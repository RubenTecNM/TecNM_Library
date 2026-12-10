#!/bin/bash
# Entrypoint de la réplica: clona el maestro con pg_basebackup la primera vez
# (deja standby.signal y primary_conninfo vía -R) y arranca PostgreSQL como standby.
set -euo pipefail

PRIMARY_HOST="${REPLICA_PRIMARY_HOST:-db_master}"
PGDATA_DIR="${PGDATA:-/var/lib/postgresql/19/docker}"

if [ ! -s "$PGDATA_DIR/PG_VERSION" ]; then
    echo "Réplica vacía: clonando desde $PRIMARY_HOST con pg_basebackup..."
    mkdir -p "$(dirname "$PGDATA_DIR")"
    pg_basebackup -h "$PRIMARY_HOST" -p 5432 -U replicator -D "$PGDATA_DIR" -Fp -Xs -P -R --slot=replication_slot
fi

exec docker-entrypoint.sh "$@"
