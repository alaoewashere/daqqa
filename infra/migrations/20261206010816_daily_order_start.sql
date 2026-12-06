begin;

-- Serialize the first order against a simultaneous start-number update.
create or replace function public.create_order(p_branch uuid,p_key uuid) returns public.orders language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_order public.orders; v_day date; v_number int; v_event public.order_events;
begin
 if not public.can_access_branch(p_branch) then raise exception 'FORBIDDEN'; end if;
 if p_key is null then raise exception 'INVALID_INPUT'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text||p_key::text,0));
 select * into v_event from public.order_events where actor=v_user and idempotency_key=p_key;
 if found then
  select * into v_order from public.orders where id=v_event.order_id;
  if v_event.type<>'created' or v_order.branch_id<>p_branch then raise exception 'IDEMPOTENCY_CONFLICT'; end if;
  return v_order;
 end if;
 if (select count(*) from public.order_events where actor=v_user and at>now()-interval '1 minute')>=120 then raise exception 'RATE_LIMITED'; end if;
 select (now() at time zone timezone)::date into v_day from public.branches where id=p_branch;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_branch::text||v_day::text,0));
 insert into public.order_counters(branch_id,local_day,last_number) values(p_branch,v_day,1) on conflict(branch_id,local_day) do update set last_number=public.order_counters.last_number+1 returning last_number into v_number;
 insert into public.orders(branch_id,number,local_day,token) values(p_branch,v_number,v_day,replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','')) returning * into v_order;
 insert into public.order_events(order_id,actor,type,idempotency_key) values(v_order.id,v_user,'created',p_key);
 return v_order;
end; $$;

create or replace function public.order_numbering(p_branch uuid)
returns table(next_number int, can_set_start boolean)
language plpgsql stable security definer set search_path='' as $$
declare v_day date;
begin
 if not public.can_access_branch(p_branch) then raise exception 'FORBIDDEN'; end if;
 select (now() at time zone b.timezone)::date into v_day from public.branches b where b.id=p_branch;
 if v_day is null then raise exception 'FORBIDDEN'; end if;
 return query
 select coalesce(c.last_number + 1, 1), c.branch_id is null
 from (select p_branch as branch_id) requested
 left join public.order_counters c on c.branch_id=requested.branch_id and c.local_day=v_day;
end; $$;

create or replace function public.set_order_start(p_branch uuid,p_start_number int)
returns int language plpgsql security definer set search_path='' as $$
declare v_day date;
begin
 if not public.can_access_branch(p_branch) then raise exception 'FORBIDDEN'; end if;
 if p_start_number is null or p_start_number not between 1 and 999999999 then raise exception 'INVALID_START_NUMBER'; end if;
 select (now() at time zone b.timezone)::date into v_day from public.branches b where b.id=p_branch;
 if v_day is null then raise exception 'FORBIDDEN'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_branch::text||v_day::text,0));
 if exists(select 1 from public.orders o where o.branch_id=p_branch and o.local_day=v_day) then
  raise exception 'ORDER_NUMBER_LOCKED';
 end if;
 insert into public.order_counters(branch_id,local_day,last_number)
 values(p_branch,v_day,p_start_number-1)
 on conflict(branch_id,local_day) do update set last_number=excluded.last_number;
 return p_start_number;
end; $$;

revoke execute on function public.order_numbering(uuid),public.set_order_start(uuid,int) from public,anon,authenticated;
grant execute on function public.order_numbering(uuid),public.set_order_start(uuid,int) to authenticated;
commit;
