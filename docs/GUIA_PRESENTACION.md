# Guía para Armar la Presentación — TecNM Library

Guía paso a paso con el **contenido exacto, tablas, datos reales, visuales recomendados y guion breve** para armar tu presentación en PowerPoint, Canva o Google Slides (**11 diapositivas**, duración estimada: 10–12 minutos).

> **Consejo visual (identidad TecNM):**
> - **Colores:** Azul TecNM (`#1B396A` / `#002351`), Dorado institucional (`#C5A059`), fondo blanco/gris muy claro (`#F8F9FF`), texto oscuro (`#0B1C30`).
> - **Regla de oro:** No pegues párrafos largos en las diapositivas; pon las tablas/bullets cortos en pantalla y di la explicación con el guion.

---

## Diapositiva 1 — Portada

**Qué poner en la diapositiva:**
- **Logo:** Isologo oficial del TecNM (`frontend/src/shared/assets/tecnm-isologo.svg`).
- **Título:** **TecNM Library — Sistema de Gestión Bibliotecaria**
- **Subtítulo:** Tecnológico Nacional de México • Campus Monclova
- **Integrantes:** Rosalinda Cedillo Osornio • Odeth Ayellén Peña Gómez
- **Materia / Proyecto Integrador:** Tópicos de BD • Programación Web / REST • Administración de Servidores / Gobernanza TI

**Qué decir:**
> "Buenos días. Presentamos **TecNM Library**, el sistema web institucional desarrollado para digitalizar y controlar la operación completa de la biblioteca del TecNM Campus Monclova, alineado a estándares de bases de datos, arquitectura REST, contenedores Docker y gobernanza TI."

---

## Diapositiva 2 — Problemática (*As-Is*) y Valor de Negocio (Criterio 1.1)

**Qué poner en la diapositiva (tabla comparativa):**

| Proceso | Antes (*As-Is* Manual) | Ahora (*To-Be* con TecNM Library) |
| :--- | :--- | :--- |
| **Inventario** | Excel estático sin sincronía entre turnos | Catálogo único en PostgreSQL 19 con búsqueda en vivo y ubicación `estante.columna.nivel` |
| **Préstamos y Devoluciones** | Registro en libretas, folios repetidos | Control en tiempo real, alertas de vencimiento y estatus *En reparación* por daño |
| **Asistencias** | Conteo manual por hoja | Registro diario con turno automático (Matutino/Vespertino) y catálogo de 7 carreras |
| **Reportes** | Armado manual cada mes/semestre | Dashboard en vivo (`Hoy`, `Semanal`, `Mensual`, `Ciclo`) + exportación CSV |
| **Respaldos** | Sin copias ni restauración verificada | Copias `.sql.gz` en volumen Docker independiente + restauración atómica |

**Visual sugerido:** Íconos simples o 2 columnas (Rojo/Gris = Antes, Azul/Dorado = Ahora).

**Qué decir:**
> "El principal valor agregado al campus es eliminar la doble captura entre turno Matutino y Vespertino, dar control patrimonial real al acervo y generar métricas inmediatas por carrera y turno útiles para acreditaciones."

---

## Diapositiva 3 — Modelo BPMN, Roles y Cuellos de Botella (Criterio 1.1)

**Qué poner en la diapositiva:**
- **Tabla de Roles (3 filas):**

| Rol | Acceso | Funciones Principales |
| :--- | :--- | :--- |
| **Lector** *(Default al primer ingreso)* | Inventario (solo lectura) | Consultar libros disponibles y ubicación física en estante |
| **Bibliotecario** | Inventario, Préstamos, Devolución, Asistencia, Dashboard | Catalogar acervo, prestar/devolver libros, registrar visitas y consultar métricas |
| **Administrador** | Panel de control y Copias de Seguridad | Asignar roles locales, reportes ejecutivos y respaldar/restaurar la BD |

- **Cuellos de botella resueltos (3 bullets cortos):**
  - Búsqueda lenta en Excel → Búsqueda multi-término sin acentos (`GET /api/books`).
  - Captura repetitiva de alumnos → Autocompletado desacoplado (`IStudentDataProvider`) listo para el Login central.
  - Desfase horario en Docker (UTC) → Zona horaria `America/Monterrey` en `db` y `backend`.

**Visual sugerido:** Captura del diagrama BPMN de circulación de `docs/1.1_Modelo_BPM_Valor_Negocio.md` (Sección 3.2 B).

**Qué decir:**
> "El proceso está modelado en BPMN separando claramente 3 roles. La identidad vive en `TecNM_LoginControl`; quien no tiene registro en `user_access` entra como rol Lector por defecto, y solo el Administrador puede asignarle otro rol (Admin o Bibliotecario) por correo institucional."

---

## Diapositiva 4 — Arquitectura y Stack Tecnológico

**Qué poner en la diapositiva (tabla compacta de 4 capas):**

| Capa | Tecnología | Rol en el Sistema |
| :--- | :--- | :--- |
| **Frontend (SPA)** | Vue 3 + TypeScript + Tailwind CSS | Interfaz responsiva con modo claro/oscuro por rol |
| **Proxy Inverso** | Nginx (`:6050`) | Único punto de entrada; sirve la SPA y reenvía `/api/*` al backend |
| **Backend (API REST)** | C# / .NET 10 + EF Core 10 | Reglas de negocio, validaciones, auditoría y respaldos (`pg_dump`/`psql`) |
| **Base de Datos e Infra** | PostgreSQL 19 + Docker (Debian 13) | Esquema en **3FN**, red interna aislada y volúmenes `postgres_data` y `backups_data` |

**Dato clave destacado (recuadro):**
> El frontend **nunca** se conecta directo a la base de datos ni al puerto interno del backend; toda petición pasa por **Nginx → API C# → PostgreSQL 19**.

**Visual sugerido:** Diagrama de arquitectura de contenedores de `README.md` (Sección *Arquitectura y Diagramas*).

**Qué decir:**
> "Usamos 3 contenedores Docker sobre Debian 13. La base de datos vive en una red interna aislada y los datos persisten en volúmenes separados para que actualizar el sistema no borre información."

---

## Diapositiva 5 — Diseño de Base de Datos (3FN) y Datos Reales

**Qué poner en la diapositiva (tarjetas de datos reales + bullets):**

| Catálogo / Elemento en PostgreSQL 19 | Cantidad / Detalle Real |
| :--- | :--- |
| **Ejemplares cargados (`Book`)** | **162** libros reales del catálogo institucional |
| **Estantes normalizados (`Shelf`)** | **120** coordenadas (`8 estantes × 3 columnas × 5 niveles`, `1.1.1` a `8.3.5`) |
| **Temas (`Topic`)** | **11** áreas de conocimiento (chips dinámicos con los 4 más recientes) |
| **Estados de libro (`BookStatus`)** | **5** (*Disponible, Prestado, En reparación, En proceso de baja, En catálogo*) |
| **Carreras (`Major`)** | **7** carreras oficiales del TecNM Monclova |
| **Auditoría y Seguridad** | Borrado lógico (`idStatus BIT(1)`), campos `idUserCreate/Update/Delete` y tabla particionada `AuditLog` con triggers |

**Visual sugerido:** Diagrama Entidad-Relación de `README.md` (o captura limpia de pgAdmin).

**Qué decir:**
> "La base de datos está normalizada en Tercera Forma Normal, utiliza borrado lógico para no perder historial patrimonial y registra cambios automáticamente mediante triggers en `AuditLog`."

---

## Diapositiva 6 — Módulos Operativos (Capturas / Demo)

**Qué poner en la diapositiva (4 cuadros con captura pequeña cada uno):**
1. **Inventario:** búsqueda en tiempo real, métricas conectadas a BD, alta de ejemplares/estantes/temas y vista de solo lectura para *Lector*.
2. **Préstamos y Devoluciones:** búsqueda de prestatario, control de vencimientos, renovaciones y flujo de libro dañado (*En reparación*).
3. **Asistencia:** fecha fija al día actual, turno automático por reloj local de Monclova y carrera obligatoria solo para *Alumno*.
4. **Dashboard General:** métricas por periodo (`Hoy`, `Semanal`, `Mensual`, `Ciclo`), gráficas por carrera/turno/género y exportación CSV.

**Visual sugerido:** 2 o 4 capturas reales de `http://localhost:6050` (en modo claro o una en modo oscuro para lucir el tema).

**Qué decir:**
> "Aquí se muestran los módulos operativos del día a día. Todos consumen datos reales de PostgreSQL 19 y aplican validaciones tanto en frontend como en backend."

---

## Diapositiva 7 — Copias de Seguridad y Restauración Atómica

**Qué poner en la diapositiva:**
- **Por qué en volumen Docker (`backups_data:/backups`) y NO en tabla SQL:**
  - Si se restaura un respaldo antiguo, no se pierde el historial ni copias más recientes.
  - Evita errores de permisos en **Debian 13 (Linux)**.
- **Tabla de operaciones implementadas (`/api/backups`):**

| Operación | Tecnología | Garantía |
| :--- | :--- | :--- |
| **Generar respaldo manual** | `pg_dump` + `GZipStream` (`.sql.gz`) | Respalda estructura completa, vistas, triggers, secuencias y datos vivos |
| **Descargar / Eliminar** | Stream `application/gzip` | Validación estricta de nombre (anti-*Path Traversal*) |
| **Restaurar BD** | `psql -v ON_ERROR_STOP=1 --single-transaction` | **Atómica:** si ocurre cualquier error, hace rollback completo |

**Visual sugerido:** Captura real de `/admin/backups` (los 3 KPIs, botón de generar respaldo e historial) + diagrama de `docs/COPIAS_DE_SEGURIDAD.md`.

**Qué decir:**
> "El módulo de Copias de Seguridad es exclusivo del Administrador. Usa `pg_dump` y `psql` de PostgreSQL 19 instalados en el contenedor Debian 13, con restauración atómica en una sola transacción."

---

## Diapositiva 8 — Catálogo de Servicios y Acuerdos SLA (Criterio 1.2)

**Qué poner en la diapositiva:**
- **Ficha resumida del servicio:**
  - **ID:** `SVC-BIB-001` — *Sistema Web de Gestión Bibliotecaria*
  - **Horario operativo:** Lunes a Viernes 07:00–21:00 h (`America/Monterrey`); consulta de catálogo 24×7.
- **Tabla de SLAs Comprometidos:**

| Indicador SLA | Objetivo | Respaldo Técnico |
| :--- | :--- | :--- |
| **Disponibilidad (*Uptime*)** | **99.0 % mensual** | `restart: unless-stopped`, `pg_isready` y `/api/health` |
| **RPO** *(pérdida máxima de datos)* | **≤ 24 h** *(0 min previo a cambios)* | Respaldos `.sql.gz` en `backups_data` + copia obligatoria pre-cambio |
| **RTO** *(tiempo de recuperación)* | **≤ 30 min** *(restauración lógica)* | Restauración `psql --single-transaction` (< 2 min) + `docker compose up -d` |
| **Tiempo de respuesta API (p95)** | **≤ 500 ms** *(búsquedas)* / **≤ 1.5 s** *(Dashboard)* | Consultas indexadas en PostgreSQL 19 |

- **Dependencias críticas:** `TecNM_LoginControl` (login y padrón), PostgreSQL 19, Nginx, volumen `backups_data` y servidor Debian 13.

**Qué decir:**
> "Definimos SLAs realistas para un servidor institucional único: 99% de uptime, RPO de 24 horas y RTO menor a 30 minutos gracias a la restauración verificada en Docker."

---

## Diapositiva 9 — Gobernanza, Riesgos y Gestión de Incidentes (Criterio 1.3)

**Qué poner en la diapositiva (2 tablas cortas lado a lado):**

**Top 4 Riesgos Críticos (de los 8 documentados en `docs/1.3`):**

| ID | Riesgo | Nivel | Mitigación Implementada |
| :--- | :--- | :---: | :--- |
| **R-01** | Caída de `TecNM_LoginControl` | Alto (15) | Identidad desacoplada: solo UUID/correo en `Loan`/`user_access` + interfaces |
| **R-02** | Pérdida/corrupción de BD | Medio (10) | Volumen `backups_data` + restauración atómica |
| **R-04** | Filtración de credenciales `.env` | Medio (10) | `.env` en `.gitignore` y `PGPASSWORD` solo en entorno |
| **R-05** | *Path Traversal* / Inyección en backups | Bajo (5) | Regex estricta en nombres y `ArgumentList` sin shell |

**Categorización de Incidentes:**

| Prioridad | Ejemplo | Respuesta | Resolución |
| :---: | :--- | :---: | :---: |
| **P1 Crítico** | Caída total / BD caída | ≤ 15 min | ≤ 2 h |
| **P2 Alto** | Fallo en préstamos o respaldos | ≤ 30 min | ≤ 4 h |
| **P3 Medio** | Fallo en exportación CSV o tema | ≤ 2 h | ≤ 1 día hábil |
| **P4 Bajo** | Dudas de uso o ajustes visuales | ≤ 1 día hábil | ≤ 3 días hábiles |

**Qué decir:**
> "Documentamos 8 riesgos con controles técnicos ya programados en el sistema, junto con un procedimiento de soporte Nivel 1 y 2 apoyado en `docker compose ps`, `/api/health` y logs."

---

## Diapositiva 10 — Gestión del Cambio y Plan de Liberación (Criterio 1.4)

**Qué poner en la diapositiva (flujo horizontal de 4 pasos):**

1. **Pre-liberación:** Compilación limpia (`npm run build`), revisión sin secretos y documentación en `/docs`.
2. **Respaldo preventivo obligatorio:** Copia manual etiquetada `pre_release_*` en `/admin/backups`.
3. **Despliegue sin interrupción operativa:**
   ```bash
   docker compose build backend nginx
   docker compose up -d --no-deps backend nginx
   ```
   *(PostgreSQL sigue activo; nunca usar `down -v` en producción).*
4. **Smoke Tests y Rollback:** Verificación de `/api/health`, Inventario y Respaldos; ante fallo, reversión con `git checkout` + restauración `.sql.gz`.

**Bloque lateral — Documentación completa en `/docs`:**
- `1.1_Modelo_BPM_Valor_Negocio.md`
- `1.2_Catalogo_Servicios_SLA.md`
- `1.3_Gobernanza_Riesgos_Incidentes.md`
- `1.4_Gestion_Cambio_Liberacion.md`
- `COPIAS_DE_SEGURIDAD.md` • `API_Reference.md` • `TOPICOS_BASE_DE_DATOS.md`

**Qué decir:**
> "Al separar los servicios en contenedores, podemos liberar actualizaciones de frontend o backend en segundos sin detener PostgreSQL y con plan de rollback inmediato."

---

## Diapositiva 11 — Cierre y Preguntas

**Qué poner en la diapositiva:**
- **Logros clave (3 bullets):**
  - Sistema funcional de punta a punta listo para desplegar en **Debian 13** con **PostgreSQL 19**.
  - Arquitectura desacoplada lista para integrarse a `TecNM_LoginControl` sin reescribir módulos.
  - Documentación completa de BPM, SLA, Riesgos, Incidentes, Cambio y Respaldos en `/docs`.
- **Cierre:** *Gracias por su atención — ¿Preguntas?* (opcional: QR o enlace al repositorio Git).

---

## Checklist rápido antes de exponer
- [ ] Tener abierto `http://localhost:6050` con los 3 contenedores corriendo (`docker compose ps`).
- [ ] Tener al menos 1 copia `.sql.gz` generada en `/admin/backups` para mostrarla en vivo si piden demo.
- [ ] Mostrar el cambio de rol (`Lector` → `Bibliotecario` → `Admin`) para demostrar la segregación de permisos.
