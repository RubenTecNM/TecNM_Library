# Autorización por rol y reportes CSV (Admin)

## Principios

- **Denegar por defecto:** todo endpoint exige sesión válida de LoginControl, salvo los públicos listados abajo. Sin sesión → `401`.
- **Mínimo privilegio por rol:** cada endpoint declara el rol permitido; una sesión válida de otro rol → `403`.
- Roles del sistema (catálogo `role`): `Admin`, `Bibliotecario`, `Lector`. El rol viaja en la sesión como reclamo `ClaimTypes.Role`.

## Alcance por rol

| Área | Admin | Bibliotecario | Lector |
| --- | --- | --- | --- |
| Accesos por rol (`/api/admin/user-access`) | Sí | No | No |
| Respaldos (`/api/backups`) | Sí | No | No |
| Reportes CSV (`/api/reports/*`) | Sí | No | No |
| Inventario — consultar (`GET /api/books*`) | No | Sí | Sí |
| Inventario — modificar (`POST/PUT/DELETE /api/books*`, siguiente folio) | No | Sí | No |
| Circulación (`/api/circulation`) | No | Sí | No |
| Asistencia (`/api/attendance`) | No | Sí | No |
| Dashboard (`/api/dashboard`) | No | Sí | No |

Admin es rol de **gobierno** (accesos, respaldos, reportes). La operación diaria es del Bibliotecario. Esto coincide con las rutas visibles en el frontend (`useAuth.ts`).

## Endpoints públicos (sin sesión)

| Método y ruta | Resultado |
| --- | --- |
| `GET /api/health` | `200 { "status": "ok" }` |
| `GET /auth/remote-login` | Flujo de canje con LoginControl |
| `GET /api/auth/me` | `200` con sesión / `401` sin sesión (la acción se autoprotege) |
| `POST /api/auth/logout` | `204` siempre (limpia la cookie si existe) |

## Reportes CSV (`GET /api/reports/*`, solo Admin)

Todos devuelven `text/csv; charset=utf-8` con BOM (compatible con Excel en español) y encabezado `Content-Disposition: attachment`.

| Ruta | Archivo | Contenido |
| --- | --- | --- |
| `/attendance?month=AAAA-MM` | `asistencia_mensual.csv` | Visitas del mes (actual si se omite): fecha, visitante, tipo, género, carrera, servicio, turno. |
| `/overdue-loans` | `prestamos_vencidos.csv` | Préstamos sin devolver con fecha límite vencida: folio de préstamo, título, inicio, vencimiento, días de atraso, ID externo del prestatario, responsable. |
| `/withdrawals-repairs` | `bajas_y_reparaciones.csv` | Ejemplares en reparación, en proceso de baja o dados de baja (eliminación lógica): folio, título, estado, estante, fecha de baja. |
| `/users` | `padron_usuarios.csv` | Accesos por correo con rol, estado (Activo/Revocado) y fechas de creación/baja. |

## Criterios de aceptación

- Sin sesión: cualquier ruta protegida responde `401`; `/api/health` y `/auth/remote-login` responden sin credencial.
- Con sesión `Lector`: `GET /api/books` responde `200`; `POST /api/books`, `/api/admin/user-access`, `/api/backups` y `/api/reports/*` responden `403`.
- Con sesión `Bibliotecario`: operación de biblioteca permitida; gobierno (`/api/admin/*`, `/api/backups`, `/api/reports/*`) responde `403`.
- Con sesión `Admin`: gobierno permitido; módulos operativos responden `403`.
- Cada reporte CSV de Admin responde `200` con encabezados en español, filas escapadas según RFC 4180 y caracteres acentuados legibles en Excel.
