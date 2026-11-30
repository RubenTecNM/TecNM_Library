namespace TecNM.Api.Features.Attendance;

public record MajorDto(
    int Id,
    string Name
);

public record VisitDto(
    int Id,
    string VisitorName,
    string VisitorType,
    string Gender,
    int? MajorId,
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
    int? MajorId,
    int ServiceId,
    DateTime EntryDate,
    string Shift,
    string? Notes
);

public record UpdateVisitRequest(
    string VisitorName,
    string VisitorType,
    string Gender,
    int? MajorId,
    int ServiceId,
    string Shift,
    string? Notes
);
