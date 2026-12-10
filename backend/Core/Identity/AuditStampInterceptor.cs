using System.Security.Claims;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Diagnostics;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Core.Identity;

/// <summary>
/// Sella los campos de auditoría de cada entidad al guardar: según la operación
/// escribe el id de <c>user_access</c> de la persona con sesión
/// (<c>IdUserCreate</c> al insertar, <c>IdUserUpdate</c> al editar,
/// <c>IdUserDelete</c> al eliminar) y la fecha si aún no viene puesta.
/// Así el <c>idusercreate=1</c> por defecto deja de tapar al autor real
/// (p. ej. el Bibliotecario con id 2). Si la sesión no tiene acceso registrado
/// (Lector por defecto), no se fuerza ningún id.
/// </summary>
public sealed class AuditStampInterceptor(IHttpContextAccessor httpContextAccessor) : SaveChangesInterceptor
{
    private const string CacheKey = "audit-access-id";

    public override InterceptionResult<int> SavingChanges(DbContextEventData eventData, InterceptionResult<int> result)
    {
        if (eventData.Context is not null)
        {
            var accessId = ResolveAccessIdSync(eventData.Context);
            if (accessId.HasValue)
            {
                Stamp(eventData.Context, accessId.Value);
            }
        }

        return result;
    }

    public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        if (eventData.Context is not null)
        {
            var accessId = await ResolveAccessIdAsync(eventData.Context, cancellationToken);
            if (accessId.HasValue)
            {
                Stamp(eventData.Context, accessId.Value);
            }
        }

        return result;
    }

    private void Stamp(DbContext context, int accessId)
    {
        var now = DateTime.UtcNow;
        foreach (var entry in context.ChangeTracker.Entries())
        {
            if (entry.State is EntityState.Detached or EntityState.Unchanged)
            {
                continue;
            }

            switch (entry.State)
            {
                case EntityState.Added when HasProperty(entry, "IdUserCreate"):
                    entry.Property("IdUserCreate").CurrentValue = accessId;
                    SetDateIfDefault(entry, "DateCreate", now);
                    break;
                case EntityState.Modified when HasProperty(entry, "IdUserUpdate"):
                    entry.Property("IdUserUpdate").CurrentValue = accessId;
                    SetDateIfDefault(entry, "DateUpdate", now);
                    break;
                case EntityState.Deleted when HasProperty(entry, "IdUserDelete"):
                    entry.Property("IdUserDelete").CurrentValue = accessId;
                    SetDateIfDefault(entry, "DateDelete", now);
                    break;
            }
        }
    }

    private static bool HasProperty(EntityEntry entry, string propertyName)
    {
        return entry.Metadata.FindProperty(propertyName) is not null;
    }

    private static void SetDateIfDefault(EntityEntry entry, string propertyName, DateTime value)
    {
        if (!HasProperty(entry, propertyName))
        {
            return;
        }

        var property = entry.Property(propertyName);
        if (property.CurrentValue is null || (property.CurrentValue is DateTime dt && dt == default))
        {
            property.CurrentValue = value;
        }
    }

    private int? ResolveAccessIdSync(DbContext context)
    {
        var email = ResolveActorEmail();
        if (string.IsNullOrWhiteSpace(email))
        {
            return null;
        }

        return context.Set<UserAccess>()
            .AsNoTracking()
            .IgnoreQueryFilters()
            .Where(a => EF.Functions.ILike(a.Email, email))
            .Select(a => (int?)a.Id)
            .FirstOrDefault();
    }

    private async Task<int?> ResolveAccessIdAsync(DbContext context, CancellationToken cancellationToken)
    {
        var httpContext = httpContextAccessor.HttpContext;
        if (httpContext is not null && httpContext.Items.TryGetValue(CacheKey, out var cached))
        {
            return cached as int?;
        }

        var email = ResolveActorEmail();
        if (string.IsNullOrWhiteSpace(email))
        {
            return null;
        }

        var accessId = await context.Set<UserAccess>()
            .AsNoTracking()
            .IgnoreQueryFilters()
            .Where(a => EF.Functions.ILike(a.Email, email))
            .Select(a => (int?)a.Id)
            .FirstOrDefaultAsync(cancellationToken);

        if (httpContext is not null)
        {
            httpContext.Items[CacheKey] = accessId;
        }

        return accessId;
    }

    private string? ResolveActorEmail()
    {
        var user = httpContextAccessor.HttpContext?.User;
        var email = user?.FindFirstValue("institutional_id");
        return string.IsNullOrWhiteSpace(email) || !email.Contains('@') ? null : email.Trim();
    }
}
