namespace TecNM.Api.Core.Identity;

public record UserSession(
    Guid ExternalUserId,
    string InstitutionalId,
    string Role,
    string Name
);

public interface IIdentityProvider
{
    Task<UserSession?> ValidateTokenAsync(string token, CancellationToken cancellationToken = default);
}

/// <summary>
/// Resuelve la identidad a partir de la sesión creada durante el canje con LoginControl.
/// </summary>
public sealed class SessionIdentityProvider(TecNM.Api.Features.Auth.ILibrarySessionStore sessions) : IIdentityProvider
{
    public Task<UserSession?> ValidateTokenAsync(string token, CancellationToken cancellationToken = default)
    {
        var remote = sessions.Get(token);
        if (remote is null)
        {
            return Task.FromResult<UserSession?>(null);
        }

        return Task.FromResult<UserSession?>(
            new UserSession(remote.ExternalUserId, remote.InstitutionalId, remote.Role, remote.Name));
    }
}
