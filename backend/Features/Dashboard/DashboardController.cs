using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Dashboard;

/// <summary>
/// Controlador RESTful del Dashboard General de Biblioteca TecNM Campus Monclova.
/// Expone métricas consolidadas de acervo, visitas, préstamos, demanda por carrera,
/// Top 5 de libros más solicitados y distribución demográfica por género.
/// </summary>
[ApiController]
[Authorize(Roles = "Bibliotecario")]
[Route("api/[controller]")]
[Produces("application/json")]
public sealed class DashboardController(IDashboardService dashboardService) : ControllerBase
{
    /// <summary>
    /// Obtiene el resumen ejecutivo completo del Dashboard filtrado por periodo.
    /// </summary>
    /// <param name="period">
    /// Periodo de análisis opcional: <c>Hoy</c>, <c>Semanal</c>, <c>Mensual</c> o <c>Ciclo</c> (por defecto <c>Ciclo</c>).
    /// </param>
    /// <param name="cancellationToken">Token de cancelación de la petición HTTP.</param>
    /// <returns>Objeto <see cref="DashboardSummaryDto"/> con todos los indicadores y series gráficas.</returns>
    /// <response code="200">Métricas consolidadas calculadas correctamente desde PostgreSQL.</response>
    /// <response code="400">El parámetro <c>period</c> no corresponde a un valor permitido.</response>
    [HttpGet]
    [ProducesResponseType(typeof(DashboardSummaryDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<DashboardSummaryDto>> GetDashboard(
        [FromQuery] string? period = "Ciclo",
        CancellationToken cancellationToken = default)
    {
        var (summary, errorMessage) = await dashboardService.GetSummaryAsync(period, cancellationToken);
        if (summary is null)
        {
            return BadRequest(new { message = errorMessage ?? "Periodo inválido." });
        }

        return Ok(summary);
    }
}
