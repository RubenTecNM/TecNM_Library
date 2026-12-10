# 💾 Módulo de Copias de Seguridad y Respaldo

Documentación técnica y operativa del módulo **Copias de Seguridad** del sistema **TecNM Library — Campus Monclova**.

---

## 1. Visión General

El módulo permite exclusivamente al perfil **Admin** (`[Authorize(Roles = "Admin")]`) respaldar y restaurar de forma completa la base de datos **PostgreSQL** directamente desde la interfaz web (`/admin/backups`), sin acceso directo del frontend a la base de datos ni al puerto interno del backend.

Toda comunicación fluye sobre **HTTPS (TLS 1.2/1.3)** a través del proxy inverso **Nginx** (`/api/backups/*`) hacia la API en **C# (.NET 10)**, que ejecuta `pg_dump` y `psql` (`postgresql-client-19` instalado en Debian 13, retrocompatible con PostgreSQL 17.4+) sobre la red interna de Docker.

```mermaid
flowchart LR
    Admin["👤 Administrador<br/>BackupsView.vue (3 KPIs + Respaldo Manual)"]
    Nginx["🌐 Nginx Proxy HTTPS<br/>https://localhost:6050/api/backups/*"]
    Api["⚙️ Backend .NET 10<br/>BackupsController [Admin] + BackupService"]
    Vol[("💾 Volumen Docker<br/>backups_data → /backups")]
    Db[("🐘 PostgreSQL<br/>db:5432 (Red Interna)")]

    Admin -->|HTTPS / Axios| Nginx
    Nginx -->|Proxy interno| Api
    Api -->|pg_dump / GZipStream| Vol
    Api -->|pg_dump / psql| Db
    Vol -->|Lectura .sql.gz + backups-state.json| Api
```

---

## 2. Almacenamiento: Volumen Docker vs. Base de Datos

Los archivos de respaldo (`.sql.gz`) y su historial (`backups-state.json`) **no se guardan en tablas de PostgreSQL**, sino en un **volumen Docker dedicado** (`backups_data`, montado en `/backups` dentro del contenedor `tecnm-library-backend`).

| Aspecto | Volumen Docker (`backups_data:/backups`) | Tabla en PostgreSQL |
| :--- | :--- | :--- |
| **Persistencia ante restauración** | Intacto: restaurar un respaldo antiguo no borra respaldos más recientes. | Riesgo: restaurar sobrescribiría la tabla de historial y perdería registros posteriores. |
| **Disponibilidad si falla la BD** | Los archivos `.sql.gz` siguen accesibles fuera de PostgreSQL. | Inaccesible si la BD está dañada. |
| **Compatibilidad en Debian 13 (Linux)** | Docker gestiona los permisos automáticamente (evita `Permission denied` de bind mounts). | N/A |
| **Aislamiento de Git** | Nunca ensucia el repositorio ni sube respaldos al control de versiones. | N/A |

### Estructura interna de `/backups`

| Archivo | Propósito |
| :--- | :--- |
| `backup_tecnm_YYYY_MM_DD_HHmmss_<etiqueta>.sql.gz` | Respaldo lógico completo de PostgreSQL comprimido con `GZipStream`. |
| `backups-state.json` | Metadatos persistentes de cada copia (`Type`, `Note`, `CreatedAtUtc`) y estado de programación en backend. |

---

## 3. ¿Cómo Funcionan el Respaldo y la Restauración?

### Generación de respaldo (`pg_dump`)

Al presionar **Generar Copia de Seguridad Ahora**, `BackupService` ejecuta `pg_dump` contra `Host=db;Port=5432` y transmite su salida estándar directamente a través de `GZipStream` hacia un archivo temporal `.tmp`, moviéndolo atómicamente a `.sql.gz` únicamente si `pg_dump` termina con código `0`.

| Flag de `pg_dump` | Función |
| :--- | :--- |
| `--format=plain` | Genera script SQL estándar legible y portable. |
| `--clean --if-exists` | Incluye sentencias `DROP ... IF EXISTS` antes de recrear objetos. |
| `--no-owner --no-privileges` | Omite dueños y roles internos del servidor para restaurar sin conflictos en Debian 13 aunque cambie el usuario de BD. |

**Contenido respaldado:** todas las tablas (incluidas `user_access` y `AuditLog`), llaves primarias/foráneas, índices, restricciones (`CHECK`, `UNIQUE`), vistas (`vw_*`), triggers, funciones, secuencias (`SERIAL`) y el 100% de los datos vivos al momento del respaldo.

### Restauración atómica (`psql`)

Para evitar bloqueos de conexiones activas, errores de orden de dependencias (vistas/FKs) o cortes de tubería (`Broken pipe`), la restauración sigue 4 pasos:

1. **Descompresión previa:** descomprime el `.sql.gz` a un archivo temporal `.sql` anteponiendo:
   ```sql
   DROP SCHEMA IF EXISTS public CASCADE;
   CREATE SCHEMA public;
   ```
2. **Liberación de conexiones:** cierra sesiones activas en la BD (`pg_terminate_backend`) y limpia el pool de Npgsql (`NpgsqlConnection.ClearAllPools()`).
3. **Ejecución atómica:** ejecuta `psql -v ON_ERROR_STOP=1 --single-transaction -f <archivo_temporal>`. Si cualquier sentencia falla, PostgreSQL hace **rollback completo** y la base de datos no queda a medias.
4. **Limpieza:** elimina el archivo temporal en bloque `finally`.

---

## 4. Interfaz Web (`BackupsView.vue`) y Zona Horaria

- **3 KPI Cards:** *Último Respaldo*, *Total de Copias* y *Espacio Utilizado* (datos reales en vivo desde `/backups`).
- **Panel principal de ancho completo:** *Generar Respaldo Manual* con etiqueta/nota opcional y botón de ejecución directa.
- **Auto-refresco silencioso:** consulta `GET /api/backups` cada **15 segundos** cuando la pestaña está visible para mantener el historial y los KPIs actualizados sin recargar la página.
- **Zona horaria institucional:** `tzdata` y `TZ=America/Monterrey` configurados en `db` y `backend` para sellos de tiempo consistentes con Monclova independientemente de la zona horaria del servidor Debian 13 anfitrión.
- *(Nota técnica: el backend conserva `BackupSchedulerService` y `PUT /api/backups/schedule` para ejecución programada si se requiere habilitar en el futuro.)*

---

## 5. Referencia de Endpoints REST (`/api/backups`)

Todos los endpoints requieren sesión válida con rol **`Admin`** (sin sesión → `401`; otro rol → `403`).

| Método | Ruta | Descripción | Respuesta |
| :---: | :--- | :--- | :--- |
| `GET` | `/api/backups` | Devuelve KPIs reales (último respaldo, total, bytes usados) e historial ordenado del más reciente al más antiguo. | `200 OK` (`BackupOverviewDto`) |
| `POST` | `/api/backups` | Genera un respaldo manual `.sql.gz` con nota opcional (`{ "note": "..." }`). | `200 OK` (`BackupRecordDto`) / `500` |
| `GET` | `/api/backups/{filename}/download` | Descarga el archivo físico `.sql.gz` (`application/gzip`). | `200 OK` (stream) / `404` |
| `DELETE` | `/api/backups/{filename}` | Elimina el archivo físico en `/backups` y su entrada en `backups-state.json`. | `204 No Content` / `404` |
| `POST` | `/api/backups/{filename}/restore` | Restaura la base de datos de forma atómica desde el archivo indicado. | `200 OK` / `404` / `500` |
| `PUT` | `/api/backups/schedule` | Actualiza `{ "enabled", "frequency", "time" }` en `backups-state.json` *(endpoint backend disponible)*. | `200 OK` (`BackupScheduleDto`) / `400` |

---

## 6. Seguridad y Control de Acceso

- **Autorización estricta:** `[Authorize(Roles = "Admin")]` en `BackupsController` y guarda de ruta en `useAuth.ts` / `router/index.ts`.
- **Prevención de *Path Traversal*:** todo `{filename}` se valida con la expresión regular `^[a-zA-Z0-9._-]+\.sql\.gz$`, `Path.GetFileName` y verificación de prefijo sobre `/backups`.
- **Prevención de inyección de comandos:** `pg_dump` y `psql` se invocan con `UseShellExecute = false` y `ProcessStartInfo.ArgumentList` (sin shell).
- **Credenciales protegidas:** la contraseña de PostgreSQL se pasa únicamente mediante la variable de entorno `PGPASSWORD` del proceso hijo.
- **Concurrencia controlada:** un `SemaphoreSlim(1, 1)` evita colisiones entre respaldos simultáneos, restauraciones y escritura de `backups-state.json`.

---

## 7. Archivos del Módulo

| Capa | Archivo | Responsabilidad |
| :--- | :--- | :--- |
| **Docker** | `backend/Dockerfile` | Instala `postgresql-client-19` (`pg_dump`/`psql`) y `tzdata` en Debian 13. |
| **Docker** | `compose.yaml` y `docker/docker-compose.yml` | Declara volumen `backups_data:/backups`, `Backups__Directory` y `TZ=America/Monterrey`. |
| **Backend (C#)** | `backend/Features/Backups/BackupDtos.cs` | Contratos DTO de entrada y salida. |
| **Backend (C#)** | `backend/Features/Backups/BackupService.cs` | Lógica de `pg_dump`, `psql --single-transaction`, archivos y estado. |
| **Backend (C#)** | `backend/Features/Backups/BackupSchedulerService.cs` | Servicio en segundo plano en backend para respaldos programados. |
| **Backend (C#)** | `backend/Features/Backups/BackupsController.cs` | Controlador REST `/api/backups` (`[Authorize(Roles = "Admin")]`). |
| **Frontend (Vue)** | `frontend/src/modules/admin/api/backupsApi.ts` | Cliente Axios sobre `/api/backups` (vía Nginx HTTPS). |
| **Frontend (Vue)** | `frontend/src/modules/admin/views/BackupsView.vue` | Interfaz de 3 KPIs, respaldo manual, auto-refresco 15 s, historial y modal de restauración. |
| **Frontend (Vue)** | `frontend/src/app/router/index.ts`, `MainLayout.vue`, `useAuth.ts` | Ruta `/admin/backups`, navegación lateral y restricción al rol `Admin`. |

---

## 8. Operación y Verificación en Docker

```bash
# Levantar o reconstruir servicios involucrados sin perder datos ni respaldos
docker compose up -d --build db backend nginx

# Verificar hora local del contenedor (debe coincidir con Monclova)
docker exec tecnm-library-backend date "+%Y-%m-%d %H:%M %Z"

# Listar respaldos almacenados en el volumen Docker
docker exec tecnm-library-backend ls -lh /backups

# Verificar integridad de un archivo .sql.gz
docker exec tecnm-library-backend sh -c "gzip -t /backups/NOMBRE.sql.gz && echo OK && zcat /backups/NOMBRE.sql.gz | tail -n 5"
```
