#!/usr/bin/env bash
# Instala/actualiza el Sistema de Biblioteca TecNM (Docker Compose) en Linux/Debian.
# - Verifica Docker, crea .env si falta, levanta PostgreSQL, aplica seeds obligatorios
#   (Topic, Book, Major, user_access) y auditoría idempotentes SIN borrar datos,
#   levanta backend+Nginx y espera la salud de la API. Nunca ejecuta down -v.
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

step "Levantando PostgreSQL"
docker compose up -d db
for _ in $(seq 1 60); do
  if docker compose exec -T db pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1; then break; fi
  sleep 2
done
docker compose exec -T db pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null

step "Aplicando seeds obligatorios y auditoría (idempotente, sin borrar datos)"
for script in database/scripts/seed-required.sql database/scripts/apply-audit-history.sql; do
  [ -f "$script" ] || { echo "ERROR: falta $script" >&2; exit 1; }
  docker compose cp "$script" "db:/tmp/$(basename "$script")"
  docker compose exec -T db sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -v ON_ERROR_STOP=1 -f /tmp/$(basename "$script")"
done

step "Verificando inserts obligatorios (Topic, Book, Major, user_access)"
COUNTS="$(docker compose exec -T db psql -U "$DB_USER" -d "$DB_NAME" -Atc "SELECT 'topic='||count(*) FROM Topic UNION ALL SELECT 'book='||count(*) FROM Book UNION ALL SELECT 'major='||count(*) FROM Major UNION ALL SELECT 'user_access='||count(*) FROM user_access;")"
printf '%s\n' "$COUNTS"
if printf '%s\n' "$COUNTS" | grep -q '=0$'; then
  echo "ERROR: un conteo obligatorio es cero; revisa seed-required.sql / database.sql" >&2
  exit 1
fi

step "Levantando backend y Nginx"
docker compose up -d --build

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
printf 'PostgreSQL (pgAdmin, solo esta PC): 127.0.0.1:5433  BD=%s  Usuario=%s (contraseña en .env)\n' "$DB_NAME" "$DB_USER"
