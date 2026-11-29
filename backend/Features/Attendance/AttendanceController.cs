using System.Security.Claims;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Attendance;

[ApiController]
[Route("api/[controller]")]
public sealed class AttendanceController(IAttendanceService attendanceService) : ControllerBase
{
    [HttpGet("visits")]
    public async Task<ActionResult<IReadOnlyList<VisitDto>>> GetVisits(
        [FromQuery] DateOnly? from = null,
        [FromQuery] DateOnly? to = null,
        CancellationToken cancellationToken = default)
    {
        var visits = await attendanceService.GetVisitsAsync(from, to, cancellationToken);
        return Ok(visits);
    }

    [HttpGet("borrowers")]
    public async Task<ActionResult<IReadOnlyList<AttendanceBorrowerDto>>> SearchBorrowers(
        [FromQuery] string? search = null,
        CancellationToken cancellationToken = default)
    {
        var borrowers = await attendanceService.SearchBorrowersAsync(search, cancellationToken);
        return Ok(borrowers);
    }

    [HttpPost("visits")]
    public async Task<ActionResult<VisitDto>> CreateVisit(
        [FromBody] CreateVisitRequest req,
        CancellationToken cancellationToken = default)
    {
        var sessionLibrarianId = ResolveSessionUserId();
        var (visit, errorMessage, statusCode) = await attendanceService.CreateVisitAsync(
            req,
            sessionLibrarianId,
            cancellationToken);

        if (visit is null)
        {
            return StatusCode(statusCode, new { message = errorMessage ?? "No se pudo registrar la visita." });
        }

        return StatusCode(statusCode, visit);
    }

    [HttpDelete("visits/{id:int}")]
    public async Task<IActionResult> DeleteVisit(int id, CancellationToken cancellationToken = default)
    {
        var deleted = await attendanceService.SoftDeleteVisitAsync(id, cancellationToken);
        if (!deleted)
        {
            return NotFound(new { message = "Registro de visita no encontrado." });
        }

        return Ok(new { message = "Registro de visita anulado correctamente." });
    }

    private int? ResolveSessionUserId()
    {
        var claimValue = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        if (int.TryParse(claimValue, out var claimId) && claimId > 0)
        {
            return claimId;
        }

        if (Request.Headers.TryGetValue("X-Librarian-Id", out var headerVal)
            && int.TryParse(headerVal.ToString(), out var headerId)
            && headerId > 0)
        {
            return headerId;
        }

        return null;
    }
}
