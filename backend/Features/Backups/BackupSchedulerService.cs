namespace TecNM.Api.Features.Backups;

public sealed class BackupSchedulerService(
    BackupService backupService,
    ILogger<BackupSchedulerService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(1));
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                var nowLocal = DateTime.Now;
                if (await backupService.ShouldRunScheduledBackupAsync(nowLocal, stoppingToken))
                {
                    await backupService.CreateBackupAsync("Automático", "Respaldo automático programado", stoppingToken);
                    await backupService.MarkScheduledRunCompletedAsync(nowLocal, stoppingToken);
                    logger.LogInformation("Respaldo automático ejecutado correctamente ({Time}).", nowLocal);
                }
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                logger.LogError(ex, "Error al ejecutar respaldo automático.");
            }
        }
    }
}
