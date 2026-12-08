# 💾 Módulo de Copias de Seguridad y Respaldo

Documentación técnica y operativa del módulo **Copias de Seguridad** del sistema **TecNM Library — Campus Monclova**.

---

## 1. Visión General

El módulo permite al perfil **Admin** respaldar y restaurar de forma completa la base de datos **PostgreSQL 19** directamente desde la interfaz web (`/admin/backups`), sin acceso directo del frontend a la base de datos ni al puerto interno del backend.

Toda comunicación fluye a través del proxy inverso **Nginx** (`/api/backups/*`) hacia la API en **C# (.NET 10)**, que ejecuta las herramientas oficiales `pg_dump` y `psql` (cliente PostgreSQL 19) sobre la red interna de Docker.

```mermaid
flowchart LR
    Admin["👤 Administrador<br/>BackupsView.vue"]
    Nginx["🌐 Nginx Proxy<br/>localhost:6050/api/backups/*"]
    Api["⚙️ Backend .NET 10<br/>BackupsController + BackupService"]
    Sched["⏱️ BackupSchedulerService<br/>(BackgroundService, 1 min)"]
    Vol[("💾 Volumen Docker<br/>backups_data → /backups")]
    Db[("🐘 PostgreSQL 19<br/>db:5432")]

    Admin -->|HTTP / Axios| Nginx
    Nginx -->|Proxy interno| Api
    Sched -->|Disparo automático| Api
    Api -->|pg_dump / GZipStream| Vol
    Api -->|pg_dump / psql| Db
    Vol -->|Lectura .sql.gz + backups-state.json| Api
```

---

## 2. Almacenamiento: Volumen Docker vs. Base de Datos

Los archivos de respaldo (`.sql.gz`) y su historial (`backups-state.json`) **no se guardan en tablas de PostgreSQL**, sino en un **volumen Docker dedicado** (`backups_data`, montado en `/backups` dentro del contenedor `tecnm-library-backend`).

| Aspecto | Volumen Docker (`backups_data:/backups`) | Tabla en PostgreSQL |
| :--- | :--- | :--- |
| **Persistencia ante restauración** | Intacto: restaurar un respaldo antiguo no borra respaldos más recientes ni la programación automática. | Riesgo: restaurar sobrescribiría la tabla de historial y perdería registros posteriores. |
| **Disponibilidad si falla la BD** | Los archivos `.sql.gz` siguen accesibles fuera de PostgreSQL. | Inaccesible si la BD está dañada. |
| **Compatibilidad en Debian 13 (Linux)** | Docker gestiona los permisos automáticamente (evita `Permission denied` de bind mounts). | N/A |
| **Aislamiento de Git** | Nunca ensucia el repositorio ni sube respaldos al control de versiones. | N/A |

### Estructura interna de `/backups`

| Archivo | Propósito |
| :--- | :--- |
| `backup_tecnm_YYYY_MM_DD_HHmmss_<etiqueta>.sql.gz` | Respaldo lógico completo de PostgreSQL comprimido con `GZipStream`. |
| `backups-state.json` | Estado persistente ligero: configuración del respaldo automático (`Schedule`), última fecha ejecutada (`LastAutoRunDate`) y metadatos de cada copia (`Type`, `Note`, `CreatedAtUtc`). |

---

## 3. ¿Cómo Funcionan el Respaldo y la Restauración?

### Generación de respaldo (`pg_dump`)

Al crear un respaldo manual o automático, `BackupService` ejecuta `pg_dump` contra `Host=db;Port=5432` y transmite su salida estándar directamente a través de `GZipStream` hacia un archivo temporal `.tmp`, moviéndolo atómicamente a `.sql.gz` únicamente si `pg_dump` termina con código `0`.

| Flag de `pg_dump` | Función |
| :--- | :--- |
| `--format=plain` | Genera script SQL estándar legible y portable. |
| `--clean --if-exists` | Incluye sentencias `DROP ... IF EXISTS` antes de recrear objetos. |
| `--no-owner --no-privileges` | Omite dueños y roles internos del servidor para restaurar sin conflictos en Debian 13 aunque cambie el usuario de BD. |

**Contenido respaldado:** todas las tablas, llaves primarias/foráneas, índices, restricciones (`CHECK`, `UNIQUE`), vistas (`vw_*`), triggers, funciones, secuencias (`SERIAL`) y el 100% de los datos vivos al momento del respaldo.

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

## 4. Respaldo Automático y Zona Horaria

`BackupSchedulerService` es un `BackgroundService` de ASP.NET Core que revisa cada **1 minuto** si corresponde disparar un respaldo automático usando la hora local del contenedor (`America/Monterrey`, configurada mediante `tzdata` y `TZ=America/Monterrey` en `db` y `backend`).

| Frecuencia | Cuándo se ejecuta | Regla anti-duplicado |
| :--- | :--- | :--- |
| **Diario** | Todos los días a la hora configurada. | Máximo 1 ejecución por día (`LastAutoRunDate`). |
| **Semanal** | Cada **lunes** a la hora configurada. | Máximo 1 ejecución ese lunes. |
| **Mensual** | El **día 1 de cada mes** a la hora configurada. | Máximo 1 ejecución ese día 1. |

- **Ventana de disparo:** `[hora_programada, hora_programada + 15 minutos)`.
- **Hora personalizable:** la interfaz usa `<input type="time">` (`HH:mm`), compatible también con registros previos en formato 12h (`AM/PM`).
- **Independencia del servidor anfitrión:** al tener `TZ=America/Monterrey` dentro de los contenedores Docker, los respaldos corren siempre con la hora de Monclova sin depender de la zona horaria del Debian 13 anfitrión.

---

## 5. Referencia de Endpoints REST (`/api/backups`)

Todos los endpoints se consumen desde el frontend mediante `http` (`/api/backups/...`) a través de Nginx.

| Método | Ruta | Descripción | Respuesta |
| :---: | :--- | :--- | :--- |
| `GET` | `/api/backups` | Devuelve KPIs reales (último respaldo, total, bytes usados), configuración programada e historial ordenado del más reciente al más antiguo. | `200 OK` (`BackupOverviewDto`) |
| `POST` | `/api/backups` | Genera un respaldo manual `.sql.gz` con nota opcional (`{ "note": "..." }`). | `200 OK` (`BackupRecordDto`) / `500` |
| `GET` | `/api/backups/{filename}/download` | Descarga el archivo físico `.sql.gz` (`application/gzip`). | `200 OK` (stream) / `404` |
| `DELETE` | `/api/backups/{filename}` | Elimina el archivo físico en `/backups` y su entrada en `backups-state.json`. | `204 No Content` / `404` |
| `POST` | `/api/backups/{filename}/restore` | Restaura la base de datos de forma atómica desde el archivo indicado. | `200 OK` / `404` / `500` |
| `PUT` | `/api/backups/schedule` | Actualiza `{ "enabled", "frequency", "time" }` en `backups-state.json`. | `200 OK` (`BackupScheduleDto`) / `400` |

### Ejemplo de respuesta de `GET /api/backups`

```json
{
  "lastBackupAtUtc": "2026-12-08T02:29:41Z",
  "totalBackups": 2,
  "totalSizeBytes": 30720,
  "schedule": {
    "enabled": true,
    "frequency": "Diario",
    "time": "03:00"
  },
  "backups": [
    {
      "filename": "backup_tecnm_2026_12_08_022941_cierre.sql.gz",
      "createdAtUtc": "2026-12-08T02:29:41Z",
      "type": "Manual",
      "sizeBytes": 15360,
      "status": "Completado",
      "note": "Cierre de semestre"
    }
  ]
}
```

---

## 6. Seguridad y Control de Acceso

- **Prevención de *Path Traversal*:** todo `{filename}` se valida con la expresión regular `^[a-zA-Z0-9._-]+\.sql\.gz$`, `Path.GetFileName` y verificación de prefijo sobre `/backups`.
- **Prevención de inyección de comandos:** `pg_dump` y `psql` se invocan con `UseShellExecute = false` y `ProcessStartInfo.ArgumentList` (sin concatenación de cadenas en shell).
- **Credenciales protegidas:** la contraseña de PostgreSQL se pasa únicamente mediante la variable de entorno `PGPASSWORD` del proceso hijo, nunca como argumento visible en línea de comandos.
- **Concurrencia controlada:** un `SemaphoreSlim(1, 1)` evita colisiones entre respaldos simultáneos, restauraciones y escritura de `backups-state.json`.
- **Acceso por rol:** la ruta `/admin/backups` y su opción en el menú lateral están habilitadas únicamente para el perfil **Admin**.

---

## 7. Archivos del Módulo

| Capa | Archivo | Responsabilidad |
| :--- | :--- | :--- |
| **Docker** | `backend/Dockerfile` | Instala `postgresql-client-19` (`pg_dump`/`psql`) y `tzdata` en Debian 13. |
| **Docker** | `compose.yaml` y `docker/docker-compose.yml` | Declara volumen `backups_data:/backups`, `Backups__Directory` y `TZ=America/Monterrey`. |
| **Backend (C#)** | `backend/Features/Backups/BackupDtos.cs` | Contratos DTO de entrada y salida. |
| **Backend (C#)** | `backend/Features/Backups/BackupService.cs` | Lógica de `pg_dump`, `psql`, manejo de archivos y persistencia de estado. |
| **Backend (C#)** | `backend/Features/Backups/BackupSchedulerService.cs` | Servicio en segundo plano para respaldos automáticos. |
| **Backend (C#)** | `backend/Features/Backups/BackupsController.cs` | Controlador REST `/api/backups`. |
| **Backend (C#)** | `backend/Program.cs` | Registro DI de `BackupService` y `BackupSchedulerService`. |
| **Frontend (Vue)** | `frontend/src/modules/admin/api/backupsApi.ts` | Cliente Axios sobre `/api/backups` (vía Nginx). |
| **Frontend (Vue)** | `frontend/src/modules/admin/views/BackupsView.vue` | Interfaz de KPIs, respaldo manual, programación, historial y modal de restauración. |
| **Frontend (Vue)** | `frontend/src/app/router/index.ts`, `MainLayout.vue`, `useMockAuth.ts` | Ruta `/admin/backups`, navegación lateral y restricción al rol `Admin`. |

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

# Ver logs del programador automático
docker logs --tail 20 tecnm-library-backend
```
