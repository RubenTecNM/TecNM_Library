namespace TecNM.Api.Features.Attendance;

public record VisitDto(
    int Id,
    int BorrowerId,
    string BorrowerName,
    string BorrowerType,
    string? InstitutionalId,
    string Major,
    int ServiceId,
    string ServiceName,
    DateTime EntryDate,
    string Shift,
    string? Notes
);

public record CreateVisitRequest(
    int BorrowerId,
    int ServiceId,
    DateTime EntryDate,
    string Shift,
    string? Notes
);

public record AttendanceBorrowerDto(
    int Id,
    string Name,
    string BorrowerType,
    string? InstitutionalId,
    string Major,
    string? Time
);
