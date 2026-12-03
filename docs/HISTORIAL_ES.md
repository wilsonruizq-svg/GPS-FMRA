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

4. **GF-80 ventana visible 5 días (APPLY 2):**

`docs/gf80-historial-window-5d.sql`
(o `supabase/migrations/20261203120000_location_history_window_5d.sql`)

Éxito: `location_history_window_5d_ok = true`.
Consulta UI/RPC: **120 h (5 d)**, hasta 2000 filas (máx 5000).
**Sin purge:** las filas antiguas se conservan en la tabla; solo la
lectura está limitada a 5 días.
(El SQL viejo de 30 d ya no usar.)

5. **GF-76 scope por grupo (APPLY OBLIGATORIO si sale en 2 grupos):**

`supabase/migrations/20261128220000_location_history_group_scope.sql`

Éxito: `location_history_group_scope_ok = true`.
Cada punto tiene `group_id`; al ver Grupo A no salen puntos de Grupo B.

6. **GF-81 intervalo duro 5 min (APPLY):**

`docs/gf81-historial-intervalo-5m.sql`
(o `supabase/migrations/20261203140000_location_history_hard_5m_interval.sql`)

Éxito: `location_history_hard_5m_ok = true`.
Sin este APPLY el trigger viejo sigue grabando ~cada 1 min al moverse (≥50 m).

## App

- Historial desde mapa/grupo (entrada discreta; no Ajustes — GF-38).
- Live: todos los del grupo con consentimiento.
- Historial de **otro**: solo admin del grupo.
- Ventana UI/RPC: **últimos 5 días** (almacenamiento largo plazo).
- Muestreo: **intervalo duro 5 min** (GF-81); omitir estático ≤~8 m; sin bypass por distancia.
- Publicación: desde `AppShell` (no requiere quedarse en pestaña Mapa).

## Nota

Sin el SQL de tabla el mapa en vivo sigue; el historial queda vacío.
Sin el trigger GF-76 el cliente aún intenta insertar, pero el trigger
cubre huecos cuando solo hay upsert live.

## GF-80 — historial siempre vacío

**Síntoma:** pantalla «Recientes» sin puntos (cualquier día). El mapa en
vivo puede funcionar igual.

**Causa más probable:** falta APPLY de GF-76 `group_scope` (y/o trigger
`from_updates`). El cliente escribe `group_id`; sin esa columna el insert
falla y antes se tragaba el error → 0 filas. La UI **no** tiene selector
de fecha: carga hasta **5 días** vía RPC (tabla sin purge).

**Qué hacer (Wilson):**

1. Correr `docs/gf80-historial-verify.sql` (solo lectura).
2. Si algún `*_ok` es false, APPLY en orden los tres SQL GF-76 de arriba.
3. Éxito: `location_history_group_scope_ok`, `history_sample_trigger_ok`,
   `location_history_window_30d_ok` = true y `location_history_row_count`
   sube tras usar la app unos minutos en movimiento.
