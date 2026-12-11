# 📘 Documentación Completa de APIs RESTful — TecNM Library

**Sistema de Gestión Bibliotecaria • Tecnológico Nacional de México — Campus Monclova**

Este documento describe de forma integral la API RESTful desarrollada en **C# / .NET 10 (`TecNM.Api`)** que actúa como única capa de comunicación entre el frontend **Vue 3** y la base de datos **PostgreSQL 19**.

---

## 1. Arquitectura de Comunicación y Convenciones Globales

El cliente web (**Vue 3**) nunca se conecta directamente a PostgreSQL. Toda petición viaja por HTTP/JSON a través del proxy inverso **Nginx** hacia los controladores RESTful del backend.

```mermaid
flowchart LR
    UI["Vue 3 + TypeScript<br/>(frontend/src/modules/*)"] -->|Axios HTTP/JSON| HTTP["Cliente centralizado<br/>shared/api/http.ts"]
    HTTP -->|"/api/*"| NGINX["Nginx Proxy<br/>localhost:6050"]
    NGINX -->|"Proxy interno"| API["Backend .NET 10<br/>localhost:6060"]
    API -->|"EF Core 10 (AsNoTracking / ACID)"| PG[("PostgreSQL 19<br/>db:5432")]
```

### URLs Base y Encabezados

| Entorno / Acceso | Base URL | Uso recomendado |
| :--- | :--- | :--- |
| **Vía Nginx (público Docker)** | `http://localhost:6050/api` | Uso desde el navegador y frontend Vue 3 |
| **Directo al Backend (.NET 10)** | `http://localhost:6060/api` | Pruebas directas con `curl`, Postman o PowerShell |

- **Formato de entrada y salida:** `application/json; charset=utf-8`
- **Borrado lógico (Soft Delete):** Ningún `DELETE` borra filas físicamente; actualiza `idStatus = B'0'` y `dateDelete` para preservar auditoría.
- **Autenticación:** Delegada a `TecNM_LoginControl` (sin login local). El canje `/auth/remote-login` crea la cookie de sesión `library_session` (HttpOnly); el rol se resuelve por correo en `user_access` (`Admin`, `Bibliotecario`, `Lector`; los correos no registrados quedan como `Lector`).

### Códigos de Respuesta HTTP Estándar

| Código | Nombre | Significado en `TecNM.Api` |
| :---: | :--- | :--- |
| `200` | `OK` | Consulta, actualización o borrado lógico exitoso. |
| `201` | `Created` | Recurso creado correctamente (`POST /api/books`, `POST /api/attendance/visits`). |
| `400` | `Bad Request` | Error de validación en parámetros query o cuerpo JSON (`{ "message": "..." }`). |
| `404` | `Not Found` | El recurso solicitado no existe o está inactivo (`idStatus = B'0'`). |
| `409` | `Conflict` | Conflicto de unicidad o estado de negocio (ej. folio duplicado o libro ya prestado). |

---

## 2. Mapa Maestro de APIs (7 Módulos • 30 Endpoints)

| # | Módulo | Prefijo | Endpoints | Controlador Backend | Cliente Frontend |
| :---: | :--- | :--- | :---: | :--- | :--- |
| 1 | **Salud** | `/api/health` | 1 | `backend/Program.cs` | *(Docker / Monitoreo)* |
| 2 | **Inventario y Acervo** | `/api/books` | 13 | `backend/Features/Books/BooksController.cs` | `frontend/src/modules/inventory/api/inventoryApi.ts` |
| 3 | **Circulación y Préstamos** | `/api/circulation` | 4 | `backend/Features/Circulation/CirculationController.cs` | `frontend/src/modules/circulation/api/circulationApi.ts` |
| 4 | **Registro de Asistencias** | `/api/attendance` | 5 | `backend/Features/Attendance/AttendanceController.cs` | `frontend/src/modules/attendance/api/attendanceApi.ts` |
| 5 | **Dashboard General** | `/api/dashboard` | 1 | `backend/Features/Dashboard/DashboardController.cs` | `frontend/src/modules/dashboard/api/dashboardApi.ts` |
| 6 | **Autenticación** | `/auth`, `/api/auth` | 3 | `backend/Features/Auth/RemoteAuthController.cs` | `frontend/src/shared/composables/useAuth.ts` |
| 7 | **Accesos por rol** | `/api/admin/user-access` | 3 | `backend/Features/Auth/UserAccessController.cs` | `frontend/src/modules/admin/views/AdminPanelView.vue` |

---

## 3. Módulo 1 — Salud del Servidor (`/api/health`)

Verifica disponibilidad del contenedor .NET 10 sin consultar tablas de dominio.

| Método | Ruta | Descripción | Respuesta `200 OK` |
| :---: | :--- | :--- | :--- |
| `GET` | `/api/health` | Comprobación de vida del backend | `{ "status": "ok" }` |

---

## 4. Módulo 2 — Inventario y Acervo (`/api/books`)

Gestiona el catálogo bibliográfico (`Book`), estantes (`Shelf`), temas (`Topic`), estatus (`BookStatus`) y métricas globales del acervo.

- **Archivos Backend:** `BooksController.cs`, `BookService.cs`, `BooksService.cs`, `BookDtos.cs`.
- **Archivo Frontend:** `frontend/src/modules/inventory/api/inventoryApi.ts`.

### 4.1 Tabla de Endpoints

| Método | Ruta | Propósito | Códigos HTTP |
| :---: | :--- | :--- | :---: |
| `GET` | `/api/books` | Lista y busca ejemplares en tiempo real con filtros y ordenamiento | `200` |
| `GET` | `/api/books/{id}` | Obtiene la ficha técnica detallada de un ejemplar por ID | `200`, `404` |
| `GET` | `/api/books/next-folio` | Calcula el siguiente número de folio consecutivo disponible | `200` |
| `GET` | `/api/books/metrics` | Devuelve los totales globales del acervo agrupados por estatus | `200` |
| `POST` | `/api/books` | Da de alta un nuevo ejemplar (con estante y temas) | `201`, `400`, `409` |
| `PUT` | `/api/books/{id}` | Actualiza la ficha completa de un ejemplar | `200`, `400`, `404`, `409` |
| `PUT` | `/api/books/{id}/status` | Cambia únicamente el estatus (`statusId`) y nota opcional | `200`, `400`, `404`, `409` |
| `DELETE` | `/api/books/{id}` | Baja lógica del ejemplar (`idStatus = B'0'`) | `200`, `404` |
| `GET` | `/api/books/shelves` | Lista el catálogo activo de estantes (`Shelf`) | `200` |
| `POST` | `/api/books/shelves` | Registra un nuevo estante | `200`, `400`, `409` |
| `GET` | `/api/books/topics` | Lista el catálogo activo de temas (`Topic`) | `200` |
| `POST` | `/api/books/topics` | Registra un nuevo tema | `200`, `400`, `409` |
| `GET` | `/api/books/statuses` | Lista el catálogo de estatus de libro (`BookStatus`) | `200` |
| `GET` | `/api/books/publishers` | Lista el catálogo de editoriales (`Publisher`) | `200` |
| `POST` | `/api/books/publishers` | Obtiene o crea una editorial por nombre (sin duplicar) | `200`, `400` |

### 4.2 Parámetros Query de `GET /api/books`

| Parámetro | Tipo | Default | Descripción |
| :--- | :--- | :---: | :--- |
| `search` | `string` | `null` | Texto libre multi-término; búsqueda insensible a mayúsculas y acentos en español. |
| `field` | `string` | `"all"` | Campo de búsqueda (`all`, `title`, `author`, `publisher`/`editorial`, `edition`/`edicion`, `dewey`, `folio`, `shelf`, `topic`, etc.). La búsqueda general también encuentra por edición y editorial. |
| `status` | `string` | `"all"` | Filtra por nombre o ID de estatus (`Disponible`, `Prestado`, etc.). |
| `sortBy` | `string` | `"dewey"` | Criterio de ordenamiento (`dewey`, `title`, `author`, `folio`). |

### 4.3 Contratos JSON Principales

**Respuesta `BookDto` (`GET /api/books` / `GET /api/books/{id}`):**
```json
{
  "id": 1,
  "title": "Estructuras de datos",
  "note": null,
  "author": "Luis Joyanes Aguilar",
  "edition": "Sin edición registrada",
  "publisherId": 1,
  "publisherName": "Sin editorial registrada",
  "folio": "1765",
  "dewey": "005.73",
  "cutter": "J88E",
  "statusId": 1,
  "statusName": "Disponible",
  "shelfId": 1,
  "shelfName": "Estante 1.1.1",
  "availableText": "Disponible",
  "availabilityPercent": 100,
  "topics": ["Algoritmos y Estructuras de Datos"]
}
```

**Cuerpo `CreateBookRequest` (`POST /api/books`):**
```json
{
  "title": "Sistemas Operativos Modernos",
  "author": "Andrew S. Tanenbaum",
  "note": null,
  "edition": "4ta Edición",
  "publisherId": 0,
  "publisherName": "Pearson Educación",
  "folio": "5010",
  "dewey": "005.43",
  "cutter": "T164s",
  "statusId": 1,
  "shelfId": 1,
  "shelfName": "Estante 1.1.1",
  "topics": ["Ingeniería de Software"]
}
```

> `edition` es **obligatoria** y `publisherName` (o `publisherId`) también: la editorial vive en el catálogo `Publisher` (normalizada) y el backend la crea si el nombre es nuevo. `note` queda solo para volumen/observaciones. Lo mismo aplica a `UpdateBookRequest` (`edition`, `publisherId`, `publisherName`).

**Respuesta `BookMetricsDto` (`GET /api/books/metrics`):**
```json
{
  "totalBooks": 162,
  "availableCount": 141,
  "borrowedCount": 21,
  "repairCount": 0,
  "discardCount": 0,
  "catalogCount": 0
}
```

---

## 5. Módulo 3 — Circulación y Préstamos (`/api/circulation`)

Controla el ciclo completo de préstamos (`Loan`), renovaciones, devoluciones, fechas de vencimiento (`DATE`) y alertas de alumnos con atraso.

- **Archivos Backend:** `CirculationController.cs`, `CirculationService.cs`, `CirculationDtos.cs`.
- **Archivo Frontend:** `frontend/src/modules/circulation/api/circulationApi.ts`.

### 5.1 Tabla de Endpoints

| Método | Ruta | Propósito | Códigos HTTP |
| :---: | :--- | :--- | :---: |
| `GET` | `/api/circulation/loans` | Devuelve resumen completo de circulación: conteos, préstamos activos/historial, alumnos con alerta de bloqueo y devoluciones del día | `200` |
| `POST` | `/api/circulation/loans` | Registra un nuevo préstamo por folio y número de control, cambiando el libro a estatus `Prestado` | `200`, `400`, `409` |
| `PUT` | `/api/circulation/loans/{id}/return` | Registra la devolución (`returnDate = hoy`) y libera el ejemplar a `Disponible` | `200`, `400`, `404` |
| `PUT` | `/api/circulation/loans/{id}/renew` | Extiende la fecha de entrega (`dueDate`) de un préstamo vigente | `200`, `400`, `404` |

### 5.2 Contratos JSON Principales

**Cuerpo `CreateLoanRequest` (`POST /api/circulation/loans`):**

| Campo | Tipo | Requerido | Descripción |
| :--- | :--- | :---: | :--- |
| `folio` | `string` | Sí | Folio único del libro a prestar. |
| `controlNumber` | `string` | Sí | Matrícula, correo o nombre completo del usuario; se resuelve contra `TecNM_LoginControl`. |
| `bookTitle` | `string?` | No | Título de referencia opcional (ignorado, se toma del catálogo). |
| `studentName` | `string?` | No | Compatibilidad; el nombre real se obtiene de `LoginControl`. |
| `careerKey` | `string?` | No | Compatibilidad; la carrera real se obtiene de `LoginControl`. |
| `borrowerType` | `string?` | No | Compatibilidad; el tipo real se obtiene de `LoginControl`. |

> El préstamo guarda únicamente `external_user_id` (UUID de LoginControl). Nombre, matrícula, carrera y semestre se enriquecen al leer mediante la API `api/modules/users`. No existe tabla local `Borrower`.

**Estructura de respuesta `CirculationSummaryDto` (`GET /api/circulation/loans`):**

| Campo | Tipo | Descripción |
| :--- | :--- | :--- |
| `activeLoans` | `int` | Total de préstamos actualmente sin devolver. |
| `scheduledToday` | `int` | Préstamos cuya fecha límite (`dueDate`) vence hoy. |
| `overdueLoans` | `int` | Préstamos vencidos (`dueDate < hoy`). |
| `blockedStudentsCount` | `int` | Cantidad de usuarios con alerta de retención/bloqueo. |
| `webRenewals` | `int` | Renovaciones realizadas. |
| `receivedToday` | `int` | Devoluciones recibidas en el día actual. |
| `historyCount` | `int` | Total de registros históricos. |
| `loans` | `CirculationLoanDto[]` | Detalle de cada préstamo (folio, libro, estudiante, fechas, días de atraso). |
| `blockedStudents` | `BlockedStudentAlertDto[]` | Alertas activas por adeudo vencido. |
| `todayReturns` | `TodayReturnDto[]` | Devoluciones registradas hoy. |

---

## 6. Módulo 4 — Registro de Asistencias (`/api/attendance`)

Administra la bitácora diaria de visitas (`Visit`) con datos propios del visitante y expone el catálogo normalizado de carreras (`Major`).

- **Archivos Backend:** `AttendanceController.cs`, `AttendanceService.cs`, `AttendanceDtos.cs`.
- **Archivo Frontend:** `frontend/src/modules/attendance/api/attendanceApi.ts`.

### 6.1 Tabla de Endpoints

| Método | Ruta | Propósito | Códigos HTTP |
| :---: | :--- | :--- | :---: |
| `GET` | `/api/attendance/majors` | Devuelve el catálogo oficial de las 7 carreras (`Major`) ordenadas por ID | `200` |
| `GET` | `/api/attendance/visits` | Lista visitas activas filtradas por rango opcional (`from`, `to` en formato `YYYY-MM-DD`) | `200` |
| `POST` | `/api/attendance/visits` | Registra una nueva visita sellando la fecha/hora actual en zona horaria local de Monclova desde el servidor | `201`, `400` |
| `PUT` | `/api/attendance/visits/{id}` | Edita los datos de una visita existente (conservando `entryDate` original) y registra auditoría (`idUserUpdate`, `dateUpdate`) | `200`, `400`, `404` |
| `DELETE` | `/api/attendance/visits/{id}` | Anula una visita mediante borrado lógico (`idStatus = B'0'`) | `200`, `404` |

### 6.2 Reglas de Negocio y Seguridad en `POST /api/attendance/visits`

| Regla | Comportamiento en el Servidor |
| :--- | :--- |
| **Fecha / Hora inmutable** | Ignora cualquier fecha manipulada por el cliente y asigna siempre la fecha y hora local actual de **Monclova** (`America/Monterrey` / `Central Standard Time (Mexico)`). |
| **Carrera condicional (`majorId`)** | Si `visitorType = "Alumno"`, `majorId` es **obligatorio** y debe existir en `Major`. Si es `Docente`, `Administrativo` u `Otro`, el servidor guarda `major_id = NULL`. |
| **Bibliotecario responsable** | Guarda `librarian_external_id` (UUID) tomado del claim `sub`/`NameIdentifier` de la sesión de LoginControl. |

### 6.3 Contratos JSON Principales

**Cuerpo `CreateVisitRequest` (`POST /api/attendance/visits`):**
```json
{
  "visitorName": "María Fernanda López Ruiz",
  "visitorType": "Alumno",
  "gender": "Femenino",
  "majorId": 1,
  "serviceId": 1,
  "entryDate": "2026-11-30T10:15:00",
  "shift": "Matutino",
  "notes": "Consulta de tesis en sala general"
}
```

**Catálogo de servicios (`serviceId`):** `1` Presencial · `2` Virtual · `3` Reunión · `4` Clase · `5` Mantenimiento · `6` Otra.

**Respuesta `VisitDto` (`201 Created` / `GET /api/attendance/visits`):**
```json
{
  "id": 5,
  "visitorName": "María Fernanda López Ruiz",
  "visitorType": "Alumno",
  "gender": "Femenino",
  "majorId": 1,
  "major": "Ing. Informática",
  "serviceId": 1,
  "serviceName": "Presencial",
  "entryDate": "2026-11-30T10:15:12",
  "shift": "Matutino",
  "notes": "Consulta de tesis en sala general"
}
```

---

## 7. Módulo 5 — Dashboard General (`/api/dashboard`)

Consolida en una sola petición RESTful todos los indicadores ejecutivos, series gráficas y rankings del Dashboard General leyendo desde PostgreSQL (`Book`, `Visit`, `Loan`) y enriqueciendo la carrera del prestatario desde `TecNM_LoginControl`.

- **Archivos Backend:** `DashboardController.cs`, `DashboardService.cs`, `DashboardDtos.cs`.
- **Archivo Frontend:** `frontend/src/modules/dashboard/api/dashboardApi.ts`.
- **Especificación extendida:** Ver también [API_Dashboard.md](API_Dashboard.md).

### 7.1 Endpoint y Parámetros

| Método | Ruta | Query Param | Default | Valores permitidos | Códigos HTTP |
| :---: | :--- | :--- | :---: | :--- | :---: |
| `GET` | `/api/dashboard` | `period` | `Ciclo` | `Hoy`, `Semanal`, `Mensual`, `Ciclo` | `200`, `400` |

### 7.2 Ventanas Temporales y Reglas de Cálculo

| Indicador / Bloque | Tablas consultadas | Comportamiento por periodo |
| :--- | :--- | :--- |
| `totalAcervo` | `Book` | Conteo global de ejemplares activos (siempre total actual). |
| `activeLoans` | `Loan` | Conteo global de préstamos sin devolver (`returnDate IS NULL`). |
| `visits` / `visitsLabel` | `Visit` | Total de visitas dentro del periodo (`Hoy`, últimos 7 días, mes actual o ciclo completo). |
| `returnRate` / `returnBadge` | `Loan` | `(devueltos / total_periodo) * 100`; clasifica en `Óptimo` (≥90%), `Bueno` (≥75%), `Regular` (≥50%), `En curso` (<50%) o `Sin préstamos`. |
| `weeklyBars` / `peakText` | `Visit` | Agrupa por día (`Lun`–`Vie`, incluyendo `Sáb`/`Dom` si hay registros) separado en `Matutino`/`Vespertino` y calcula día/hora pico. |
| `careers` | `Major`, `Visit`, `Loan` | Suma visitas + préstamos por cada una de las 7 carreras oficiales y calcula porcentaje de demanda. |
| `topBooks` | `Loan`, `Book` | Top 5 títulos con mayor número de préstamos en el periodo. |
| `menCount` / `womenCount` | `Visit` | Conteo de visitas por género (`Masculino` / `Femenino`) en el periodo. |

---

## 8. Módulo 6 — Autenticación (`/auth`, `/api/auth`)

Delega el inicio de sesión a `TecNM_LoginControl` y mantiene una sesión local basada en cookie.

| Método | Ruta | Propósito | Códigos HTTP |
| :---: | :--- | :--- | :---: |
| `GET` | `/auth/remote-login` | Inicia el flujo con LoginControl (`ticket`) o completa el canje (`code`, `state`) y crea la cookie `library_session`. Sin `ticket`/`code` redirige al portal de LoginControl para iniciar sesión y lanzar el módulo | `302` |
| `GET` | `/api/auth/me` | Devuelve el usuario de la sesión (`id`, `name`, `role`, `institutionalId`) | `200`, `401` |
| `POST` | `/api/auth/logout` | Elimina la sesión y la cookie | `204` |

- El rol se resuelve por los correos devueltos por LoginControl contra la tabla `user_access`. Sin coincidencia: `Lector`.
- `ModuleAccess:ApiKey` debe ser una clave hexadecimal de 64 caracteres emitida por LoginControl.

## 9. Módulo 7 — Accesos por Rol (`/api/admin/user-access`)

Autoriza correos institucionales y les asigna rol dentro del módulo de biblioteca.

| Método | Ruta | Propósito | Códigos HTTP |
| :---: | :--- | :--- | :---: |
| `GET` | `/api/admin/user-access` | Lista los accesos activos (`id`, `email`, `roleId`, `roleName`, `dateCreate`) | `200` |
| `POST` | `/api/admin/user-access` | Crea o actualiza un acceso (`{ "email": "...", "role": "Admin\|Bibliotecario\|Lector" }`) | `200`, `400` |
| `DELETE` | `/api/admin/user-access/{id}` | Revoca el acceso mediante borrado lógico (`idStatus = B'0'`) | `204`, `404` |

## 10. Guía Rápida de Pruebas (PowerShell y `curl`)

```powershell
# 1. Verificar salud del backend
Invoke-RestMethod "http://localhost:6050/api/health"

# 2. Consultar Dashboard del ciclo completo
Invoke-RestMethod "http://localhost:6050/api/dashboard?period=Ciclo" | ConvertTo-Json -Depth 5

# 3. Buscar libros en tiempo real
Invoke-RestMethod "http://localhost:6050/api/books?search=estructuras" | ConvertTo-Json -Depth 3

# 4. Listar catálogo de carreras oficiales
Invoke-RestMethod "http://localhost:6050/api/attendance/majors"

# 5. Registrar una visita de alumno
$body = @{
  visitorName = "Juan Pérez"
  visitorType = "Alumno"
  gender      = "Masculino"
  majorId     = 1
  serviceId   = 1
  entryDate   = (Get-Date -Format "yyyy-MM-ddTHH:mm:ss")
  shift       = "Matutino"
  notes       = "Estudio en sala"
} | ConvertTo-Json

Invoke-RestMethod -Uri "http://localhost:6050/api/attendance/visits" `
  -Method Post -ContentType "application/json" -Body $body
```
