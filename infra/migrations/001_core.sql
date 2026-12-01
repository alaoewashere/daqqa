-- Daqqa M0/M1. Run once in a NEW Supabase project's SQL editor.
-- Functions use explicit schemas and fixed search_path:
-- https://supabase.com/docs/guides/database/functions
begin;
create table public.tenants(id uuid primary key default gen_random_uuid(),name text not null,name_ar text not null,shirt_text text not null default 'DAQQA' check(char_length(shirt_text)<=14),brand_primary text not null default '#B94733' check(brand_primary ~ '^#[0-9A-Fa-f]{6}$'),created_at timestamptz not null default now());
create table public.branches(id uuid primary key default gen_random_uuid(),tenant_id uuid not null references public.tenants on delete cascade,name text not null,timezone text not null default 'Asia/Riyadh',created_at timestamptz not null default now(),unique(id,tenant_id));
create table public.staff(user_id uuid primary key references auth.users on delete cascade,tenant_id uuid not null references public.tenants,branch_id uuid not null,role text not null check(role in ('owner','staff')),foreign key(branch_id,tenant_id) references public.branches(id,tenant_id));
create table public.order_counters(branch_id uuid not null references public.branches on delete cascade,local_day date not null,last_number int not null,primary key(branch_id,local_day));
create table public.orders(id uuid primary key default gen_random_uuid(),branch_id uuid not null references public.branches on delete cascade,number int not null,local_day date not null,token text not null unique check(token ~ '^[a-f0-9]{64}$'),status text not null default 'created' check(status in ('created','preparing','ready','collected','cancelled','expired')),version int not null default 1,created_at timestamptz not null default now(),preparing_at timestamptz,ready_at timestamptz,collected_at timestamptz,ended_at timestamptz,expires_at timestamptz not null default now()+interval '24 hours',unique(branch_id,local_day,number));
create index orders_branch_created on public.orders(branch_id,created_at desc);
create table public.order_events(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders on delete cascade,actor uuid references auth.users on delete set null,type text not null,idempotency_key uuid not null,at timestamptz not null default now(),unique(actor,idempotency_key));
create table public.dispatch_outbox(id uuid primary key default gen_random_uuid(),event_id uuid not null unique references public.order_events on delete cascade,order_id uuid not null references public.orders on delete cascade,version int not null,status text not null,created_at timestamptz not null default now(),processed_at timestamptz);
-- The outbox records future delivery work atomically; no push worker in M1.
create function public.can_access_branch(p_branch uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.staff s join public.branches b on b.tenant_id=s.tenant_id where s.user_id=auth.uid() and b.id=p_branch and (s.role='owner' or s.branch_id=b.id)); $$;
create function public.my_tenant() returns uuid language sql stable security definer set search_path='' as $$ select tenant_id from public.staff where user_id=auth.uid(); $$;
alter table public.tenants enable row level security;
alter table public.branches enable row level security;
alter table public.staff enable row level security;
alter table public.orders enable row level security;
alter table public.order_counters enable row level security;
alter table public.order_events enable row level security;
alter table public.dispatch_outbox enable row level security;
create policy own_tenant on public.tenants for select to authenticated using(id=public.my_tenant());
create policy own_branches on public.branches for select to authenticated using(public.can_access_branch(id));
create policy own_membership on public.staff for select to authenticated using(user_id=auth.uid());
create policy own_orders on public.orders for select to authenticated using(public.can_access_branch(branch_id));
create policy own_events on public.order_events for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id and public.can_access_branch(o.branch_id)));
revoke all on public.tenants,public.branches,public.staff,public.orders,public.order_counters,public.order_events,public.dispatch_outbox from anon,authenticated;
grant select on public.tenants,public.branches,public.staff,public.orders,public.order_events to authenticated;

create function public.onboard_cafe(p_name text,p_name_ar text,p_branch text,p_timezone text) returns uuid language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_tenant uuid; v_branch uuid;
begin
 if v_user is null then raise exception 'UNAUTHORIZED'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text,0));
 select branch_id into v_branch from public.staff where user_id=v_user;
 if found then return v_branch; end if;
 if char_length(trim(p_name)) not between 2 and 60 or char_length(trim(p_name_ar)) not between 2 and 60 or char_length(trim(p_branch)) not between 2 and 60 then raise exception 'INVALID_INPUT'; end if;
 if not exists(select 1 from pg_catalog.pg_timezone_names where name=p_timezone) then raise exception 'INVALID_TIMEZONE'; end if;
 insert into public.tenants(name,name_ar) values(trim(p_name),trim(p_name_ar)) returning id into v_tenant;
 insert into public.branches(tenant_id,name,timezone) values(v_tenant,trim(p_branch),p_timezone) returning id into v_branch;
 insert into public.staff(user_id,tenant_id,branch_id,role) values(v_user,v_tenant,v_branch,'owner');
 return v_branch;
end; $$;

create function public.create_order(p_branch uuid,p_key uuid) returns public.orders language plpgsql security definer set search_path='' as $$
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
 insert into public.order_counters(branch_id,local_day,last_number) values(p_branch,v_day,1) on conflict(branch_id,local_day) do update set last_number=public.order_counters.last_number+1 returning last_number into v_number;
 insert into public.orders(branch_id,number,local_day,token) values(p_branch,v_number,v_day,replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','')) returning * into v_order;
 insert into public.order_events(order_id,actor,type,idempotency_key) values(v_order.id,v_user,'created',p_key);
 return v_order;
end; $$;

create function public.transition_order(p_order uuid,p_to text,p_key uuid,p_expected_version int) returns public.orders language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_order public.orders; v_event public.order_events; v_event_id uuid;
begin
 if v_user is null then raise exception 'UNAUTHORIZED'; end if;
 if p_key is null or p_expected_version is null then raise exception 'INVALID_INPUT'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text||p_key::text,0));
 select * into v_order from public.orders where id=p_order for update;
 if not found or not public.can_access_branch(v_order.branch_id) then raise exception 'FORBIDDEN'; end if;
 select * into v_event from public.order_events where actor=v_user and idempotency_key=p_key;
 if found then
  if v_event.order_id<>p_order or v_event.type<>p_to then raise exception 'IDEMPOTENCY_CONFLICT'; end if;
  return v_order;
 end if;
 if (select count(*) from public.order_events where actor=v_user and at>now()-interval '1 minute')>=120 then raise exception 'RATE_LIMITED'; end if;
 if v_order.version<>p_expected_version then raise exception 'VERSION_CONFLICT'; end if;
 if v_order.expires_at<=now() then raise exception 'ORDER_EXPIRED'; end if;
 if not ((v_order.status='created' and p_to in ('preparing','cancelled')) or (v_order.status='preparing' and p_to in ('ready','cancelled')) or (v_order.status='ready' and p_to in ('collected','cancelled'))) then raise exception 'INVALID_TRANSITION'; end if;
 update public.orders set status=p_to,version=version+1,
 preparing_at=case when p_to='preparing' then now() else preparing_at end,
 ready_at=case when p_to='ready' then now() else ready_at end,
 collected_at=case when p_to='collected' then now() else collected_at end,
 ended_at=case when p_to in ('collected','cancelled') then now() else ended_at end,
 expires_at=case when p_to in ('collected','cancelled') then now()+interval '5 minutes' else expires_at end
 where id=p_order returning * into v_order;
 insert into public.order_events(order_id,actor,type,idempotency_key) values(p_order,v_user,p_to,p_key) returning id into v_event_id;
 insert into public.dispatch_outbox(event_id,order_id,version,status) values(v_event_id,p_order,v_order.version,p_to);
 return v_order;
end; $$;

-- Public capability lookup: no table grants, no tenant/customer enumeration.
-- Token is 244 random bits. Return only customer-safe fields, never token or actor.
create function public.customer_order(p_token text) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',o.id,'number',o.number,'status',o.status,'version',o.version,'created_at',o.created_at,'expires_at',o.expires_at,'cafe_name',t.name,'cafe_name_ar',t.name_ar,'shirt_text',t.shirt_text,'brand_primary',t.brand_primary,'branch_name',b.name)
 from public.orders o join public.branches b on b.id=o.branch_id join public.tenants t on t.id=b.tenant_id where o.token=p_token and p_token ~ '^[a-f0-9]{64}$' and o.expires_at>now();
$$;
-- Run hourly by trusted scheduled job; service_role only. Never expose to browser.
create function public.cleanup_orders() returns void language plpgsql security definer set search_path='' as $$
begin
 update public.orders set status='expired',version=version+1,ended_at=now() where expires_at<=now() and status in ('created','preparing','ready');
 delete from public.orders where coalesce(ended_at,created_at)<now()-interval '24 hours';
 delete from public.order_counters where local_day<current_date-2;
end; $$;
revoke execute on function public.can_access_branch(uuid),public.my_tenant(),public.onboard_cafe(text,text,text,text),public.create_order(uuid,uuid),public.transition_order(uuid,text,uuid,int),public.customer_order(text),public.cleanup_orders() from public,anon,authenticated;
grant execute on function public.can_access_branch(uuid),public.my_tenant(),public.onboard_cafe(text,text,text,text),public.create_order(uuid,uuid),public.transition_order(uuid,text,uuid,int) to authenticated;
grant execute on function public.customer_order(text) to anon,authenticated;
grant execute on function public.cleanup_orders() to service_role;
commit;
