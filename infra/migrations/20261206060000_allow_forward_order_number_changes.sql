begin;

create or replace function public.set_order_start(p_branch uuid,p_start_number int)
returns int language plpgsql security definer set search_path='' as $$
declare v_day date; v_next int;
begin
 if not public.can_access_branch(p_branch) then raise exception 'FORBIDDEN'; end if;
 if p_start_number is null or p_start_number not between 1 and 999999999 then raise exception 'INVALID_START_NUMBER'; end if;
 select (now() at time zone b.timezone)::date into v_day from public.branches b where b.id=p_branch;
 if v_day is null then raise exception 'FORBIDDEN'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_branch::text||v_day::text,0));
 select greatest(
  coalesce((select c.last_number+1 from public.order_counters c where c.branch_id=p_branch and c.local_day=v_day),1),
  coalesce((select max(o.number)+1 from public.orders o where o.branch_id=p_branch and o.local_day=v_day),1)
 ) into v_next;
 if p_start_number<v_next then raise exception 'ORDER_NUMBER_TOO_LOW'; end if;
 insert into public.order_counters(branch_id,local_day,last_number)
 values(p_branch,v_day,p_start_number-1)
 on conflict(branch_id,local_day) do update set last_number=excluded.last_number;
 return p_start_number;
end; $$;

revoke execute on function public.set_order_start(uuid,int) from public,anon,authenticated;
grant execute on function public.set_order_start(uuid,int) to authenticated;

commit;
