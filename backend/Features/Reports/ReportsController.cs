using System.Text;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Reports;

[ApiController]
[Authorize(Roles = "Admin")]
[Route("api/reports")]
public sealed class ReportsController(IReportsService reportsService) : ControllerBase
{
    [HttpGet("attendance")]
    public async Task<IActionResult> Attendance([FromQuery] string? month, CancellationToken cancellationToken)
    {
        var csv = await reportsService.GetAttendanceCsvAsync(month, cancellationToken);
        return Csv(csv, "asistencia_mensual.csv");
    }

    [HttpGet("overdue-loans")]
    public async Task<IActionResult> OverdueLoans(CancellationToken cancellationToken)
    {
        var csv = await reportsService.GetOverdueLoansCsvAsync(cancellationToken);
        return Csv(csv, "prestamos_vencidos.csv");
    }

    [HttpGet("withdrawals-repairs")]
    public async Task<IActionResult> WithdrawalsRepairs(CancellationToken cancellationToken)
    {
        var csv = await reportsService.GetWithdrawalsRepairsCsvAsync(cancellationToken);
        return Csv(csv, "bajas_y_reparaciones.csv");
    }

    [HttpGet("users")]
    public async Task<IActionResult> Users(CancellationToken cancellationToken)
    {
        var csv = await reportsService.GetUsersCsvAsync(cancellationToken);
        return Csv(csv, "padron_usuarios.csv");
    }

    private FileContentResult Csv(string content, string filename)
    {
        return File(Encoding.UTF8.GetBytes(content), "text/csv; charset=utf-8", filename);
    }
}
