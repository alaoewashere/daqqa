begin;
alter table public.tenants
 add column notification_locale text not null default 'ar'
 check (notification_locale in ('ar','en','tr'));

alter table public.devices drop constraint if exists devices_locale_check;
alter table public.devices add constraint devices_locale_check
 check (locale in ('ar','en','tr')) not valid;
alter table public.devices validate constraint devices_locale_check;

-- Preserve the original onboarding RPC for older clients. New clients pass the cafe's chosen alert language.
create function public.onboard_cafe_with_locale(
 p_name text,p_name_ar text,p_branch text,p_timezone text,p_notification_locale text
) returns uuid language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_tenant uuid; v_branch uuid;
begin
 if v_user is null then raise exception 'UNAUTHORIZED'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text,0));
 select branch_id into v_branch from public.staff where user_id=v_user;
 if found then return v_branch; end if;
 if char_length(trim(p_name)) not between 2 and 60
   or char_length(trim(p_name_ar)) not between 2 and 60
   or char_length(trim(p_branch)) not between 2 and 60 then raise exception 'INVALID_INPUT'; end if;
 if not exists(select 1 from pg_catalog.pg_timezone_names where name=p_timezone) then raise exception 'INVALID_TIMEZONE'; end if;
 if p_notification_locale is null or p_notification_locale not in ('ar','en','tr') then raise exception 'INVALID_NOTIFICATION_LOCALE'; end if;
 insert into public.tenants(name,name_ar,notification_locale)
 values(trim(p_name),trim(p_name_ar),p_notification_locale) returning id into v_tenant;
 insert into public.branches(tenant_id,name,timezone) values(v_tenant,trim(p_branch),p_timezone) returning id into v_branch;
 insert into public.staff(user_id,tenant_id,branch_id,role) values(v_user,v_tenant,v_branch,'owner');
 return v_branch;
end; $$;

revoke execute on function public.onboard_cafe_with_locale(text,text,text,text,text) from public,anon,authenticated;
grant execute on function public.onboard_cafe_with_locale(text,text,text,text,text) to authenticated;

create or replace function public.customer_order(p_token text) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',o.id,'number',o.number,'status',o.status,'version',o.version,
  'created_at',o.created_at,'expires_at',o.expires_at,
  'cafe_name',t.name,'cafe_name_ar',t.name_ar,'shirt_text',t.shirt_text,
  'brand_primary',t.brand_primary,'branch_name',b.name,
  'notification_locale',t.notification_locale
 )
 from public.orders o
 join public.branches b on b.id=o.branch_id
 join public.tenants t on t.id=b.tenant_id
 where o.token=p_token and p_token ~ '^[a-f0-9]{64}$' and o.expires_at>now();
$$;
commit;