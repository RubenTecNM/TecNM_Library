<div align="center">

# 📚 TecNM Library — Sistema de Gestión Bibliotecaria

**Tecnológico Nacional de México • Campus Monclova**

Sistema web institucional para el control integral del acervo bibliográfico, circulación de préstamos, registro diario de asistencias y analítica ejecutiva en tiempo real.

[![Vue 3](https://img.shields.io/badge/Vue-3.5-4FC08D?style=for-the-badge&logo=vuedotjs&logoColor=white)](https://vuejs.org/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5-3178C6?style=for-the-badge&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![.NET 10](https://img.shields.io/badge/.NET-10.0-512BD4?style=for-the-badge&logo=dotnet&logoColor=white)](https://dotnet.microsoft.com/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17.4-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![Nginx](https://img.shields.io/badge/Nginx-Reverse_Proxy-009639?style=for-the-badge&logo=nginx&logoColor=white)](https://nginx.org/)

</div>

---

## ✨ Características Principales

| Módulo | Funcionalidades Clave |
| :--- | :--- |
| **📊 Dashboard General** | Indicadores en tiempo real desde PostgreSQL (`Hoy`, `Semanal`, `Mensual`, `Ciclo`): Total de Acervo, Visitas del periodo, Préstamos Activos, Tasa de Devolución, Afluencia Semanal por Turno, Demanda por Carrera (`Major`), Top 5 Libros más solicitados, Distribución por Género y exportación a CSV. |
| **📖 Inventario y Acervo** | Catálogo real de ejemplares con búsqueda reactiva en tiempo real (multi-término e insensible a mayúsculas y acentos en español) por título, autor, clasificación Dewey, Cutter, folio, estante y tema; ficha técnica detallada, alta de ejemplares y métricas globales del acervo. |
| **🔄 Circulación y Préstamos** | Registro de préstamos y devoluciones con fechas de inicio/vencimiento (`DATE`), alertas de estatus (*En Tiempo*, *Vence Hoy*, *Vencido*, *Devuelto*) y padrón institucional validado de prestamistas (`Borrower`). |
| **🪪 Registro de Asistencias** | Control diario de entradas independiente del módulo de préstamos: fecha bloqueada al día actual con sello de hora local de Monclova desde el servidor, catálogo normalizado de 7 carreras (`Major`) que se deshabilita automáticamente para *Docente*, *Administrativo* y *Otro*, filtros por rango, paginación, anulación con borrado lógico y exportación CSV. |
| **🛡️ Auditoría y Seguridad** | Base de datos en **3FN** con campos de auditoría obligatorios, borrado lógico (`idStatus BIT(1)`), tabla particionada `AuditLog` con triggers automáticos, credenciales estrictamente mediante `.env` y autenticación delegada a `TecNM_LoginControl`. |
| **💾 Copias de Seguridad** | Respaldo manual y automático programable (`Diario`, `Semanal`, `Mensual` con hora personalizable) mediante `pg_dump` comprimido (`.sql.gz`), descarga, eliminación y restauración atómica (`psql --single-transaction`) en volumen Docker dedicado `backups_data`. Ver **[docs/COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md)**. |

---

## 🛠️ Stack Tecnológico

| Capa | Tecnologías |
| :--- | :--- |
| **Frontend** | Vue 3 (Composition API + `<script setup>`), TypeScript, Vite 7, Tailwind CSS, Vue Router, Axios |
| **Backend** | C# / .NET 10 Web API (RESTful), Entity Framework Core 10, Npgsql, Arquitectura por Features (Thin Controllers + Services) |
| **Base de Datos** | PostgreSQL 17.4 — Normalización 3FN, vistas analíticas (`vw_*`), particionamiento declarativo (`AuditLog`) y triggers PL/pgSQL |
| **Infraestructura** | Docker & Docker Compose, Nginx sobre Debian 13 (proxy inverso + SPA), red interna aislada para BD y volumen persistente `postgres_data` |

---

## 🏗️ Arquitectura y Diagramas

### 1. Arquitectura de Contenedores y Flujo RESTful

> El frontend **nunca** accede directamente a la base de datos. Toda operación fluye vía HTTP/JSON a través de Nginx hacia la API RESTful en .NET 10.

```mermaid
flowchart LR
    User["👤 Usuario / Bibliotecario<br/>Navegador Web"]
    Nginx["🌐 Nginx Proxy + SPA<br/>localhost:6050"]
    Front["⚡ Vue 3 + TypeScript<br/>(Dashboard, Inventario,<br/>Préstamos, Asistencias)"]
    Api["⚙️ Backend .NET 10 API<br/>localhost:6060/api/*"]
    Db[("🐘 PostgreSQL 17.4<br/>db:5432 (Red Interna)")]
    Vol[("💾 Volumen Persistente<br/>postgres_data")]
    Auth["🔐 TecNM_LoginControl<br/>Autenticación Institucional"]

    User -->|HTTP| Nginx
    Nginx -->|Sirve SPA| Front
    Nginx -->|Proxy /api/*| Api
    Front -->|Axios REST JSON| Nginx
    Api -->|EF Core 10 / Npgsql| Db
    Db --- Vol
    Api -.->|Identidad / Sesión| Auth
```

### 2. Modelo Entidad-Relación (3FN)

```mermaid
erDiagram
    BookStatus ||--o{ Book : "clasifica"
    Shelf ||--o{ Book : "ubica"
    Book ||--o{ Book_Author : "escrito_por"
    Author ||--o{ Book_Author : "participa_en"
    Book ||--o{ Book_Topic : "trata_sobre"
    Topic ||--o{ Book_Topic : "agrupa"
    Book ||--o{ Loan : "se_presta_en"
    Role ||--o{ Borrower : "asigna"
    Borrower ||--o{ Loan : "solicita"
    Service ||--o{ Visit : "motiva"
    Major ||--o{ Visit : "carrera_opcional"
    Borrower ||--o{ Visit : "registra_bibliotecario"

    Book {
        int id PK
        varchar title
        varchar author
        varchar folio UK
        varchar dewey
        varchar cutter
        int status_id FK
        int shelf_id FK
        bit idStatus
    }

    Borrower {
        int id PK
        varchar name
        varchar borrower_type
        varchar studentid UK
        varchar employeeid UK
        varchar institutional_id
        varchar major
        varchar gender
        varchar email UK
        int role_id FK
        bit idStatus
    }

    Loan {
        int id PK
        int book_id FK
        int borrower_id FK
        date startDate
        date dueDate
        date returnDate
        varchar responsible
        bit idStatus
    }

    Major {
        int id PK
        varchar name UK
        bit idStatus
    }

    Service {
        int id PK
        varchar name UK
        bit idStatus
    }

    Visit {
        int id PK
        varchar visitor_name
        varchar visitor_type
        varchar gender
        int major_id FK
        int librarian_id FK
        int service_id FK
        timestamp entryDate
        varchar shift
        text notes
        bit idStatus
    }
```

---

## 🔌 Endpoints RESTful Principales

> Consulta la especificación completa de los **23 endpoints** (parámetros, payloads JSON, códigos HTTP y ejemplos PowerShell) en **[docs/API_Reference.md](docs/API_Reference.md)**.

| Módulo | Método | Ruta | Descripción |
| :--- | :---: | :--- | :--- |
| **Salud** | `GET` | `/api/health` | Verifica disponibilidad del servicio backend. |
| **Dashboard** | `GET` | `/api/dashboard?period=Ciclo` | Métricas ejecutivas consolidadas (`Hoy`, `Semanal`, `Mensual`, `Ciclo`). Ver [docs/API_Dashboard.md](docs/API_Dashboard.md). |
| **Inventario** | `GET` | `/api/books` | Listado y búsqueda en tiempo real (`search`, `field`, `status`, `sortBy`). |
| **Inventario** | `GET` | `/api/books/metrics` | Conteo global de ejemplares por estatus. |
| **Asistencias** | `GET` | `/api/attendance/majors` | Catálogo de las 7 carreras oficiales (`Major`). |
| **Asistencias** | `GET` | `/api/attendance/visits?from=&to=` | Historial de visitas filtrado por rango de fechas. |
| **Asistencias** | `POST` | `/api/attendance/visits` | Registra una nueva visita (sello de hora local de Monclova en servidor). |
| **Asistencias** | `DELETE` | `/api/attendance/visits/{id}` | Anulación de visita mediante borrado lógico (`idStatus = B'0'`). |
| **Circulación** | `GET / POST` | `/api/circulation` | Gestión de préstamos activos y registro de devoluciones. |
| **Copias de Seguridad** | `GET / POST / PUT / DELETE` | `/api/backups` | Respaldos `.sql.gz`, descarga, restauración atómica y programación automática. Ver [docs/COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md). |

---

## 🚀 Prerrequisitos e Instalación

### Prerrequisitos
- **[Git](https://git-scm.com/)**
- **[Docker Desktop](https://www.docker.com/products/docker-desktop/)** (con Docker Compose v2)

> No necesitas instalar .NET SDK, Node.js ni PostgreSQL localmente para correr el sistema completo con Docker.

### 1. Clonar el repositorio

```bash
git clone <URL-del-repositorio>
cd TecNM_Library
```

### 2. Configurar variables de entorno (`.env`)

Crea tu archivo `.env` en la raíz a partir de la plantilla `.env.example` (el archivo `.env` está protegido por `.gitignore` y nunca debe subirse al repositorio):

```powershell
Copy-Item .env.example .env
```

Edita `.env` con tus credenciales locales de PostgreSQL:

```env
COMPOSE_PROJECT_NAME=tecnm-library
POSTGRES_DB=tecnm_library
POSTGRES_USER=tecnm_user
POSTGRES_PASSWORD=TuPasswordSeguro2026!
TECNM_FRONTEND_PORT=6050
TECNM_BACKEND_PORT=6060
CORS_ALLOWED_ORIGINS=http://localhost:6050,http://127.0.0.1:6050
```

### 3. Levantar el stack con Docker Compose

```powershell
docker compose up -d --build
```

### 4. Puertos y URLs de acceso

| Servicio | Contenedor | URL / Acceso |
| :--- | :--- | :--- |
| **Frontend + Proxy API** | `tecnm-library-nginx` | [http://localhost:6050](http://localhost:6050) |
| **Backend API (.NET 10)** | `tecnm-library-backend` | [http://localhost:6060/api/health](http://localhost:6060/api/health) |
| **Base de Datos (PostgreSQL)** | `tecnm-library-postgres` | `db:5432` *(solo red interna Docker)* |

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
│   ├── Data/
│   │   └── TecNMDbContext.cs       # Mapeo EF Core, filtros soft-delete y BitArray
│   ├── Features/
│   │   ├── Attendance/             # Controlador, servicio y DTOs de Asistencias
│   │   ├── Backups/                # Copias de seguridad (pg_dump/psql + scheduler)
│   │   ├── Books/                  # Entidades del dominio y servicio de Inventario
│   │   ├── Circulation/            # Lógica de préstamos y devoluciones
│   │   └── Dashboard/              # API analítica consolidada (/api/dashboard)
│   ├── Dockerfile
│   └── Program.cs                  # Configuración DI, CORS y pipeline HTTP
├── frontend/                       # SPA en Vue 3 + TypeScript + Vite
│   └── src/
│       ├── app/                    # Router y layout institucional (MainLayout)
│       ├── modules/
│       │   ├── admin/              # Panel de control y Copias de Seguridad (backupsApi.ts)
│       │   ├── attendance/         # Registro de Asistencias + attendanceApi.ts
│       │   ├── circulation/        # Préstamos y devoluciones
│       │   ├── dashboard/          # Dashboard General + dashboardApi.ts
│       │   └── inventory/          # Catálogo, búsqueda en vivo + inventoryApi.ts
│       └── shared/                 # Cliente Axios (http.ts), estilos y componentes
├── docker/                         # Configuración Nginx y compose de réplica
│   └── nginx/
├── docs/                           # Documentación técnica, gobernanza TI y bitácora
│   ├── 1.1_Modelo_BPM_Valor_Negocio.md     # Modelo BPMN, roles, cuellos de botella y valor de negocio
│   ├── 1.2_Catalogo_Servicios_SLA.md       # Ficha de servicio, SLAs (Uptime 99%, RPO, RTO) y dependencias
│   ├── 1.3_Gobernanza_Riesgos_Incidentes.md # Matriz de riesgos, incidentes P1-P4 y soporte
│   ├── 1.4_Gestion_Cambio_Liberacion.md    # Plan de liberación sin interrupción, rollback e índice /docs
│   ├── COPIAS_DE_SEGURIDAD.md              # Arquitectura, endpoints y operación de respaldos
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
| **1.1** | [1.1_Modelo_BPM_Valor_Negocio.md](docs/1.1_Modelo_BPM_Valor_Negocio.md) | Flujos BPMN por rol, cuellos de botella y valor agregado al campus. |
| **1.2** | [1.2_Catalogo_Servicios_SLA.md](docs/1.2_Catalogo_Servicios_SLA.md) | Ficha de servicio institucional, Uptime 99%, RPO/RTO y dependencias críticas (`TecNM_LoginControl`). |
| **1.3** | [1.3_Gobernanza_Riesgos_Incidentes.md](docs/1.3_Gobernanza_Riesgos_Incidentes.md) | Matriz de riesgos, categorización de incidentes P1–P4 y procedimiento de soporte. |
| **1.4** | [1.4_Gestion_Cambio_Liberacion.md](docs/1.4_Gestion_Cambio_Liberacion.md) | Plan de liberación sin interrupción operativa, *smoke tests*, rollback e índice de `/docs`. |
| **Backups** | [COPIAS_DE_SEGURIDAD.md](docs/COPIAS_DE_SEGURIDAD.md) | Respaldos `.sql.gz`, volumen `backups_data` y restauración atómica PostgreSQL 19. |

---

## 👥 Autores, Institución y Licencia

### Institución y Proyecto Integrador
- **Institución:** Tecnológico Nacional de México — Campus Monclova
- **Asignaturas integradas:**
  - *Tópicos de Base de Datos* (`IFF-1026`) — Normalización 3FN, vistas analíticas, particionamiento y auditoría.
  - *Programación Web / Servicios RESTful* (`IFF-1019`) — API RESTful en .NET 10 desacoplada del cliente Vue 3.
  - *Administración de Servidores / Contenedores* (`IFH-1002`) — Orquestación Docker, Nginx, volúmenes persistentes y seguridad por `.env`.

### Equipo de Desarrollo
- **Rosalinda Cedillo Osornio**
- **Odeth Ayellén Peña Gómez**

### Licencia
Proyecto desarrollado con fines **académicos e institucionales** para el **Tecnológico Nacional de México — Campus Monclova**.
