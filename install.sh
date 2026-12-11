#!/usr/bin/env bash
# Instala/actualiza el Sistema de Biblioteca TecNM en Linux/Debian.
# - Verifica Docker, crea .env si falta, usa PostgreSQL NATIVO del host (sin
#   contenedor de BD): si la BD esta vacia carga database.sql; si ya existe
#   aplica los scripts idempotentes (auditoria, editorial, seeds) SIN borrar
#   datos, levanta backend+Nginx y espera la salud de la API. Nunca down -v.
# - En el servidor del maestro (Debian 13 + PG 19 nativo) usa mejor:
#   scripts/install-debian13-native.sh (menu interactivo).
set -euo pipefail

cd "$(dirname "$0")"
HEALTH_TIMEOUT="${HEALTH_TIMEOUT_SECONDS:-180}"
WITH_REPLICATION=0
while [ $# -gt 0 ]; do
  case "$1" in
    --with-replication) WITH_REPLICATION=1; shift ;;
    *) echo "ERROR: argumento no reconocido: $1 (usa --with-replication)" >&2; exit 1 ;;
  esac
done

step() { printf '\n==> %s\n' "$*"; }
env_value() { awk -F= -v k="$1" '$1==k { sub(/^[^=]*=/, ""); print; exit }' .env 2>/dev/null || true; }

step "Verificando Docker"
command -v docker >/dev/null 2>&1 || { echo "ERROR: instala Docker Engine con Compose v2 y vuelve a ejecutar." >&2; exit 1; }
docker info >/dev/null

step "Verificando .env"
if [ ! -f .env ]; then
  cp .env.example .env
  echo "AVISO: .env creado desde .env.example; completa POSTGRES_PASSWORD y MODULE_ACCESS_*."
fi
if [ -z "$(env_value POSTGRES_PASSWORD)" ]; then
  echo "ERROR: define POSTGRES_PASSWORD en .env y vuelve a ejecutar." >&2
  exit 1
fi
DB_USER="$(env_value POSTGRES_USER)"; DB_USER="${DB_USER:-tecnm_admin}"
DB_NAME="$(env_value POSTGRES_DB)"; DB_NAME="${DB_NAME:-tecnm_library}"
FRONTEND_PORT="$(env_value TECNM_FRONTEND_PORT)"; FRONTEND_PORT="${FRONTEND_PORT:-6050}"

step "Validando compose.yaml"
docker compose config --quiet

step "Verificando PostgreSQL nativo en el host"
command -v psql >/dev/null 2>&1 || { echo "ERROR: no se encontro psql. Instala el cliente de PostgreSQL (la BD es nativa, sin contenedor)." >&2; exit 1; }
DB_HOST_LOCAL="127.0.0.1"
DB_PORT_LOCAL="$(env_value POSTGRES_PORT)"; DB_PORT_LOCAL="${DB_PORT_LOCAL:-5432}"
export PGPASSWORD="$(env_value POSTGRES_PASSWORD)"
psql_db() { psql -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" -U "$DB_USER" -d "$DB_NAME" "$@"; }
psql_admin() { psql -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" -U "$DB_USER" -d postgres "$@"; }

for _ in $(seq 1 30); do
  if pg_isready -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" >/dev/null 2>&1; then break; fi
  sleep 2
done
pg_isready -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" >/dev/null || { echo "ERROR: PostgreSQL nativo no responde en $DB_HOST_LOCAL:$DB_PORT_LOCAL" >&2; exit 1; }
psql_admin -Atc "SELECT 1" >/dev/null 2>&1 || { echo "ERROR: sin conexion con usuario $DB_USER (revisa credenciales en .env)" >&2; exit 1; }

if [ "$(psql_admin -Atc "SELECT count(*) FROM pg_database WHERE datname='$DB_NAME';")" = "0" ]; then
  step "Creando BD nativa $DB_NAME"
  psql_admin -v ON_ERROR_STOP=1 -c "CREATE DATABASE \"$DB_NAME\";" >/dev/null || { echo "ERROR: no se pudo crear $DB_NAME (el usuario necesita CREATEDB); creala manualmente." >&2; exit 1; }
fi

TABLES="$(psql_db -Atc "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';" 2>/dev/null || echo 0)"
if [ "$TABLES" = "0" ]; then
  step "BD vacia: cargando database.sql completo"
  psql_db -v ON_ERROR_STOP=1 -q -f database.sql
else
  step "BD existente: aplicando auditoria, editorial y seeds (idempotente, sin borrar datos)"
  for script in database/scripts/apply-audit-history.sql database/scripts/apply-publisher-edition.sql database/scripts/seed-required.sql; do
    [ -f "$script" ] || { echo "ERROR: falta $script" >&2; exit 1; }
    psql_db -v ON_ERROR_STOP=1 -q -f "$script"
  done
fi

step "Verificando inserts obligatorios (Topic, Book, Major, user_access)"
COUNTS="$(psql_db -Atc "SELECT 'topic='||count(*) FROM Topic UNION ALL SELECT 'book='||count(*) FROM Book UNION ALL SELECT 'major='||count(*) FROM Major UNION ALL SELECT 'user_access='||count(*) FROM user_access;")"
printf '%s\n' "$COUNTS"
if printf '%s\n' "$COUNTS" | grep -q '=0$'; then
  echo "ERROR: un conteo obligatorio es cero; revisa seed-required.sql / database.sql" >&2
  exit 1
fi

step "Asegurando certificado HTTPS (.docker/certs no va en Git)"
mkdir -p .docker/certs
if [ ! -s .docker/certs/localhost.crt ] || [ ! -s .docker/certs/localhost.key ]; then
  command -v openssl >/dev/null 2>&1 || { echo "ERROR: se necesita openssl para generar el certificado (sudo apt install -y openssl)." >&2; exit 1; }
  openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
    -keyout .docker/certs/localhost.key -out .docker/certs/localhost.crt \
    -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,DNS:modulo.tecnm-monclova.local,IP:127.0.0.1" >/dev/null 2>&1 \
    || { echo "ERROR: openssl no pudo generar el certificado." >&2; exit 1; }
  chmod 600 .docker/certs/localhost.key 2>/dev/null || true
  echo "Certificado autofirmado generado en .docker/certs"
fi

step "Levantando backend y Nginx (BD nativa, sin contenedor)"
docker compose up -d --build backend nginx

step "Esperando salud de la API en https://localhost:${FRONTEND_PORT}/api/health"
deadline=$(( $(date +%s) + HEALTH_TIMEOUT ))
until curl -kfsS "https://localhost:${FRONTEND_PORT}/api/health" >/dev/null 2>&1; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "ERROR: la API no respondió a tiempo. Revisa: docker compose logs backend nginx" >&2
    exit 1
  fi
  sleep 3
done

if [ "$WITH_REPLICATION" -eq 1 ]; then
  step "Levantando réplica maestro-esclavo (stack separado)"
  docker compose --env-file .env -f docker/docker-compose.replication.yml up -d
  replica_ready=0
  for _ in $(seq 1 60); do
    if [ "$(docker compose --env-file .env -f docker/docker-compose.replication.yml exec -T db_replica psql -U "$DB_USER" -d "$DB_NAME" -Atc 'SELECT pg_is_in_recovery();' 2>/dev/null || true)" = "t" ]; then
      replica_ready=1; break
    fi
    sleep 3
  done
  if [ "$replica_ready" -ne 1 ]; then
    echo "ERROR: la réplica no llegó a standby. Revisa: docker compose -f docker/docker-compose.replication.yml logs db_replica" >&2
    exit 1
  fi
  STREAMING="$(docker compose --env-file .env -f docker/docker-compose.replication.yml exec -T db_master psql -U "$DB_USER" -d "$DB_NAME" -Atc "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming';")"
  printf 'Réplica en standby; conexiones streaming en maestro: %s\n' "$STREAMING"
fi

printf '\nInstalación completa.\n'
printf 'Frontend:  https://localhost:%s\n' "$FRONTEND_PORT"
printf 'Dominio:   https://modulo.tecnm-monclova.local:%s (requiere hosts -> 127.0.0.1)\n' "$FRONTEND_PORT"
printf 'PostgreSQL nativo: %s:%s  BD=%s  Usuario=%s (contraseña en .env)\n' "$DB_HOST_LOCAL" "$DB_PORT_LOCAL" "$DB_NAME" "$DB_USER"
