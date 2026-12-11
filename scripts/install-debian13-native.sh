#!/usr/bin/env bash
# =============================================================================
# Instalador del Modulo de Biblioteca TecNM para Debian 13 con PostgreSQL 19
# NATIVO (sin contenedor de base de datos).
#
# - La BD es el PostgreSQL 19 ya instalado en el servidor (no se instala otro).
# - La aplicacion (backend + Nginx) corre en Docker y se conecta a la BD
#   nativa por host.docker.internal.
# - Antes de levantar la app verifica los puertos 6050 (frontend/Nginx) y
#   6060 (backend) y detiene los procesos/contenedores ajenos que los ocupen.
# - Menu interactivo: 1 Completo · 2 Solo BD · 3 Verificar · 4 Salir
#   Tambien acepta banderas: --full | --db-only | --verify
# - Las credenciales se piden por teclado y solo quedan en el .env del
#   servidor (nunca en este script ni en Git). No borra datos existentes.
# Uso:  bash scripts/install-debian13-native.sh [--full|--db-only|--verify]
# =============================================================================
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
HEALTH_TIMEOUT="${HEALTH_TIMEOUT_SECONDS:-180}"
ENV_FILE="$ROOT_DIR/.env"

DB_HOST_LOCAL="127.0.0.1"
DB_PORT_LOCAL="5432"
DB_NAME=""
DB_USER=""
DB_PASS=""
FRONTEND_PORT="6050"
BACKEND_PORT="6060"
HEALTH_URL=""

paso() { printf '\n==> %s\n' "$*"; }
aviso() { printf 'AVISO: %s\n' "$*" >&2; }
error() { printf 'ERROR: %s\n' "$*" >&2; }

# -----------------------------------------------------------------------------
# Arte ASCII (decorativo) y cabecera
# -----------------------------------------------------------------------------
mostrar_arte() {
  cat <<'ARTE'

⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡸⠉⠑⠢⠤⠤⢤⡞⠉⢢⠒⠉⢆⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣷⠄⠀⠀⠀⠀⢞⠀⢿⠋⠙⣶⠚⡄⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢰⠃⠀⠀⠀⠀⠀⠀⠉⠉⠛⠪⣋⢴⠃⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠒⢺⠂⠀⣴⡄⠀⠀⠀⠀⠀⣤⡀⠠⢼⠤⠤⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠐⢙⣯⠄⠈⠁⠀⠰⠵⠀⠀⠉⠁⣌⡽⠒⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢉⣀⡱⠢⠄⣀⣀⣀⣀⣀⣀⠤⠊⠉⠃⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⣠⠤⢤⣤⠤⢤⡔⠊⡇⡆⠑⢄⢢⠀⠀⠀⠀⢀⣗⢦⠔⠒⠲⣒⠢⢄⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠎⠀⢀⠀⠀⠀⠀⠈⠀⠁⡇⠒⠒⠢⣵⡄⣠⠒⠉⠹⡀⢣⠀⡄⠈⢠⠀⢳⠀⠀⠀⠀
⠀⠀⠀⢠⠞⡄⠀⡎⠀⠀⠀⢠⠀⢸⡀⢣⣀⣀⡀⠀⢻⠁⣀⡄⠀⠇⠈⢧⠇⢀⡼⠀⡼⠀⠀⠀⠀
⠀⠀⡰⡽⠀⢇⠀⠙⠦⠄⠴⢻⠀⡜⠀⠀⠑⠦⡈⠁⠀⡏⠀⢀⡼⠃⠀⠘⢪⡉⠀⢢⠈⢦⡀⠀⠀
⠀⠸⢡⣡⠀⠃⠀⠀⠀⠀⠀⡸⢠⡁⠀⠀⠀⠀⠈⠉⠒⡗⠊⠁⠀⠀⠀⠀⠀⢃⠀⠈⡇⠀⣣⠀⠀
⢀⠇⡰⠁⠀⠀⠀⠀⠀⢀⡔⡡⠃⣆⠀⠀⠀⠀⠀⠀⣠⢃⡀⠀⠀⠀⠀⠀⢀⡗⠀⠀⣧⠀⠈⢢⠀
⢸⠀⡇⠀⠀⠐⠤⡤⠴⢯⡚⠀⢀⣈⠢⣄⣀⣀⠤⡞⠓⢲⠓⠦⣀⣀⣀⡠⠾⣀⣀⠜⠡⢄⠀⠀⡇
⠸⡄⢧⠀⠀⠀⢺⡁⠀⠀⠑⢾⡁⡀⠀⢰⡈⢦⠉⠥⠤⠚⡟⠒⠤⠔⢃⡟⠀⡏⠁⠀⣠⠞⠀⢀⡗
⢸⠋⢨⠀⠀⠀⠀⢇⠀⠀⠀⠀⠈⢷⠀⠺⡑⠤⢮⠀⠀⠀⢳⠀⠀⡸⠉⡇⢰⠁⠔⠊⢁⡀⠀⡹⠀
⠘⡄⢸⠀⠀⠀⢀⡗⠀⠀⠀⠀⠀⠀⡗⠀⢳⡀⢸⠗⠒⠒⢲⠒⠉⠓⠀⡇⠸⠁⠀⣠⠎⠀⡰⠃⠀
⠀⢇⠈⠇⠀⠤⡊⠀⠀⠀⠀⠀⠀⠀⢣⡀⠀⠑⠺⣄⠀⢀⣸⣄⣀⠴⠂⣇⣎⠠⠞⠋⢀⠜⠁⠀⠀
⠀⠸⡄⠀⠀⠀⢰⠀⠀⠀⠀⠀⠀⢀⠯⣕⠦⠀⢠⠆⠉⠁⢸⠀⠀⠀⠖⣨⢧⠀⠀⡰⠋⠀⠀⠀⠀
⠀⠀⠙⣄⠀⠀⠈⣇⣀⠀⠀⠀⠀⡜⢆⠀⠉⠚⠥⢄⣀⣀⣈⣀⣀⠼⠖⠁⡜⢄⠈⠙⡆⠀⠀⠀⠀
⠀⠀⠀⠈⢦⡀⠀⠈⠀⡱⠀⠀⡼⠁⠀⠑⣄⠀⠀⠀⠀⠀⠀⠀⠀⠀⣠⠊⠀⠈⢦⠤⠊⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠈⠑⠒⠊⠁⠀⡜⠀⠀⠀⠀⣌⠳⢄⠀⠀⠀⠀⠀⣠⠞⠁⠀⡴⠀⠈⣇⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⠀⠀⢠⠀⠀⠈⡆⠀⠑⣄⣀⠴⠊⠁⠀⠀⢸⠀⠀⠀⢸⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠀⢸⠀⠀⠀⢸⡀⠀⡛⡄⠀⠀⡆⠀⠀⢸⠀⠀⠀⠈⠆⠀⠀⠀⠀

          Sistema de Biblioteca TecNM - Instalador Debian 13 + PostgreSQL 19 nativo
ARTE
}

# -----------------------------------------------------------------------------
# Utilidades de .env y de fechas
# -----------------------------------------------------------------------------
env_value() {
  awk -F= -v k="$1" '$1==k { sub(/^[^=]*=/, ""); print; exit }' "$ENV_FILE" 2>/dev/null || true
}

set_env_value() {
  local key="$1" value="$2" tmp
  tmp="$(mktemp)"
  if [ -f "$ENV_FILE" ]; then
    grep -v "^${key}=" "$ENV_FILE" > "$tmp" || true
  fi
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  mv "$tmp" "$ENV_FILE"
  chmod 600 "$ENV_FILE" 2>/dev/null || true
}

prompt_value() {
  # prompt_value VARIABLE "Etiqueta" "valor por defecto" [secreto]
  local var_name="$1" label="$2" default_value="${3:-}" secret="${4:-}"
  local reply=""
  if [ -n "$secret" ]; then
    read -r -s -p "$label: " reply || true
    printf '\n'
  else
    read -r -p "$label${default_value:+ [$default_value]}: " reply || true
  fi
  reply="${reply:-$default_value}"
  printf -v "$var_name" '%s' "$reply"
}

psql_db() {
  PGPASSWORD="$DB_PASS" psql -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" -U "$DB_USER" -d "$DB_NAME" "$@"
}

psql_admin_db() {
  PGPASSWORD="$DB_PASS" psql -h "$DB_HOST_LOCAL" -p "$DB_PORT_LOCAL" -U "$DB_USER" -d postgres "$@"
}

# -----------------------------------------------------------------------------
# Verificaciones previas: Debian 13 y PostgreSQL 19 nativos
# -----------------------------------------------------------------------------
verificar_entorno() {
  paso "Verificando Debian 13 y PostgreSQL 19 nativos"
  if [ -r /etc/os-release ]; then
    OS_ID="$(awk -F= '$1=="ID" {print $2}' /etc/os-release)"
    OS_VERSION="$(awk -F= '$1=="VERSION_ID" {print $2}' /etc/os-release | tr -d '"')"
    printf 'Sistema: ID=%s VERSION_ID=%s\n' "$OS_ID" "$OS_VERSION"
    if [ "$OS_ID" != "debian" ] || [ "$OS_VERSION" != "13" ]; then
      aviso "este script esta probado para Debian 13 (detectado: $OS_ID $OS_VERSION); se continua bajo tu responsabilidad."
    fi
  else
    aviso "no se encontro /etc/os-release; se asume un entorno tipo Debian."
  fi

  command -v psql >/dev/null 2>&1 || {
    error "no se encontro psql. Este servidor debe tener PostgreSQL 19 instalado de forma nativa."
    error "Instalalo con tu administrador (en Debian 13 viene del repositorio PGDG) y vuelve a ejecutar."
    exit 1
  }
  PSQL_VERSION="$(psql --version)"
  printf '%s\n' "$PSQL_VERSION"
  case "$PSQL_VERSION" in
    *" 19."*) ;;
    *) aviso "se esperaba PostgreSQL 19 y se encontro otra version; verifica que el servidor sea el 19 configurado por el maestro." ;;
  esac
}

# -----------------------------------------------------------------------------
# Configuracion (.env del servidor; nunca en el repo)
# -----------------------------------------------------------------------------
cargar_configuracion() {
  paso "Configuracion de conexion a la base de datos"
  if [ ! -f "$ENV_FILE" ]; then
    if [ -f "$ROOT_DIR/.env.example" ]; then
      cp "$ROOT_DIR/.env.example" "$ENV_FILE"
      chmod 600 "$ENV_FILE" 2>/dev/null || true
      paso ".env creado desde .env.example; ahora se capturan los valores de este servidor"
    else
      : > "$ENV_FILE"
    fi
  fi

  DB_NAME="$(env_value POSTGRES_DB)"
  prompt_value DB_NAME "Nombre de la base de datos" "${DB_NAME:-tecnm_library}"
  DB_USER="$(env_value POSTGRES_USER)"
  prompt_value DB_USER "Usuario de PostgreSQL" "${DB_USER:-TecNM_Library}"
  DB_PASS="$(env_value POSTGRES_PASSWORD)"
  if [ -z "$DB_PASS" ]; then
    prompt_value DB_PASS "Contrasena de PostgreSQL (no se muestra)" "" secreto
  fi
  [ -n "$DB_PASS" ] || { error "la contrasena de PostgreSQL es obligatoria."; exit 1; }
  case "$DB_NAME" in *[!A-Za-z0-9_]*|"") error "nombre de BD invalido: $DB_NAME (solo letras, numeros y guion bajo)."; exit 1 ;; esac
  case "$DB_USER" in *[!A-Za-z0-9_]*|"") error "usuario invalido: $DB_USER (solo letras, numeros y guion bajo)."; exit 1 ;; esac

  FRONTEND_PORT="$(env_value TECNM_FRONTEND_PORT)"
  prompt_value FRONTEND_PORT "Puerto del frontend (Nginx)" "${FRONTEND_PORT:-6050}"
  BACKEND_PORT="$(env_value TECNM_BACKEND_PORT)"
  prompt_value BACKEND_PORT "Puerto interno del backend" "${BACKEND_PORT:-6060}"

  # Persistir SOLO en el .env local del servidor (ignorado por Git, modo 600).
  set_env_value POSTGRES_HOST "host.docker.internal"
  set_env_value POSTGRES_PORT "$DB_PORT_LOCAL"
  set_env_value POSTGRES_DB "$DB_NAME"
  set_env_value POSTGRES_USER "$DB_USER"
  set_env_value POSTGRES_PASSWORD "$DB_PASS"
  set_env_value TECNM_FRONTEND_PORT "$FRONTEND_PORT"
  set_env_value TECNM_BACKEND_PORT "$BACKEND_PORT"
  if [ -z "$(env_value MODULE_ACCESS_API_KEY)" ]; then
    paso "Integracion con TecNM_LoginControl (opcional ahora; deja vacio y completalo despues en .env)"
    local module_id module_key exchange_url authorize_url
    prompt_value module_id "MODULE_ACCESS_MODULE_ID" ""
    prompt_value module_key "MODULE_ACCESS_API_KEY" "" secreto
    prompt_value exchange_url "MODULE_ACCESS_EXCHANGE_URL" "https://host.docker.internal:5173/api/modules/exchange"
    prompt_value authorize_url "MODULE_ACCESS_AUTHORIZE_URL" "https://localhost:5173/api/modules/authorize"
    [ -n "$module_id" ] && set_env_value MODULE_ACCESS_MODULE_ID "$module_id"
    [ -n "$module_key" ] && set_env_value MODULE_ACCESS_API_KEY "$module_key"
    set_env_value MODULE_ACCESS_EXCHANGE_URL "$exchange_url"
    set_env_value MODULE_ACCESS_AUTHORIZE_URL "$authorize_url"
  fi
  HEALTH_URL="https://localhost:${FRONTEND_PORT}/api/health"
}

# -----------------------------------------------------------------------------
# Base de datos nativa: conexion, creacion si falta y carga/actualizacion SQL
# -----------------------------------------------------------------------------
asegurar_bd() {
  paso "Probando conexion a PostgreSQL nativo ($DB_HOST_LOCAL:$DB_PORT_LOCAL / $DB_NAME)"
  if ! psql_admin_db -Atc "SELECT 1" >/dev/null 2>&1; then
    error "sin conexion con usuario '$DB_USER' en $DB_HOST_LOCAL:$DB_PORT_LOCAL."
    error "Verifica usuario/contrasena y que pg_hba.conf permita acceso desde 127.0.0.1."
    exit 1
  fi
  local existe
  existe="$(psql_admin_db -Atc "SELECT count(*) FROM pg_database WHERE datname = '$DB_NAME';")"
  if [ "$existe" = "0" ]; then
    paso "La BD '$DB_NAME' no existe; intentando crearla"
    if ! psql_admin_db -v ON_ERROR_STOP=1 -c "CREATE DATABASE \"$DB_NAME\";" >/dev/null 2>&1; then
      error "no se pudo crear la BD (el usuario necesita CREATEDB o ser admin)."
      error "Creala en el servidor, por ejemplo: sudo -u postgres createdb -O \"$DB_USER\" $DB_NAME"
      exit 1
    fi
    paso "BD '$DB_NAME' creada"
  fi
}

preparar_bd() {
  verificar_entorno
  cargar_configuracion
  asegurar_bd

  local tablas
  tablas="$(psql_db -Atc "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';")"
  if [ "$tablas" = "0" ]; then
    paso "BD vacia: cargando database.sql completo (esquema 3FN + semillas + auditoria + editorial/edicion)"
    psql_db -v ON_ERROR_STOP=1 -q -f "$ROOT_DIR/database.sql"
  else
    paso "BD con datos ($tablas tablas): aplicando scripts idempotentes, SIN borrar nada"
    local script
    for script in \
      "database/scripts/apply-audit-history.sql" \
      "database/scripts/apply-publisher-edition.sql" \
      "database/scripts/seed-required.sql"; do
      [ -f "$ROOT_DIR/$script" ] || { error "falta $script"; exit 1; }
      paso "Aplicando $script"
      psql_db -v ON_ERROR_STOP=1 -q -f "$ROOT_DIR/$script"
    done
  fi
  verificar_conteos
}

verificar_conteos() {
  paso "Verificando conteos obligatorios en la BD"
  local conteos
  conteos="$(psql_db -Atc "SELECT 'topic='||count(*) FROM Topic UNION ALL SELECT 'book='||count(*) FROM Book UNION ALL SELECT 'major='||count(*) FROM Major UNION ALL SELECT 'user_access='||count(*) FROM user_access UNION ALL SELECT 'publisher='||count(*) FROM Publisher;")"
  printf '%s\n' "$conteos"
  if printf '%s\n' "$conteos" | grep -q '=0$'; then
    error "un conteo obligatorio esta en cero; revisa database.sql / seed-required.sql"
    return 1
  fi
  local sin_editorial triggers
  sin_editorial="$(psql_db -Atc "SELECT count(*) FROM Book WHERE publisher_id = 1;" 2>/dev/null || echo "?")"
  triggers="$(psql_db -Atc "SELECT count(*) FROM pg_trigger WHERE tgname LIKE 'trg_audit%';" 2>/dev/null || echo "?")"
  printf 'Libros con editorial sin registrar (marcador): %s | Triggers de auditoria: %s\n' "$sin_editorial" "$triggers"
}

# -----------------------------------------------------------------------------
# Puertos 6050 (frontend) y 6060 (backend): liberar lo que los ocupe
# -----------------------------------------------------------------------------
liberar_puerto() {
  local puerto="$1"
  command -v ss >/dev/null 2>&1 || { aviso "sin 'ss' no puedo verificar el puerto $puerto automaticamente."; return 0; }
  if ! ss -tln 2>/dev/null | grep -q ":${puerto} "; then
    printf 'Puerto %s libre\n' "$puerto"
    return 0
  fi
  paso "El puerto $puerto esta en uso; liberandolo para el modulo de biblioteca"

  # 1) Contenedores Docker AJENOS que publiquen el puerto: detenerlos.
  if command -v docker >/dev/null 2>&1; then
    local contenedores
    contenedores="$(docker ps --format '{{.ID}} {{.Names}} {{.Ports}}' 2>/dev/null | grep ":${puerto}->" | awk '{print $1}' || true)"
    local cid nombre
    for cid in $contenedores; do
      nombre="$(docker inspect -f '{{.Name}}' "$cid" 2>/dev/null | sed 's#^/##' || true)"
      case "$nombre" in
        tecnm-library-*) printf 'El puerto %s lo usa nuestro contenedor %s (se recreara al levantar)\n' "$puerto" "$nombre" ;;
        *) aviso "deteniendo contenedor ajeno '$nombre' que ocupa el puerto $puerto"; docker stop "$cid" >/dev/null 2>&1 || true ;;
      esac
    done
  fi

  # 2) Procesos nativos/Docker-proxy restantes: terminarlos (TERM, luego KILL).
  local pids pid intentos
  for intentos in 1 2 3 4 5; do
    ss -tln 2>/dev/null | grep -q ":${puerto} " || break
    pids="$(ss -tlnp 2>/dev/null | grep ":${puerto} " | grep -o 'pid=[0-9]*' | cut -d= -f2 | sort -u || true)"
    if [ -z "$pids" ]; then
      # Sin permiso para ver el PID (no root): reintentar con sudo si existe.
      if command -v sudo >/dev/null 2>&1; then
        pids="$(sudo ss -tlnp 2>/dev/null | grep ":${puerto} " | grep -o 'pid=[0-9]*' | cut -d= -f2 | sort -u || true)"
      fi
    fi
    [ -n "$pids" ] || { error "el puerto $puerto sigue ocupado y no pude identificar el proceso (¿ permisos?). Libéralo manualmente y reintenta."; return 1; }
    local pid cmd
    for pid in $pids; do
      cmd="$(ps -p "$pid" -o comm= 2>/dev/null || true)"
      if [ "$cmd" = "docker-proxy" ]; then
        aviso "el PID $pid es docker-proxy; el contenedor dueño ya fue detenido arriba (si persiste, revisa: docker ps)"
        continue
      fi
      aviso "terminando proceso $pid (${cmd:-desconocido}) que ocupa el puerto $puerto"
      kill "$pid" 2>/dev/null || sudo kill "$pid" 2>/dev/null || true
    done
    sleep 2
  done

  # 3) Ultimo recurso: KILL a lo que siga escuchando.
  if ss -tln 2>/dev/null | grep -q ":${puerto} "; then
    pids="$(ss -tlnp 2>/dev/null | grep ":${puerto} " | grep -o 'pid=[0-9]*' | cut -d= -f2 | sort -u || true)"
    for pid in $pids; do
      [ "$(ps -p "$pid" -o comm= 2>/dev/null || true)" = "docker-proxy" ] && continue
      aviso "forzando cierre del proceso $pid en el puerto $puerto"
      kill -9 "$pid" 2>/dev/null || sudo kill -9 "$pid" 2>/dev/null || true
    done
    sleep 1
  fi

  if ss -tln 2>/dev/null | grep -q ":${puerto} "; then
    error "el puerto $puerto sigue ocupado; liberalo manualmente y vuelve a ejecutar."
    return 1
  fi
  printf 'Puerto %s liberado\n' "$puerto"
}

# -----------------------------------------------------------------------------
# Aplicacion: backend + Nginx en Docker contra la BD nativa
# -----------------------------------------------------------------------------
asegurar_certificados() {
  # Nginx exige /https/localhost.crt|key (montado desde ./.docker/certs).
  # Esa carpeta NO va en Git: en un clon nuevo hay que generar el certificado.
  local cert_dir="$ROOT_DIR/.docker/certs"
  local crt="$cert_dir/localhost.crt" key="$cert_dir/localhost.key"
  mkdir -p "$cert_dir"
  if [ -s "$crt" ] && [ -s "$key" ]; then
    printf 'Certificado HTTPS existente en %s\n' "$cert_dir"
    return 0
  fi
  paso "Generando certificado HTTPS autofirmado (no existe en un clon nuevo)"
  if ! command -v openssl >/dev/null 2>&1; then
    paso "openssl no esta instalado; instalandolo con apt"
    if [ "$(id -u)" = "0" ] && command -v apt-get >/dev/null 2>&1; then
      apt-get update >/dev/null && apt-get install -y --no-install-recommends openssl >/dev/null \
        || { error "no se pudo instalar openssl con apt."; exit 1; }
    elif command -v sudo >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1; then
      sudo apt-get update >/dev/null && sudo apt-get install -y --no-install-recommends openssl >/dev/null \
        || { error "no se pudo instalar openssl con apt."; exit 1; }
    else
      error "se necesita openssl para generar el certificado (sudo apt install -y openssl) y volver a ejecutar."
      exit 1
    fi
  fi
  openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
    -keyout "$key" -out "$crt" \
    -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,DNS:modulo.tecnm-monclova.local,IP:127.0.0.1" \
    >/dev/null 2>&1 || { error "openssl no pudo generar el certificado."; exit 1; }
  chmod 600 "$key" 2>/dev/null || true
  printf 'Certificado creado en %s (autofirmado: el navegador pedira confiar en el)\n' "$cert_dir"
}

levantar_app() {
  paso "Verificando Docker para la aplicacion"
  command -v docker >/dev/null 2>&1 || { error "este servidor necesita Docker para backend/Nginx (la BD es nativa, no se usa imagen de Postgres)."; exit 1; }
  docker info >/dev/null 2>&1 || { error "Docker no responde (¿daemon detenido o sin permisos?)."; exit 1; }

  paso "Validando compose.yaml"
  docker compose config --quiet

  asegurar_certificados

  paso "Liberando puertos ${FRONTEND_PORT} (frontend) y ${BACKEND_PORT} (backend)"
  # Nuestros propios contenedores se detienen primero para recrearlos limpios.
  docker compose stop backend nginx >/dev/null 2>&1 || true
  liberar_puerto "$FRONTEND_PORT"
  liberar_puerto "$BACKEND_PORT"

  paso "Levantando backend y Nginx (sin contenedor de BD)"
  docker compose up -d --build backend nginx

  paso "Esperando salud de la API en $HEALTH_URL"
  local deadline
  deadline=$(( $(date +%s) + HEALTH_TIMEOUT ))
  until curl -kfsS "$HEALTH_URL" >/dev/null 2>&1; do
    if [ "$(date +%s)" -ge "$deadline" ]; then
      error "la API no respondio en ${HEALTH_TIMEOUT}s. Revisa: docker compose logs backend nginx"
      exit 1
    fi
    sleep 3
  done
  paso "API saludable"
}

# -----------------------------------------------------------------------------
# Verificacion general
# -----------------------------------------------------------------------------
verificar_todo() {
  verificar_entorno
  cargar_configuracion
  asegurar_bd
  verificar_conteos || true

  paso "Puertos de la aplicacion"
  if ss -tln 2>/dev/null | grep -q ":${FRONTEND_PORT} "; then printf 'Puerto %s (frontend): en uso (esperado con Nginx arriba)\n' "$FRONTEND_PORT"; else aviso "puerto $FRONTEND_PORT libre: la app no esta levantada (opcion 1 = Completo)."; fi
  if ss -tln 2>/dev/null | grep -q ":${BACKEND_PORT} "; then printf 'Puerto %s (backend): en uso\n' "$BACKEND_PORT"; else printf 'Puerto %s (backend): libre en el host (normal: solo interno en Docker)\n' "$BACKEND_PORT"; fi

  paso "Salud del modulo de biblioteca"
  if curl -kfsS "$HEALTH_URL" >/dev/null 2>&1; then
    printf 'API: %s -> OK\n' "$HEALTH_URL"
  else
    aviso "la API no responde en $HEALTH_URL (¿app levantada con la opcion 1?)"
  fi
  if command -v docker >/dev/null 2>&1; then
    docker ps --format '  {{.Names}} | {{.Status}}' 2>/dev/null | grep -i tecnm-library || aviso "sin contenedores tecnm-library en ejecucion"
  fi
}

# -----------------------------------------------------------------------------
# Menu principal
# -----------------------------------------------------------------------------
instalar_completo() {
  preparar_bd
  levantar_app
  paso "Instalacion completa"
  printf 'Frontend: https://localhost:%s\n' "$FRONTEND_PORT"
  printf 'BD nativa: %s:%s / %s (usuario %s)\n' "$DB_HOST_LOCAL" "$DB_PORT_LOCAL" "$DB_NAME" "$DB_USER"
}

mostrar_menu() {
  printf '\n'
  printf '==================== MENU ====================\n'
  printf '  1) Completo   - BD nativa + liberar puertos + levantar la app\n'
  printf '  2) Solo BD    - preparar/verificar PostgreSQL nativo\n'
  printf '  3) Verificar  - salud, conteos y puertos\n'
  printf '  4) Salir\n'
  printf '============================================\n'
}

main() {
  case "${1:-}" in
    --full)     instalar_completo; return 0 ;;
    --db-only)  preparar_bd; return 0 ;;
    --verify)   verificar_todo; return 0 ;;
    --help|-h)
      printf 'Uso: bash %s [--full|--db-only|--verify]\nSin argumentos: menu interactivo.\n' "$0"
      return 0 ;;
    "") ;;
    *) error "argumento no reconocido: $1 (usa --full, --db-only o --verify)"; return 2 ;;
  esac

  mostrar_arte
  local opcion
  while true; do
    mostrar_menu
    read -r -p "Elige una opcion [1-4]: " opcion || opcion="4"
    case "$opcion" in
      1) instalar_completo ;;
      2) preparar_bd ;;
      3) verificar_todo; printf '\nVerificacion terminada (vuelve al menu).\n' ;;
      4|0) printf 'Saliendo.\n'; return 0 ;;
      *) aviso "opcion no valida: $opcion" ;;
    esac
  done
}

main "$@"
