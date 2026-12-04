-- Return the persisted order lifecycle timestamps to App Clip clients.
-- The elapsed clock itself starts on each device when tracking begins; ended_at is the
-- authoritative handoff time used to freeze that device's clock.
begin;

create or replace function public.customer_order(p_token text) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',o.id,
  'number',o.number,
  'status',o.status,
  'version',o.version,
  'created_at',o.created_at,
  'preparing_at',o.preparing_at,
  'ready_at',o.ready_at,
  'collected_at',o.collected_at,
  'ended_at',o.ended_at,
  'expires_at',o.expires_at,
  'cafe_name',t.name,
  'cafe_name_ar',t.name_ar,
  'shirt_text',t.shirt_text,
  'brand_primary',t.brand_primary,
  'branch_name',b.name,
  'notification_locale',t.notification_locale
 )
 from public.orders o
 join public.branches b on b.id=o.branch_id
 join public.tenants t on t.id=b.tenant_id
 where o.token=p_token and p_token ~ '^[a-f0-9]{64}$' and o.expires_at>now();
$$;

commit;
