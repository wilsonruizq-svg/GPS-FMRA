-- GPS-FMRA — GF-76: historial acotado por grupo (group_id)
-- =====================================================================
-- Problema: location_history no tenía group_id; al estar en 2 grupos las
-- mismas filas salían en el historial de ambos.
--
-- Fix:
--   1) Columna group_id (FK family_groups)
--   2) Backfill: copia filas sin grupo a cada membresía activa; borra nulls
--   3) RPCs filtran h.group_id = p_group_id
--   4) Trigger muestrea UNA fila por membresía activa del usuario
--   5) INSERT RLS: solo si eres miembro activo de ese group_id
--
-- APPLY (Wilson) — SQL Editor → pegar TODO → Run.
-- Éxito: location_history_group_scope_ok = true
-- Idempotente. No incluye secretos.

-- Helper distancia (idempotente; también en from-updates).
create or replace function public._history_distance_m(
  lat1 double precision,
  lon1 double precision,
  lat2 double precision,
  lon2 double precision
)
returns double precision
language sql
immutable
parallel safe
as $$
  select case
    when lat1 is null or lon1 is null or lat2 is null or lon2 is null then null
    else (
      6371000.0 * 2.0 * asin(
        sqrt(
          power(sin(radians(lat2 - lat1) / 2.0), 2) +
          cos(radians(lat1)) * cos(radians(lat2)) *
          power(sin(radians(lon2 - lon1) / 2.0), 2)
        )
      )
    )
  end;
$$;

-- ---------------------------------------------------------------------------
-- 1) Columna + índice
-- ---------------------------------------------------------------------------
alter table public.location_history
  add column if not exists group_id uuid references public.family_groups (id) on delete cascade;

create index if not exists location_history_group_user_recorded_idx
  on public.location_history (group_id, user_id, recorded_at desc);

-- ---------------------------------------------------------------------------
-- 2) Backfill: filas legacy (group_id null) → una por membresía activa
-- ---------------------------------------------------------------------------
insert into public.location_history (user_id, group_id, lat, lon, accuracy_m, recorded_at, created_at)
select
  h.user_id,
  gm.group_id,
  h.lat,
  h.lon,
  h.accuracy_m,
  h.recorded_at,
  h.created_at
from public.location_history h
join public.group_memberships gm
  on gm.user_id = h.user_id
 and gm.status = 'active'
where h.group_id is null
  and not exists (
    select 1
    from public.location_history x
    where x.user_id = h.user_id
      and x.group_id = gm.group_id
      and x.recorded_at = h.recorded_at
      and x.lat = h.lat
      and x.lon = h.lon
  );

delete from public.location_history where group_id is null;

-- ---------------------------------------------------------------------------
-- 3) NOT NULL cuando ya no quedan nulls (si tabla vacía, skip)
-- ---------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from public.location_history limit 1)
     and not exists (select 1 from public.location_history where group_id is null) then
    alter table public.location_history
      alter column group_id set not null;
  elsif not exists (select 1 from public.location_history limit 1) then
    alter table public.location_history
      alter column group_id set not null;
  end if;
exception
  when others then
    -- Si aún hay nulls raros, dejamos nullable; RPCs filtran group_id = p_group_id.
    null;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4) RLS INSERT: propio + miembro activo del group_id
-- ---------------------------------------------------------------------------
drop policy if exists location_history_insert_own on public.location_history;
create policy location_history_insert_own
  on public.location_history for insert to authenticated
  with check (
    user_id = auth.uid()
    and group_id is not null
    and public.is_active_member(group_id, auth.uid())
  );

-- SELECT own-only se mantiene (admin lee vía security definer RPC).
drop policy if exists location_history_select_own on public.location_history;
create policy location_history_select_own
  on public.location_history for select to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 5) RPCs: filtrar por group_id
-- ---------------------------------------------------------------------------
create or replace function public.list_group_location_history(
  p_group_id uuid,
  p_hours integer default 720,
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
  v_hours integer := greatest(1, least(coalesce(p_hours, 720), 720));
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
  left join public.profiles p on p.id = h.user_id
  where h.user_id = v_uid
    and h.group_id = p_group_id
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
  p_hours integer default 720,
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
  p_hours integer default 720,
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
  v_hours integer := greatest(1, least(coalesce(p_hours, 720), 720));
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
    and h.group_id = p_group_id
    and h.recorded_at >= (now() at time zone 'utc') - make_interval(hours => v_hours)
  order by h.recorded_at desc
  limit v_limit;
end;
$$;

revoke all on function public.list_member_location_history(uuid, uuid, integer, integer) from public;
revoke all on function public.list_member_location_history(uuid, uuid, integer, integer) from anon;
grant execute on function public.list_member_location_history(uuid, uuid, integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- 6) Trigger: una muestra por membresía activa (scoped)
-- ---------------------------------------------------------------------------
create or replace function public.location_updates_sample_history()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  r record;
  v_last_lat double precision;
  v_last_lon double precision;
  v_last_at timestamptz;
  v_dist double precision;
  v_min_interval interval := interval '5 minutes';
  v_static_m double precision := 8.0;
  v_significant_m double precision := 50.0;
  v_should boolean;
begin
  if new.user_id is null or new.lat is null or new.lon is null then
    return new;
  end if;
  if new.recorded_at is null then
    new.recorded_at := now();
  end if;

  for r in
    select gm.group_id
    from public.group_memberships gm
    where gm.user_id = new.user_id
      and gm.status = 'active'
  loop
    v_last_lat := null;
    v_last_lon := null;
    v_last_at := null;
    v_should := false;

    select h.lat, h.lon, h.recorded_at
      into v_last_lat, v_last_lon, v_last_at
    from public.location_history h
    where h.user_id = new.user_id
      and h.group_id = r.group_id
    order by h.recorded_at desc
    limit 1;

    if v_last_at is null then
      v_should := true;
    else
      v_dist := public._history_distance_m(v_last_lat, v_last_lon, new.lat, new.lon);

      if v_dist is not null
         and v_dist < v_static_m
         and new.recorded_at <= v_last_at + interval '90 seconds' then
        v_should := false;
      elsif v_dist is not null and v_dist >= v_significant_m then
        v_should := true;
      elsif new.recorded_at < v_last_at + v_min_interval then
        v_should := false;
      elsif v_dist is not null and v_dist <= v_static_m then
        v_should := false;
      else
        v_should := true;
      end if;
    end if;

    if v_should then
      insert into public.location_history (
        user_id, group_id, lat, lon, accuracy_m, recorded_at
      ) values (
        new.user_id, r.group_id, new.lat, new.lon, new.accuracy_m, new.recorded_at
      );
    end if;
  end loop;

  return new;
end;
$$;

drop trigger if exists location_updates_sample_history_trg on public.location_updates;
create trigger location_updates_sample_history_trg
  after insert or update of lat, lon, recorded_at, accuracy_m
  on public.location_updates
  for each row
  execute function public.location_updates_sample_history();

comment on column public.location_history.group_id is
  'Grupo al que pertenece el punto de historial (no global por usuario).';

notify pgrst, 'reload schema';

select
  exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'location_history'
      and column_name = 'group_id'
  ) as location_history_group_scope_ok,
  (
    select pg_get_functiondef(
      'public.list_member_location_history(uuid,uuid,integer,integer)'::regprocedure
    ) like '%h.group_id = p_group_id%'
  ) as rpc_filters_group_id;
