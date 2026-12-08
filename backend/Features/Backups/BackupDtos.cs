namespace TecNM.Api.Features.Backups;

public sealed record BackupRecordDto(
    string Filename,
    DateTime CreatedAtUtc,
    string Type,
    long SizeBytes,
    string Status,
    string? Note);

public sealed record BackupScheduleDto(
    bool Enabled,
    string Frequency,
    string Time);

public sealed record BackupOverviewDto(
    DateTime? LastBackupAtUtc,
    int TotalBackups,
    long TotalSizeBytes,
    BackupScheduleDto Schedule,
    IReadOnlyList<BackupRecordDto> Backups);

public sealed record CreateBackupRequest(string? Note);

public sealed record UpdateBackupScheduleRequest(
    bool Enabled,
    string Frequency,
    string Time);
