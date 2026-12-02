begin;
-- Explicit grants + branch-scoped RLS: https://supabase.com/docs/guides/database/postgres/row-level-security
alter table public.branches add column google_review_url text check(google_review_url is null or (char_length(google_review_url)<=1000 and google_review_url ~ '^https://(g\.page|maps\.app\.goo\.gl|search\.google\.com|www\.google\.com|google\.com|maps\.google\.com)/'));
grant update(google_review_url) on public.branches to authenticated;
create policy owner_review_link on public.branches for update to authenticated using(exists(select 1 from public.staff s where s.user_id=auth.uid() and s.tenant_id=branches.tenant_id and s.role='owner')) with check(exists(select 1 from public.staff s where s.user_id=auth.uid() and s.tenant_id=branches.tenant_id and s.role='owner'));
-- Daily anonymous totals survive short-lived order deletion; no customer identifiers.
create table public.branch_daily_stats(branch_id uuid references public.branches on delete cascade,day date,orders bigint not null default 0,prep_seconds double precision not null default 0,prep_count bigint not null default 0,pickup_seconds double precision not null default 0,pickup_count bigint not null default 0,push_jobs bigint not null default 0,push_accepted bigint not null default 0,primary key(branch_id,day));
alter table public.branch_daily_stats enable row level security;
create policy branch_stats_read on public.branch_daily_stats for select to authenticated using(public.can_access_branch(branch_id));
revoke all on public.branch_daily_stats from anon,authenticated;
grant select on public.branch_daily_stats to authenticated;
create table public.order_reviews(id uuid primary key default gen_random_uuid(),order_id uuid unique references public.orders on delete set null,branch_id uuid not null references public.branches on delete cascade,rating int check(rating between 1 and 5),tags text[] not null default '{}' check(cardinality(tags)<=5 and tags <@ array['easy','helpful','fast','confusing','missed_alert']::text[]),google_clicked boolean not null default false,created_at timestamptz not null default now());
create index order_reviews_branch_date on public.order_reviews(branch_id,created_at desc);
alter table public.order_reviews enable row level security;
create policy branch_reviews_read on public.order_reviews for select to authenticated using(public.can_access_branch(branch_id));
revoke all on public.order_reviews from anon,authenticated;
grant select on public.order_reviews to authenticated;

create function public.capture_order_stats() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if TG_OP='INSERT' then
 insert into public.branch_daily_stats(branch_id,day,orders) values(new.branch_id,new.local_day,1) on conflict(branch_id,day) do update set orders=public.branch_daily_stats.orders+1;
 else
 if old.ready_at is null and new.ready_at is not null and new.preparing_at is not null then
 update public.branch_daily_stats set prep_seconds=prep_seconds+greatest(0,extract(epoch from new.ready_at-new.preparing_at)),prep_count=prep_count+1 where branch_id=new.branch_id and day=new.local_day;
 end if;
 if old.collected_at is null and new.collected_at is not null and new.ready_at is not null then
 update public.branch_daily_stats set pickup_seconds=pickup_seconds+greatest(0,extract(epoch from new.collected_at-new.ready_at)),pickup_count=pickup_count+1 where branch_id=new.branch_id and day=new.local_day;
 end if;
 end if;return new;
end;$$;
create trigger capture_order_stats after insert or update on public.orders for each row execute function public.capture_order_stats();
create function public.capture_push_stats() returns trigger language plpgsql security definer set search_path='' as $$
declare b uuid;d date;
begin
 select branch_id,local_day into b,d from public.orders where id=new.order_id;
 if b is null then return new;end if;
 if TG_OP='INSERT' then
 update public.branch_daily_stats set push_jobs=push_jobs+1,push_accepted=push_accepted+case when new.status='accepted' then 1 else 0 end where branch_id=b and day=d;
 elsif old.status is distinct from new.status then
 update public.branch_daily_stats set push_accepted=push_accepted+(case when new.status='accepted' then 1 else 0 end)-(case when old.status='accepted' then 1 else 0 end) where branch_id=b and day=d;
 end if;return new;
end;$$;
create trigger capture_push_stats after insert or update on public.delivery_jobs for each row execute function public.capture_push_stats();
revoke execute on function public.capture_order_stats(),public.capture_push_stats() from public,anon,authenticated;
-- Backfill only data still retained. Never fabricate deleted historical orders.
insert into public.branch_daily_stats(branch_id,day,orders,prep_seconds,prep_count,pickup_seconds,pickup_count)
select branch_id,local_day,count(*),coalesce(sum(greatest(0,extract(epoch from ready_at-preparing_at))) filter(where ready_at is not null and preparing_at is not null),0),count(*) filter(where ready_at is not null and preparing_at is not null),coalesce(sum(greatest(0,extract(epoch from collected_at-ready_at))) filter(where collected_at is not null and ready_at is not null),0),count(*) filter(where collected_at is not null and ready_at is not null) from public.orders group by branch_id,local_day;
update public.branch_daily_stats s set push_jobs=x.jobs,push_accepted=x.accepted from(select o.branch_id,o.local_day,count(*) jobs,count(*) filter(where j.status='accepted') accepted from public.delivery_jobs j join public.orders o on o.id=j.order_id group by o.branch_id,o.local_day)x where s.branch_id=x.branch_id and s.day=x.local_day;

-- Server-only capability RPC: locks the valid collected order, one immutable review per order.
create function public.record_order_review(p_token text,p_action text,p_rating int default null,p_tags text[] default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
declare o public.orders;r public.order_reviews;link text;
begin
 if p_token is null or p_token !~ '^[a-f0-9]{64}$' or p_action is null or p_action not in ('submit','skip','google') then raise exception 'INVALID_INPUT';end if;
 select * into o from public.orders where token=p_token and status='collected' and collected_at>now()-interval '24 hours' for update;
 if not found then raise exception 'REVIEW_UNAVAILABLE';end if;
 if p_action='submit' and (p_rating is null or p_rating not between 1 and 5 or p_tags is null or cardinality(p_tags)>5 or not(p_tags <@ array['easy','helpful','fast','confusing','missed_alert']::text[])) then raise exception 'INVALID_INPUT';end if;
 insert into public.order_reviews(order_id,branch_id,rating,tags) values(o.id,o.branch_id,case when p_action='submit' then p_rating end,case when p_action='submit' then p_tags else '{}' end) on conflict(order_id) do nothing;
 select * into r from public.order_reviews where order_id=o.id;
 select google_review_url into link from public.branches where id=o.branch_id;
 if p_action='google' and link is not null and not r.google_clicked then update public.order_reviews set google_clicked=true where id=r.id;end if;
 return jsonb_build_object('ok',true,'googleUrl',link,'rating',r.rating);
end;$$;
revoke execute on function public.record_order_review(text,text,int,text[]) from public,anon,authenticated;
grant execute on function public.record_order_review(text,text,int,text[]) to service_role;

-- Invoker keeps table RLS active, with an explicit branch check as well.
create function public.branch_review_analytics(p_branch uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare start_day date;today date;start_time timestamptz;result jsonb;
begin
 if not public.can_access_branch(p_branch) then raise exception 'FORBIDDEN';end if;
 select (now() at time zone timezone)::date into today from public.branches where id=p_branch;start_day:=today-29;
 select start_day::timestamp at time zone timezone into start_time from public.branches where id=p_branch;
 select jsonb_build_object('orders',coalesce(sum(orders),0),'preparation',sum(prep_seconds)/nullif(sum(prep_count),0),'pickup',sum(pickup_seconds)/nullif(sum(pickup_count),0),'accepted',100.0*sum(push_accepted)/nullif(sum(push_jobs),0)) into result from public.branch_daily_stats where branch_id=p_branch and day between start_day and today;
 return result||jsonb_build_object('googleUrl',(select google_review_url from public.branches where id=p_branch),'average',(select avg(rating) from public.order_reviews where branch_id=p_branch and created_at>=start_time),'googleClicks',(select count(*) from public.order_reviews where branch_id=p_branch and google_clicked and created_at>=start_time),'reviews',coalesce((select jsonb_agg(x) from(select id,rating,tags,created_at from public.order_reviews where branch_id=p_branch and rating is not null and created_at>=start_time order by created_at desc limit 50)x),'[]'::jsonb),'days',(select jsonb_agg(jsonb_build_object('day',d::date,'orders',coalesce(s.orders,0)) order by d) from generate_series(start_day::timestamp,today::timestamp,interval '1 day')d left join public.branch_daily_stats s on s.branch_id=p_branch and s.day=d::date));
end;$$;
revoke execute on function public.branch_review_analytics(uuid) from public,anon;
grant execute on function public.branch_review_analytics(uuid) to authenticated;
commit;
