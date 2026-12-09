namespace TecNM.Api.Core.Identity;

public record UserSession(
    int UserId,
    string InstitutionalId,
    string Role,
    string Name
);

public interface IIdentityProvider
{
    Task<UserSession?> ValidateTokenAsync(string token, CancellationToken cancellationToken = default);
}

public sealed class MockIdentityProvider(TecNM.Api.Features.Auth.ILibrarySessionStore sessions) : IIdentityProvider
{
    private static readonly Dictionary<string, UserSession> MockSessions = new(StringComparer.Ordinal)
    {
        ["admin-token"] = new(1, "ADM-001", "Admin", "Administrador TecNM"),
        ["librarian-token"] = new(2, "BIB-001", "Librarian", "Lic. Martha Elena Vazquez Torres"),
        ["student-token"] = new(3, "21050001", "Student", "Carlos Eduardo Hernandez Lopez"),
    };

    public Task<UserSession?> ValidateTokenAsync(string token, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(token))
        {
            return Task.FromResult<UserSession?>(null);
        }

        var trimmed = token.Trim();
        if (MockSessions.TryGetValue(trimmed, out var session))
        {
            return Task.FromResult<UserSession?>(session);
        }

        var remote = sessions.Get(trimmed);
        if (remote is null)
        {
            return Task.FromResult<UserSession?>(null);
        }

        return Task.FromResult<UserSession?>(new UserSession(remote.UserId, remote.InstitutionalId, remote.Role, remote.Name));
    }
}
