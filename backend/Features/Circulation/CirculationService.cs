using System.Globalization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Core.RealTime;
using TecNM.Api.Data;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Circulation;

public interface ICirculationService
{
    Task<CirculationSummaryDto> GetCirculationSummaryAsync(string? tipoUsuario = null, string? carrera = null);
    Task<IReadOnlyList<CirculationLoanDto>> SearchActiveLoansAsync(string search, string? tipoUsuario = null, string? carrera = null);
    Task<StudentDataDto?> LookupBorrowerAsync(string query);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsConflict)> CreateLoanAsync(CreateLoanRequest req);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> ReturnLoanAsync(int loanId, bool isDamaged = false);
    Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> RenewLoanAsync(int loanId);
}

public sealed class CirculationService(
    TecNMDbContext db,
    IStudentDataProvider studentDataProvider,
    IHubContext<NotificationHub> hubContext) : ICirculationService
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
            if (int.TryParse(suffix, NumberStyles.None, CultureInfo.InvariantCulture, out var num)
                && num > maxConsecutive)
            {
                maxConsecutive = num;
            }
        }

        return $"{prefix}{(maxConsecutive + 1).ToString("D4", CultureInfo.InvariantCulture)}";
    }

    private static readonly Dictionary<string, string> CareerLabels = new(StringComparer.OrdinalIgnoreCase)
    {
        ["sistemas"] = "Ing. Informática",
        ["informatica"] = "Ing. Informática",
        ["industrial"] = "Ing. Industrial",
        ["mecatronica"] = "Ing. Mecatrónica",
        ["mecanica"] = "Ing. Mecánica",
        ["gestion"] = "Ing. en Gestión Empresarial",
        ["energias"] = "Ing. en Energías Renovables",
        ["electronica"] = "Ing. Electrónica",
    };

    public async Task<IReadOnlyList<CirculationLoanDto>> SearchActiveLoansAsync(
        string search,
        string? tipoUsuario = null,
        string? carrera = null)
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        var normalizedSearch = BookService.NormalizeSearchText(search);
        var cleanSearch = search.Trim();

        var activeLoans = await db.Loans
            .Include(l => l.Book)
            .Include(l => l.Borrower)
            .AsNoTracking()
            .Where(l => l.ReturnDate == null)
            .OrderByDescending(l => l.StartDate)
            .ThenByDescending(l => l.Id)
            .ToListAsync();

        if (!string.IsNullOrWhiteSpace(tipoUsuario))
        {
            var normalizedTipo = BookService.NormalizeSearchText(tipoUsuario);
            activeLoans = activeLoans
                .Where(l => BookService.NormalizeSearchText(l.Borrower?.BorrowerType) == normalizedTipo)
                .ToList();
        }

        if (!string.IsNullOrWhiteSpace(carrera))
        {
            var normalizedCarrera = BookService.NormalizeSearchText(carrera);
            activeLoans = activeLoans
                .Where(l =>
                {
                    var major = l.Borrower?.Major ?? string.Empty;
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
                var loanFolio = l.LoanFolio ?? string.Empty;
                var bookFolio = BookService.NormalizeFolio(l.Book?.Folio);
                var name = BookService.NormalizeSearchText(l.Borrower?.Name);
                var studentId = l.Borrower?.StudentId ?? string.Empty;
                var employeeId = l.Borrower?.EmployeeId ?? string.Empty;
                var institutionalId = l.Borrower?.InstitutionalId ?? string.Empty;

                return loanFolio.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || bookFolio.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || studentId.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || employeeId.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || institutionalId.Contains(cleanSearch, StringComparison.OrdinalIgnoreCase)
                    || name.Contains(normalizedSearch, StringComparison.Ordinal);
            })
            .Select(l => MapLoanToDto(l, today))
            .ToList();

        return matched;
    }

    public async Task<StudentDataDto?> LookupBorrowerAsync(string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return null;
        }

        var clean = query.Trim();
        var norm = BookService.NormalizeSearchText(clean);

        var borrowers = await db.Borrowers
            .AsNoTracking()
            .ToListAsync();

        var dbBorrower = borrowers.FirstOrDefault(b =>
            string.Equals(b.StudentId, clean, StringComparison.OrdinalIgnoreCase)
            || string.Equals(b.EmployeeId, clean, StringComparison.OrdinalIgnoreCase)
            || string.Equals(b.InstitutionalId, clean, StringComparison.OrdinalIgnoreCase)
            || string.Equals(b.Email, clean, StringComparison.OrdinalIgnoreCase)
            || BookService.NormalizeSearchText(b.Name).Contains(norm, StringComparison.Ordinal));

        if (dbBorrower is not null)
        {
            var activeLoansCount = await db.Loans
                .CountAsync(l => l.BorrowerId == dbBorrower.Id && l.ReturnDate == null);

            var idCode = dbBorrower.InstitutionalId ?? dbBorrower.StudentId ?? dbBorrower.EmployeeId ?? clean;
            var email = !string.IsNullOrWhiteSpace(dbBorrower.Email)
                ? dbBorrower.Email
                : $"{idCode.ToLowerInvariant().Replace(" ", "")}@monclova.tecnm.mx";

            return new StudentDataDto(
                Matricula: idCode,
                Nombre: dbBorrower.Name,
                Carrera: dbBorrower.Major ?? "Personal Institucional",
                Semestre: dbBorrower.Semester ?? "N/A",
                Tipo: dbBorrower.BorrowerType,
                Correo: email,
                Turno: dbBorrower.Time ?? "Matutino",
                PrestamosActivos: activeLoansCount
            );
        }

        var mockResult = await studentDataProvider.SearchAsync(clean);
        if (mockResult is null)
        {
            return null;
        }

        var mockBorrower = borrowers.FirstOrDefault(b =>
            string.Equals(b.StudentId, mockResult.Matricula, StringComparison.OrdinalIgnoreCase)
            || string.Equals(b.EmployeeId, mockResult.Matricula, StringComparison.OrdinalIgnoreCase)
            || string.Equals(b.InstitutionalId, mockResult.Matricula, StringComparison.OrdinalIgnoreCase));

        var mockActive = mockBorrower is not null
            ? await db.Loans.CountAsync(l => l.BorrowerId == mockBorrower.Id && l.ReturnDate == null)
            : mockResult.PrestamosActivos;

        return mockResult with { PrestamosActivos = mockActive };
    }

    public async Task<CirculationSummaryDto> GetCirculationSummaryAsync(
        string? tipoUsuario = null,
        string? carrera = null)
    {
        var now = DateTime.UtcNow;
        var today = DateOnly.FromDateTime(now);
        var loans = await db.Loans
            .Include(l => l.Book)
            .Include(l => l.Borrower)
            .AsNoTracking()
            .OrderByDescending(l => l.StartDate)
            .ThenByDescending(l => l.Id)
            .ToListAsync();

        if (!string.IsNullOrWhiteSpace(tipoUsuario))
        {
            var normalizedTipo = BookService.NormalizeSearchText(tipoUsuario);
            loans = loans
                .Where(l => BookService.NormalizeSearchText(l.Borrower?.BorrowerType) == normalizedTipo)
                .ToList();
        }

        if (!string.IsNullOrWhiteSpace(carrera))
        {
            var normalizedCarrera = BookService.NormalizeSearchText(carrera);
            loans = loans
                .Where(l =>
                {
                    var major = l.Borrower?.Major ?? string.Empty;
                    var normMajor = BookService.NormalizeSearchText(major);
                    var key = ResolveCareerKey(major);
                    return normMajor.Contains(normalizedCarrera, StringComparison.Ordinal)
                        || key.Equals(normalizedCarrera, StringComparison.OrdinalIgnoreCase);
                })
                .ToList();
        }

        var mappedLoans = loans.Select(l => MapLoanToDto(l, today)).ToList();

        var blockedStudents = mappedLoans
            .Where(l => l.HasEnrollmentBlock)
            .Select(l => new BlockedStudentAlertDto(
                LoanId: l.Id,
                BorrowerId: l.BorrowerId,
                StudentName: l.StudentName,
                ControlNumber: l.ControlNumber,
                CareerLabel: l.CareerLabel,
                Folio: l.Folio,
                BookTitle: l.BookTitle,
                DueDate: l.DueDate,
                DaysOverdue: l.DaysOverdue,
                BlockReason: l.EnrollmentBlockReason ?? "Bloqueo de inscripción activo por ejemplar vencido pendiente de entrega."
            ))
            .ToList();

        var todayReturns = loans
            .Where(l => l.ReturnDate.HasValue && l.ReturnDate.Value == today)
            .OrderByDescending(l => l.DateUpdate ?? l.DateCreate)
            .Select(l =>
            {
                var wasOverdueWhenReturned = l.ReturnDate!.Value > l.DueDate;
                var control = l.Borrower?.InstitutionalId
                              ?? l.Borrower?.StudentId
                              ?? l.Borrower?.EmployeeId
                              ?? "S/N";
                var timeStamp = (l.DateUpdate ?? l.DateCreate).ToLocalTime();
                return new TodayReturnDto(
                    Id: l.Id,
                    Folio: BookService.NormalizeFolio(l.Book?.Folio),
                    BookTitle: l.Book?.Title ?? "Ejemplar bibliográfico",
                    Time: timeStamp.ToString("HH:mm 'hrs'", CultureInfo.InvariantCulture),
                    StudentInfo: $"{l.Borrower?.Name ?? "Estudiante"} (No. {control})",
                    Detail: wasOverdueWhenReturned
                        ? "Entregado con retraso • Bloqueo de inscripción liberado"
                        : "En buen estado • Sin bloqueo de inscripción",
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
        var now = DateTime.UtcNow;
        var today = DateOnly.FromDateTime(now);
        if (today.DayOfWeek == DayOfWeek.Sunday)
        {
            return (null, "No se pueden registrar préstamos los domingos", false);
        }

        var cleanFolio = BookService.NormalizeFolio(req.Folio);
        if (string.IsNullOrWhiteSpace(cleanFolio) || string.IsNullOrWhiteSpace(req.ControlNumber))
        {
            return (null, "Folio del libro y Número de Control (matrícula) son obligatorios.", false);
        }

        var control = req.ControlNumber.Trim();
        var mockStudent = await studentDataProvider.GetByMatriculaAsync(control);

        // Verificar si el solicitante existe, si tiene bloqueo o si alcanzó el límite de 3 préstamos activos
        var borrower = await db.Borrowers
            .FirstOrDefaultAsync(b => b.StudentId == control || b.EmployeeId == control || b.InstitutionalId == control);

        if (borrower is not null)
        {
            var activeLoansCount = await db.Loans
                .CountAsync(l => l.BorrowerId == borrower.Id && l.ReturnDate == null);

            if (activeLoansCount >= MaxActiveLoansPerBorrower)
            {
                return (null, "Límite de 3 préstamos alcanzado", false);
            }

            var hasOverdueLoan = await db.Loans
                .AnyAsync(l => l.BorrowerId == borrower.Id && l.ReturnDate == null && l.DueDate < today);

            if (hasOverdueLoan)
            {
                return (null, $"BLOQUEO DE INSCRIPCIÓN ACTIVO: El solicitante {borrower.Name} ({control}) tiene un ejemplar vencido pendiente de entrega. Debe devolverlo para liberar su bloqueo.", true);
            }
        }
        else
        {
            var resolvedName = !string.IsNullOrWhiteSpace(req.StudentName)
                ? req.StudentName.Trim()
                : mockStudent?.Nombre;

            if (string.IsNullOrWhiteSpace(resolvedName))
            {
                return (null, "Nombre del solicitante no encontrado para la matrícula proporcionada.", false);
            }

            var resolvedType = !string.IsNullOrWhiteSpace(req.BorrowerType)
                ? req.BorrowerType.Trim()
                : (mockStudent?.Tipo ?? (!char.IsDigit(control[0]) ? "Docente" : "Alumno"));

            var isTeacherOrStaff = string.Equals(resolvedType, "Docente", StringComparison.OrdinalIgnoreCase)
                || string.Equals(resolvedType, "Administrativo", StringComparison.OrdinalIgnoreCase)
                || string.Equals(resolvedType, "Directivo", StringComparison.OrdinalIgnoreCase)
                || string.Equals(resolvedType, "Intendencia", StringComparison.OrdinalIgnoreCase)
                || string.Equals(resolvedType, "Personal", StringComparison.OrdinalIgnoreCase);

            var normalizedDbBorrowerType = resolvedType switch
            {
                _ when string.Equals(resolvedType, "Administrativo", StringComparison.OrdinalIgnoreCase) => "Administrativo",
                _ when isTeacherOrStaff => "Docente",
                _ => "Alumno"
            };

            var careerLabel = !string.IsNullOrWhiteSpace(req.CareerKey)
                ? (CareerLabels.TryGetValue(req.CareerKey.Trim(), out var label) ? label : req.CareerKey.Trim())
                : (mockStudent?.Carrera ?? "Ing. Informática");

            borrower = new Borrower
            {
                Name = resolvedName,
                BorrowerType = normalizedDbBorrowerType,
                StudentId = isTeacherOrStaff ? null : control,
                EmployeeId = isTeacherOrStaff ? control : null,
                Major = careerLabel,
                Semester = isTeacherOrStaff ? null : (mockStudent?.Semestre ?? "Semestre Vigente"),
                Time = mockStudent?.Turno ?? "Matutino",
                Gender = "Masculino",
                Email = !string.IsNullOrWhiteSpace(mockStudent?.Correo)
                    ? mockStudent.Correo
                    : $"{control.ToLowerInvariant().Replace("-", "")}@monclova.tecnm.mx",
                RoleId = 3,
                DateCreate = now,
                IdStatus = true
            };

            db.Borrowers.Add(borrower);
            await db.SaveChangesAsync();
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
            BorrowerId = borrower.Id,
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
            .Include(l => l.Borrower)
            .AsNoTracking()
            .FirstAsync(l => l.Id == loan.Id);

        var dto = MapLoanToDto(createdLoan, today);
        await hubContext.Clients.All.SendAsync("LoanCreated", new
        {
            folio = loan.LoanFolio,
            libro = book.Title,
            solicitante = borrower.Name,
            fechaLimite = loan.DueDate.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture)
        });

        return (dto, null, false);
    }

    public async Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> ReturnLoanAsync(int loanId, bool isDamaged = false)
    {
        var loan = await db.Loans
            .Include(l => l.Book)
            .Include(l => l.Borrower)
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
        var today = DateOnly.FromDateTime(now);
        loan.ReturnDate = today;
        loan.DateUpdate = now;

        if (loan.Book is not null)
        {
            loan.Book.StatusId = isDamaged ? RepairBookStatusId : AvailableBookStatusId;
            loan.Book.DateUpdate = now;
        }

        await db.SaveChangesAsync();
        var returnedDto = MapLoanToDto(loan, today);

        await hubContext.Clients.All.SendAsync("LoanReturned", new
        {
            folio = !string.IsNullOrWhiteSpace(loan.LoanFolio) ? loan.LoanFolio : BookService.NormalizeFolio(loan.Book?.Folio),
            libro = loan.Book?.Title,
            estado = returnedDto.ReturnStatus,
            danado = isDamaged
        });

        return (returnedDto, null, false);
    }

    public async Task<(CirculationLoanDto? Loan, string? Error, bool IsNotFound)> RenewLoanAsync(int loanId)
    {
        var loan = await db.Loans
            .Include(l => l.Book)
            .Include(l => l.Borrower)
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
        var today = DateOnly.FromDateTime(now);
        // Si ya estaba vencido o por vencer, al renovar se añaden otros 3 días hábiles al plazo de entrega
        var baseDate = loan.DueDate < today ? today : loan.DueDate;
        loan.DueDate = AddBusinessDays(baseDate, RenewalAdditionalBusinessDays);
        loan.DateUpdate = now;

        await db.SaveChangesAsync();
        return (MapLoanToDto(loan, today), null, false);
    }

    private static CirculationLoanDto MapLoanToDto(Loan loan, DateOnly today)
    {
        var folio = BookService.NormalizeFolio(loan.Book?.Folio);
        var bookTitle = loan.Book?.Title ?? "Ejemplar bibliográfico";
        var bookSubtitle = !string.IsNullOrWhiteSpace(loan.Book?.Author)
            ? $"{loan.Book!.Author} • {loan.Book.Note ?? "Acervo TecNM"}"
            : loan.Book?.Note ?? "Acervo TecNM Monclova";

        var borrowerName = loan.Borrower?.Name ?? "Estudiante TecNM";
        var controlNumber = loan.Borrower?.InstitutionalId
                            ?? loan.Borrower?.StudentId
                            ?? loan.Borrower?.EmployeeId
                            ?? "21280000";
        var borrowerType = loan.Borrower?.BorrowerType ?? "Alumno";
        var rawMajor = loan.Borrower?.Major ?? "Ing. Informática";
        var major = rawMajor.Contains("Sistemas", StringComparison.OrdinalIgnoreCase)
            ? "Ing. Informática"
            : rawMajor;
        var careerKey = ResolveCareerKey(major);

        var isReturned = loan.ReturnDate.HasValue;
        var isOverdue = !isReturned && loan.DueDate < today;
        var isDueToday = !isReturned && !isOverdue && loan.DueDate == today;
        var daysDiff = loan.DueDate.DayNumber - today.DayNumber;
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
            statusText = $"Vencido (-{daysOverdue} {(daysOverdue == 1 ? "día" : "días")}) • Bloqueo de Inscripción";
            enrollmentBlockReason = $"Bloqueo de inscripción activo por retraso de {daysOverdue} {(daysOverdue == 1 ? "día" : "días")} en entrega del folio {folio}.";
        }
        else if (isDueToday)
        {
            state = "vence_hoy";
            statusText = "Vence Hoy (Plazo 3 días)";
        }
        else
        {
            state = "en_tiempo";
            var remaining = Math.Max(1, daysDiff);
            statusText = $"En tiempo ({remaining} {(remaining == 1 ? "día" : "días")})";
        }

        var careerDisplay = hasEnrollmentBlock
            ? $"{major} • BLOQUEO DE INSCRIPCIÓN"
            : major;

        return new CirculationLoanDto(
            Id: loan.Id,
            Folio: folio,
            BookId: loan.BookId,
            BookTitle: bookTitle,
            BookFullTitle: bookTitle,
            BookSubtitle: bookSubtitle,
            BorrowerId: loan.BorrowerId,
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
            BookStatusId: loan.Book?.StatusId ?? 0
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
        return "sistemas";
    }

    private static string FormatSpanishDate(DateOnly date)
    {
        string[] months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        var month = months[date.Month - 1];
        return $"{date.Day:D2}/{month}/{date.Year % 100:D2}";
    }
}
