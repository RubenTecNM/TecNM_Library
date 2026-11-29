using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Attendance;

public interface IAttendanceService
{
    Task<IReadOnlyList<VisitDto>> GetVisitsAsync(DateOnly? from, DateOnly? to, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<AttendanceBorrowerDto>> SearchBorrowersAsync(string? search, CancellationToken cancellationToken = default);
    Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> CreateVisitAsync(
        CreateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default);
    Task<bool> SoftDeleteVisitAsync(int id, CancellationToken cancellationToken = default);
}

public sealed class AttendanceService(TecNMDbContext db) : IAttendanceService
{
    private const int MaxBorrowerSuggestions = 15;

    public async Task<IReadOnlyList<VisitDto>> GetVisitsAsync(
        DateOnly? from,
        DateOnly? to,
        CancellationToken cancellationToken = default)
    {
        var query = db.Visits
            .AsNoTracking()
            .Include(v => v.Borrower)
            .Include(v => v.Service)
            .AsQueryable();

        if (from.HasValue)
        {
            var startBoundary = DateTime.SpecifyKind(from.Value.ToDateTime(TimeOnly.MinValue), DateTimeKind.Unspecified);
            query = query.Where(v => v.EntryDate >= startBoundary);
        }

        if (to.HasValue)
        {
            var endExclusive = DateTime.SpecifyKind(to.Value.AddDays(1).ToDateTime(TimeOnly.MinValue), DateTimeKind.Unspecified);
            query = query.Where(v => v.EntryDate < endExclusive);
        }

        var visits = await query
            .OrderByDescending(v => v.EntryDate)
            .ThenByDescending(v => v.Id)
            .ToListAsync(cancellationToken);

        return visits.Select(MapToDto).ToList();
    }

    public async Task<IReadOnlyList<AttendanceBorrowerDto>> SearchBorrowersAsync(
        string? search,
        CancellationToken cancellationToken = default)
    {
        var query = db.Borrowers
            .AsNoTracking()
            .Where(b => b.IdStatus);

        if (!string.IsNullOrWhiteSpace(search))
        {
            var pattern = $"%{EscapeLike(search.Trim())}%";
            query = query.Where(b =>
                EF.Functions.ILike(b.Name, pattern, "\\")
                || (b.InstitutionalId != null && EF.Functions.ILike(b.InstitutionalId, pattern, "\\"))
                || (b.StudentId != null && EF.Functions.ILike(b.StudentId, pattern, "\\"))
                || (b.EmployeeId != null && EF.Functions.ILike(b.EmployeeId, pattern, "\\")));
        }

        return await query
            .OrderBy(b => b.Name)
            .Take(MaxBorrowerSuggestions)
            .Select(b => new AttendanceBorrowerDto(
                b.Id,
                b.Name,
                b.BorrowerType,
                b.InstitutionalId,
                b.Major,
                b.Time))
            .ToListAsync(cancellationToken);
    }

    public async Task<(VisitDto? Visit, string? ErrorMessage, int StatusCode)> CreateVisitAsync(
        CreateVisitRequest req,
        int? sessionLibrarianId,
        CancellationToken cancellationToken = default)
    {
        if (req.BorrowerId <= 0)
        {
            return (null, "Debes seleccionar un visitante válido del catálogo.", StatusCodes.Status400BadRequest);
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

        var borrower = await db.Borrowers
            .AsNoTracking()
            .FirstOrDefaultAsync(b => b.Id == req.BorrowerId && b.IdStatus, cancellationToken);
        if (borrower is null)
        {
            return (null, "El visitante seleccionado no existe o está inactivo.", StatusCodes.Status404NotFound);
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
            BorrowerId = borrower.Id,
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

        visit.Borrower = borrower;
        visit.Service = service;
        return (MapToDto(visit), null, StatusCodes.Status201Created);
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

        // Fallback to an active Bibliotecario (2) or Admin (1) until TecNM_LoginControl session claims are wired.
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

    private static string EscapeLike(string value)
    {
        return value
            .Replace("\\", "\\\\", StringComparison.Ordinal)
            .Replace("%", "\\%", StringComparison.Ordinal)
            .Replace("_", "\\_", StringComparison.Ordinal);
    }

    private static VisitDto MapToDto(Visit visit)
    {
        return new VisitDto(
            visit.Id,
            visit.BorrowerId,
            visit.Borrower?.Name ?? "Visitante",
            visit.Borrower?.BorrowerType ?? "Otro",
            visit.Borrower?.InstitutionalId,
            visit.Borrower?.Major ?? "Comunidad TecNM",
            visit.ServiceId,
            visit.Service?.Name ?? "Presencial",
            visit.EntryDate,
            visit.Shift,
            visit.Notes
        );
    }
}
