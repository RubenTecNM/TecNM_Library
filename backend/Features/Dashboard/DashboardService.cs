using System.Globalization;
using System.Text;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Auth;

namespace TecNM.Api.Features.Dashboard;

/// <summary>
/// Contrato de negocio para la consolidación de métricas del Dashboard General.
/// </summary>
public interface IDashboardService
{
    /// <summary>
    /// Calcula los indicadores clave, afluencia por turno, demanda por carrera, Top 5 de libros
    /// y distribución por género desde PostgreSQL para el periodo indicado.
    /// </summary>
    Task<(DashboardSummaryDto? Summary, string? ErrorMessage)> GetSummaryAsync(
        string? period,
        CancellationToken cancellationToken = default);
}

/// <summary>
/// Servicio de solo lectura que consulta Book, Visit, Loan y Major en PostgreSQL
/// para alimentar los indicadores del Dashboard General.
/// </summary>
public sealed class DashboardService(TecNMDbContext db, ILoginUserDirectory userDirectory) : IDashboardService
{
    private static readonly string[] CareerColors =
    [
        "#1b396a",
        "#1b396a",
        "#1b396a",
        "#1b396a",
        "#435e91",
        "#435e91",
        "#c5a059"
    ];

    public async Task<(DashboardSummaryDto? Summary, string? ErrorMessage)> GetSummaryAsync(
        string? period,
        CancellationToken cancellationToken = default)
    {
        var normalizedPeriod = NormalizePeriod(period);
        if (normalizedPeriod is null)
        {
            return (null, "Periodo inválido. Valores permitidos: Hoy, Semanal, Mensual o Ciclo.");
        }

        var localNow = GetCampusLocalNowUnspecified();
        var (visitStart, visitEndExclusive, loanStart, loanEndExclusive, visitsLabel) =
            ResolvePeriodBounds(normalizedPeriod, localNow);

        // 1. KPI: Total Acervo (ejemplares activos)
        var totalAcervo = await db.Books
            .AsNoTracking()
            .CountAsync(cancellationToken);

        // 2. KPI: Préstamos activos actuales (returnDate IS NULL)
        var activeLoans = await db.Loans
            .AsNoTracking()
            .CountAsync(l => l.ReturnDate == null, cancellationToken);

        // 3. Visitas del periodo
        var visitsQuery = db.Visits
            .AsNoTracking()
            .AsQueryable();

        if (visitStart.HasValue)
        {
            visitsQuery = visitsQuery.Where(v => v.EntryDate >= visitStart.Value);
        }

        if (visitEndExclusive.HasValue)
        {
            visitsQuery = visitsQuery.Where(v => v.EntryDate < visitEndExclusive.Value);
        }

        var visits = await visitsQuery
            .Select(v => new
            {
                v.EntryDate,
                v.Shift,
                v.Gender,
                v.MajorId
            })
            .ToListAsync(cancellationToken);

        // 4. Préstamos del periodo (para tasa de devolución, demanda por carrera y Top 5)
        var loansQuery = db.Loans
            .AsNoTracking()
            .Include(l => l.Book)
            .AsQueryable();

        if (loanStart.HasValue)
        {
            loansQuery = loansQuery.Where(l => l.StartDate >= loanStart.Value);
        }

        if (loanEndExclusive.HasValue)
        {
            loansQuery = loansQuery.Where(l => l.StartDate < loanEndExclusive.Value);
        }

        var loans = await loansQuery
            .Select(l => new
            {
                l.ReturnDate,
                l.ExternalUserId,
                BookTitle = l.Book != null ? l.Book.Title : "Título sin especificar",
                BookAuthor = l.Book != null ? l.Book.Author : null,
                BookDewey = l.Book != null ? l.Book.Dewey : null
            })
            .ToListAsync(cancellationToken);

        // 5. Tasa de devolución
        var totalLoansInPeriod = loans.Count;
        var returnedLoansInPeriod = loans.Count(l => l.ReturnDate.HasValue);
        var (returnRate, returnBadge) = ComputeReturnMetrics(totalLoansInPeriod, returnedLoansInPeriod);

        // 6. Distribución por género (sobre visitas del periodo)
        var menCount = visits.Count(v => v.Gender.Equals("Masculino", StringComparison.OrdinalIgnoreCase));
        var womenCount = visits.Count(v => v.Gender.Equals("Femenino", StringComparison.OrdinalIgnoreCase));

        // 7. Afluencia semanal por turno + pico de concurrencia
        var (weeklyBars, peakText) = BuildWeeklyAttendance(visits.Select(v => (v.EntryDate, v.Shift)).ToList());

        // 8. Préstamos y consulta por carrera (catálogo oficial Major)
        var majors = await db.Majors
            .AsNoTracking()
            .OrderBy(m => m.Id)
            .Select(m => new { m.Id, m.Name })
            .ToListAsync(cancellationToken);

        var visitsByMajorId = visits
            .Where(v => v.MajorId.HasValue)
            .GroupBy(v => v.MajorId!.Value)
            .ToDictionary(g => g.Key, g => g.Count());

        var careerByUser = new Dictionary<Guid, string>();
        foreach (var userId in loans.Select(l => l.ExternalUserId).Where(id => id != Guid.Empty).Distinct())
        {
            var user = await userDirectory.GetByIdAsync(userId, cancellationToken);
            if (!string.IsNullOrWhiteSpace(user?.CareerName))
            {
                careerByUser[userId] = user!.CareerName!;
            }
        }

        var loansByMajorId = new Dictionary<int, int>();
        foreach (var loan in loans)
        {
            var careerName = careerByUser.GetValueOrDefault(loan.ExternalUserId);
            var matchedMajorId = MatchMajorId(careerName, majors.Select(m => (m.Id, m.Name)));
            if (matchedMajorId.HasValue)
            {
                loansByMajorId[matchedMajorId.Value] = loansByMajorId.GetValueOrDefault(matchedMajorId.Value) + 1;
            }
        }

        var rawCareers = majors
            .Select(m =>
            {
                var careerLoans = loansByMajorId.GetValueOrDefault(m.Id);
                var careerVisits = visitsByMajorId.GetValueOrDefault(m.Id);
                return new
                {
                    m.Name,
                    Loans = careerLoans,
                    Visits = careerVisits,
                    Total = careerLoans + careerVisits
                };
            })
            .OrderByDescending(c => c.Total)
            .ThenByDescending(c => c.Loans)
            .ThenBy(c => c.Name)
            .ToList();

        var grandCareerTotal = rawCareers.Sum(c => c.Total);
        var careers = rawCareers
            .Select((c, index) =>
            {
                var pct = grandCareerTotal > 0
                    ? (int)Math.Round((double)c.Total * 100.0 / grandCareerTotal, MidpointRounding.AwayFromZero)
                    : 0;
                var color = CareerColors[Math.Min(index, CareerColors.Length - 1)];
                return new CareerUsageDto(c.Name, pct, c.Loans, c.Visits, color);
            })
            .ToList();

        // 9. Top 5 libros más solicitados
        var topBooks = loans
            .GroupBy(l => new
            {
                Title = l.BookTitle.Trim(),
                Author = string.IsNullOrWhiteSpace(l.BookAuthor) ? "Autor institucional" : l.BookAuthor.Trim(),
                Dewey = string.IsNullOrWhiteSpace(l.BookDewey) ? "S/C" : l.BookDewey.Trim()
            })
            .Select(g => new
            {
                g.Key.Title,
                g.Key.Author,
                g.Key.Dewey,
                Count = g.Count()
            })
            .OrderByDescending(x => x.Count)
            .ThenBy(x => x.Title)
            .Take(5)
            .Select((x, idx) => new TopBookDto(idx + 1, x.Title, x.Author, x.Count, x.Dewey))
            .ToList();

        var summary = new DashboardSummaryDto(
            normalizedPeriod,
            visitsLabel,
            totalAcervo,
            visits.Count,
            activeLoans,
            returnRate,
            returnBadge,
            peakText,
            menCount,
            womenCount,
            weeklyBars,
            careers,
            topBooks
        );

        return (summary, null);
    }

    private static (IReadOnlyList<WeeklyAttendanceDayDto> Bars, string PeakText) BuildWeeklyAttendance(
        IReadOnlyList<(DateTime EntryDate, string Shift)> visits)
    {
        var dayDefs = new (DayOfWeek Day, string ShortLabel, string FullLabel)[]
        {
            (DayOfWeek.Monday, "Lun", "Lunes"),
            (DayOfWeek.Tuesday, "Mar", "Martes"),
            (DayOfWeek.Wednesday, "Mié", "Miércoles"),
            (DayOfWeek.Thursday, "Jue", "Jueves"),
            (DayOfWeek.Friday, "Vie", "Viernes"),
            (DayOfWeek.Saturday, "Sáb", "Sábado"),
            (DayOfWeek.Sunday, "Dom", "Domingo")
        };

        var counts = dayDefs.Select(d =>
        {
            var dayVisits = visits.Where(v => v.EntryDate.DayOfWeek == d.Day).ToList();
            var morning = dayVisits.Count(v => v.Shift.Equals("Matutino", StringComparison.OrdinalIgnoreCase));
            var afternoon = dayVisits.Count(v => v.Shift.Equals("Vespertino", StringComparison.OrdinalIgnoreCase));
            var topHour = dayVisits
                .GroupBy(v => v.EntryDate.Hour)
                .OrderByDescending(g => g.Count())
                .ThenBy(g => g.Key)
                .Select(g => (int?)g.Key)
                .FirstOrDefault();

            return new
            {
                d.Day,
                d.ShortLabel,
                d.FullLabel,
                Morning = morning,
                Afternoon = afternoon,
                Total = morning + afternoon,
                TopHour = topHour
            };
        }).ToList();

        // Mostrar Lun–Vie siempre, e incluir Sáb/Dom si tienen visitas registradas
        var visibleDays = counts
            .Where(d => d.Day is >= DayOfWeek.Monday and <= DayOfWeek.Friday || d.Total > 0)
            .ToList();

        var maxTotal = visibleDays.Max(d => d.Total);
        var peakDay = maxTotal > 0 ? visibleDays.First(d => d.Total == maxTotal) : null;

        var bars = visibleDays
            .Select(d =>
            {
                var isPeak = peakDay is not null && d.Day == peakDay.Day;
                var label = isPeak ? $"{d.ShortLabel} (Pico)" : d.ShortLabel;
                return new WeeklyAttendanceDayDto(label, d.Morning, d.Afternoon, isPeak);
            })
            .ToList();

        var peakText = peakDay is null
            ? "Sin visitas registradas en el periodo"
            : peakDay.TopHour.HasValue
                ? $"{peakDay.FullLabel} {peakDay.TopHour.Value:00}:00 hrs ({peakDay.Total} {(peakDay.Total == 1 ? "visita" : "visitas")})"
                : $"{peakDay.FullLabel} ({peakDay.Total} {(peakDay.Total == 1 ? "visita" : "visitas")})";

        return (bars, peakText);
    }

    private static (string Rate, string Badge) ComputeReturnMetrics(int totalLoans, int returnedLoans)
    {
        if (totalLoans == 0)
        {
            return ("N/A", "Sin préstamos");
        }

        var pct = Math.Round((double)returnedLoans * 100.0 / totalLoans, 1, MidpointRounding.AwayFromZero);
        var rate = $"{pct.ToString("0.0", CultureInfo.InvariantCulture)}%";
        var badge = pct switch
        {
            >= 90.0 => "Óptimo",
            >= 75.0 => "Bueno",
            >= 50.0 => "Regular",
            _ => "En curso"
        };

        return (rate, badge);
    }

    private static int? MatchMajorId(string? rawMajor, IEnumerable<(int Id, string Name)> majors)
    {
        if (string.IsNullOrWhiteSpace(rawMajor))
        {
            return null;
        }

        var cleanRaw = NormalizeText(rawMajor);
        foreach (var major in majors)
        {
            var cleanMajor = NormalizeText(major.Name);
            var coreKeyword = cleanMajor
                .Replace("ing.", string.Empty, StringComparison.Ordinal)
                .Replace("ingenieria", string.Empty, StringComparison.Ordinal)
                .Replace("en ", string.Empty, StringComparison.Ordinal)
                .Trim();

            if (!string.IsNullOrEmpty(coreKeyword) && cleanRaw.Contains(coreKeyword, StringComparison.Ordinal))
            {
                return major.Id;
            }
        }

        // Alias institucional: Sistemas Computacionales se agrupa en Ing. Informática si existe en catálogo
        if (cleanRaw.Contains("sistemas", StringComparison.Ordinal))
        {
            var info = majors.FirstOrDefault(m => NormalizeText(m.Name).Contains("informatica", StringComparison.Ordinal));
            if (info.Id > 0) return info.Id;
        }

        return null;
    }

    private static string NormalizeText(string input)
    {
        var normalized = input.Trim().ToLowerInvariant().Normalize(NormalizationForm.FormD);
        var sb = new StringBuilder(normalized.Length);
        foreach (var ch in normalized)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(ch) != UnicodeCategory.NonSpacingMark)
            {
                sb.Append(ch);
            }
        }

        return sb.ToString().Normalize(NormalizationForm.FormC);
    }

    private static string? NormalizePeriod(string? period)
    {
        if (string.IsNullOrWhiteSpace(period)) return "Ciclo";
        var trimmed = period.Trim();
        if (trimmed.Equals("Hoy", StringComparison.OrdinalIgnoreCase)) return "Hoy";
        if (trimmed.Equals("Semanal", StringComparison.OrdinalIgnoreCase)) return "Semanal";
        if (trimmed.Equals("Mensual", StringComparison.OrdinalIgnoreCase)) return "Mensual";
        if (trimmed.Equals("Ciclo", StringComparison.OrdinalIgnoreCase)) return "Ciclo";
        return null;
    }

    private static (
        DateTime? VisitStart,
        DateTime? VisitEndExclusive,
        DateOnly? LoanStart,
        DateOnly? LoanEndExclusive,
        string VisitsLabel)
        ResolvePeriodBounds(string period, DateTime localNow)
    {
        var today = DateOnly.FromDateTime(localNow);

        return period switch
        {
            "Hoy" => (
                today.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                today.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                today,
                today.AddDays(1),
                "Visitas de Hoy"
            ),
            "Semanal" => (
                today.AddDays(-6).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                today.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                today.AddDays(-6),
                today.AddDays(1),
                "Visitas de la Semana"
            ),
            "Mensual" => (
                new DateOnly(today.Year, today.Month, 1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                new DateOnly(today.Year, today.Month, 1).AddMonths(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
                new DateOnly(today.Year, today.Month, 1),
                new DateOnly(today.Year, today.Month, 1).AddMonths(1),
                "Visitas del Mes"
            ),
            _ => (
                null,
                null,
                null,
                null,
                "Visitas del Ciclo"
            )
        };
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
}
