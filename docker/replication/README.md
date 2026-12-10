# Réplica maestro–esclavo (PostgreSQL 19)

Stack separado del principal (`compose.yaml`): define un maestro con streaming
físico y una réplica en `hot_standby` lista para lecturas de reportes sin
afectar la transaccionalidad. Volúmenes independientes
(`tecnm-library-postgres-master-data`, `tecnm-library-postgres-replica-data`);
la aplicación principal sigue usando su propio contenedor `db`.

## Levantar

Desde la raíz del repo:

```bash
docker compose --env-file .env -f docker/docker-compose.replication.yml up -d
```

- `01-replication-user.sh` (maestro, solo en la primera inicialización) crea el
  rol `replicator`, el slot físico `replication_slot` y la regla `pg_hba` para replicación.
- `replica-entrypoint.sh` clona el maestro con `pg_basebackup -R` la primera vez
  (deja `standby.signal` + `primary_conninfo`) y arranca como standby.

## Verificar streaming

```bash
# En el maestro: debe listar la réplica en estado "streaming"
docker compose --env-file .env -f docker/docker-compose.replication.yml exec db_master \
  psql -U tecnm_admin -d tecnm_library -c "SELECT client_addr, state, sync_state FROM pg_stat_replication;"

# En la réplica: debe devolver "t" (en recuperación = standby)
docker compose --env-file .env -f docker/docker-compose.replication.yml exec db_replica \
  psql -U tecnm_admin -d tecnm_library -Atc "SELECT pg_is_in_recovery();"
```

Verificado el 2026-12-09: un `INSERT` en el maestro apareció en la réplica y su
`DELETE` también se propagó.
