-- GPS-FMRA — GF-80: verificar historial (solo lectura)
-- =====================================================================
-- Pegar en SQL Editor → Run. No modifica datos.
-- Si algún flag es false → APPLY el archivo indicado en docs/HISTORIAL_ES.md
-- (orden: from_updates → window_30d → group_scope).

select
  to_regclass('public.location_history') is not null
    as location_history_table_ok,
  exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'location_history'
      and column_name = 'group_id'
  ) as location_history_group_scope_ok,
  exists (
    select 1
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname = 'location_updates'
      and t.tgname = 'location_updates_sample_history_trg'
      and not t.tgisinternal
  ) as history_sample_trigger_ok,
  (
    select pg_get_functiondef(
      'public.list_member_location_history(uuid,uuid,integer,integer)'::regprocedure
    ) like '%least(coalesce(p_hours, 120), 120)%'
  ) as location_history_window_5d_ok,
  (
    select count(*)::int from public.location_history
  ) as location_history_row_count;
