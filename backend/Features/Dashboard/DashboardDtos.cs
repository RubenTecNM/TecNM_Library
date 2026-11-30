namespace TecNM.Api.Features.Dashboard;

/// <summary>
/// Resumen ejecutivo consolidado para el Dashboard General de Biblioteca TecNM Campus Monclova.
/// </summary>
/// <param name="Period">Periodo consultado: Hoy, Semanal, Mensual o Ciclo.</param>
/// <param name="VisitsLabel">Etiqueta descriptiva del KPI de visitas según el periodo.</param>
/// <param name="TotalAcervo">Total de ejemplares activos registrados en el acervo (tabla Book).</param>
/// <param name="Visits">Total de visitas activas registradas dentro del periodo (tabla Visit).</param>
/// <param name="ActiveLoans">Cantidad actual de préstamos activos sin devolver (tabla Loan con returnDate IS NULL).</param>
/// <param name="ReturnRate">Porcentaje formateado de préstamos devueltos en el periodo (ej. "85.7%" o "N/A").</param>
/// <param name="ReturnBadge">Clasificación cualitativa de la tasa de devolución (Óptimo, Bueno, Regular, Atención, Sin datos).</param>
/// <param name="PeakText">Resumen textual del día/horario con mayor concurrencia en el periodo.</param>
/// <param name="MenCount">Cantidad de visitas registradas con género Masculino en el periodo.</param>
/// <param name="WomenCount">Cantidad de visitas registradas con género Femenino en el periodo.</param>
/// <param name="WeeklyBars">Afluencia por día de la semana desglosada por turno (Matutino / Vespertino).</param>
/// <param name="Careers">Distribución porcentual y absoluta de préstamos y visitas por carrera oficial (tabla Major).</param>
/// <param name="TopBooks">Top 5 títulos más solicitados en préstamo durante el periodo.</param>
public record DashboardSummaryDto(
    string Period,
    string VisitsLabel,
    int TotalAcervo,
    int Visits,
    int ActiveLoans,
    string ReturnRate,
    string ReturnBadge,
    string PeakText,
    int MenCount,
    int WomenCount,
    IReadOnlyList<WeeklyAttendanceDayDto> WeeklyBars,
    IReadOnlyList<CareerUsageDto> Careers,
    IReadOnlyList<TopBookDto> TopBooks
);

/// <summary>
/// Conteo de visitas de un día de la semana separado por turno.
/// </summary>
/// <param name="Label">Etiqueta corta del día (Lun, Mar, Mié, Jue, Vie, Sáb, Dom).</param>
/// <param name="Morning">Visitas registradas en turno Matutino.</param>
/// <param name="Afternoon">Visitas registradas en turno Vespertino.</param>
/// <param name="IsPeak">Indica si corresponde al día con mayor afluencia total del periodo.</param>
public record WeeklyAttendanceDayDto(
    string Label,
    int Morning,
    int Afternoon,
    bool IsPeak
);

/// <summary>
/// Demanda de biblioteca (préstamos y consultas/visitas) asociada a una carrera del catálogo Major.
/// </summary>
/// <param name="Name">Nombre oficial de la carrera.</param>
/// <param name="Percent">Porcentaje de participación respecto al total de actividad por carrera.</param>
/// <param name="Loans">Cantidad de préstamos registrados para esta carrera en el periodo.</param>
/// <param name="Visits">Cantidad de visitas registradas para esta carrera en el periodo.</param>
/// <param name="Color">Color institucional asignado a la barra de progreso en formato hexadecimal.</param>
public record CareerUsageDto(
    string Name,
    int Percent,
    int Loans,
    int Visits,
    string Color
);

/// <summary>
/// Posición en el ranking Top 5 de libros más solicitados en circulación.
/// </summary>
/// <param name="Rank">Posición en el ranking (1 a 5).</param>
/// <param name="Title">Título del libro.</param>
/// <param name="Author">Autor principal o texto institucional si no está especificado.</param>
/// <param name="Loans">Número total de préstamos del título en el periodo.</param>
/// <param name="Dewey">Clasificación decimal Dewey del ejemplar.</param>
public record TopBookDto(
    int Rank,
    string Title,
    string Author,
    int Loans,
    string Dewey
);
