# Guía de Tópicos de Base de Datos (IFF-1026) — Sistema de Biblioteca

Este documento describe cómo el módulo de **Biblioteca Central** del TecNM Campus Monclova cumple los requerimientos de **Tópicos de Base de Datos (`IFF-1026`)**, conforme al esquema vigente en [`database.sql`](../database.sql) (PostgreSQL 19).

> **Nota:** un diseño anterior usaba una tabla local `Borrower` con `studentid`/`employeeid`. Fue reemplazado por la integración con `TecNM_LoginControl` (ver sección 1). Las bitácoras históricas conservan ese diseño como registro de su época; la descripción vigente es esta guía.

---

## 1. Modelo normalizado (3FN), `TecNM_LoginControl` y Alumno vs. Docente/Administrativo

Tablas del negocio: catálogos `BookStatus`, `Shelf`, `Topic`, `Author`, `Role`, `Major`, `Service`; núcleo `Book`, `Loan`, `Visit`, `user_access`; intermedias N:M `Book_Author` y `Book_Topic`. Cada tabla operativa lleva campos de auditoría (`idUserCreate/dateCreate/idUserUpdate/dateUpdate/idUserDelete/dateDelete`) y borrado lógico `idStatus BIT(1)`.

### Identidad externa (sin duplicar el padrón TecNM)

Los usuarios viven en **TecNM_LoginControl**. Este módulo solo referencia a la persona:

- **Préstamos (`Loan`):** `external_user_id UUID NOT NULL` (identidad resuelta contra LoginControl vía API). No se guardan localmente matrícula, nombre ni datos personales del prestatario.
- **Registro diario (`Visit`):** `visitor_type` (`Alumno`, `Docente`, `Administrativo`, `Otro`) + `librarian_external_id UUID NULL`.
- **Autorización local (`user_access`):** `email UNIQUE → role_id` (`Admin`, `Bibliotecario`). Un correo autenticado sin registro recibe el rol `Lector` por defecto; sin sesión la API responde `401` y rol insuficiente `403` (denegar por defecto).

### Alumno vs. Docente/Administrativo en `Visit`

- **`chk_visit_major_by_type`**: si `visitor_type = 'Alumno'`, `major_id` es **obligatorio**; si es `Docente`, `Administrativo` u `Otro`, `major_id` debe ser `NULL`.
- **CHECK adicionales**: `visitor_type`, `shift ∈ ('Matutino','Vespertino')`, `gender ∈ ('Masculino','Femenino')`.
- FK: `major_id → Major(id)`, `service_id → Service(id)`, ambas `ON DELETE RESTRICT`.

---

## 2. Bitácoras activas de auditoría (triggers) y particionamiento

En [`database.sql`](../database.sql) (secciones 13 y 14):

- **Tabla `AuditLog` particionada por rango** (`PARTITION BY RANGE (operation_date)`): `AuditLog_2026_H1`, `AuditLog_2026_H2` y `AuditLog_Default`. PK compuesta `(id, operation_date)`; `operation` con CHECK (`INSERT`/`UPDATE`/`DELETE`); índice `idx_auditlog_table_date`.
- **Función PL/pgSQL `fn_register_audit_log()`** + triggers `AFTER INSERT OR UPDATE OR DELETE … FOR EACH ROW` sobre las **13 tablas** del módulo (`Book`, `Loan`, `user_access`, `Visit`, `BookStatus`, `Shelf`, `Topic`, `Author`, `Major`, `Service`, `Role`, `Book_Author`, `Book_Topic`).
- Cada trigger guarda: `table_name`, `record_id`, `operation`, `institutional_user_id`, `actor_id`/`actor_name`/`actor_email` (identidad de la sesión, fijada por `AuditActorMiddleware` en variables `app.actor_*` de la conexión), `db_user`, `operation_date` y las fotos `old_data`/`new_data` en `JSONB` (`to_jsonb(NEW/OLD)`).
- Lectura: `GET /api/audit` (solo `Admin`) con cambios campo a campo; las bajas lógicas se etiquetan como tales (llegan como `UPDATE` con `idStatus=false`).

> En volúmenes existentes los triggers/actor se aplican con `database/scripts/apply-audit-history.sql` (idempotente); editar `database.sql` solo configura instalaciones nuevas.

---

## 3. Replicación maestro–esclavo y vistas de reportes

- **Instancia maestro (`db_master` / Primary):** recibe escrituras. Parámetros: `wal_level=replica`, `max_wal_senders=10`, `max_replication_slots=10`, `hot_standby_feedback=on`.
- **Réplica (`db_replica` / Standby):** `hot_standby=on`; clonada con `pg_basebackup -R` (`standby.signal` + `primary_conninfo`) por `docker/replication/replica-entrypoint.sh`; rol `replicator` y slot físico `replication_slot` creados por `docker/replication/01-replication-user.sh`. Definición en [`docker/docker-compose.replication.yml`](../docker/docker-compose.replication.yml); verificación documentada en [`docker/replication/README.md`](../docker/replication/README.md) (`pg_stat_replication` en `streaming`, `pg_is_in_recovery() = t`).
- El `compose.yaml` principal también fija `wal_level=replica` y `hot_standby=on` en `db`, pero la app usa su contenedor `db`; el stack de replicación es separado.

**Vistas SQL** (definidas en `database.sql`, sección 15):

| Vista | Contenido |
| :--- | :--- |
| `vw_attendance_summary_by_type` | Visitas agrupadas por fecha, `visitor_type` (`borrower_type`), género, turno, carrera (`Major`, “No aplica” si es NULL) y servicio. |
| `vw_active_loans_detail` | Préstamos activos con `external_user_id`, título/folio del libro y estado calculado (`Devuelto`/`Vencido`/`Vence Hoy`/`En Tiempo`). |
| `vw_inventory_metrics` | Conteos del acervo por estado (`COUNT(*) FILTER …`): total, disponibles, prestados, reparación, baja y catálogo. |

Todas filtran `idStatus = B'1'`. Regla del proyecto: el código C# no usa SQL crudo; lo complejo/pesado se encapsula en estas vistas y se lee con EF Core/LINQ.

---

## 4. Respaldos automatizados y recuperación ante desastres

Scripts en [`database/scripts/`](../database/scripts/). Los artefactos generados (`database/backups/`) están excluidos de Git (`.gitignore`); se regeneran con cada ejecución.

| Script | Tipo | Comando | Objetivo |
| :--- | :--- | :--- | :--- |
| `backup-full.sh` | Completo `pg_dump -Fc` + SHA-256 + retención de 7 copias | `bash database/scripts/backup-full.sh` | **RPO:** 24 h (con WAL: < 15 min) |
| `backup-incremental.sh` | Incremental: `pg_switch_wal()` + `pg_basebackup` (WAL) + delta CSV de `AuditLog` (24 h) | `bash database/scripts/backup-incremental.sh` | **RPO:** < 15 min |
| `restore-disaster-recovery.sh` | Restauración `pg_restore --clean --if-exists --no-owner` tras verificar SHA-256 y terminar conexiones; valida conteos de `Book`/`user_access`/`Loan`/`Visit`/`AuditLog` | `bash database/scripts/restore-disaster-recovery.sh <archivo.dump>` | **RTO:** < 10 min |

Adicional al plan de desastre por scripts, el módulo web **Copias de Seguridad** (solo `Admin`, `/api/backups`) genera `.sql.gz` con `pg_dump` en el volumen Docker `backups_data` y restaura con `psql --single-transaction` (atómica). Detalle en [`COPIAS_DE_SEGURIDAD.md`](COPIAS_DE_SEGURIDAD.md).

---

## 5. Verificación en vivo

```powershell
powershell -ExecutionPolicy Bypass -File .\database\scripts\verify-topicos-bd.ps1
```

Consulta el tipo de visitante/carrera en `Visit`, prueba un trigger con un `UPDATE` inofensivo sobre `BookStatus`, lista las particiones de `AuditLog` con su conteo, valida las 3 vistas y genera un respaldo completo de prueba. Requiere el contenedor `tecnm-library-postgres` en ejecución.
