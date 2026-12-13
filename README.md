<div align="center">

# 📚 TecNM Library | Sistema de Gestión Bibliotecaria

**Tecnológico Nacional de México • Campus Monclova**

Sistema web institucional para el control integral del acervo bibliográfico, circulación de préstamos, registro diario de asistencias y analítica ejecutiva en tiempo real.

[![Vue 3.5](https://img.shields.io/badge/Vue-3.5-4FC08D?style=for-the-badge&logo=vuedotjs&logoColor=white)](https://vuejs.org/)
[![TypeScript 5.9](https://img.shields.io/badge/TypeScript-5.9-3178C6?style=for-the-badge&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![.NET 10](https://img.shields.io/badge/.NET-10.0-512BD4?style=for-the-badge&logo=dotnet&logoColor=white)](https://dotnet.microsoft.com/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-19-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![Nginx HTTPS](https://img.shields.io/badge/Nginx-HTTPS_Proxy-009639?style=for-the-badge&logo=nginx&logoColor=white)](https://nginx.org/)

</div>

---

## 🎯 Problemática y Objetivo del Proyecto

### Problemática
Actualmente la biblioteca del TecNM Campus Monclova opera con hojas de cálculo en Excel y registros en papel; las operaciones diarias se manejan completamente en archivos locales sin sincronización entre el turno matutino y vespertino. Esto provoca búsquedas lentas del acervo, errores de captura y folios duplicados en préstamos y asistencias, reportes mensuales y semestrales tardados, ausencia de trazabilidad sobre quién modifica cada registro y un alto riesgo de pérdida de información al no contar con respaldos verificables.

### Objetivo General
Desarrollar e implementar un sistema web institucional contenerizado e integrado al servicio central de autenticación **`TecNM_LoginControl`**, que centralice en tiempo real la gestión del acervo bibliográfico, préstamos, devoluciones, asistencias y analítica ejecutiva sobre **PostgreSQL 19**, garantizando segregación de funciones por rol, auditoría automática de movimientos y continuidad operativa mediante copias de seguridad con restauración atómica.

---

## 👥 Roles y Permisos del Sistema

El acceso se rige por una política **denegar por defecto** (`401` sin sesión / `403` sin permiso). Todo usuario autenticado mediante `TecNM_LoginControl` recibe el rol **Lector** por defecto salvo que su correo tenga un rol asignado en `user_access` (ver [specs/authorization.spec.md](specs/authorization.spec.md)).

| Rol | Tipo de Perfil | Qué puede hacer | Módulos / Rutas Autorizadas |
| :--- | :--- | :--- | :--- |
| **Lector** *(Default)* | Consulta | Buscar libros en tiempo real, ver disponibilidad, ficha técnica y ubicación física (`estante.columna.nivel`). No puede editar ni dar de baja. | `/inventory` (`GET /api/books*`) |
| **Bibliotecario** | Operación Diaria | Gestionar inventario completo (alta, edición, bajas, estantes, temas y editoriales), registrar préstamos, renovaciones y devoluciones (incluyendo reporte de daños), capturar asistencias diarias y consultar el Dashboard. | `/inventory`, `/circulation`, `/returns`, `/attendance`, `/dashboard` |
| **Admin** | Gobierno TI | Administrar accesos y roles por correo (`user_access`), revisar el historial de auditoría de las 14 tablas con detalle campo a campo (`GET /api/audit`), descargar reportes CSV (`/api/reports/*`) y generar, descargar, eliminar o restaurar copias de seguridad (`.sql.gz`). | `/admin`, `/admin/backups` |

```mermaid
flowchart LR
    Login["🔐 TecNM_LoginControl<br/>Sesión Institucional"] --> Access{"📋 Tabla user_access<br/>Resolución de Rol por Correo"}

    Access -->|Por defecto| Lector["📖 Lector<br/>Solo Consulta"]
    Access -->|role_id = 2| Biblio["🧑‍💼 Bibliotecario<br/>Operación Diaria"]
    Access -->|role_id = 1| Admin["🛡️ Admin<br/>Gobierno TI"]

    Lector --> M1["Inventario solo lectura<br/>GET /api/books*"]
    Biblio --> M2["Inventario CRUD<br/>Estantes, Temas, Editoriales"]
    Biblio --> M3["Préstamos y Devoluciones<br/>/api/circulation/*"]
    Biblio --> M4["Asistencias y Dashboard<br/>/api/attendance · /api/dashboard"]
    Admin --> M5["Panel de Control<br/>Accesos + Auditoría /api/audit"]
    Admin --> M6["Copias de Seguridad<br/>/api/backups + Reportes CSV"]
```

---

## ✨ Características Principales

| Módulo | Funcionalidades Clave |
| :--- | :--- |
| **📊 Dashboard General** | Indicadores en tiempo real desde PostgreSQL (`Hoy`, `Semanal`, `Mensual`, `Ciclo`): Total de Acervo, Visitas del periodo, Préstamos Activos, Tasa de Devolución, Afluencia Semanal por Turno, Demanda por Carrera (`Major`), Top 5 Libros más solicitados, Distribución por Género y exportación a CSV. |
| **📖 Inventario y Acervo** | Catálogo real de ejemplares con búsqueda reactiva en tiempo real (multi-término e insensible a mayúsculas y acentos en español) por título, autor, clasificación Dewey, Cutter, folio, estante y tema; ficha técnica detallada, alta de ejemplares y métricas globales del acervo. Un ejemplar en proceso de baja puede reactivarse a **Disponible** o **En reparación**; ni los disponibles ni los dados de baja pueden pasar a **En catálogo** (estatus reservado a ejemplares recién llegados). |
| **🔄 Circulación y Préstamos** | Registro de préstamos y devoluciones con fechas de inicio/vencimiento (`DATE`), alertas de estatus (*En Tiempo*, *Vence Hoy*, *Vencido*, *Devuelto*) y datos del prestatario enriquecidos desde `TecNM_LoginControl` (solo se guarda `external_user_id`). |
| **🪪 Registro de Asistencias** | Control diario de entradas independiente del módulo de préstamos: fecha bloqueada al día actual con sello de hora local de Monclova desde el servidor, catálogo normalizado de 7 carreras (`Major`) que se deshabilita automáticamente para *Docente*, *Administrativo* y *Otro*, filtros por rango, paginación, anulación con borrado lógico y exportación CSV. |
| **🛡️ Gobernanza, Auditoría y Seguridad** | Base de datos en **3FN**, borrado lógico (`idStatus BIT(1)`), **autorización por rol denegar-por-defecto** (`401` sin sesión / `403` rol insuficiente; `Admin` gobierno, `Bibliotecario` operación, `Lector` consulta vía `user_access` + `TecNM_LoginControl`), historial de auditoría en las **14 tablas** con captura del actor real de la sesión (`AuditActorMiddleware` + interceptor transaccional + `GET /api/audit`): se muestra **nombre** (desde LoginControl por el correo resuelto), **correo** y **rol** de la persona que hizo cada movimiento —sin correos fijos—; el respaldo por `user_access` solo aplica a movimientos históricos sin actor. Los reportes CSV (`/api/reports/*`, solo Admin) permanecen en backend; el cuadro ya no está en la UI. **HTTPS (TLS 1.2/1.3)** en Nginx. |
| **💾 Copias de Seguridad** | Módulo exclusivo de `Admin` (`[Authorize(Roles = "Admin")]`): respaldo manual completo con `pg_dump` comprimido (`.sql.gz`), 3 KPIs con auto-refresco silencioso, descarga, eliminación y restauración atómica (`psql --single-transaction`) en volumen Docker `backups_data`. Ver **[docs/COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md)**. |

---

## 🛠️ Stack Tecnológico

| Capa | Tecnologías |
| :--- | :--- |
| **Frontend** | Vue 3 (Composition API + `<script setup>`), TypeScript, Vite 7, Tailwind CSS, Vue Router, Axios |
| **Backend** | C# / .NET 10 Web API (RESTful), Entity Framework Core 10, Npgsql, Arquitectura por Features (Thin Controllers + Services) |
| **Base de Datos** | PostgreSQL 19 — Normalización 3FN, vistas analíticas (`vw_*`), particionamiento declarativo (`AuditLog`) y triggers PL/pgSQL |

## 🏗️ Arquitectura y Diagramas

### 1. Arquitectura de Contenedores y Flujo RESTful

> El frontend **nunca** accede directamente a la base de datos. Toda operación fluye vía HTTPS/JSON a través de Nginx (`:6050`) hacia la API RESTful en .NET 10.

```mermaid
flowchart LR
    User["👤 Usuario / Bibliotecario / Admin<br/>Navegador Web (Vue 3 SPA)"]
    Nginx["🌐 Nginx Proxy HTTPS<br/>https://localhost:6050<br/>TLS 1.2/1.3 · ./.docker/certs"]
    Api["⚙️ Backend .NET 10 API<br/>backend:6060<br/>EF Core 10 · pg_dump / psql"]
    Db[("🐘 PostgreSQL 19<br/>db:5432 - Red Interna")]
    VolDb[("💾 Volumen<br/>postgres_data")]
    VolBak[("💾 Volumen<br/>backups_data - /backups")]
    Auth["🔐 TecNM_LoginControl<br/>Canje de Sesión y Directorio"]

    User -->|HTTPS /api/*, /auth/remote-login y SPA| Nginx
    Nginx -->|Proxy HTTP interno :6060| Api
    Api -->|EF Core 10 / Npgsql + pg_dump/psql| Db
    Db --- VolDb
    Api --- VolBak
    Api -->|POST exchange + GET users| Auth
```

### 2. Modelo Entidad-Relación (3FN)

```mermaid
erDiagram
    BookStatus ||--o{ Book : "clasifica"
    Publisher ||--o{ Book : "publica"
    Shelf ||--o{ Book : "ubica"
    Book ||--o{ Book_Author : "escrito_por"
    Author ||--o{ Book_Author : "participa_en"
    Book ||--o{ Book_Topic : "trata_sobre"
    Topic ||--o{ Book_Topic : "agrupa"
    Book ||--o{ Loan : "se_presta_en"
    Role ||--o{ user_access : "asigna"
    Service ||--o{ Visit : "motiva"
    Major ||--o{ Visit : "carrera_opcional"
    LOGINCONTROL ||..o{ user_access : "autoriza_correo"
    LOGINCONTROL ||..o{ Loan : "solicita_uuid"
    LOGINCONTROL ||..o{ Visit : "bibliotecario_uuid"
    LOGINCONTROL ||..o{ AuditLog : "ejecuta_accion"

    BookStatus {
        int id PK
        varchar name
        bit idstatus
    }

    Shelf {
        int id PK
        varchar name
        int estante_number UK
        int column_number UK
        int level_number UK
        bit idstatus
    }

    Author {
        int id PK
        varchar name
        varchar lastname
        bit idstatus
    }

    Topic {
        int id PK
        varchar name
        bit idstatus
    }

    Publisher {
        int id PK
        varchar name UK
        bit idstatus
    }

    Book {
        int id PK
        varchar title
        text note
        varchar author
        varchar edition
        int publisher_id FK
        varchar folio UK
        varchar isbn
        varchar dewey
        varchar cutter
        int status_id FK
        int shelf_id FK
        bit idstatus
    }

    Role {
        int id PK
        varchar name UK
        varchar description
        bit idstatus
    }

    user_access {
        int id PK
        varchar email UK
        int role_id FK
        bit idstatus
    }

    Loan {
        int id PK
        varchar loan_folio UK
        int book_id FK
        uuid external_user_id
        date startdate
        date duedate
        date returndate
        varchar responsible
        bit idstatus
    }

    Major {
        int id PK
        varchar name UK
        bit idstatus
    }

    Service {
        int id PK
        varchar name UK
        varchar description
        bit idstatus
    }

    Visit {
        int id PK
        varchar visitor_name
        varchar visitor_type
        varchar gender
        int major_id FK
        uuid librarian_external_id
        int service_id FK
        timestamp entrydate
        varchar shift
        text notes
        bit idstatus
    }

    AuditLog {
        bigint id PK
        varchar table_name
        int record_id
        varchar operation
        int institutional_user_id
        varchar actor_id
        varchar actor_name
        varchar actor_email
        varchar db_user
        timestamp operation_date PK
        jsonb old_data
        jsonb new_data
    }
```

---

## 🔌 Endpoints RESTful Principales

> Consulta la especificación completa de los endpoints (45 acciones HTTP en controladores, más `GET /api/health`; parámetros, payloads JSON, códigos HTTP y ejemplos PowerShell) en **[docs/API_Reference.md](docs/API_Reference.md)**.

| Módulo | Método | Ruta | Descripción |
| :--- | :---: | :--- | :--- |
| **Salud** | `GET` | `/api/health` | Verifica disponibilidad del servicio backend *(público)*. |
| **Autenticación** | `GET / POST` | `/auth/remote-login`, `/api/auth/me`, `/api/auth/logout` | Canje de sesión con `TecNM_LoginControl`, perfil/rol activo y cierre de sesión. |
| **Dashboard** | `GET` | `/api/dashboard?period=Ciclo` | Métricas ejecutivas consolidadas (`Hoy`, `Semanal`, `Mensual`, `Ciclo`) *(Bibliotecario)*. Ver [docs/API_Dashboard.md](docs/API_Dashboard.md). |
| **Inventario** | `GET / POST / PUT / DELETE` | `/api/books`, `/api/books/metrics` | Búsqueda en vivo (`Lector`/`Bibliotecario`) y gestión de acervo, estantes y temas (`Bibliotecario`). |
| **Asistencias** | `GET / POST / DELETE` | `/api/attendance/majors`, `/api/attendance/visits` | Catálogo de 7 carreras (`Major`), registro diario con hora local y borrado lógico *(Bibliotecario)*. |
| **Circulación** | `GET / POST / PUT` | `/api/circulation/loans`, `/api/circulation/students` | Préstamos activos, renovaciones, devoluciones y búsqueda en `LoginControl` *(Bibliotecario)*. |
| **Accesos (Admin)** | `GET / POST / DELETE` | `/api/admin/user-access` | Asignación y revocación de roles por correo (`Admin`, `Bibliotecario`, `Lector`) *(Admin)*. |
| **Auditoría (Admin)** | `GET` | `/api/audit` | Historial paginado de `AuditLog` (14 tablas) con filtros y cambios campo a campo *(Admin)*. |
| **Reportes CSV (Admin)** | `GET` | `/api/reports/{attendance\|overdue-loans\|withdrawals-repairs\|users}` | Descarga de reportes institucionales en CSV UTF-8 con BOM *(Admin)*. |
| **Copias de Seguridad** | `GET / POST / PUT / DELETE` | `/api/backups` | Respaldos `.sql.gz`, descarga y restauración atómica *(Admin)*. Ver [docs/COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md). |

---

## 🚀 Prerrequisitos e Instalación

### Prerrequisitos
- **[Git](https://git-scm.com/)**
- **[Docker Desktop](https://www.docker.com/products/docker-desktop/)** (con Docker Compose v2)

> No necesitas instalar .NET SDK, Node.js ni PostgreSQL localmente para correr el sistema completo con Docker.

### 1. Clonar el repositorio

```bash
git clone <URL-del-repositorio>
cd <carpeta-del-repo>
```

### 2. Configurar variables de entorno (`.env`)

Crea tu archivo `.env` en la raíz a partir de la plantilla `.env.example` (el archivo `.env` está protegido por `.gitignore` y nunca debe subirse al repositorio):

```powershell
Copy-Item .env.example .env
```

Edita `.env` con tus credenciales locales de PostgreSQL y la integración con LoginControl (mismos nombres que `.env.example`):

```env
COMPOSE_PROJECT_NAME=tecnm-library
TECNM_FRONTEND_PORT=6050
TECNM_BACKEND_PORT=6060
POSTGRES_DB=tecnm_library
POSTGRES_USER=tecnm_admin
POSTGRES_PASSWORD=DefineUnaContrasenaSegura
ASPNETCORE_ENVIRONMENT=Development
CORS_ALLOWED_ORIGINS=http://localhost:6050,http://127.0.0.1:6050
MODULE_ACCESS_MODULE_ID=00000000-0000-0000-0000-000000000000
MODULE_ACCESS_API_KEY=
MODULE_ACCESS_EXCHANGE_URL=https://host.docker.internal:5173/api/modules/exchange
MODULE_ACCESS_AUTHORIZE_URL=https://localhost:5173/api/modules/authorize
```

> `MODULE_ACCESS_API_KEY` es la clave hexadecimal de 64 caracteres emitida por LoginControl; nunca la subas al repositorio. En volúmenes ya inicializados, los cambios en `database.sql` no se aplican solos: para auditoría en todas las tablas ejecuta una sola vez `database/scripts/apply-audit-history.sql` (ver [docs/setup.md](docs/setup.md)).

### 3. Levantar el stack con Docker Compose

```powershell
docker compose up -d --build
```

**Alternativa guiada:** `.\install.ps1` (Windows) o `./install.sh` (Linux/Debian) verifican Docker, crean `.env` si falta, levantan PostgreSQL, aplican los **inserts obligatorios** (`database/scripts/seed-required.sql`: Topic, Book, Major, user_access + prerrequisitos) y la auditoría idempotente **sin borrar volúmenes**, levantan backend/Nginx y esperan la salud. Nunca ejecutan `docker compose down -v`. Con `-WithReplication` (PowerShell) o `--with-replication` (bash) levantan además la réplica maestro–esclavo y verifican su streaming.

### 4. Puertos y URLs de acceso

| Servicio | Contenedor | URL / Acceso |
| :--- | :--- | :--- |
| **Frontend + Proxy HTTPS** | `tecnm-library-nginx` | [https://localhost:6050](https://localhost:6050) *(certificados en `./.docker/certs`; dominio local `modulo.tecnm-monclova.local` con entrada en `hosts`)* |
| **Backend API (.NET 10)** | `tecnm-library-backend` | Solo vía Nginx: `https://localhost:6050/api/health` *(puerto `6060` interno, no publicado)* |
| **Base de Datos (PostgreSQL)** | `tecnm-library-postgres` | `db:5432` interna; desde tu PC solo loopback `127.0.0.1:5433` (pgAdmin) |

### Comandos útiles de operación

```powershell
# Reconstruir solo backend y frontend sin borrar datos de PostgreSQL
docker compose up -d --build backend nginx

# Reiniciar la base de datos desde cero (aplica cambios en database.sql)
docker compose down -v
docker compose up -d --build

# Ver estado y logs en vivo
docker compose ps
docker compose logs -f backend
```

---

## 📂 Estructura del Proyecto

```text
TecNM_Library/
├── backend/                        # API RESTful en C# (.NET 10 + EF Core 10)
│   ├── Core/Identity/              # SessionBearerAuth, AuditActorMiddleware e interceptor transaccional
│   ├── Data/
│   │   └── TecNMDbContext.cs       # Mapeo EF Core, filtros soft-delete y BitArray
│   ├── Features/
│   │   ├── Attendance/             # Controlador, servicio y DTOs de Asistencias
│   │   ├── Audit/                  # Historial de auditoría (GET /api/audit) sobre AuditLog
│   │   ├── Auth/                   # Login remoto (LoginControl), user_access y directorio
│   │   ├── Backups/                # Copias de seguridad (pg_dump/psql + scheduler)
│   │   ├── Books/                  # Entidades del dominio y servicio de Inventario
│   │   ├── Circulation/            # Lógica de préstamos y devoluciones
│   │   ├── Dashboard/              # API analítica consolidada (/api/dashboard)
│   │   └── Reports/                # Reportes CSV UTF-8 para Admin (/api/reports/*)
│   ├── Dockerfile
│   └── Program.cs                  # DI, CORS, política denegar-por-defecto y pipeline HTTP
├── database/scripts/               # Scripts idempotentes para volúmenes existentes (audit)
├── frontend/                       # SPA en Vue 3 + TypeScript + Vite
│   └── src/
│       ├── app/                    # Router con guardas por rol y MainLayout
│       ├── modules/
│       │   ├── admin/              # Panel de control (accesos + auditoría) y Copias de Seguridad
│       │   ├── attendance/         # Registro de Asistencias + attendanceApi.ts
│       │   ├── circulation/        # Préstamos y devoluciones
│       │   ├── dashboard/          # Dashboard General + dashboardApi.ts
│       │   ├── home/               # Portada pública
│       │   └── inventory/          # Catálogo, búsqueda en vivo + inventoryApi.ts (specs/)
│       └── shared/                 # Cliente Axios (http.ts), useAuth.ts, estilos y componentes
├── docker/                         # Configuración Nginx (HTTPS TLS 1.2/1.3) y réplica
│   └── nginx/
├── specs/                          # Especificaciones técnicas (authorization, audit, docker, health, template)
├── docs/                           # Documentación técnica, gobernanza TI y bitácora
│   ├── 1.1_Modelo_BPM_Valor_Negocio.md     # Modelo BPMN, roles, cuellos de botella y valor de negocio
│   ├── 1.2_Catalogo_Servicios_SLA.md       # Ficha de servicio, SLAs (Uptime 99%, RPO, RTO) y dependencias
│   ├── 1.3_Gobernanza_Riesgos_Incidentes.md # Matriz de riesgos, incidentes P1-P4 y soporte
│   ├── 1.4_Gestion_Cambio_Liberacion.md    # Plan de liberación sin interrupción, rollback e índice /docs
│   ├── COPIAS_DE_SEGURIDAD.md              # Arquitectura, endpoints y operación de respaldos
│   ├── GUIA_PRESENTACION.md                # Guía diapositiva por diapositiva para exposición
│   ├── API_Reference.md                    # Documentación completa de las APIs RESTful
│   ├── API_Dashboard.md                    # Especificación detallada de GET /api/dashboard
│   └── Bitácora Odeth.md                   # Registro cronológico completo de cambios
├── compose.yaml                    # Orquestación principal (PostgreSQL + API + Nginx)
├── database.sql                    # Esquema 3FN, semillas, vistas y triggers de auditoría
└── .env.example                    # Plantilla segura de variables de entorno
```

---

## 📑 Documentación de Gobernanza, BPM y Operación (`/docs`)

| Criterio | Documento | Alcance |
| :---: | :--- | :--- |
| **1.1 Modelo BPM y valor de negocio** | [1.1_Modelo_BPM_Valor_Negocio.md](docs/1.1_Modelo_BPM_Valor_Negocio.md) | Modela el proceso en BPMN con rigor; identifica claramente roles, cuellos de botella y la justificación del valor agregado que el módulo genera al campus. |
| **1.2 Catálogo de Servicios y Acuerdos SLA** | [1.2_Catalogo_Servicios_SLA.md](docs/1.2_Catalogo_Servicios_SLA.md) | Ficha de servicio completa en el catálogo institucional; define SLAs realistas (Uptime 99%, RPO, RTO) y dependencias críticas, como el login central. |
| **1.3 Gobernanza, Riesgo y Gestión de incidentes** | [1.3_Gobernanza_Riesgos_Incidentes.md](docs/1.3_Gobernanza_Riesgos_Incidentes.md) | Matriz de riesgos documentada; categorización formal de incidentes y procedimiento estandarizado para atención de fallas y soporte al usuario final. |
| **1.4 Gestión del cambio y carpeta `/docs`** | [1.4_Gestion_Cambio_Liberacion.md](docs/1.4_Gestion_Cambio_Liberacion.md) | Plan de liberación sin interrupción operativa; documentación completa en `/docs`. |
| **Backups** | [COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md) | Respaldos `.sql.gz`, volumen `backups_data` y restauración atómica en PostgreSQL. |

---

## 👥 Autores, Institución y Licencia

### Institución y Proyecto Integrador
- **Institución:** Tecnológico Nacional de México — Campus Monclova
- **Asignaturas integradas:**
  - *Fundamentos de Gestión de Servicios de TI* (`IFE-1014`) — Modelado de procesos BPMN, catálogo de servicios institucional, acuerdos SLA (Uptime 99%, RPO/RTO), gestión de riesgos, incidentes y cambios.
  - *Tópicos de Base de Datos* (`IFF-1026`) — Normalización 3FN, vistas analíticas, particionamiento, replicación, auditoría con triggers y respaldos.
  - *Programación en Ambiente Cliente-Servidor / Servicios RESTful* (`IFF-1019`) — API RESTful en .NET 10 desacoplada del cliente Vue 3 e identidad federada.
  - *Administración de Servidores / Contenedores* (`IFH-1002`) — Orquestación Docker, Nginx HTTPS, volúmenes persistentes, límites de recursos y seguridad por `.env` en Debian 13.

### Equipo de Desarrollo
- **Rosalinda Cedillo Osornio** (https://github.com/Rositapro)
- **Odeth Ayellén Peña Gómez** (https://github.com/OdethLen)

### Licencia
Proyecto desarrollado con fines **académicos e institucionales** para el **Tecnológico Nacional de México — Campus Monclova**.

```text
       .--.                   .---.
   .---|__|           .-.     |~~~|
.--|===|--|_          |_|     |~~~|--.
|  |===|  |'\     .---!~|  .--|   |--|
|%%|   |  |.'\    |===| |--|%%|   |  |
|%%|   |  |\.'\   |   | |__|  |   |  |
|  |   |  | \  \  |===| |==|  |   |  |
|  |   |__|  \.'\ |   |_|__|  |~~~|__|
|  |===|--|   \.'\|===|~|--|%%|~~~|--|
^--^---'--^    `-'`---^-^--^--^---'--' hjw
```
