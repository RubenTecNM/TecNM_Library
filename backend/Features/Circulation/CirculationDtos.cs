namespace TecNM.Api.Features.Circulation;

public record StudentDataDto(
    string Matricula,
    string Nombre,
    string Carrera,
    string? Semestre,
    string Tipo,
    string Correo = "",
    string Turno = "Matutino",
    int PrestamosActivos = 0,
    string AreaDepartamento = "N/A"
);

public record CirculationLoanDto(
    int Id,
    string Folio,
    int BookId,
    string BookTitle,
    string BookFullTitle,
    string BookSubtitle,
    Guid ExternalUserId,
    string StudentName,
    string ControlNumber,
    string BorrowerType,
    string CareerKey,
    string CareerLabel,
    string LoanDate,
    string DueDate,
    string? ReturnDate,
    string State,
    string StatusText,
    bool IsOverdue,
    bool IsDueToday,
    bool HasEnrollmentBlock,
    string? EnrollmentBlockReason,
    int DaysOverdue,
    string LoanFolio = "",
    string? ReturnStatus = null,
    int BookStatusId = 0,
    string? ShelfName = null,
    string? Dewey = null,
    string? Cutter = null
);

public record BlockedStudentAlertDto(
    int LoanId,
    Guid ExternalUserId,
    string StudentName,
    string ControlNumber,
    string CareerLabel,
    string Folio,
    string BookTitle,
    string DueDate,
    int DaysOverdue,
    string BlockReason
);

public record TodayReturnDto(
    int Id,
    string Folio,
    string BookTitle,
    string Time,
    string StudentInfo,
    string Detail,
    bool WasBlocked
);

public record CirculationSummaryDto(
    int ActiveLoans,
    int ScheduledToday,
    int OverdueLoans,
    int BlockedStudentsCount,
    int WebRenewals,
    int ReceivedToday,
    int HistoryCount,
    IReadOnlyList<CirculationLoanDto> Loans,
    IReadOnlyList<BlockedStudentAlertDto> BlockedStudents,
    IReadOnlyList<TodayReturnDto> TodayReturns
);

public record CreateLoanRequest(
    string Folio,
    string? BookTitle,
    string? StudentName,
    string ControlNumber,
    string? CareerKey = null,
    string? BorrowerType = null
);

public record ReturnLoanRequest(
    bool IsDamaged = false
);
