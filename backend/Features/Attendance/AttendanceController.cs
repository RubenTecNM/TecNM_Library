using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Attendance;

[ApiController]
[Route("api/[controller]")]
public sealed class AttendanceController(IAttendanceService attendanceService) : ControllerBase
{
    [HttpGet("majors")]
    [Authorize]
    public async Task<ActionResult<IReadOnlyList<MajorDto>>> GetMajors(
        CancellationToken cancellationToken = default)
    {
        var majors = await attendanceService.GetMajorsAsync(cancellationToken);
        return Ok(majors);
    }

    [HttpGet("visits")]
    [Authorize]
    public async Task<ActionResult<IReadOnlyList<VisitDto>>> GetVisits(
        [FromQuery] DateOnly? from = null,
        [FromQuery] DateOnly? to = null,
        CancellationToken cancellationToken = default)
    {
        var visits = await attendanceService.GetVisitsAsync(from, to, cancellationToken);
        return Ok(visits);
    }

    [HttpPost("visits")]
    [Authorize(Roles = "Admin,Librarian")]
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

    [HttpPut("visits/{id:int}")]
    [Authorize(Roles = "Admin,Librarian")]
    [ProducesResponseType(typeof(VisitDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<VisitDto>> UpdateVisit(
        int id,
        [FromBody] UpdateVisitRequest req,
        CancellationToken cancellationToken = default)
    {
        var sessionLibrarianId = ResolveSessionUserId();
        var (visit, errorMessage, statusCode) = await attendanceService.UpdateVisitAsync(
            id,
            req,
            sessionLibrarianId,
            cancellationToken);

        if (visit is null)
        {
            return StatusCode(statusCode, new { message = errorMessage ?? "No se pudo actualizar la visita." });
        }

        return Ok(visit);
    }

    [HttpDelete("visits/{id:int}")]
    [Authorize(Roles = "Admin,Librarian")]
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
