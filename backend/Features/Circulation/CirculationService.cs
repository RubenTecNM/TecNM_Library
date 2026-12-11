using System.Globalization;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Auth;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Circulation;

public interface ICirculationService
{
    Task<StudentDataDto?> LookupBorrowerAsync(string query);
    Task<CirculationSummaryDto> GetCirculationSummaryAsync(string? tipoUsuario = null, string? carrera = null);
    Task<IReadOnlyList<CirculationLoanDto>> SearchActiveLoansAsync(string search, string? tipoUsuario = null, string? carrera = null);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsConflict)> CreateLoanAsync(CreateLoanRequest req);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> ReturnLoanAsync(int loanId, bool isDamaged = false);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> RenewLoanAsync(int loanId);
}

public sealed class CirculationService(TecNMDbContext db, ILoginUserDirectory userDirectory) : ICirculationService
{
    /// <summary>
    /// Plazo oficial de préstamo y renovación: 3 días hábiles (lunes a viernes).
    /// </summary>
    private const int StandardLoanBusinessDays = 3;
    private const int RenewalAdditionalBusinessDays = 3;
    private const int MaxActiveLoansPerBorrower = 3;
    private const int AvailableBookStatusId = 1;
    private const int BorrowedBookStatusId = 2;
    private const int RepairBookStatusId = 3;

    /// <summary>
    /// Suma días hábiles (lunes a viernes), ignorando sábados y domingos.
    /// </summary>
    public static DateOnly AddBusinessDays(DateOnly startDate, int businessDays)
    {
        var current = startDate;
        var added = 0;
        while (added < businessDays)
        {
            current = current.AddDays(1);
            if (current.DayOfWeek is not (DayOfWeek.Saturday or DayOfWeek.Sunday))
            {
                added++;
            }
        }

        return current;
    }

    /// <summary>
    /// Cuenta los días hábiles (lunes a viernes) que quedan desde hoy
    /// (excluido) hasta el vencimiento (incluido). La etiqueta de estatus
    /// usa este conteo: el plazo es de 3 días hábiles aunque el calendario
    /// sume un fin de semana intermedio.
    /// </summary>
    public static int CountRemainingBusinessDays(DateOnly today, DateOnly dueDate)
    {
        var remaining = 0;
        var current = today;
        while (current < dueDate)
        {
            current = current.AddDays(1);
            if (current.DayOfWeek is not (DayOfWeek.Saturday or DayOfWeek.Sunday))
            {
                remaining++;
            }
        }

        return remaining;
    }

    /// <summary>
    /// Fecha actual en la zona horaria de la biblioteca (America/Monterrey).
    /// Usar UTC aquí adelantaba el "hoy" 6 horas: después de las 18:00 locales
    /// el préstamo ya se contaba como de un día hábil después.
    /// </summary>
    public static DateOnly TodayInLibrary()
    {
        try
        {
            var libraryTimeZone = TimeZoneInfo.FindSystemTimeZoneById("America/Monterrey");
            return DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, libraryTimeZone));
        }
        catch (TimeZoneNotFoundException)
        {
            return DateOnly.FromDateTime(DateTime.Now);
        }
        catch (InvalidTimeZoneException)
        {
            return DateOnly.FromDateTime(DateTime.Now);
        }
    }

    private async Task<string> GenerateNextLoanFolioAsync(int year)
    {
        var prefix = $"PR-{year}-";
        var yearFolios = await db.Loans
            .IgnoreQueryFilters()
            .Where(l => l.LoanFolio != null && l.LoanFolio.StartsWith(prefix))
            .Select(l => l.LoanFolio!)
            .ToListAsync();

        var maxConsecutive = 0;
        foreach (var folio in yearFolios)
        {
            var suffix = folio[prefix.Length..];
            if (int.TryParse(suffix, NumberStyles.Integer, CultureInfo.InvariantCulture, out var num)
                && num > maxConsecutive)
            {
                maxConsecutive = num;
            }
        }

        return $"{prefix}{(maxConsecutive + 1):D4}";
    }

    public async Task<StudentDataDto?> LookupBorrowerAsync(string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return null;
        }

        var user = await ResolveUserAsync(query.Trim());
        if (user is null)
        {
            return null;
        }

        var activeLoansCount = await db.Loans
            .CountAsync(l => l.ExternalUserId == user.Id && l.ReturnDate == null);

        return BuildStudentData(user, activeLoansCount);
    }

    public async Task<IReadOnlyList<CirculationLoanDto>> SearchActiveLoansAsync(
        string search,
        string? tipoUsuario = null,
        string? carrera = null)
    {
        var today = TodayInLibrary();
        var normalizedSearch = BookService.NormalizeSearchText(search);
        var cleanSearch = search.Trim();

        var activeLoans = await db.Loans
            .Include(l => l.Book)
                .ThenInclude(b => b!.Shelf)
            .AsNoTracking()
            .Where(l => l.ReturnDate == null)
            .OrderByDescending(l => l.StartDate)
            .ThenByDescending(l => l.Id)
            .ToListAsync();

        var users = await BuildUserMapAsync(activeLoans.Select(l => l.ExternalUserId));

        if (!string.IsNullOrWhiteSpace(tipoUsuario))
        {
            var normalizedTipo = BookService.NormalizeSearchText(tipoUsuario);
            activeLoans = activeLoans
                .Where(l => BookService.NormalizeSearchText(ResolveBorrowerType(users, l.ExternalUserId)) == normalizedTipo)
                .ToList();
        }

        if (!string.IsNullOrWhiteSpace(carrera))
        {
            var normalizedCarrera = BookService.NormalizeSearchText(carrera);
            activeLoans = activeLoans
                .Where(l =>
                {
                    var major = ResolveMajor(users, l.ExternalUserId);
                    var normMajor = BookService.NormalizeSearchText(major);
                    var key = ResolveCareerKey(major);
                    return normMajor.Contains(normalizedCarrera, StringComparison.Ordinal)
                        || key.Equals(normalizedCarrera, StringComparison.OrdinalIgnoreCase);
                })
                .ToList();
        }

        var matched = activeLoans
            .Where(l =>
            {
                var user = GetUser(users, l.ExternalUserId);
                var loanFolio = l.LoanFolio ?? string.Empty;
                var bookFolio = BookService.NormalizeFolio(l.Book?.Folio);
                var name = BookService.NormalizeSearchText(user?.FullName);
                var enrollment = user?.Enrollment ?? string.Empty;
                var email = user?.Email ?? string.Empty;
                var externalId = l.ExternalUserId.ToString();

                return loanFolio.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || bookFolio.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || enrollment.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || email.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || externalId.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || name.Contains(normalizedSearch, StringComparison.Ordinal);
            })
            .Select(l => MapLoanToDto(l, GetUser(users, l.ExternalUserId), today))
            .ToList();

        return matched;
    }

    public async Task<CirculationSummaryDto> GetCirculationSummaryAsync(
        string? tipoUsuario = null,
        string? carrera = null)
    {
        var today = TodayInLibrary();
        var loans = await db.Loans
            .Include(l => l.Book)
                .ThenInclude(b => b!.Shelf)
            .AsNoTracking()
            .OrderByDescending(l => l.StartDate)
            .ThenByDescending(l => l.Id)
            .ToListAsync();

        var users = await BuildUserMapAsync(loans.Select(l => l.ExternalUserId));

        if (!string.IsNullOrWhiteSpace(tipoUsuario))
        {
            var normalizedTipo = BookService.NormalizeSearchText(tipoUsuario);
            loans = loans
                .Where(l => BookService.NormalizeSearchText(ResolveBorrowerType(users, l.ExternalUserId)) == normalizedTipo)
                .ToList();
        }

        if (!string.IsNullOrWhiteSpace(carrera))
        {
            var normalizedCarrera = BookService.NormalizeSearchText(carrera);
            loans = loans
                .Where(l =>
                {
                    var major = ResolveMajor(users, l.ExternalUserId);
                    var normMajor = BookService.NormalizeSearchText(major);
                    var key = ResolveCareerKey(major);
                    return normMajor.Contains(normalizedCarrera, StringComparison.Ordinal)
                        || key.Equals(normalizedCarrera, StringComparison.OrdinalIgnoreCase);
                })
                .ToList();
        }

        var mappedLoans = loans.Select(l => MapLoanToDto(l, GetUser(users, l.ExternalUserId), today)).ToList();

        var blockedStudents = mappedLoans
            .Where(l => l.HasEnrollmentBlock)
            .Select(l => new BlockedStudentAlertDto(
                LoanId: l.Id,
                ExternalUserId: l.ExternalUserId,
                StudentName: l.StudentName,
                ControlNumber: l.ControlNumber,
                CareerLabel: l.CareerLabel,
                Folio: l.Folio,
                BookTitle: l.BookTitle,
                DueDate: l.DueDate,
                DaysOverdue: l.DaysOverdue,
                BlockReason: l.EnrollmentBlockReason ?? (l.BorrowerType == "Alumno"
                    ? "Bloqueo de inscripción activo por ejemplar vencido pendiente de entrega."
                    : "Bloqueo de préstamos activo por ejemplar vencido pendiente de entrega.")
            ))
            .ToList();

        var todayReturns = loans
            .Where(l => l.ReturnDate.HasValue && l.ReturnDate.Value == today)
            .OrderByDescending(l => l.DateUpdate ?? l.DateCreate)
            .Select(l =>
            {
                var user = GetUser(users, l.ExternalUserId);
                var wasOverdueWhenReturned = l.ReturnDate!.Value > l.DueDate;
                var control = user?.Enrollment ?? user?.Email ?? "S/N";
                var timeStamp = (l.DateUpdate ?? l.DateCreate).ToLocalTime();
                return new TodayReturnDto(
                    Id: l.Id,
                    Folio: BookService.NormalizeFolio(l.Book?.Folio),
                    BookTitle: l.Book?.Title ?? "Ejemplar bibliográfico",
                    Time: timeStamp.ToString("HH:mm 'hrs'", CultureInfo.InvariantCulture),
                    StudentInfo: $"{user?.FullName ?? "Usuario"} (No. {control})",
                    Detail: wasOverdueWhenReturned
                        ? (user?.IsStudent == true
                            ? "Entregado con retraso • Bloqueo de inscripción liberado"
                            : "Entregado con retraso • Bloqueo de préstamos liberado")
                        : (user?.IsStudent == true
                            ? "En buen estado • Sin bloqueo de inscripción"
                            : "En buen estado • Sin bloqueo de préstamos"),
                    WasBlocked: wasOverdueWhenReturned
                );
            })
            .ToList();

        var activeLoansCount = mappedLoans.Count(l => l.State != "devuelto");
        var scheduledTodayCount = mappedLoans.Count(l => l.IsDueToday);
        var overdueCount = mappedLoans.Count(l => l.IsOverdue);
        var historyCount = mappedLoans.Count(l => l.State == "devuelto");

        return new CirculationSummaryDto(
            ActiveLoans: activeLoansCount,
            ScheduledToday: scheduledTodayCount,
            OverdueLoans: overdueCount,
            BlockedStudentsCount: blockedStudents.Count,
            WebRenewals: mappedLoans.Count(l => l.State == "en_tiempo"),
            ReceivedToday: todayReturns.Count,
            HistoryCount: historyCount,
            Loans: mappedLoans,
            BlockedStudents: blockedStudents,
            TodayReturns: todayReturns
        );
    }

    public async Task<(CirculationLoanDto? Loan, string? Error, bool IsConflict)> CreateLoanAsync(CreateLoanRequest req)
    {
        var cleanFolio = BookService.NormalizeFolio(req.Folio);
        if (string.IsNullOrWhiteSpace(cleanFolio) || string.IsNullOrWhiteSpace(req.ControlNumber))
        {
            return (null, "Folio del libro y Número de Control (matrícula) son obligatorios.", false);
        }

        var control = req.ControlNumber.Trim();
        var now = DateTime.UtcNow;
        var today = TodayInLibrary();

        var user = await ResolveUserAsync(control);
        if (user is null)
        {
            return (null, "El número de control no corresponde a ningún usuario registrado en LoginControl.", false);
        }

        var activeLoansCount = await db.Loans
            .CountAsync(l => l.ExternalUserId == user.Id && l.ReturnDate == null);

        if (activeLoansCount >= MaxActiveLoansPerBorrower)
        {
            return (null, "Límite de 3 préstamos alcanzado", false);
        }

        var hasOverdueLoan = await db.Loans
            .AnyAsync(l => l.ExternalUserId == user.Id && l.ReturnDate == null && l.DueDate < today);

        if (hasOverdueLoan)
        {
            var blockTitle = user.IsStudent ? "BLOQUEO DE INSCRIPCIÓN ACTIVO" : "BLOQUEO DE PRÉSTAMOS ACTIVO";
            return (null, $"{blockTitle}: El solicitante {user.FullName} ({control}) tiene un ejemplar vencido pendiente de entrega. Debe devolverlo para liberar su bloqueo.", true);
        }

        // Buscar el libro en el catálogo oficial de Inventario por folio
        var book = await db.Books
            .Include(b => b.Status)
            .FirstOrDefaultAsync(b => b.Folio == cleanFolio || b.Folio == "#" + cleanFolio);

        if (book is null)
        {
            return (null, $"El folio '{cleanFolio}' no existe en el Inventario. Primero registre el ejemplar en el módulo de Inventario antes de prestarlo.", false);
        }

        var activeLoanOnBook = await db.Loans
            .AnyAsync(l => l.BookId == book.Id && l.ReturnDate == null);

        if (activeLoanOnBook || book.StatusId == 2)
        {
            return (null, $"El ejemplar '{book.Title}' (Folio {cleanFolio}) ya se encuentra en un préstamo activo.", true);
        }

        if (book.StatusId != 1)
        {
            var currentStatusName = book.Status?.Name ?? book.StatusId switch
            {
                3 => "En reparación",
                4 => "En proceso de baja",
                5 => "En catálogo",
                _ => "No disponible"
            };
            return (null, $"El ejemplar '{book.Title}' (Folio {cleanFolio}) tiene estatus '{currentStatusName}' en Inventario y no puede prestarse hasta que su estado sea 'Disponible'.", true);
        }

        book.StatusId = BorrowedBookStatusId; // Prestado
        book.DateUpdate = now;

        // Folio anual consecutivo PR-{AÑO}-{0001} y plazo de 3 días hábiles (lunes a viernes)
        var loanFolio = await GenerateNextLoanFolioAsync(today.Year);
        var loan = new Loan
        {
            LoanFolio = loanFolio,
            BookId = book.Id,
            ExternalUserId = user.Id,
            StartDate = today,
            DueDate = AddBusinessDays(today, StandardLoanBusinessDays),
            ReturnDate = null,
            Responsible = "Lic. Martha Elena Vázquez Torres",
            DateCreate = now,
            IdStatus = true
        };

        db.Loans.Add(loan);
        await db.SaveChangesAsync();

        var createdLoan = await db.Loans
            .Include(l => l.Book)
                .ThenInclude(b => b!.Shelf)
            .AsNoTracking()
            .FirstAsync(l => l.Id == loan.Id);

        return (MapLoanToDto(createdLoan, user, today), null, false);
    }

    public async Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> ReturnLoanAsync(int loanId, bool isDamaged = false)
    {
        var loan = await db.Loans
            .Include(l => l.Book)
                .ThenInclude(b => b!.Shelf)
            .FirstOrDefaultAsync(l => l.Id == loanId);

        if (loan is null)
        {
            return (null, "Préstamo no encontrado.", true);
        }

        if (loan.ReturnDate.HasValue)
        {
            return (null, "Este préstamo ya fue devuelto anteriormente.", false);
        }

        var now = DateTime.UtcNow;
        var today = TodayInLibrary();
        loan.ReturnDate = today;
        loan.DateUpdate = now;

        if (loan.Book is not null)
        {
            loan.Book.StatusId = isDamaged ? RepairBookStatusId : AvailableBookStatusId;
            loan.Book.DateUpdate = now;
        }

        await db.SaveChangesAsync();
        var user = await userDirectory.GetByIdAsync(loan.ExternalUserId);
        return (MapLoanToDto(loan, user, today), null, false);
    }

    public async Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> RenewLoanAsync(int loanId)
    {
        var loan = await db.Loans
            .Include(l => l.Book)
                .ThenInclude(b => b!.Shelf)
            .FirstOrDefaultAsync(l => l.Id == loanId);

        if (loan is null)
        {
            return (null, "Préstamo no encontrado.", true);
        }

        if (loan.ReturnDate.HasValue)
        {
            return (null, "No se puede renovar un préstamo que ya fue devuelto.", false);
        }

        var now = DateTime.UtcNow;
        var today = TodayInLibrary();
        // Si ya estaba vencido o por vencer, al renovar se añaden otros 3 días hábiles al plazo de entrega
        var baseDate = loan.DueDate < today ? today : loan.DueDate;
        loan.DueDate = AddBusinessDays(baseDate, RenewalAdditionalBusinessDays);
        loan.DateUpdate = now;

        await db.SaveChangesAsync();
        var user = await userDirectory.GetByIdAsync(loan.ExternalUserId);
        return (MapLoanToDto(loan, user, today), null, false);
    }

    private async Task<LoginControlUser?> ResolveUserAsync(string query)
    {
        var clean = query.Trim();
        if (clean.Length == 0)
        {
            return null;
        }

        if (clean.Contains('@'))
        {
            return await userDirectory.GetByEmailAsync(clean);
        }

        var byEnrollment = await userDirectory.GetByEnrollmentAsync(clean);
        if (byEnrollment is not null)
        {
            return byEnrollment;
        }

        // La API de LoginControl solo permite nombre completo exacto (concatenado, sin espacios y en minúsculas).
        var normalizedName = string.Concat(clean.Where(c => !char.IsWhiteSpace(c))).ToLowerInvariant();
        var search = await userDirectory.SearchAsync(fullName: normalizedName);
        return search.Count > 0 ? search[0] : null;
    }

    private async Task<Dictionary<Guid, LoginControlUser>> BuildUserMapAsync(IEnumerable<Guid> ids)
    {
        var map = new Dictionary<Guid, LoginControlUser>();
        var distinct = ids.Where(id => id != Guid.Empty).Distinct().ToList();
        foreach (var id in distinct)
        {
            var user = await userDirectory.GetByIdAsync(id);
            if (user is not null)
            {
                map[id] = user;
            }
        }

        return map;
    }

    private static LoginControlUser? GetUser(IReadOnlyDictionary<Guid, LoginControlUser> map, Guid id) =>
        map.TryGetValue(id, out var user) ? user : null;

    private static string ResolveBorrowerType(IReadOnlyDictionary<Guid, LoginControlUser> map, Guid id)
    {
        var user = GetUser(map, id);
        return user is null ? "Otro" : user.IsStudent ? "Alumno" : "Personal";
    }

    private static string ResolveMajor(IReadOnlyDictionary<Guid, LoginControlUser> map, Guid id) =>
        GetUser(map, id)?.CareerName ?? string.Empty;

    private static StudentDataDto BuildStudentData(LoginControlUser user, int activeLoansCount) => new(
        Matricula: user.Enrollment ?? user.Email ?? user.Id.ToString(),
        Nombre: user.FullName,
        Carrera: user.CareerName ?? "N/A",
        Semestre: FormatSemester(user.Semester),
        Tipo: user.IsStudent ? "Alumno" : "Personal",
        Correo: user.Email ?? string.Empty,
        Turno: CalculateShift(DateTime.Now),
        PrestamosActivos: activeLoansCount,
        AreaDepartamento: "N/A"
    );

    private static string? FormatSemester(int? semester) => semester switch
    {
        null => null,
        1 => "1er semestre",
        2 => "2do semestre",
        3 => "3er semestre",
        4 => "4to semestre",
        5 => "5to semestre",
        6 => "6to semestre",
        7 => "7mo semestre",
        8 => "8vo semestre",
        9 => "9no semestre",
        10 => "10mo semestre",
        11 => "11vo semestre",
        12 => "12vo semestre",
        _ => $"{semester} semestre"
    };

    private static string CalculateShift(DateTime localNow) =>
        localNow.Hour is >= 7 and <= 14 ? "Matutino" : "Vespertino";

    private static CirculationLoanDto MapLoanToDto(Loan loan, LoginControlUser? user, DateOnly today)
    {
        var folio = BookService.NormalizeFolio(loan.Book?.Folio);
        var bookTitle = loan.Book?.Title ?? "Ejemplar bibliográfico";
        var bookSubtitle = !string.IsNullOrWhiteSpace(loan.Book?.Author)
            ? $"{loan.Book!.Author} • {loan.Book.Note ?? "Acervo TecNM"}"
            : loan.Book?.Note ?? "Acervo TecNM Monclova";

        var borrowerName = user?.FullName ?? "Usuario no disponible";
        var controlNumber = user?.Enrollment ?? user?.Email ?? loan.ExternalUserId.ToString();
        var borrowerType = user is null ? "Otro" : user.IsStudent ? "Alumno" : "Personal";
        var major = user?.CareerName ?? "N/A";
        var careerKey = ResolveCareerKey(major);

        var isReturned = loan.ReturnDate.HasValue;
        var isOverdue = !isReturned && loan.DueDate < today;
        var isDueToday = !isReturned && !isOverdue && loan.DueDate == today;
        var daysOverdue = isOverdue ? Math.Max(1, today.DayNumber - loan.DueDate.DayNumber) : 0;

        string state;
        string statusText;
        string? returnStatus = null;
        bool hasEnrollmentBlock = false;
        string? enrollmentBlockReason = null;

        if (isReturned)
        {
            var actualReturnDate = loan.ReturnDate!.Value;
            var isLateReturn = actualReturnDate > loan.DueDate;
            var delayDays = isLateReturn ? actualReturnDate.DayNumber - loan.DueDate.DayNumber : 0;

            state = "devuelto";
            daysOverdue = delayDays;
            returnStatus = isLateReturn
                ? $"Con Retraso ({delayDays} {(delayDays == 1 ? "día" : "días")})"
                : "A Tiempo";
            statusText = returnStatus;
        }
        else if (isOverdue)
        {
            state = "vencido";
            hasEnrollmentBlock = true;
            // Al alumno se le bloquea la inscripción; al personal (docente/
            // administrativo) solo se le bloquean nuevos préstamos.
            var blockLabel = borrowerType == "Alumno" ? "Bloqueo de Inscripción" : "Bloqueo de Préstamos";
            statusText = $"Vencido (-{daysOverdue} {(daysOverdue == 1 ? "día" : "días")}) • {blockLabel}";
            enrollmentBlockReason = borrowerType == "Alumno"
                ? $"Bloqueo de inscripción activo por retraso de {daysOverdue} {(daysOverdue == 1 ? "día" : "días")} en entrega del folio {folio}."
                : $"Bloqueo de préstamos activo por retraso de {daysOverdue} {(daysOverdue == 1 ? "día" : "días")} en entrega del folio {folio}.";
        }
        else if (isDueToday)
        {
            state = "vence_hoy";
            statusText = "Vence Hoy (Plazo 3 días hábiles)";
        }
        else
        {
            state = "en_tiempo";
            var remaining = Math.Max(1, CountRemainingBusinessDays(today, loan.DueDate));
            statusText = $"En tiempo ({remaining} {(remaining == 1 ? "día hábil" : "días hábiles")})";
        }

        var careerDisplay = hasEnrollmentBlock
            ? $"{major} • {(borrowerType == "Alumno" ? "BLOQUEO DE INSCRIPCIÓN" : "BLOQUEO DE PRÉSTAMOS")}"
            : major;

        return new CirculationLoanDto(
            Id: loan.Id,
            Folio: folio,
            BookId: loan.BookId,
            BookTitle: bookTitle,
            BookFullTitle: bookTitle,
            BookSubtitle: bookSubtitle,
            ExternalUserId: loan.ExternalUserId,
            StudentName: borrowerName,
            ControlNumber: controlNumber,
            BorrowerType: borrowerType,
            CareerKey: careerKey,
            CareerLabel: careerDisplay,
            LoanDate: FormatSpanishDate(loan.StartDate),
            DueDate: isDueToday ? $"{FormatSpanishDate(loan.DueDate)} (Hoy)" : FormatSpanishDate(loan.DueDate),
            ReturnDate: loan.ReturnDate.HasValue ? FormatSpanishDate(loan.ReturnDate.Value) : null,
            State: state,
            StatusText: statusText,
            IsOverdue: isOverdue,
            IsDueToday: isDueToday,
            HasEnrollmentBlock: hasEnrollmentBlock,
            EnrollmentBlockReason: enrollmentBlockReason,
            DaysOverdue: daysOverdue,
            LoanFolio: loan.LoanFolio ?? string.Empty,
            ReturnStatus: returnStatus,
            BookStatusId: loan.Book?.StatusId ?? 0,
            ShelfName: loan.Book?.Shelf?.Name,
            Dewey: loan.Book?.Dewey,
            Cutter: loan.Book?.Cutter
        );
    }

    private static string ResolveCareerKey(string major)
    {
        var norm = BookService.NormalizeSearchText(major);
        if (norm.Contains("industrial")) return "industrial";
        if (norm.Contains("mecatronica")) return "mecatronica";
        if (norm.Contains("mecanica")) return "mecanica";
        if (norm.Contains("gestion")) return "gestion";
        if (norm.Contains("renovable") || norm.Contains("energia")) return "energias";
        if (norm.Contains("electronica")) return "electronica";
        if (norm.Contains("informatica") || norm.Contains("sistemas") || norm.Contains("ing_inf")) return "sistemas";
        return string.Empty;
    }

    private static string FormatSpanishDate(DateOnly date)
    {
        string[] months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        var month = months[date.Month - 1];
        return $"{date.Day:D2}/{month}/{date.Year % 100:D2}";
    }
}
