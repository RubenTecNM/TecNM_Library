using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Auth;

public sealed record UserAccessDto(int Id, string Email, int RoleId, string RoleName, DateTime DateCreate);

public sealed record UpsertUserAccessRequest(string Email, string? Role);

public interface IUserAccessService
{
    /// <summary>Resuelve el rol por correo; devuelve "Lector" cuando no hay coincidencia.</summary>
    Task<string> ResolveRoleAsync(IEnumerable<string?> emails, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<UserAccessDto>> ListAsync(CancellationToken cancellationToken = default);
    Task<(UserAccessDto? Access, string? Error, int StatusCode)> UpsertAsync(
        UpsertUserAccessRequest request,
        CancellationToken cancellationToken = default);
    Task<bool> DeleteAsync(int id, CancellationToken cancellationToken = default);
}

public sealed class UserAccessService(TecNMDbContext db) : IUserAccessService
{
    public const string DefaultRole = "Lector";

    private static readonly Dictionary<string, int> RoleIdByName = new(StringComparer.OrdinalIgnoreCase)
    {
        ["admin"] = 1,
        ["bibliotecario"] = 2,
        ["lector"] = 3
    };

    public async Task<string> ResolveRoleAsync(IEnumerable<string?> emails, CancellationToken cancellationToken = default)
    {
        var normalized = emails
            .Where(email => !string.IsNullOrWhiteSpace(email))
            .Select(email => email!.Trim().ToLowerInvariant())
            .Distinct()
            .ToList();

        if (normalized.Count == 0)
        {
            return DefaultRole;
        }

        var roleName = await db.UserAccesses
            .AsNoTracking()
            .Where(access => normalized.Contains(access.Email.ToLower()))
            .OrderByDescending(access => access.RoleId)
            .Select(access => access.Role != null ? access.Role.Name : DefaultRole)
            .FirstOrDefaultAsync(cancellationToken);

        return string.IsNullOrWhiteSpace(roleName) ? DefaultRole : roleName;
    }

    public async Task<IReadOnlyList<UserAccessDto>> ListAsync(CancellationToken cancellationToken = default)
    {
        return await db.UserAccesses
            .AsNoTracking()
            .OrderBy(access => access.Email)
            .Select(access => new UserAccessDto(
                access.Id,
                access.Email,
                access.RoleId,
                access.Role != null ? access.Role.Name : DefaultRole,
                access.DateCreate))
            .ToListAsync(cancellationToken);
    }

    public async Task<(UserAccessDto? Access, string? Error, int StatusCode)> UpsertAsync(
        UpsertUserAccessRequest request,
        CancellationToken cancellationToken = default)
    {
        var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
        if (string.IsNullOrWhiteSpace(email) || !email.Contains('@'))
        {
            return (null, "Debes proporcionar un correo institucional válido.", StatusCodes.Status400BadRequest);
        }

        if (!TryResolveRoleId(request.Role, out var roleId))
        {
            return (null, "El rol debe ser Admin, Bibliotecario o Lector.", StatusCodes.Status400BadRequest);
        }

        var now = DateTime.UtcNow;
        var access = await db.UserAccesses
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(item => item.Email.ToLower() == email, cancellationToken);

        if (access is null)
        {
            access = new UserAccess
            {
                Email = email,
                RoleId = roleId,
                DateCreate = now,
                IdStatus = true
            };
            db.UserAccesses.Add(access);
        }
        else
        {
            access.RoleId = roleId;
            access.IdStatus = true;
            access.DateUpdate = now;
        }

        await db.SaveChangesAsync(cancellationToken);

        var roleName = await db.Roles
            .AsNoTracking()
            .Where(role => role.Id == access.RoleId)
            .Select(role => role.Name)
            .FirstOrDefaultAsync(cancellationToken) ?? DefaultRole;

        return (new UserAccessDto(access.Id, access.Email, access.RoleId, roleName, access.DateCreate), null, StatusCodes.Status200OK);
    }

    public async Task<bool> DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var access = await db.UserAccesses.FirstOrDefaultAsync(item => item.Id == id, cancellationToken);
        if (access is null)
        {
            return false;
        }

        access.IdStatus = false;
        access.DateDelete = DateTime.UtcNow;
        await db.SaveChangesAsync(cancellationToken);
        return true;
    }

    private static bool TryResolveRoleId(string? role, out int roleId)
    {
        if (int.TryParse(role, out var numeric) && RoleIdByName.ContainsValue(numeric))
        {
            roleId = numeric;
            return true;
        }

        if (!string.IsNullOrWhiteSpace(role) && RoleIdByName.TryGetValue(role.Trim(), out roleId))
        {
            return true;
        }

        roleId = 0;
        return false;
    }
}
