#!/bin/bash
# Crea el rol de replicación y el slot físico en el maestro (solo primera inicialización).
set -euo pipefail

REPLICATION_PASSWORD="${REPLICATION_PASSWORD:-$POSTGRES_PASSWORD}"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    DO \$\$
    BEGIN
        IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'replicator') THEN
            CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD '$REPLICATION_PASSWORD';
        ELSE
            ALTER ROLE replicator WITH REPLICATION LOGIN PASSWORD '$REPLICATION_PASSWORD';
        END IF;
    END
    \$\$;
    SELECT pg_create_physical_replication_slot('replication_slot')
    WHERE NOT EXISTS (SELECT 1 FROM pg_replication_slots WHERE slot_name = 'replication_slot');
EOSQL

PGDATA_DIR="${PGDATA:-/var/lib/postgresql/19/docker}"
if ! grep -qE '^host[[:space:]]+replication[[:space:]]+replicator' "$PGDATA_DIR/pg_hba.conf"; then
    echo "host replication replicator all scram-sha-256" >> "$PGDATA_DIR/pg_hba.conf"
fi
