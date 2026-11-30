using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Attendance;

public interface IAttendanceService
{
    Task<IReadOnlyList<MajorDto>> GetMajorsAsync(CancellationToken cancellationToken = default);

    Task<IReadOnlyList<VisitDto>> GetVisitsAsync(
        DateOnly? from = null,
        DateOnly? to = null,
        CancellationToken cancellationToken = default);

    Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> CreateVisitAsync(
        CreateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default);

    Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> UpdateVisitAsync(
        int id,
        UpdateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default);

    Task<bool> SoftDeleteVisitAsync(int id, CancellationToken cancellationToken = default);
}

public sealed class AttendanceService(TecNMDbContext db) : IAttendanceService
{
    public async Task<IReadOnlyList<MajorDto>> GetMajorsAsync(CancellationToken cancellationToken = default)
    {
        return await db.Majors
            .AsNoTracking()
            .OrderBy(m => m.Id)
            .Select(m => new MajorDto(m.Id, m.Name))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<VisitDto>> GetVisitsAsync(
        DateOnly? from = null,
        DateOnly? to = null,
        CancellationToken cancellationToken = default)
    {
        var query = db.Visits
            .AsNoTracking()
            .Include(v => v.Major)
            .Include(v => v.Service)
            .AsQueryable();

        if (from.HasValue)
        {
            var start = from.Value.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified);
            query = query.Where(v => v.EntryDate >= start);
        }

        if (to.HasValue)
        {
            var endExclusive = to.Value.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified);
            query = query.Where(v => v.EntryDate < endExclusive);
        }

        var visits = await query
            .OrderByDescending(v => v.EntryDate)
            .ThenByDescending(v => v.Id)
            .ToListAsync(cancellationToken);

        return visits.Select(MapToDto).ToList();
    }

    public async Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> CreateVisitAsync(
        CreateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default)
    {
        var cleanName = req.VisitorName?.Trim();
        if (string.IsNullOrWhiteSpace(cleanName))
        {
            return (null, "Debes escribir el nombre del visitante.", StatusCodes.Status400BadRequest);
        }

        if (cleanName.Length > 150)
        {
            return (null, "El nombre del visitante no puede exceder 150 caracteres.", StatusCodes.Status400BadRequest);
        }

        var normalizedType = NormalizeVisitorType(req.VisitorType);
        if (normalizedType is null)
        {
            return (null, "El tipo de visitante debe ser Alumno, Docente, Administrativo u Otro.", StatusCodes.Status400BadRequest);
        }

        var normalizedGender = NormalizeGender(req.Gender);
        if (normalizedGender is null)
        {
            return (null, "El género debe ser 'Masculino' o 'Femenino'.", StatusCodes.Status400BadRequest);
        }

        Major? major = null;
        if (normalizedType == "Alumno")
        {
            if (req.MajorId is not > 0)
            {
                return (null, "Debes seleccionar una carrera para visitantes de tipo Alumno.", StatusCodes.Status400BadRequest);
            }

            major = await db.Majors
                .AsNoTracking()
                .FirstOrDefaultAsync(m => m.Id == req.MajorId.Value && m.IdStatus, cancellationToken);
            if (major is null)
            {
                return (null, "La carrera seleccionada no existe en el catálogo.", StatusCodes.Status400BadRequest);
            }
        }

        if (req.ServiceId <= 0)
        {
            return (null, "Debes seleccionar un servicio válido.", StatusCodes.Status400BadRequest);
        }

        var normalizedShift = NormalizeShift(req.Shift);
        if (normalizedShift is null)
        {
            return (null, "El turno debe ser 'Matutino' o 'Vespertino'.", StatusCodes.Status400BadRequest);
        }

        var service = await db.Services
            .AsNoTracking()
            .FirstOrDefaultAsync(s => s.Id == req.ServiceId && s.IdStatus, cancellationToken);
        if (service is null)
        {
            return (null, "El servicio seleccionado no existe en el catálogo.", StatusCodes.Status400BadRequest);
        }

        var librarianId = await ResolveLibrarianIdAsync(sessionLibrarianId, cancellationToken);
        if (librarianId is null)
        {
            return (null, "No se encontró un bibliotecario o administrador activo para registrar la visita.", StatusCodes.Status400BadRequest);
        }

        // Siempre usar la fecha y hora actual del servidor en zona horaria local (Monclova)
        // para impedir fechas pasadas o futuras manipuladas desde el cliente.
        var entryDate = GetCampusLocalNowUnspecified();
        var nowUnspecified = DateTime.SpecifyKind(DateTime.UtcNow, DateTimeKind.Unspecified);

        var visit = new Visit
        {
            VisitorName = cleanName,
            VisitorType = normalizedType,
            Gender = normalizedGender,
            MajorId = major?.Id,
            LibrarianId = librarianId.Value,
            ServiceId = service.Id,
            EntryDate = entryDate,
            Shift = normalizedShift,
            Notes = string.IsNullOrWhiteSpace(req.Notes) ? null : req.Notes.Trim(),
            IdUserCreate = librarianId.Value,
            DateCreate = nowUnspecified,
            IdStatus = true
        };

        db.Visits.Add(visit);
        await db.SaveChangesAsync(cancellationToken);

        visit.Major = major;
        visit.Service = service;
        return (MapToDto(visit), null, StatusCodes.Status201Created);
    }

    public async Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> UpdateVisitAsync(
        int id,
        UpdateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default)
    {
        var visit = await db.Visits.FirstOrDefaultAsync(v => v.Id == id, cancellationToken);
        if (visit is null)
        {
            return (null, "Registro de visita no encontrado.", StatusCodes.Status404NotFound);
        }

        var cleanName = req.VisitorName?.Trim();
        if (string.IsNullOrWhiteSpace(cleanName))
        {
            return (null, "Debes escribir el nombre del visitante.", StatusCodes.Status400BadRequest);
        }

        if (cleanName.Length > 150)
        {
            return (null, "El nombre del visitante no puede exceder 150 caracteres.", StatusCodes.Status400BadRequest);
        }

        var normalizedType = NormalizeVisitorType(req.VisitorType);
        if (normalizedType is null)
        {
            return (null, "El tipo de visitante debe ser Alumno, Docente, Administrativo u Otro.", StatusCodes.Status400BadRequest);
        }

        var normalizedGender = NormalizeGender(req.Gender);
        if (normalizedGender is null)
        {
            return (null, "El género debe ser 'Masculino' o 'Femenino'.", StatusCodes.Status400BadRequest);
        }

        Major? major = null;
        if (normalizedType == "Alumno")
        {
            if (req.MajorId is not > 0)
            {
                return (null, "Debes seleccionar una carrera para visitantes de tipo Alumno.", StatusCodes.Status400BadRequest);
            }

            major = await db.Majors
                .AsNoTracking()
                .FirstOrDefaultAsync(m => m.Id == req.MajorId.Value && m.IdStatus, cancellationToken);
            if (major is null)
            {
                return (null, "La carrera seleccionada no existe en el catálogo.", StatusCodes.Status400BadRequest);
            }
        }

        if (req.ServiceId <= 0)
        {
            return (null, "Debes seleccionar un servicio válido.", StatusCodes.Status400BadRequest);
        }

        var normalizedShift = NormalizeShift(req.Shift);
        if (normalizedShift is null)
        {
            return (null, "El turno debe ser 'Matutino' o 'Vespertino'.", StatusCodes.Status400BadRequest);
        }

        var service = await db.Services
            .AsNoTracking()
            .FirstOrDefaultAsync(s => s.Id == req.ServiceId && s.IdStatus, cancellationToken);
        if (service is null)
        {
            return (null, "El servicio seleccionado no existe en el catálogo.", StatusCodes.Status400BadRequest);
        }

        var librarianId = await ResolveLibrarianIdAsync(sessionLibrarianId, cancellationToken);
        if (librarianId is null)
        {
            return (null, "No se encontró un bibliotecario o administrador activo para auditar la edición.", StatusCodes.Status400BadRequest);
        }

        visit.VisitorName = cleanName;
        visit.VisitorType = normalizedType;
        visit.Gender = normalizedGender;
        visit.MajorId = major?.Id;
        visit.ServiceId = service.Id;
        visit.Shift = normalizedShift;
        visit.Notes = string.IsNullOrWhiteSpace(req.Notes) ? null : req.Notes.Trim();

        // Campos de auditoría de actualización
        visit.IdUserUpdate = librarianId.Value;
        visit.DateUpdate = DateTime.SpecifyKind(DateTime.UtcNow, DateTimeKind.Unspecified);

        await db.SaveChangesAsync(cancellationToken);

        visit.Major = major;
        visit.Service = service;
        return (MapToDto(visit), null, StatusCodes.Status200OK);
    }

    public async Task<bool> SoftDeleteVisitAsync(int id, CancellationToken cancellationToken = default)
    {
        var visit = await db.Visits.FirstOrDefaultAsync(v => v.Id == id, cancellationToken);
        if (visit is null)
        {
            return false;
        }

        visit.IdStatus = false;
        visit.DateDelete = DateTime.SpecifyKind(DateTime.UtcNow, DateTimeKind.Unspecified);
        await db.SaveChangesAsync(cancellationToken);
        return true;
    }

    private async Task<int?> ResolveLibrarianIdAsync(int? sessionLibrarianId, CancellationToken cancellationToken)
    {
        if (sessionLibrarianId is > 0)
        {
            var exists = await db.Borrowers
                .AsNoTracking()
                .AnyAsync(b => b.Id == sessionLibrarianId.Value && b.IdStatus, cancellationToken);
            if (exists)
            {
                return sessionLibrarianId.Value;
            }
        }

        var staffId = await db.Borrowers
            .AsNoTracking()
            .Where(b => b.IdStatus && (b.RoleId == 2 || b.RoleId == 1))
            .OrderByDescending(b => b.RoleId)
            .ThenBy(b => b.Id)
            .Select(b => (int?)b.Id)
            .FirstOrDefaultAsync(cancellationToken);

        return staffId;
    }

    private static DateTime GetCampusLocalNowUnspecified()
    {
        try
        {
            var tz = TimeZoneInfo.FindSystemTimeZoneById(
                OperatingSystem.IsWindows() ? "Central Standard Time (Mexico)" : "America/Monterrey");
            return DateTime.SpecifyKind(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, tz), DateTimeKind.Unspecified);
        }
        catch (TimeZoneNotFoundException)
        {
            return DateTime.SpecifyKind(DateTime.UtcNow.AddHours(-6), DateTimeKind.Unspecified);
        }
    }

    private static string? NormalizeShift(string? shift)
    {
        if (string.IsNullOrWhiteSpace(shift)) return null;
        var trimmed = shift.Trim();
        if (trimmed.Equals("Matutino", StringComparison.OrdinalIgnoreCase)) return "Matutino";
        if (trimmed.Equals("Vespertino", StringComparison.OrdinalIgnoreCase)) return "Vespertino";
        return null;
    }

    private static string? NormalizeVisitorType(string? visitorType)
    {
        if (string.IsNullOrWhiteSpace(visitorType)) return null;
        var trimmed = visitorType.Trim();
        if (trimmed.Equals("Alumno", StringComparison.OrdinalIgnoreCase)) return "Alumno";
        if (trimmed.Equals("Docente", StringComparison.OrdinalIgnoreCase)) return "Docente";
        if (trimmed.Equals("Administrativo", StringComparison.OrdinalIgnoreCase)) return "Administrativo";
        if (trimmed.Equals("Otro", StringComparison.OrdinalIgnoreCase)) return "Otro";
        return null;
    }

    private static string? NormalizeGender(string? gender)
    {
        if (string.IsNullOrWhiteSpace(gender)) return null;
        var trimmed = gender.Trim();
        if (trimmed.Equals("Masculino", StringComparison.OrdinalIgnoreCase)) return "Masculino";
        if (trimmed.Equals("Femenino", StringComparison.OrdinalIgnoreCase)) return "Femenino";
        return null;
    }

    private static VisitDto MapToDto(Visit visit)
    {
        return new VisitDto(
            visit.Id,
            visit.VisitorName,
            visit.VisitorType,
            visit.Gender,
            visit.MajorId,
            visit.Major?.Name ?? "No aplica",
            visit.ServiceId,
            visit.Service?.Name ?? "Presencial",
            visit.EntryDate,
            visit.Shift,
            visit.Notes
        );
    }
}
