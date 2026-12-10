using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Backups;

[ApiController]
[Authorize(Roles = "Admin")]
[Route("api/[controller]")]
public sealed class BackupsController(BackupService backupService) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<BackupOverviewDto>> GetOverview(CancellationToken ct)
    {
        var overview = await backupService.GetOverviewAsync(ct);
        return Ok(overview);
    }

    [HttpPost]
    public async Task<ActionResult<BackupRecordDto>> CreateManualBackup(
        [FromBody] CreateBackupRequest? request,
        CancellationToken ct)
    {
        try
        {
            var created = await backupService.CreateBackupAsync("Manual", request?.Note, ct);
            return Ok(created);
        }
        catch (Exception ex)
        {
            return StatusCode(500, new { message = $"No se pudo generar el respaldo: {ex.Message}" });
        }
    }

    [HttpGet("{filename}/download")]
    public IActionResult DownloadBackup(string filename)
    {
        var path = backupService.ResolveExistingBackupPath(filename);
        if (path is null)
        {
            return NotFound(new { message = "Archivo de respaldo no encontrado." });
        }

        return PhysicalFile(path, "application/gzip", filename);
    }

    [HttpDelete("{filename}")]
    public async Task<IActionResult> DeleteBackup(string filename, CancellationToken ct)
    {
        var deleted = await backupService.DeleteBackupAsync(filename, ct);
        if (!deleted)
        {
            return NotFound(new { message = "Archivo de respaldo no encontrado." });
        }

        return NoContent();
    }

    [HttpPost("{filename}/restore")]
    public async Task<IActionResult> RestoreBackup(string filename, CancellationToken ct)
    {
        try
        {
            await backupService.RestoreBackupAsync(filename, ct);
            return Ok(new { message = $"Base de datos restaurada correctamente desde {filename}." });
        }
        catch (FileNotFoundException)
        {
            return NotFound(new { message = "Archivo de respaldo no encontrado." });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new { message = $"Error al restaurar el respaldo: {ex.Message}" });
        }
    }

    [HttpPut("schedule")]
    public async Task<ActionResult<BackupScheduleDto>> UpdateSchedule(
        [FromBody] UpdateBackupScheduleRequest request,
        CancellationToken ct)
    {
        try
        {
            var updated = await backupService.UpdateScheduleAsync(request, ct);
            return Ok(updated);
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }
}
