using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using TecNM.Api.Core.Identity;

namespace TecNM.Api.Features.RemoteAuth;

[ApiController]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class RemoteAuthController(
    IOptions<RemoteAuthOptions> options,
    RemoteAuthService remoteAuthService,
    LocalSessionService localSessionService,
    IIdentityProvider identityProvider,
    IWebHostEnvironment environment) : ControllerBase
{
    private const string StateCookieName = "module_state";

    [HttpGet("/auth/remote-login")]
    [AllowAnonymous]
    public async Task<IActionResult> RemoteLogin(
        [FromQuery] string? ticket,
        [FromQuery] string? code,
        [FromQuery] string? state,
        CancellationToken cancellationToken)
    {
        Response.Headers["Referrer-Policy"] = "no-referrer";

        var cfg = options.Value;
        var frontendBase = ResolveFrontendBase(cfg);

        // Primera llegada: ticket presente y code ausente
        if (!string.IsNullOrWhiteSpace(ticket) && string.IsNullOrWhiteSpace(code))
        {
            var trimmedTicket = ticket.Trim();
            if (trimmedTicket.Length > 2048
                || trimmedTicket.Any(char.IsControl)
                || !RemoteAuthOptions.TryGetValidUri(cfg.AuthorizeUrl, environment.IsDevelopment(), out var authorizeUri))
            {
                return Redirect($"{frontendBase}/login?session=error");
            }

            var generatedState = remoteAuthService.GenerateState();
            Response.Cookies.Append(StateCookieName, generatedState, new CookieOptions
            {
                Path = "/auth/remote-login",
                MaxAge = TimeSpan.FromSeconds(120),
                HttpOnly = true,
                SameSite = SameSiteMode.Lax,
                Secure = Request.IsHttps
            });

            var separator = string.IsNullOrEmpty(authorizeUri.Query) ? "?" : "&";
            var redirectTarget =
                $"{authorizeUri}{separator}ticket={Uri.EscapeDataString(trimmedTicket)}&state={Uri.EscapeDataString(generatedState)}";

            return Redirect(redirectTarget);
        }

        // Segunda llegada: code o state presente
        if (!string.IsNullOrWhiteSpace(code) || !string.IsNullOrWhiteSpace(state))
        {
            var cookieState = Request.Cookies[StateCookieName];
            Response.Cookies.Delete(StateCookieName, new CookieOptions
            {
                Path = "/auth/remote-login",
                HttpOnly = true,
                SameSite = SameSiteMode.Lax,
                Secure = Request.IsHttps
            });

            if (string.IsNullOrWhiteSpace(code) || !remoteAuthService.ValidateState(state, cookieState))
            {
                return Redirect($"{frontendBase}/login?session=error");
            }

            var exchange = await remoteAuthService.ExchangeAsync(code.Trim(), cancellationToken);
            if (exchange is null)
            {
                return Redirect($"{frontendBase}/login?session=error");
            }

            _ = localSessionService.CreateToken(exchange.User, out var localExpiresAt);
            var effectiveExpiresAt = exchange.CentralSessionExpiresAt < localExpiresAt
                ? exchange.CentralSessionExpiresAt
                : localExpiresAt;

            var sessionToken = localSessionService.CreateToken(exchange.User, effectiveExpiresAt);

            Response.Cookies.Append(LocalSessionService.CookieName, sessionToken, new CookieOptions
            {
                Path = "/",
                Expires = effectiveExpiresAt,
                HttpOnly = true,
                SameSite = SameSiteMode.Lax,
                Secure = Request.IsHttps
            });

            return Redirect($"{frontendBase}/");
        }

        // Acceso directo: sin ticket ni code/state
        if (RemoteAuthOptions.TryGetValidUri(cfg.PortalUrl, environment.IsDevelopment(), out var portalUri))
        {
            return Redirect(portalUri.ToString());
        }

        return Redirect($"{frontendBase}/login?session=error");
    }

    [HttpGet("/api/session")]
    [AllowAnonymous]
    public async Task<IActionResult> GetSession(CancellationToken cancellationToken)
    {
        if (Request.Cookies.TryGetValue(LocalSessionService.CookieName, out var sessionCookie))
        {
            var payload = localSessionService.ValidateToken(sessionCookie);
            if (payload is not null)
            {
                return Ok(new
                {
                    user = payload.User,
                    expiresAt = payload.ExpiresAt
                });
            }
        }

        if (Request.Headers.TryGetValue("Authorization", out var authHeaderValues))
        {
            var authHeader = authHeaderValues.ToString().Trim();
            if (authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            {
                var token = authHeader["Bearer ".Length..].Trim();
                if (!string.IsNullOrWhiteSpace(token))
                {
                    var mockSession = await identityProvider.ValidateTokenAsync(token, cancellationToken);
                    if (mockSession is not null)
                    {
                        var mockUser = new LocalSessionUser(
                            Id: mockSession.UserId.ToString(),
                            Name: mockSession.Name,
                            Email: string.Empty,
                            Role: mockSession.Role);

                        return Ok(new
                        {
                            user = mockUser,
                            expiresAt = DateTimeOffset.UtcNow.AddHours(8)
                        });
                    }
                }
            }
        }

        return Unauthorized();
    }

    [HttpPost("/api/session/logout")]
    [AllowAnonymous]
    public IActionResult Logout()
    {
        if (Request.Cookies.TryGetValue(LocalSessionService.CookieName, out var sessionCookie))
        {
            localSessionService.Revoke(sessionCookie);
        }

        Response.Cookies.Delete(LocalSessionService.CookieName, new CookieOptions
        {
            Path = "/",
            HttpOnly = true,
            SameSite = SameSiteMode.Lax,
            Secure = Request.IsHttps
        });

        return NoContent();
    }

    private string ResolveFrontendBase(RemoteAuthOptions cfg)
    {
        if (RemoteAuthOptions.TryGetValidUri(cfg.FrontendUrl, environment.IsDevelopment(), out var frontendUri))
        {
            return frontendUri.ToString().TrimEnd('/');
        }

        return environment.IsDevelopment() ? "http://localhost:6050" : string.Empty;
    }
}
