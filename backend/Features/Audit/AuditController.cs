using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Audit;

[ApiController]
[Authorize(Roles = "Admin")]
[Route("api/audit")]
public sealed class AuditController(IAuditService auditService) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<AuditListDto>> List(
        [FromQuery] DateOnly? from,
        [FromQuery] DateOnly? to,
        [FromQuery] string? table,
        [FromQuery] string? operation,
        [FromQuery] string? actor,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 25,
        CancellationToken cancellationToken = default)
    {
        if (from.HasValue && to.HasValue && to.Value < from.Value)
        {
            return BadRequest(new { message = "La fecha final debe ser posterior o igual a la fecha inicial." });
        }

        var query = new AuditQuery(
            from?.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
            to?.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified),
            table,
            operation,
            actor,
            page,
            pageSize);

        var result = await auditService.ListAsync(query, cancellationToken);
        return Ok(result);
    }
}
