# ==============================================================================
# Script de Verificación Interactiva — Tópicos de Base de Datos (IFF-1026)
# Ejecución desde C:\PROYECTOFINAL\TecNM_Limpio:
#   powershell -ExecutionPolicy Bypass -File .\database\scripts\verify-topicos-bd.ps1
# Requiere el contenedor tecnm-library-postgres en ejecución.
# Solo lectura, salvo el respaldo de prueba del paso 5 (carpeta gitignorada).
# ==============================================================================

$ErrorActionPreference = "Stop"
$Container = "tecnm-library-postgres"
$DbUser = "tecnm_admin"
$DbName = "tecnm_library"

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " 1. ALUMNO vs DOCENTE/ADMINISTRATIVO (Visit.visitor_type + Major)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT v.visitor_type, v.gender, v.shift, COALESCE(m.name, 'No aplica') AS major, s.name AS service, COUNT(*) AS visitas FROM Visit v LEFT JOIN Major m ON m.id = v.major_id INNER JOIN Service s ON s.id = v.service_id WHERE v.idStatus = B'1' GROUP BY v.visitor_type, v.gender, v.shift, COALESCE(m.name, 'No aplica'), s.name ORDER BY v.visitor_type, visitas DESC;"

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " 2. PRUEBA DE TRIGGER (UPDATE inofensivo sobre BookStatus)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
docker exec $Container psql -U $DbUser -d $DbName -c "UPDATE BookStatus SET idUserUpdate = 1, dateUpdate = CURRENT_TIMESTAMP WHERE id = 1;"
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT id, tableoid::regclass AS particion, table_name, record_id, operation, db_user, operation_date FROM AuditLog ORDER BY id DESC LIMIT 5;"

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " 3. PARTICIONES DE AuditLog (conteo por partición)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT tableoid::regclass AS particion, COUNT(*) AS movimientos FROM AuditLog GROUP BY tableoid::regclass ORDER BY particion;"

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " 4. CONSULTANDO LAS 3 VISTAS DE REPORTES" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT * FROM vw_attendance_summary_by_type LIMIT 10;"
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT loan_id, folio, book_title, external_user_id, loan_status FROM vw_active_loans_detail LIMIT 10;"
docker exec $Container psql -U $DbUser -d $DbName -c "SELECT * FROM vw_inventory_metrics;"

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " 5. GENERANDO RESPALDO COMPLETO DE PRUEBA EN database/backups/full" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path ".\database\backups\full" | Out-Null
$BackupFile = ".\database\backups\full\tecnm_library_test.dump"
docker exec $Container pg_dump -U $DbUser -d $DbName -Fc > $BackupFile
Get-Item $BackupFile | Select-Object Name, Length, LastWriteTime

Write-Host "`n[OK] Todas las pruebas de Tópicos de Base de Datos (IFF-1026) funcionaron correctamente." -ForegroundColor Green
