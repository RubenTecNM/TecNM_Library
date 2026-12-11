<#
.SYNOPSIS
    Instala/actualiza el Sistema de Biblioteca TecNM (Docker Compose) en Windows.
.DESCRIPTION
    - Verifica Docker Desktop y su daemon.
    - Crea .env desde .env.example si no existe (debes completar los secretos).
    - Levanta PostgreSQL, aplica seeds obligatorios (Topic, Book, Major, user_access)
      y la auditoría idempotente SIN borrar volúmenes ni datos.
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

Write-Step 'Levantando PostgreSQL'
Invoke-Checked { docker compose up -d db } 'No se pudo levantar el contenedor db'

$dbUser = Get-EnvValue 'POSTGRES_USER' 'tecnm_admin'
$dbName = Get-EnvValue 'POSTGRES_DB' 'tecnm_library'
$ready = $false
for ($i = 0; $i -lt 60 -and -not $ready; $i++) {
    docker compose exec -T db pg_isready -U $dbUser -d $dbName *> $null
    $ready = ($LASTEXITCODE -eq 0)
    if (-not $ready) { Start-Sleep -Seconds 2 }
}
if (-not $ready) { throw 'PostgreSQL no respondio a tiempo. Revisa: docker compose logs db' }

Write-Step 'Aplicando seeds obligatorios y auditoria (idempotente, sin borrar datos)'
foreach ($script in @('database\scripts\seed-required.sql', 'database\scripts\apply-audit-history.sql')) {
    $full = Join-Path $Root $script
    if (-not (Test-Path -LiteralPath $full)) { throw "Falta $script" }
    $containerScript = '/tmp/' + (Split-Path $script -Leaf)
    Invoke-Checked { docker compose cp $script "db:$containerScript" } "Copiar $script"
    Invoke-Checked { docker compose exec -T db psql -U $dbUser -d $dbName -v ON_ERROR_STOP=1 -f $containerScript } "Aplicar $script"
}

Write-Step 'Verificando inserts obligatorios (Topic, Book, Major, user_access)'
$counts = docker compose exec -T db psql -U $dbUser -d $dbName -Atc "SELECT 'topic='||count(*) FROM Topic UNION ALL SELECT 'book='||count(*) FROM Book UNION ALL SELECT 'major='||count(*) FROM Major UNION ALL SELECT 'user_access='||count(*) FROM user_access;"
if ($LASTEXITCODE -ne 0) { throw 'No se pudieron consultar los conteos obligatorios.' }
Write-Host ($counts -join "`n")
foreach ($line in $counts) {
    if ($line -match '=0$') { throw "Conteo obligatorio en cero: $line (revisa seed-required.sql / database.sql)" }
}

Write-Step 'Levantando backend y Nginx'
Invoke-Checked { docker compose up -d --build } 'docker compose up'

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
Write-Host "PostgreSQL (pgAdmin, solo esta PC): 127.0.0.1:5433  BD=$dbName  Usuario=$dbUser (contrasena en .env)"
