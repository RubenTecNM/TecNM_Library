using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;
using TecNM.Api.Features.RemoteAuth;

namespace TecNM.Api.Core.Identity;

public sealed class MockBearerAuthenticationHandler(
    IOptionsMonitor<AuthenticationSchemeOptions> options,
    ILoggerFactory logger,
    UrlEncoder encoder,
    IIdentityProvider identityProvider,
    LocalSessionService localSessionService)
    : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    public const string SchemeName = "Bearer";

    protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        if (Request.Headers.TryGetValue("Authorization", out var authHeaderValues))
        {
            var authHeader = authHeaderValues.ToString().Trim();
            if (!authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            {
                return AuthenticateResult.Fail("El encabezado Authorization debe usar el formato 'Bearer <token>'.");
            }

            var token = authHeader["Bearer ".Length..].Trim();
            if (string.IsNullOrWhiteSpace(token))
            {
                return AuthenticateResult.Fail("Token Bearer vacío.");
            }

            var session = await identityProvider.ValidateTokenAsync(token, Context.RequestAborted);
            if (session is null)
            {
                return AuthenticateResult.Fail("Token inválido o no reconocido por TecNM_LoginControl (Mock).");
            }

            var bearerClaims = new[]
            {
                new Claim(ClaimTypes.NameIdentifier, session.UserId.ToString()),
                new Claim("sub", session.UserId.ToString()),
                new Claim("institutional_id", session.InstitutionalId),
                new Claim(ClaimTypes.Name, session.Name),
                new Claim(ClaimTypes.Role, session.Role),
            };

            var bearerIdentity = new ClaimsIdentity(bearerClaims, Scheme.Name);
            var bearerPrincipal = new ClaimsPrincipal(bearerIdentity);
            return AuthenticateResult.Success(new AuthenticationTicket(bearerPrincipal, Scheme.Name));
        }

        if (Request.Cookies.TryGetValue(LocalSessionService.CookieName, out var sessionCookie))
        {
            var payload = localSessionService.ValidateToken(sessionCookie);
            if (payload is not null)
            {
                var cookieClaims = new[]
                {
                    new Claim(ClaimTypes.NameIdentifier, payload.User.Id),
                    new Claim("sub", payload.User.Id),
                    new Claim(ClaimTypes.Name, payload.User.Name),
                    new Claim(ClaimTypes.Role, payload.User.Role),
                    new Claim("email", payload.User.Email),
                };

                var cookieIdentity = new ClaimsIdentity(cookieClaims, Scheme.Name);
                var cookiePrincipal = new ClaimsPrincipal(cookieIdentity);
                return AuthenticateResult.Success(new AuthenticationTicket(cookiePrincipal, Scheme.Name));
            }
        }

        return AuthenticateResult.NoResult();
    }
}
