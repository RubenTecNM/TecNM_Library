using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using TecNM.Api.Core.Realtime;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Attendance;

[ApiController]
[Authorize(Roles = "Bibliotecario")]
[Route("api/[controller]")]
public sealed class AttendanceController(IAttendanceService attendanceService, IHubContext<LibraryHub> hubContext) : ControllerBase
{
    private async Task NotifyAttendanceAsync(string message, int? visitId = null)
    {
        await hubContext.Clients.All.SendAsync("attendanceUpdated", new { message, visitId });
    }
    [HttpGet("majors")]
    public async Task<ActionResult<IReadOnlyList<MajorDto>>> GetMajors(
        CancellationToken cancellationToken = default)
    {
        var majors = await attendanceService.GetMajorsAsync(cancellationToken);
        return Ok(majors);
    }

    [HttpGet("visits")]
    public async Task<ActionResult<IReadOnlyList<VisitDto>>> GetVisits(
        [FromQuery] DateOnly? from = null,
        [FromQuery] DateOnly? to = null,
        CancellationToken cancellationToken = default)
    {
        var visits = await attendanceService.GetVisitsAsync(from, to, cancellationToken);
        return Ok(visits);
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

        await NotifyAttendanceAsync($"Se registró una visita de {visit.VisitorName}.", visit.Id);
        return StatusCode(statusCode, visit);
    }

    [HttpPut("visits/{id:int}")]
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

        await NotifyAttendanceAsync($"Se actualizó la visita {id}.", id);
        return Ok(visit);
    }

    [HttpDelete("visits/{id:int}")]
    public async Task<IActionResult> DeleteVisit(int id, CancellationToken cancellationToken = default)
    {
        var deleted = await attendanceService.SoftDeleteVisitAsync(id, cancellationToken);
        if (!deleted)
        {
            return NotFound(new { message = "Registro de visita no encontrado." });
        }

        await NotifyAttendanceAsync($"Se anuló el registro de visita {id}.", id);
        return Ok(new { message = "Registro de visita anulado correctamente." });
    }

    private Guid? ResolveSessionUserId()
    {
        var claimValue = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        return Guid.TryParse(claimValue, out var claimId) && claimId != Guid.Empty ? claimId : null;
    }
}
