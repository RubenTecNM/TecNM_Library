<#
.SYNOPSIS
    Instala/actualiza el Sistema de Biblioteca TecNM (Docker Compose) en Windows.
.DESCRIPTION
    - Verifica Docker Desktop y su daemon.
    - Crea .env desde .env.example si no existe (debes completar los secretos).
    - Usa PostgreSQL NATIVO del host (sin contenedor de BD): si la BD está vacía
      carga database.sql; si existe aplica auditoría, editorial y seeds idempotentes
      SIN borrar datos.
    - Levanta backend + Nginx y espera la salud de la API.
    - Con -WithReplication levanta también el stack maestro/réplica (docker/) y
      verifica el streaming de la réplica. Sin ese switch no se toca ese stack.
.NOTES
    No ejecuta nunca `docker compose down -v`. No imprime secretos.
#>
[CmdletBinding()]
param(
    [int]$HealthTimeoutSeconds = 180,
    [switch]$WithReplication
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
if (-not $Root) { $Root = (Get-Location).Path }
Set-Location -LiteralPath $Root

function Write-Step([string]$Message) { Write-Host "`n==> $Message" -ForegroundColor Cyan }

function Invoke-Checked([scriptblock]$Command, [string]$Description) {
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $Description (codigo $LASTEXITCODE)" }
}

function Get-EnvValue([string]$Name, [string]$Default = '') {
    $envFile = Join-Path $Root '.env'
    if (Test-Path -LiteralPath $envFile) {
        foreach ($line in (Get-Content -LiteralPath $envFile)) {
            if ($line -match "^\s*$([regex]::Escape($Name))\s*=\s*(.*)$") {
                return $Matches[1].Trim().Trim('"').Trim("'")
            }
        }
    }
    return $Default
}

Write-Step 'Verificando Docker'
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw 'No se encontro el comando docker. Instala Docker Desktop y vuelve a ejecutar.'
}
Invoke-Checked { docker info --format '{{.ServerVersion}}' | Out-Null } 'Docker daemon no responde (abre Docker Desktop)'

Write-Step 'Verificando .env'
$envExample = Join-Path $Root '.env.example'
$envFile = Join-Path $Root '.env'
if (-not (Test-Path -LiteralPath $envFile)) {
    if (-not (Test-Path -LiteralPath $envExample)) { throw 'Falta .env.example en la raiz del repositorio.' }
    Copy-Item -LiteralPath $envExample -Destination $envFile
    Write-Warning '.env creado desde .env.example: completa POSTGRES_PASSWORD y MODULE_ACCESS_* antes de continuar en produccion.'
}
if (-not (Get-EnvValue 'POSTGRES_PASSWORD')) {
    throw 'Define POSTGRES_PASSWORD en .env y vuelve a ejecutar este instalador.'
}

Write-Step 'Validando compose.yaml'
Invoke-Checked { docker compose config --quiet } 'compose.yaml invalido'

Write-Step 'Verificando PostgreSQL nativo en el host'
$psqlExe = $null
$psqlCmd = Get-Command psql -ErrorAction SilentlyContinue
if ($psqlCmd) { $psqlExe = $psqlCmd.Source }
else {
    $candidate = Get-ChildItem -Path 'C:\Program Files\PostgreSQL\*\bin\psql.exe' -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
    if ($candidate) { $psqlExe = $candidate.FullName }
}
if (-not $psqlExe) { throw 'No se encontro psql (PostgreSQL nativo). Instala PostgreSQL en esta PC o agrega su carpeta bin al PATH.' }

$dbUser = Get-EnvValue 'POSTGRES_USER' 'tecnm_admin'
$dbName = Get-EnvValue 'POSTGRES_DB' 'tecnm_library'
$dbHostLocal = '127.0.0.1'
$dbPortLocal = Get-EnvValue 'POSTGRES_PORT' '5432'
$env:PGPASSWORD = Get-EnvValue 'POSTGRES_PASSWORD'
function Invoke-PsqlDb([string]$Database, [string[]]$PsqlArgs) {
    & $script:psqlExe -h $dbHostLocal -p $dbPortLocal -U $dbUser -d $Database @PsqlArgs
}

$probe = Invoke-PsqlDb 'postgres' @('-Atc', 'SELECT 1') 2>$null
if ($LASTEXITCODE -ne 0) { throw "Sin conexion a PostgreSQL nativo en $dbHostLocal`:$dbPortLocal con usuario $dbUser (revisa credenciales en .env)." }

$dbExists = (Invoke-PsqlDb 'postgres' @('-Atc', "SELECT count(*) FROM pg_database WHERE datname='$dbName';") | Out-String).Trim()
if ($dbExists -eq '0') {
    Write-Step "Creando BD nativa $dbName"
    Invoke-PsqlDb 'postgres' @('-v', 'ON_ERROR_STOP=1', '-c', "CREATE DATABASE `"$dbName`";") | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "No se pudo crear $dbName (el usuario necesita CREATEDB); creala manualmente." }
}

$tables = (Invoke-PsqlDb $dbName @('-Atc', "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';") 2>$null | Out-String).Trim()
if (-not $tables) { $tables = '0' }
if ($tables -eq '0') {
    Write-Step 'BD vacia: cargando database.sql completo'
    Invoke-PsqlDb $dbName @('-v', 'ON_ERROR_STOP=1', '-q', '-f', (Join-Path $Root 'database.sql')) | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Fallo al cargar database.sql' }
}
else {
    Write-Step 'BD existente: aplicando auditoria, editorial y seeds (idempotente, sin borrar datos)'
    foreach ($scriptRel in @('database\scripts\apply-audit-history.sql', 'database\scripts\apply-publisher-edition.sql', 'database\scripts\seed-required.sql')) {
        $full = Join-Path $Root $scriptRel
        if (-not (Test-Path -LiteralPath $full)) { throw "Falta $scriptRel" }
        Invoke-PsqlDb $dbName @('-v', 'ON_ERROR_STOP=1', '-q', '-f', $full) | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Fallo al aplicar $scriptRel" }
    }
}

Write-Step 'Verificando inserts obligatorios (Topic, Book, Major, user_access)'
$counts = Invoke-PsqlDb $dbName @('-Atc', "SELECT 'topic='||count(*) FROM Topic UNION ALL SELECT 'book='||count(*) FROM Book UNION ALL SELECT 'major='||count(*) FROM Major UNION ALL SELECT 'user_access='||count(*) FROM user_access;")
if ($LASTEXITCODE -ne 0) { throw 'No se pudieron consultar los conteos obligatorios.' }
Write-Host ($counts -join "`n")
foreach ($line in $counts) {
    if ($line -match '=0$') { throw "Conteo obligatorio en cero: $line (revisa seed-required.sql / database.sql)" }
}

Write-Step 'Levantando backend y Nginx'
Invoke-Checked { docker compose up -d --build backend nginx } 'docker compose up (backend+nginx, BD nativa)'

$frontendPort = Get-EnvValue 'TECNM_FRONTEND_PORT' '6050'
$healthUrl = "https://localhost:$frontendPort/api/health"
Write-Step "Esperando salud de la API en $healthUrl"
$deadline = (Get-Date).AddSeconds($HealthTimeoutSeconds)
$healthy = $false
while ((Get-Date) -lt $deadline -and -not $healthy) {
    curl.exe -k -fsS $healthUrl *> $null
    $healthy = ($LASTEXITCODE -eq 0)
    if (-not $healthy) { Start-Sleep -Seconds 3 }
}
if (-not $healthy) { throw "La API no respondio en $HealthTimeoutSeconds s. Revisa: docker compose logs backend nginx" }

if ($WithReplication) {
    Write-Step 'Levantando replica maestro-esclavo (stack separado)'
    Invoke-Checked { docker compose --env-file .env -f docker\docker-compose.replication.yml up -d } 'No se pudo levantar la replica'

    $replicaReady = $false
    for ($i = 0; $i -lt 60 -and -not $replicaReady; $i++) {
        $inRecovery = docker compose --env-file .env -f docker\docker-compose.replication.yml exec -T db_replica psql -U $dbUser -d $dbName -Atc 'SELECT pg_is_in_recovery();' 2>$null
        $replicaReady = ($LASTEXITCODE -eq 0 -and "$inRecovery".Trim() -eq 't')
        if (-not $replicaReady) { Start-Sleep -Seconds 3 }
    }
    if (-not $replicaReady) { throw 'La replica no llego a standby a tiempo. Revisa: docker compose -f docker/docker-compose.replication.yml logs db_replica' }

    $streaming = docker compose --env-file .env -f docker\docker-compose.replication.yml exec -T db_master psql -U $dbUser -d $dbName -Atc 'SELECT count(*) FROM pg_stat_replication WHERE state = ''streaming'';'
    Write-Host "Replica en standby (pg_is_in_recovery=t); conexiones streaming en maestro: $streaming"
}

Write-Host "`nInstalacion completa." -ForegroundColor Green
Write-Host "Frontend:  https://localhost:$frontendPort"
Write-Host "Dominio:   https://modulo.tecnm-monclova.local:$frontendPort (requiere entrada en hosts -> 127.0.0.1)"
Write-Host "PostgreSQL nativo: $dbHostLocal`:$dbPortLocal  BD=$dbName  Usuario=$dbUser (contrasena en .env)"
