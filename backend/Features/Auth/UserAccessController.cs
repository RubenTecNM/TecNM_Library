using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Auth;

[ApiController]
[Authorize(Roles = "Admin")]
[Route("api/admin/user-access")]
public sealed class UserAccessController(IUserAccessService userAccessService) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<UserAccessDto>>> List(CancellationToken cancellationToken)
    {
        var items = await userAccessService.ListAsync(cancellationToken);
        return Ok(items);
    }

    [HttpPost]
    public async Task<ActionResult<UserAccessDto>> Upsert(
        [FromBody] UpsertUserAccessRequest request,
        CancellationToken cancellationToken)
    {
        var (access, error, statusCode) = await userAccessService.UpsertAsync(request, cancellationToken);
        if (access is null)
        {
            return StatusCode(statusCode, new { message = error ?? "No se pudo guardar el acceso." });
        }

        return Ok(access);
    }

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        var deleted = await userAccessService.DeleteAsync(id, cancellationToken);
        if (!deleted)
        {
            return NotFound(new { message = "El acceso indicado no existe." });
        }

        return NoContent();
    }
}
