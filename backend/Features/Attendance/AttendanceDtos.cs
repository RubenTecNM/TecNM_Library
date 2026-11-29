namespace TecNM.Api.Features.Attendance;

public record VisitDto(
    int Id,
    string VisitorName,
    string VisitorType,
    string Gender,
    string Major,
    int ServiceId,
    string ServiceName,
    DateTime EntryDate,
    string Shift,
    string? Notes
);

public record CreateVisitRequest(
    string VisitorName,
    string VisitorType,
    string Gender,
    string Major,
    int ServiceId,
    DateTime EntryDate,
    string Shift,
    string? Notes
);
