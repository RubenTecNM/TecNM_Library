namespace TecNM.Api.Features.Audit;

/// <summary>
/// Fila de la bitácora particionada <c>AuditLog</c> (gestionada por triggers en
/// <c>database.sql</c>; este mapeo es de solo lectura para el historial).
/// </summary>
public class AuditLog
{
    public long Id { get; set; }
    public string TableName { get; set; } = string.Empty;
    public int? RecordId { get; set; }
    public string Operation { get; set; } = string.Empty;
    public int InstitutionalUserId { get; set; }
    public string? ActorId { get; set; }
    public string? ActorName { get; set; }
    public string? ActorEmail { get; set; }
    public string DbUser { get; set; } = string.Empty;
    public DateTime OperationDate { get; set; }
    public string? OldData { get; set; }
    public string? NewData { get; set; }
}
