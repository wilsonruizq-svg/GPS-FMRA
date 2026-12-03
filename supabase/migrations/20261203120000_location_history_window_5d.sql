-- GPS-FMRA — GF-80 / APPLY 2: ventana visible 5 días (120 h)
-- =====================================================================
-- Almacenamiento: sin purge (filas antiguas se conservan).
-- Lectura RPC: default y máximo 120 horas. Limit default 2000 / máx 5000.
-- APPLY (Wilson) — SQL Editor → pegar TODO → Run.
-- Éxito: location_history_window_5d_ok = true
-- Idempotente. No incluye secretos.
--
-- Orden: 1) from_updates  2) ESTE  3) group_scope
-- Si ya corriste group_scope (con 720), corre ESTE otra vez al final.

create or replace function public.list_group_location_history(
  p_group_id uuid,
  p_hours integer default 120,
  p_limit integer default 2000
)
returns table (
  id uuid,
  user_id uuid,
  lat double precision,
  lon double precision,
  accuracy_m double precision,
  recorded_at timestamptz,
  display_name text
)
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_hours integer := greatest(1, least(coalesce(p_hours, 120), 120));
  v_limit integer := greatest(1, least(coalesce(p_limit, 2000), 5000));
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;
  if not public.is_active_member(p_group_id, v_uid) then
    raise exception 'not a group member';
  end if;

  return query
  select
    h.id,
    h.user_id,
    h.lat,
    h.lon,
    h.accuracy_m,
    h.recorded_at,
    p.display_name
  from public.location_history h
  join public.group_memberships gm
    on gm.user_id = h.user_id
   and gm.group_id = p_group_id
   and gm.status = 'active'
  left join public.profiles p on p.id = h.user_id
  where h.user_id = v_uid
    and h.recorded_at >= (now() at time zone 'utc') - make_interval(hours => v_hours)
  order by h.recorded_at desc
  limit v_limit;
end;
$$;

revoke all on function public.list_group_location_history(uuid, integer, integer) from public;
revoke all on function public.list_group_location_history(uuid, integer, integer) from anon;
grant execute on function public.list_group_location_history(uuid, integer, integer) to authenticated;

create or replace function public.list_own_location_history(
  p_group_id uuid,
  p_hours integer default 120,
  p_limit integer default 2000
)
returns table (
  id uuid,
  user_id uuid,
  lat double precision,
  lon double precision,
  accuracy_m double precision,
  recorded_at timestamptz,
  display_name text
)
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select * from public.list_group_location_history(p_group_id, p_hours, p_limit);
$$;

revoke all on function public.list_own_location_history(uuid, integer, integer) from public;
revoke all on function public.list_own_location_history(uuid, integer, integer) from anon;
grant execute on function public.list_own_location_history(uuid, integer, integer) to authenticated;

create or replace function public.list_member_location_history(
  p_group_id uuid,
  p_user_id uuid,
  p_hours integer default 120,
  p_limit integer default 2000
)
returns table (
  id uuid,
  user_id uuid,
  lat double precision,
  lon double precision,
  accuracy_m double precision,
  recorded_at timestamptz,
  display_name text
)
language plpgsql
stable
security definer
set search_path = public
set row_security = off
as $$
declare
  v_hours integer := greatest(1, least(coalesce(p_hours, 120), 120));
  v_limit integer := greatest(1, least(coalesce(p_limit, 2000), 5000));
  v_uid uuid := auth.uid();
  v_target uuid := p_user_id;
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;
  if p_group_id is null or v_target is null then
    raise exception 'group and user required';
  end if;
  if not public.is_active_member(p_group_id, v_uid) then
    raise exception 'not a group member';
  end if;

  if v_target <> v_uid and not public.is_group_admin(p_group_id, v_uid) then
    raise exception 'not allowed to view this member history';
  end if;

  if not public.is_active_member(p_group_id, v_target) then
    raise exception 'target is not an active member';
  end if;

  return query
  select
    h.id,
    h.user_id,
    h.lat,
    h.lon,
    h.accuracy_m,
    h.recorded_at,
    p.display_name
  from public.location_history h
  left join public.profiles p on p.id = h.user_id
  where h.user_id = v_target
    and h.recorded_at >= (now() at time zone 'utc') - make_interval(hours => v_hours)
  order by h.recorded_at desc
  limit v_limit;
end;
$$;

revoke all on function public.list_member_location_history(uuid, uuid, integer, integer) from public;
revoke all on function public.list_member_location_history(uuid, uuid, integer, integer) from anon;
grant execute on function public.list_member_location_history(uuid, uuid, integer, integer) to authenticated;

notify pgrst, 'reload schema';

select
  (
    select pg_get_functiondef(
      'public.list_member_location_history(uuid,uuid,integer,integer)'::regprocedure
    ) like '%least(coalesce(p_hours, 120), 120)%'
  ) as location_history_window_5d_ok;
