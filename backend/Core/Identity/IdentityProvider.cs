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

public sealed class MockIdentityProvider : IIdentityProvider
{
    private static readonly Dictionary<string, UserSession> MockSessions = new(StringComparer.Ordinal)
    {
        ["admin-token"] = new(1, "ADM-001", "Admin", "Administrador TecNM"),
        ["librarian-token"] = new(2, "BIB-001", "Librarian", "Lic. Martha Elena Vázquez Torres"),
        ["student-token"] = new(3, "21050001", "Student", "Carlos Eduardo Hernández López"),
    };

    public Task<UserSession?> ValidateTokenAsync(string token, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(token))
        {
            return Task.FromResult<UserSession?>(null);
        }

        return Task.FromResult(MockSessions.TryGetValue(token.Trim(), out var session) ? session : null);
    }
}
