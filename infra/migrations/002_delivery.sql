begin;
create table public.devices(id uuid primary key,order_id uuid not null references public.orders on delete cascade,platform text not null check(platform in ('web_push','ios_live_activity')),encrypted_payload text not null,locale text not null check(locale in ('ar','en')),created_at timestamptz not null default now(),unique(id,order_id));
create index devices_order on public.devices(order_id);
create table public.delivery_jobs(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders on delete cascade,device_id uuid not null references public.devices on delete cascade,version int not null,status text not null default 'pending' check(status in ('pending','sending','accepted','failed','gone','superseded')),attempt int not null default 0,available_at timestamptz not null default now(),lease_id uuid,lease_until timestamptz,provider_code text,latency_ms int,created_at timestamptz not null default now(),unique(device_id,version));
create index jobs_available on public.delivery_jobs(available_at) where status in ('pending','sending');
create index jobs_order on public.delivery_jobs(order_id);
alter table public.devices enable row level security;
alter table public.delivery_jobs enable row level security;
revoke all on public.devices,public.delivery_jobs from anon,authenticated;
grant all on public.devices,public.delivery_jobs to service_role;
grant select on public.orders,public.tenants,public.branches,public.dispatch_outbox to service_role;
grant update on public.dispatch_outbox to service_role;
grant select on public.delivery_jobs to authenticated;
create policy own_delivery_status on public.delivery_jobs for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id and public.can_access_branch(o.branch_id)));
create function public.enqueue_delivery() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.delivery_jobs(order_id,device_id,version) select new.order_id,d.id,new.version from public.devices d where d.order_id=new.order_id on conflict(device_id,version) do nothing;
 return new;
end; $$;
create trigger enqueue_order_delivery after insert on public.dispatch_outbox for each row execute function public.enqueue_delivery();
create function public.register_device(p_token text,p_id uuid,p_platform text,p_encrypted text,p_locale text) returns uuid language plpgsql security definer set search_path='' as $$
declare o public.orders; n int;
begin
 select * into o from public.orders where token=p_token and expires_at>now() for update;
 if not found or o.status in ('collected','cancelled','expired') then raise exception 'ORDER_EXPIRED'; end if;
 if length(p_encrypted)>12000 or p_encrypted is null then raise exception 'INVALID_INPUT'; end if;
 if exists(select 1 from public.devices where id=p_id and order_id<>o.id) then raise exception 'DEVICE_CONFLICT'; end if;
 select count(*) into n from public.devices where order_id=o.id and id<>p_id;
 if n>=3 then raise exception 'DEVICE_LIMIT'; end if;
 insert into public.devices(id,order_id,platform,encrypted_payload,locale) values(p_id,o.id,p_platform,p_encrypted,p_locale) on conflict(id) do update set encrypted_payload=excluded.encrypted_payload,locale=excluded.locale;
 insert into public.delivery_jobs(order_id,device_id,version) values(o.id,p_id,o.version) on conflict(device_id,version) do nothing;
 return p_id;
end; $$;
create function public.unregister_device(p_token text,p_id uuid) returns void language sql security definer set search_path='' as $$ delete from public.devices where id=p_id and order_id in(select id from public.orders where token=p_token and expires_at>now()); $$;
create function public.claim_deliveries(p_limit int default 30) returns setof public.delivery_jobs language sql security definer set search_path='' as $$
 update public.delivery_jobs j set status='sending',attempt=attempt+1,lease_id=gen_random_uuid(),lease_until=now()+interval '45 seconds'
 where id in(select id from public.delivery_jobs where (status='pending' and available_at<=now()) or (status='sending' and lease_until<now()) order by available_at for update skip locked limit least(greatest(p_limit,1),50)) returning j.*;
$$;
create function public.reping_order(p_order uuid,p_key uuid) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders;
begin
 select * into o from public.orders where id=p_order for update;
 if not found or not public.can_access_branch(o.branch_id) then raise exception 'FORBIDDEN'; end if;
 if o.status<>'ready' or o.expires_at<=now() then raise exception 'ORDER_EXPIRED'; end if;
 if exists(select 1 from public.order_events where actor=auth.uid() and idempotency_key=p_key) then return; end if;
 if exists(select 1 from public.order_events where order_id=p_order and type='reping' and at>now()-interval '15 seconds') then raise exception 'RATE_LIMITED'; end if;
 insert into public.order_events(order_id,actor,type,idempotency_key) values(p_order,auth.uid(),'reping',p_key);
 update public.delivery_jobs set status='pending',attempt=0,available_at=now(),lease_id=null,lease_until=null where order_id=p_order and version=o.version and status<>'sending';
end; $$;
revoke execute on function public.enqueue_delivery(),public.register_device(text,uuid,text,text,text),public.unregister_device(text,uuid),public.claim_deliveries(int),public.reping_order(uuid,uuid) from public,anon,authenticated;
grant execute on function public.register_device(text,uuid,text,text,text),public.unregister_device(text,uuid),public.claim_deliveries(int) to service_role;
grant execute on function public.reping_order(uuid,uuid) to authenticated;
commit;
