# Historial de auditoría (Panel de control, Admin)

## Objetivo

Reemplazar el cuadro "Reportes y Auditoría" de la pantalla **Panel de control** por el **historial de movimientos** capturado automáticamente en `AuditLog`. Solo se quita el cuadro de la interfaz; los endpoints CSV `/api/reports/*` permanecen en el backend.

## Captura (todas las tablas)

La tabla particionada `AuditLog` (definida en `database.sql`) registra cada `INSERT`, `UPDATE` y `DELETE` mediante triggers sobre todas las tablas del módulo:

`book`, `loan`, `user_access`, `visit`, `bookstatus`, `shelf`, `topic`, `author`, `major`, `service`, `role`, `book_author`, `book_topic`.

> Nota operativa: editar `database.sql` configura instalaciones nuevas. En volúmenes existentes se aplica `database/scripts/apply-audit-history.sql` (idempotente), que agrega las columnas de actor y los triggers faltantes.

### Actor real (quién hizo el movimiento)

Al inicio de cada petición mutante autenticada, un middleware abre la conexión del `DbContext` del request y adjunta la identidad de la sesión (`external_user_id`, nombre e `institutional_id`) como variables de sesión de PostgreSQL (`app.actor_id`, `app.actor_name`, `app.actor_email`) en **esa misma conexión**, que EF Core reutiliza para guardar. El trigger las copia a `AuditLog.actor_id`, `actor_name` y `actor_email`, de modo que el historial identifica a la persona que inició sesión e insertó/editó/eliminó (cada bibliotecario con su propio correo, no uno fijo). Los movimientos anteriores a este cambio, o sin sesión (semillas/scripts), pueden mostrar actor no disponible o el ID heredado (`institutional_user_id`).

Las bajas lógicas (`idstatus = false`) llegan como `UPDATE`; la interfaz y la API las etiquetan como **Baja lógica**, no como borrado físico.

### Resolución del actor al leer (quién se muestra)

La columna Usuario muestra el **nombre** de la persona arriba y su **correo** debajo. El backend resuelve el actor en este orden:

1. Actor de la sesión capturado en `AuditLog` (`actor_id`/`actor_name`/`actor_email`).
2. Visita: bibliotecario guardado en el registro (`librarian_external_id`), resuelto en LoginControl por GUID.
3. Correo de `user_access` según el área: operación (libros, préstamos, visitas, catálogos) → cuenta **Bibliotecario**; accesos y roles → cuenta **Admin**. Aplica solo a movimientos sin actor de sesión (históricos); si el ID heredado corresponde a una cuenta del rol esperado, se usa esa.
4. Con el correo, se consulta **LoginControl** (`GET /api/modules/users/by-email`) para anteponer el nombre completo y el ID externo de la persona **de ese correo**. Si LoginControl no responde, se muestra el correo sin nombre.
5. Último recurso: el nombre guardado en el registro (`responsible` del préstamo), solo si no hay correo resuelto ni nombre de LoginControl. Nunca se muestra un nombre guardado encima de un correo distinto.

El **rol** del actor (`actorRole`: `Admin`, `Bibliotecario` o `Lector`) se deriva de su correo en `user_access`/`role` y se muestra junto al nombre y correo. Si el actor no tiene acceso registrado, se indica “Sin rol registrado”.

## API

`GET /api/audit` — solo rol **Admin** (sin sesión → `401`; otro rol → `403`).

Parámetros opcionales:

| Parámetro | Descripción |
| --- | --- |
| `from`, `to` | Fechas `AAAA-MM-DD` (inclusive). Por defecto: últimos 30 días. |
| `table` | Nombre físico de tabla (p. ej. `book`). |
| `operation` | `INSERT`, `UPDATE` o `DELETE`. |
| `actor` | Texto a buscar en ID, nombre o correo del actor. |
| `page`, `pageSize` | Paginación (1 y 25 por defecto; máximo 100). |

Respuesta: `{ items, total, page, pageSize }`. Cada elemento incluye fecha, tabla, etiqueta legible, operación, ID del registro, actor (ID, nombre, correo) y `changes`: lista de campos con valor anterior → valor nuevo cuando existen `old_data`/`new_data`.

## Interfaz (Panel de control)

- Se elimina el recuadro de reportes y su descarga CSV desde esta pantalla.
- En su lugar, una sección de ancho completo **Historial de auditoría** con la misma identidad visual (tarjetas, tipografía y colores TecNM del panel):
  - Filtros por **fecha desde/hasta** (obligatorios para acotar), tabla, operación y texto.
  - Tabla paginada: fecha, usuario (nombre + identificador), movimiento, tabla y registro afectado.
  - Detalle expandible por movimiento con los campos cambiados (antes → después).

## Criterios de aceptación

- Un alta de libro, una edición, una baja lógica, un registro de visita y un préstamo generan su fila en `AuditLog` con el actor de la sesión.
- `GET /api/audit` sin sesión responde `401`; con Bibliotecario o Lector responde `403`; con Admin responde `200`.
- Filtrar por un rango de fechas devuelve solo movimientos dentro del rango; sin fechas, solo los últimos 30 días.
- La pantalla ya no muestra el cuadro de reportes; los endpoints `/api/reports/*` siguen respondiendo para Admin.
