begin;
create or replace function public.register_device(p_token text,p_id uuid,p_platform text,p_encrypted text,p_locale text) returns uuid language plpgsql security definer set search_path='' as $$
declare o public.orders; n int;
begin
 select * into o from public.orders where token=p_token and expires_at>now() for update;
 if not found or o.status in ('collected','cancelled','expired') then raise exception 'ORDER_EXPIRED'; end if;
 if length(p_encrypted)>12000 or p_encrypted is null then raise exception 'INVALID_INPUT'; end if;
 if exists(select 1 from public.devices where id=p_id and order_id<>o.id) then raise exception 'DEVICE_CONFLICT'; end if;
 select count(*) into n from public.devices where order_id=o.id and id<>p_id and active;
 if n>=3 then raise exception 'DEVICE_LIMIT'; end if;
 insert into public.devices(id,order_id,platform,encrypted_payload,locale) values(p_id,o.id,p_platform,p_encrypted,p_locale) on conflict(id) do update set encrypted_payload=excluded.encrypted_payload,locale=excluded.locale,active=true;
 insert into public.delivery_jobs(order_id,device_id,version) values(o.id,p_id,o.version) on conflict(device_id,version) do nothing;
 return p_id;
end; $$;
commit;
