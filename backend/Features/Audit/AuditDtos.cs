namespace TecNM.Api.Features.Audit;

public sealed record AuditChangeDto(string Field, string? OldValue, string? NewValue);

public sealed record AuditEntryDto(
    long Id,
    DateTime OperationDate,
    string TableName,
    string TableLabel,
    string Operation,
    string OperationLabel,
    int? RecordId,
    string? ActorId,
    string? ActorName,
    string? ActorEmail,
    int InstitutionalUserId,
    string Summary,
    IReadOnlyList<AuditChangeDto> Changes,
    string? ActorRole = null);

public sealed record AuditListDto(
    IReadOnlyList<AuditEntryDto> Items,
    int Total,
    int Page,
    int PageSize);

public sealed record AuditQuery(
    DateTime? From,
    DateTime? ToExclusive,
    string? Table,
    string? Operation,
    string? Actor,
    int Page,
    int PageSize);
