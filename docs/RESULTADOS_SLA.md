# Resultados de medición SLA y simulacro de recuperación (DR)

**Fecha:** 2026-12-09 · **Entorno:** Docker Compose local (Nginx HTTPS `:6050` → backend .NET 10 → PostgreSQL 19). Los valores son de este entorno, no del servidor institucional final.

## 1. Prueba de carga / SLA (k6)

Script: `scripts/stress-health.js` (20 VU constantes, 30 s, contra `https://host.docker.internal:6050`).

| Métrica | Resultado |
| --- | --- |
| Peticiones totales | 28 534 (948/s) |
| Iteraciones | 14 267 (474/s) |
| Fallos HTTP | 0.00 % (0) |
| Checks (`health 200`, `home 200`) | 100 % (28 534/28 534) |
| Duración HTTP p95 | **74.09 ms** (objetivo SLA health ≤ 200 ms ✅) |
| Duración HTTP mediana / p90 / máx | 11.35 ms / 55.66 ms / 600.04 ms |
| Datos recibidos | 85 MB |

Reproducir:

```bash
docker run --rm -v "${PWD}/scripts:/scripts" grafana/k6 run /scripts/stress-health.js
```

## 2. Simulacro de respaldo y restauración (DR)

| Paso | Evidencia |
| --- | --- |
| Respaldo completo | `pg_dump -Fc` → `tecnm_library_full_20261209_203807.dump` (135 803 bytes), SHA-256 `eb3ad0556ec68f3b0239a2ce5295f3499bcc9779d51e04f7b352c7fa2edf8b88` (archivo `.sha256` junto al dump, fuera de Git) |
| Respaldo incremental/basebackup | `pg_switch_wal` + `pg_basebackup -Ft -z -X fetch` → carpeta `wal_20261209_203832/` (`base.tar.gz` 4.2 MB + `backup_manifest`) y delta de auditoría `auditlog_delta.csv` (51 filas) |
| Restauración simulada | BD temporal `tecnm_drill_restore` creada desde el respaldo completo; conteos restaurados: `book=166`, `loan=3`, `visit=1`, `auditlog=51`; BD temporal eliminada al terminar |
| Procedimiento | Escritura: `pg_dump`/`psql --single-transaction` vía `/admin/backups`; scripts: `database/scripts/backup-full.sh`, `backup-incremental.sh`, `restore-disaster-recovery.sh` |

> Nota: los dumps/basebackups son artefactos locales fuera de Git (`database/backups/` está en `.gitignore` y se regenera con `database/scripts/backup-*.sh`; incluye la copia local de la migración PG17→PG19). Este documento registra hashes, tamaños y conteos como evidencia reproducible.
