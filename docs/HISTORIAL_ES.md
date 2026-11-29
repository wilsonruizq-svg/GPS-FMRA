# Historial de ubicaciones (consent-first)

## SQL (Wilson)

1. Tabla + RPC base:

`supabase/migrations/20261102272000_location_history.sql`

Éxito: `location_history_ok = true`.

2. Own-only + admin (si aún no aplicados): ver migraciones
   `location_history_own_only` y `location_history_admin_group`.

3. **GF-76 (APPLY):** muestreo automático desde `location_updates`:

`supabase/migrations/20261128200000_location_history_from_updates.sql`

Éxito: `location_history_from_updates_ok = true` y
`history_sample_trigger_ok = true`.

## App

- Historial desde mapa/grupo (entrada discreta; no Ajustes — GF-38).
- Live: todos los del grupo con consentimiento.
- Historial de **otro**: solo admin del grupo.
- Muestreo: ~5 min o movimiento ≥ ~50 m; sin puntos estáticos duplicados.
- Publicación: desde `AppShell` (no requiere quedarse en pestaña Mapa).

## Nota

Sin el SQL de tabla el mapa en vivo sigue; el historial queda vacío.
Sin el trigger GF-76 el cliente aún intenta insertar, pero el trigger
cubre huecos cuando solo hay upsert live.
