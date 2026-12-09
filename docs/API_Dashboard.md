# Documentación API RESTful — Dashboard General (`/api/dashboard`)

API de solo lectura del backend **.NET 10 (`TecNM.Api`)** que consolida indicadores ejecutivos desde PostgreSQL (`Book`, `Visit`, `Loan`, `Major`) y enriquece la carrera del prestatario desde `TecNM_LoginControl`, para desacoplar el frontend Vue 3 de la base de datos.

- **Base URL (desarrollo / Docker):** `http://localhost:6060/api/dashboard` (o vía Nginx en `http://localhost:6050/api/dashboard`)
- **Formato:** `application/json` (UTF-8)
- **Controlador:** `backend/Features/Dashboard/DashboardController.cs`
- **Servicio:** `backend/Features/Dashboard/DashboardService.cs`
- **DTOs:** `backend/Features/Dashboard/DashboardDtos.cs`

---

## ¿Por qué un endpoint dedicado `/api/dashboard` y no reutilizar `/api/books`, `/api/attendance` y `/api/circulation`?

Las APIs existentes (`/api/books`, `/api/attendance/visits`, `/api/circulation`) devuelven listados operativos completos para cada módulo. Consumirlas desde el Dashboard obligaría a hacer múltiples peticiones pesadas y calcular agregaciones en el navegador. `GET /api/dashboard` resuelve todo en **una sola petición RESTful ligera**, calculada del lado del servidor sobre los mismos registros activos (`idStatus = B'1'`).

---

## Endpoint: Obtener Resumen Ejecutivo

### `GET /api/dashboard`

Devuelve KPIs generales, afluencia semanal por turno, demanda por carrera (`Major`), Top 5 libros más solicitados y distribución por género para el periodo seleccionado.

#### Parámetros Query

| Parámetro | Tipo | Requerido | Default | Valores permitidos | Descripción |
| :--- | :--- | :---: | :---: | :--- | :--- |
| `period` | `string` | No | `Ciclo` | `Hoy`, `Semanal`, `Mensual`, `Ciclo` | Ventana temporal para visitas, tasa de devolución, demanda por carrera, Top 5 y género. (No sensible a mayúsculas). |

> **Nota sobre KPIs globales:** `totalAcervo` (ejemplares activos en `Book`) y `activeLoans` (préstamos vigentes con `returnDate IS NULL`) reflejan siempre el estado actual de la biblioteca independientemente del periodo.

#### Ejemplo de petición (`curl`)

```bash
curl -X GET "http://localhost:6050/api/dashboard?period=Mensual" \
  -H "Accept: application/json"
```

#### Respuesta exitosa — `200 OK`

```json
{
  "period": "Ciclo",
  "visitsLabel": "Visitas del Ciclo",
  "totalAcervo": 162,
  "visits": 4,
  "activeLoans": 19,
  "returnRate": "13.6%",
  "returnBadge": "En curso",
  "peakText": "Viernes 10:00 hrs (2 visitas)",
  "menCount": 3,
  "womenCount": 1,
  "weeklyBars": [
    { "label": "Lun", "morning": 0, "afternoon": 0, "isPeak": false },
    { "label": "Mar", "morning": 0, "afternoon": 0, "isPeak": false },
    { "label": "Mié", "morning": 0, "afternoon": 0, "isPeak": false },
    { "label": "Jue", "morning": 0, "afternoon": 0, "isPeak": false },
    { "label": "Vie (Pico)", "morning": 2, "afternoon": 0, "isPeak": true }
  ],
  "careers": [
    { "name": "Ing. Informática", "percent": 77, "loans": 15, "visits": 2, "color": "#1b396a" },
    { "name": "Ing. Industrial", "percent": 23, "loans": 4, "visits": 1, "color": "#1b396a" }
  ],
  "topBooks": [
    { "rank": 1, "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "loans": 3, "dewey": "005.73" }
  ]
}
```

#### Esquema de respuesta (`DashboardSummaryDto`)

| Campo | Tipo | Descripción |
| :--- | :--- | :--- |
| `period` | `string` | Periodo normalizado (`Hoy`, `Semanal`, `Mensual`, `Ciclo`). |
| `visitsLabel` | `string` | Etiqueta del KPI de visitas acorde al periodo. |
| `totalAcervo` | `int` | Total de libros activos (`Book`). |
| `visits` | `int` | Total de visitas activas en el periodo (`Visit`). |
| `activeLoans` | `int` | Total de préstamos activos sin devolver (`Loan.returnDate IS NULL`). |
| `returnRate` | `string` | Porcentaje devuelto en el periodo (`"98.4%"`) o `"N/A"` si no hubo préstamos. |
| `returnBadge` | `string` | Etiqueta: `Óptimo` (≥90%), `Bueno` (≥75%), `Regular` (≥50%), `En curso` (<50%) o `Sin préstamos`. |
| `peakText` | `string` | Día y hora de mayor concurrencia en el periodo. |
| `menCount` | `int` | Visitas con `gender = 'Masculino'` en el periodo. |
| `womenCount` | `int` | Visitas con `gender = 'Femenino'` en el periodo. |
| `weeklyBars` | `WeeklyAttendanceDayDto[]` | Barras por día (`label`, `morning`, `afternoon`, `isPeak`). Incluye `Sáb`/`Dom` cuando tienen registros. |
| `careers` | `CareerUsageDto[]` | Demanda combinada (`loans` + `visits`, `percent`, `color`) sobre las carreras activas de `Major`. |
| `topBooks` | `TopBookDto[]` | Top 5 libros más prestados (`rank`, `title`, `author`, `loans`, `dewey`). |

#### Respuesta de error — `400 Bad Request`

Cuando `period` no corresponde a un valor permitido:

```json
{
  "message": "Periodo inválido. Valores permitidos: Hoy, Semanal, Mensual o Ciclo."
}
```
