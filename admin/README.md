# Admin: gestión de invitados

El panel (`/admin`) usa **Supabase Auth** (email + contraseña). Ya no hay una contraseña hardcodeada en el frontend.

La página pública de RSVP **no** lee ni escribe la tabla `guests` con la clave anónima. Usa funciones RPC acotadas por el `token` de cada invitación.

## 1. Aplicar las migraciones (obligatorio antes de publicar el frontend)

En Supabase → **SQL Editor**, ejecutá estos archivos **en orden**:

1. `supabase/migrations/20261227180000_schema_invitation_people.sql`  
   Crea `invitation_people`, agrega `guests.side` y `guests.created_at`, y normaliza grupos.
2. `supabase/migrations/20261227180100_backfill_invitation_people.sql`  
   Completa las 85 invitaciones reales (personas, niños, lado y grupo) y borra la fila de prueba `ZZZ-RLS-TEST-DELETE-ME`.
3. `supabase/migrations/20261227180200_rls_and_rsvp_rpcs.sql`  
   Cierra el RLS abierto (`anon_read` / `anon_update`), deja lectura/escritura de admin solo para usuarios autenticados, y crea:
   - `get_invitation_by_token(p_token)`
   - `submit_rsvp(...)`
   - `rsvp_ping()` (keep-alive)

Las tres migraciones son idempotentes: se pueden volver a correr sin duplicar personas.

**Importante:** aplicá las migraciones **antes** de mergear el frontend a `main`. Si Vercel publica el sitio nuevo y las RPC todavía no existen, el RSVP no va a poder cargar invitaciones.

## 2. Crear el usuario admin en Supabase Auth

1. En el proyecto **S&K wedding**: **Authentication → Providers → Email**.
2. Dejá Email habilitado y **desactivá el registro público** (Disable sign ups). Así solo las cuentas que vos crees pueden entrar al panel.
3. **Authentication → Users → Add user**.
4. Cargá el email y una contraseña fuerte. Marcá el usuario como confirmado si el dashboard lo pide.
5. Entrá a `https://saramauri.vercel.app/admin` con ese email y contraseña.

Para sumar a otra persona (por ejemplo Sara), creá otro usuario de Auth. Cualquier usuario autenticado del proyecto puede administrar invitados, así que no dejes el registro público abierto.

## 3. Qué cambia en los datos

| Antes | Ahora |
| --- | --- |
| 1 fila en `guests` por invitación | `guests` sigue siendo la invitación; `invitation_people` tiene 1 fila por persona |
| Headcount estimado con `&` + `plus_one_name` | Headcount = cantidad real de filas en `invitation_people` |
| Un solo `is_attending` | Cada persona tiene `attending` (`true` / `false` / `null`) |
| `guests.is_attending` era la única respuesta | Se mantiene como resumen: `true` si al menos una persona va, `false` si todas declinan, `null` si falta respuesta |

`guests.side` admite `sara`, `mauricio`, `ambos` o `null`.

Grupos canónicos (el panel solo ofrece estos valores):

- `Amigos Ambos` (`side`: `ambos`)
- `Amigos Mauricio` (`side`: `mauricio`)
- `Amigos Sara` (`side`: `sara`)
- `Familia Sara` (`side`: `sara`)
- `Familia Mauricio` (`side`: `mauricio`)

En **Resumen por grupo**, esas filas cuentan adultos. La fila `Chicos / Hijos` agrupa a todas las personas con `is_child`. En el editor, **+ Agregar hijo / chico** suma un menor a cualquier invitación.

## 4. Columnas útiles

### `guests`

| Columna | Descripción |
| --- | --- |
| `name` | Nombre de la invitación (sobre / link) |
| `side` | `sara`, `mauricio`, `ambos` o vacío |
| `group_name` | Grupo normalizado |
| `token` | UUID del link personal `/?t=TOKEN` |
| `is_attending` | Resumen de asistencia |
| `plus_one_name` | Compatibilidad: acompañantes confirmados |
| `link_sent_at` | Cuándo se marcó el link como enviado |
| `event_selections` | Eventos, transfer y alojamiento |
| `created_at` / `updated_at` | Timestamps |

### `invitation_people`

| Columna | Descripción |
| --- | --- |
| `guest_id` | Invitación |
| `full_name` | Nombre de la persona |
| `is_primary` | Persona principal de la invitación |
| `attending` | `true`, `false` o `null` |
| `is_child` | Niño/a |
| `sort_order` | Orden dentro de la invitación |

## 5. Links personalizados

El panel copia el link de cada invitación:

```
https://saramauri.vercel.app/?t=TOKEN
```

El RSVP carga solo esa invitación y sus personas. El botón **Sí** del primer paso ya no guarda asistencia: se graba recién al confirmar el formulario.

## 6. CSV

La exportación incluye invitación, personas, acompañantes, lado, grupo, headcount, confirmados, declinados, pendientes, contacto, notas y link.

## 7. Desarrollo local

Serví la carpeta del repo y abrí:

- RSVP de prueba: `http://localhost:4173/?mock=1`
- Admin de prueba: `http://localhost:4173/admin/?mock=1`

El modo `mock=1` solo funciona en `localhost` / `127.0.0.1` y no toca Supabase.
