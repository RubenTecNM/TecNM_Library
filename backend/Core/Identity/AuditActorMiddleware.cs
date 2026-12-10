using System.Security.Claims;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;

namespace TecNM.Api.Core.Identity;

/// <summary>
/// Para peticiones mutantes autenticadas, abre la conexión del <see cref="TecNMDbContext"/>
/// del request y fija <c>app.actor_id/app.actor_name/app.actor_email</c> en esa misma
/// conexión (nivel sesión). EF Core reutiliza la conexión ya abierta para guardar,
/// así el trigger de <c>AuditLog</c> registra a la persona de la sesión en cada movimiento.
/// La conexión se devuelve al terminar el request; el siguiente request mutante
/// sobrescribe los valores antes de cualquier escritura.
/// </summary>
public sealed class AuditActorMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext httpContext, TecNMDbContext db)
    {
        if (IsMutatingMethod(httpContext.Request.Method)
            && httpContext.User.Identity?.IsAuthenticated == true
            && db.Database.IsRelational())
        {
            var user = httpContext.User;
            var actorId = user.FindFirstValue("external_user_id") ?? user.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;
            var actorName = user.FindFirstValue(ClaimTypes.Name) ?? string.Empty;
            var actorEmail = user.FindFirstValue("institutional_id") ?? string.Empty;

            await db.Database.OpenConnectionAsync(httpContext.RequestAborted);
            await db.Database.ExecuteSqlInterpolatedAsync(
                $"SELECT set_config('app.actor_id', {actorId}, false), set_config('app.actor_name', {actorName}, false), set_config('app.actor_email', {actorEmail}, false)",
                httpContext.RequestAborted);
        }

        await next(httpContext);
    }

    private static bool IsMutatingMethod(string method)
    {
        return HttpMethods.IsPost(method)
            || HttpMethods.IsPut(method)
            || HttpMethods.IsPatch(method)
            || HttpMethods.IsDelete(method);
    }
}
