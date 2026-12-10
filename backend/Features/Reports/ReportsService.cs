using System.Globalization;
using System.Text;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;

namespace TecNM.Api.Features.Reports;

public interface IReportsService
{
    Task<string> GetAttendanceCsvAsync(string? month, CancellationToken cancellationToken = default);
    Task<string> GetOverdueLoansCsvAsync(CancellationToken cancellationToken = default);
    Task<string> GetWithdrawalsRepairsCsvAsync(CancellationToken cancellationToken = default);
    Task<string> GetUsersCsvAsync(CancellationToken cancellationToken = default);
}

/// <summary>
/// Genera reportes CSV de gobierno (solo Admin). Sin dependencias externas:
/// el CSV incluye BOM para que Excel interprete UTF-8 y acentos correctamente.
/// </summary>
public sealed class ReportsService(TecNMDbContext db) : IReportsService
{
    private const int RepairBookStatusId = 3;
    private const int WithdrawalBookStatusId = 4;

    public async Task<string> GetAttendanceCsvAsync(string? month, CancellationToken cancellationToken = default)
    {
        var (year, monthNumber) = ResolveMonth(month);
        var start = new DateTime(year, monthNumber, 1, 0, 0, 0, DateTimeKind.Unspecified);
        var endExclusive = start.AddMonths(1);

        var visits = await db.Visits
            .AsNoTracking()
            .Include(v => v.Major)
            .Include(v => v.Service)
            .Where(v => v.EntryDate >= start && v.EntryDate < endExclusive)
            .OrderBy(v => v.EntryDate)
            .Select(v => new
            {
                v.EntryDate,
                v.VisitorName,
                v.VisitorType,
                v.Gender,
                MajorName = v.Major != null ? v.Major.Name : string.Empty,
                ServiceName = v.Service != null ? v.Service.Name : string.Empty,
                v.Shift
            })
            .ToListAsync(cancellationToken);

        var builder = CsvBuilder.Create(
            "Fecha",
            "Visitante",
            "Tipo de visitante",
            "Género",
            "Carrera",
            "Servicio",
            "Turno");

        foreach (var visit in visits)
        {
            builder.AddRow(
                visit.EntryDate.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture),
                visit.VisitorName,
                visit.VisitorType,
                visit.Gender,
                visit.MajorName,
                visit.ServiceName,
                visit.Shift);
        }

        return builder.Build();
    }

    public async Task<string> GetOverdueLoansCsvAsync(CancellationToken cancellationToken = default)
    {
        var today = DateOnly.FromDateTime(GetCampusLocalNowUnspecified());

        var loans = await db.Loans
            .AsNoTracking()
            .Include(l => l.Book)
            .Where(l => l.ReturnDate == null && l.DueDate < today)
            .OrderBy(l => l.DueDate)
            .Select(l => new
            {
                l.LoanFolio,
                BookTitle = l.Book != null ? l.Book.Title : "Título sin especificar",
                l.BookId,
                l.StartDate,
                l.DueDate,
                l.ExternalUserId,
                l.Responsible
            })
            .ToListAsync(cancellationToken);

        var builder = CsvBuilder.Create(
            "Folio de préstamo",
            "Título",
            "Folio del ejemplar",
            "Fecha de préstamo",
            "Fecha límite",
            "Días de atraso",
            "ID externo del prestatario",
            "Responsable");

        foreach (var loan in loans)
        {
            builder.AddRow(
                loan.LoanFolio ?? string.Empty,
                loan.BookTitle,
                loan.BookId.ToString(CultureInfo.InvariantCulture),
                loan.StartDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                loan.DueDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                (today.DayNumber - loan.DueDate.DayNumber).ToString(CultureInfo.InvariantCulture),
                loan.ExternalUserId.ToString(),
                loan.Responsible);
        }

        return builder.Build();
    }

    public async Task<string> GetWithdrawalsRepairsCsvAsync(CancellationToken cancellationToken = default)
    {
        // Incluye eliminados lógicamente (baja definitiva), ignorando el filtro global de IdStatus.
        var books = await db.Books
            .AsNoTracking()
            .IgnoreQueryFilters()
            .Include(b => b.Status)
            .Include(b => b.Shelf)
            .Where(b => !b.IdStatus || b.StatusId == RepairBookStatusId || b.StatusId == WithdrawalBookStatusId)
            .OrderBy(b => b.Title)
            .Select(b => new
            {
                b.Folio,
                b.Title,
                b.IdStatus,
                b.DateDelete,
                StatusName = b.Status != null ? b.Status.Name : string.Empty,
                ShelfName = b.Shelf != null ? b.Shelf.Name : string.Empty
            })
            .ToListAsync(cancellationToken);

        var builder = CsvBuilder.Create(
            "Folio",
            "Título",
            "Estado",
            "Estante",
            "Fecha de baja");

        foreach (var book in books)
        {
            builder.AddRow(
                book.Folio,
                book.Title,
                book.IdStatus ? book.StatusName : "Baja (eliminado)",
                book.ShelfName,
                book.DateDelete?.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture) ?? string.Empty);
        }

        return builder.Build();
    }

    public async Task<string> GetUsersCsvAsync(CancellationToken cancellationToken = default)
    {
        // Incluye accesos revocados para reflejar el padrón completo con su estado.
        var accesses = await db.UserAccesses
            .AsNoTracking()
            .IgnoreQueryFilters()
            .Include(a => a.Role)
            .OrderBy(a => a.Email)
            .Select(a => new
            {
                a.Email,
                RoleName = a.Role != null ? a.Role.Name : "Lector",
                a.IdStatus,
                a.DateCreate,
                a.DateDelete
            })
            .ToListAsync(cancellationToken);

        var builder = CsvBuilder.Create(
            "Correo institucional",
            "Rol",
            "Estado",
            "Fecha de creación",
            "Fecha de revocación");

        foreach (var access in accesses)
        {
            builder.AddRow(
                access.Email,
                access.RoleName,
                access.IdStatus ? "Activo" : "Revocado",
                access.DateCreate.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture),
                access.DateDelete?.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture) ?? string.Empty);
        }

        return builder.Build();
    }

    private static (int Year, int Month) ResolveMonth(string? month)
    {
        if (!string.IsNullOrWhiteSpace(month)
            && DateTime.TryParseExact(month.Trim(), "yyyy-MM", CultureInfo.InvariantCulture, DateTimeStyles.None, out var parsed))
        {
            return (parsed.Year, parsed.Month);
        }

        var now = GetCampusLocalNowUnspecified();
        return (now.Year, now.Month);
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

    private sealed class CsvBuilder
    {
        private readonly StringBuilder _builder = new();

        private CsvBuilder()
        {
            _builder.Append('\uFEFF');
        }

        public static CsvBuilder Create(params string[] headers)
        {
            var builder = new CsvBuilder();
            builder.AppendRow(headers);
            return builder;
        }

        public void AddRow(params object?[] values)
        {
            AppendRow(values.Select(v => v?.ToString() ?? string.Empty).ToArray());
        }

        public string Build() => _builder.ToString();

        private void AppendRow(params string[] values)
        {
            _builder.AppendLine(string.Join(",", values.Select(Escape)));
        }

        private static string Escape(string value)
        {
            if (!value.Contains(',') && !value.Contains('"') && !value.Contains('\n') && !value.Contains('\r'))
            {
                return value;
            }

            return "\"" + value.Replace("\"", "\"\"") + "\"";
        }
    }
}
