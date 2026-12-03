-- GPS-FMRA — GF-81: intervalo duro de 5 minutos en muestreo de historial.
-- APPLY: pegar TODO en SQL Editor → Run.
-- Éxito: location_history_hard_5m_ok = true y history_sample_trigger_ok = true
--
-- Causa: location_updates_sample_history() saltaba el intervalo de 5 min
-- si la distancia era ≥50 m → puntos ~cada 1 min al moverse.
-- Reglas nuevas: 1er punto sí; <5 min → no; ≥5 min y >~8 m → sí; estático → no.
-- Scope por grupo activo se mantiene.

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
    elsif new.recorded_at < v_last_at + v_min_interval then
      -- Intervalo mínimo duro: no saltar por distancia significativa.
      v_should := false;
    else
      v_dist := public._history_distance_m(v_last_lat, v_last_lon, new.lat, new.lon);
      if v_dist is not null and v_dist <= v_static_m then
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

comment on function public.location_updates_sample_history() is
  'GF-81: sample location_history at hard 5 min min-interval per active group; skip static ≤8 m.';

drop trigger if exists location_updates_sample_history_trg on public.location_updates;
create trigger location_updates_sample_history_trg
  after insert or update of lat, lon, recorded_at, accuracy_m
  on public.location_updates
  for each row
  execute function public.location_updates_sample_history();

notify pgrst, 'reload schema';

select
  (
    select pg_get_functiondef(
      'public.location_updates_sample_history()'::regprocedure
    ) like '%Intervalo mínimo duro%'
  ) as location_history_hard_5m_ok,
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
