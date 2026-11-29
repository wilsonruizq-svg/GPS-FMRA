-- GPS-FMRA — GF-76: muestrear location_history desde location_updates
-- =====================================================================
-- Problema: el cliente a veces solo hace upsert live; en background OEM el
-- isolate Dart puede no insertar historial. Este trigger copia a historial
-- con throttle (5 min / movimiento significativo), dedupe si el cliente ya
-- insertó un punto cercano.
--
-- APPLY (Wilson) — SQL Editor → pegar TODO → Run.
-- Éxito: location_history_from_updates_ok = true
-- Idempotente. No incluye secretos.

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

create or replace function public.location_updates_sample_history()
returns trigger
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  v_last_lat double precision;
  v_last_lon double precision;
  v_last_at timestamptz;
  v_dist double precision;
  v_min_interval interval := interval '5 minutes';
  v_static_m double precision := 8.0;
  v_significant_m double precision := 50.0;
begin
  if new.user_id is null or new.lat is null or new.lon is null then
    return new;
  end if;
  if new.recorded_at is null then
    new.recorded_at := now();
  end if;

  select h.lat, h.lon, h.recorded_at
    into v_last_lat, v_last_lon, v_last_at
  from public.location_history h
  where h.user_id = new.user_id
  order by h.recorded_at desc
  limit 1;

  if v_last_at is null then
    insert into public.location_history (user_id, lat, lon, accuracy_m, recorded_at)
    values (new.user_id, new.lat, new.lon, new.accuracy_m, new.recorded_at);
    return new;
  end if;

  v_dist := public._history_distance_m(v_last_lat, v_last_lon, new.lat, new.lon);

  -- Dedupe: cliente ya insertó casi el mismo punto (mismo upsert / carrera).
  if v_dist is not null
     and v_dist < v_static_m
     and new.recorded_at <= v_last_at + interval '90 seconds' then
    return new;
  end if;

  if v_dist is not null and v_dist >= v_significant_m then
    insert into public.location_history (user_id, lat, lon, accuracy_m, recorded_at)
    values (new.user_id, new.lat, new.lon, new.accuracy_m, new.recorded_at);
    return new;
  end if;

  if new.recorded_at < v_last_at + v_min_interval then
    return new;
  end if;

  if v_dist is not null and v_dist <= v_static_m then
    return new;
  end if;

  insert into public.location_history (user_id, lat, lon, accuracy_m, recorded_at)
  values (new.user_id, new.lat, new.lon, new.accuracy_m, new.recorded_at);
  return new;
end;
$$;

drop trigger if exists location_updates_sample_history_trg on public.location_updates;
create trigger location_updates_sample_history_trg
  after insert or update of lat, lon, recorded_at, accuracy_m
  on public.location_updates
  for each row
  execute function public.location_updates_sample_history();

comment on function public.location_updates_sample_history() is
  'GF-76: muestrea location_history desde upserts live (throttle + dedupe).';

notify pgrst, 'reload schema';

select
  to_regclass('public.location_history') is not null
    as location_history_from_updates_ok,
  exists (
    select 1
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname = 'location_updates'
      and t.tgname = 'location_updates_sample_history_trg'
      and not t.tgisinternal
  ) as history_sample_trigger_ok;
