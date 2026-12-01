begin;
alter table public.orders add column push_timestamp bigint not null default floor(extract(epoch from now()));
alter table public.devices add column active boolean not null default true;
create table public.deliveries(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders on delete cascade,device_id uuid references public.devices on delete set null,version int not null,attempt int not null,status text not null,provider_code text,latency_ms int,at timestamptz not null default now());
alter table public.deliveries enable row level security;
revoke all on public.deliveries from anon,authenticated;
grant all on public.deliveries to service_role;
grant select on public.deliveries to authenticated;
create policy own_deliveries on public.deliveries for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id and public.can_access_branch(o.branch_id)));
create index deliveries_order on public.deliveries(order_id,at desc);
create function public.order_push_clock() returns trigger language plpgsql set search_path='' as $$ begin if new.version>old.version then new.push_timestamp=greatest(old.push_timestamp+1,floor(extract(epoch from clock_timestamp()))::bigint);end if;return new;end; $$;
create trigger order_push_clock before update on public.orders for each row execute function public.order_push_clock();
create or replace function public.enqueue_delivery() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.delivery_jobs(order_id,device_id,version) select new.order_id,d.id,new.version from public.devices d where d.order_id=new.order_id and d.active on conflict(device_id,version) do nothing;return new;end; $$;
create or replace function public.cleanup_orders() returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; e uuid;
begin
 for o in update public.orders set status='expired',version=version+1,ended_at=now() where expires_at<=now() and status in ('created','preparing','ready') returning * loop
 insert into public.order_events(order_id,type,idempotency_key) values(o.id,'expired',gen_random_uuid()) returning id into e;
 insert into public.dispatch_outbox(event_id,order_id,version,status) values(e,o.id,o.version,'expired');
 end loop;
 delete from public.orders where coalesce(ended_at,created_at)<now()-interval '24 hours';
 delete from public.order_counters where local_day<current_date-2;
end; $$;
revoke execute on function public.order_push_clock() from public,anon,authenticated;
-- Supabase bootstrap helper is an event trigger, never a client API.
do $$ begin if to_regprocedure('public.rls_auto_enable()') is not null then execute 'revoke execute on function public.rls_auto_enable() from public, anon, authenticated';end if;end; $$;
commit;
