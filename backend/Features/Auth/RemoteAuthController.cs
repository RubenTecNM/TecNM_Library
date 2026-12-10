using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Auth;

public sealed record LibrarySession(string Token, Guid ExternalUserId, string InstitutionalId, string Role, string Name);

public interface ILibrarySessionStore
{
    LibrarySession Create(string name, string role, string institutionalId, Guid externalUserId);
    LibrarySession? Get(string? token);
    void Remove(string? token);
}

public sealed class LibrarySessionStore : ILibrarySessionStore
{
    private readonly ConcurrentDictionary<string, LibrarySession> _sessions = new();

    public LibrarySession Create(string name, string role, string institutionalId, Guid externalUserId)
    {
        var token = Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant();
        var session = new LibrarySession(token, externalUserId, institutionalId, role, name);
        _sessions[token] = session;
        return session;
    }

    public LibrarySession? Get(string? token)
    {
        if (string.IsNullOrWhiteSpace(token)) return null;
        return _sessions.TryGetValue(token, out var s) ? s : null;
    }

    public void Remove(string? token)
    {
        if (!string.IsNullOrWhiteSpace(token)) _sessions.TryRemove(token, out _);
    }
}

[ApiController]
public sealed class RemoteAuthController(
    IConfiguration configuration,
    IHttpClientFactory httpClientFactory,
    ILibrarySessionStore sessions,
    IUserAccessService userAccessService) : ControllerBase
{
    public const string StateCookieName = "library_module_state";
    public const string SessionCookieName = "library_session";

    [AllowAnonymous]
    [HttpGet("/auth/remote-login")]
    public async Task<IActionResult> RemoteLogin([FromQuery] string? ticket, [FromQuery] string? code, [FromQuery] string? state, CancellationToken ct)
    {
        if (!string.IsNullOrWhiteSpace(ticket))
        {
            var authorizeUrl = configuration["ModuleAccess:AuthorizeUrl"];
            if (string.IsNullOrWhiteSpace(authorizeUrl))
                return Problem("El modulo no esta configurado.", statusCode: 503);

            var newState = NewState();
            Response.Cookies.Append(StateCookieName, newState, new CookieOptions
            {
                HttpOnly = true,
                Secure = true,
                SameSite = SameSiteMode.Lax,
                Path = "/auth/remote-login",
                MaxAge = TimeSpan.FromMinutes(2),
                IsEssential = true
            });
            var separator = authorizeUrl.Contains('?') ? '&' : '?';
            return Redirect($"{authorizeUrl}{separator}ticket={Uri.EscapeDataString(ticket)}&state={Uri.EscapeDataString(newState)}");
        }

        if (!string.IsNullOrWhiteSpace(code) && !string.IsNullOrWhiteSpace(state))
        {
            var expected = Request.Cookies[StateCookieName];
            DeleteStateCookie();
            if (string.IsNullOrWhiteSpace(expected) || !FixedEquals(expected, state))
                return Redirect("/?session=error");

            var exchange = await ExchangeAsync(code, ct);
            if (exchange is null) return Redirect("/?session=error");

            var session = sessions.Create(exchange.Name, exchange.Role, exchange.InstitutionalId, exchange.ExternalUserId);
            Response.Cookies.Append(SessionCookieName, session.Token, new CookieOptions
            {
                HttpOnly = true,
                Secure = true,
                SameSite = SameSiteMode.Lax,
                Path = "/",
                IsEssential = true
            });
            return Redirect("/");
        }

        // Sin ticket ni código el usuario debe iniciar sesión en LoginControl y lanzar el módulo desde ahí.
        var portalUrl = configuration["ModuleAccess:AuthorizeUrl"];
        if (!string.IsNullOrWhiteSpace(portalUrl) && Uri.TryCreate(portalUrl, UriKind.Absolute, out var portalUri))
            return Redirect($"{portalUri.Scheme}://{portalUri.Authority}");

        return Redirect("/?session=error");
    }

    [AllowAnonymous]
    [HttpGet("/api/auth/me")]
    public IActionResult Me()
    {
        var token = Request.Cookies[SessionCookieName];
        var session = sessions.Get(token);
        if (session is null) return Unauthorized(new { message = "No hay sesion activa." });
        return Ok(new
        {
            user = new
            {
                id = session.ExternalUserId,
                session.Name,
                session.Role,
                session.InstitutionalId
            }
        });
    }

    [AllowAnonymous]
    [HttpPost("/api/auth/logout")]
    public IActionResult Logout()
    {
        var token = Request.Cookies[SessionCookieName];
        sessions.Remove(token);
        Response.Cookies.Delete(SessionCookieName, new CookieOptions { Path = "/", Secure = true, SameSite = SameSiteMode.Lax, HttpOnly = true });
        return NoContent();
    }

    private void DeleteStateCookie() =>
        Response.Cookies.Delete(StateCookieName, new CookieOptions { HttpOnly = true, Secure = true, SameSite = SameSiteMode.Lax, Path = "/auth/remote-login", IsEssential = true });

    private static string NewState()
    {
        const string chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_";
        var bytes = RandomNumberGenerator.GetBytes(48);
        var sb = new StringBuilder(48);
        foreach (var b in bytes) sb.Append(chars[b % chars.Length]);
        return sb.ToString();
    }

    private static bool FixedEquals(string a, string b)
    {
        var ba = Encoding.UTF8.GetBytes(a);
        var bb = Encoding.UTF8.GetBytes(b);
        return ba.Length == bb.Length && CryptographicOperations.FixedTimeEquals(ba, bb);
    }

    private async Task<ExchangeResult?> ExchangeAsync(string code, CancellationToken ct)
    {
        var moduleId = configuration["ModuleAccess:ModuleId"];
        var apiKey = configuration["ModuleAccess:ApiKey"];
        var exchangeUrl = configuration["ModuleAccess:ExchangeUrl"];
        if (string.IsNullOrWhiteSpace(moduleId) || string.IsNullOrWhiteSpace(apiKey) || string.IsNullOrWhiteSpace(exchangeUrl))
            return null;

        var client = httpClientFactory.CreateClient("logincontrol");
        using var request = new HttpRequestMessage(HttpMethod.Post, exchangeUrl);
        request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey);
        request.Content = JsonContent.Create(new { moduleId, code });
        using var response = await client.SendAsync(request, ct);
        if (!response.IsSuccessStatusCode) return null;

        using var doc = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(ct), cancellationToken: ct);
        var root = doc.RootElement;
        if (!root.TryGetProperty("user", out var user)) return null;

        if (!user.TryGetProperty("id", out var idProp) || !Guid.TryParse(idProp.GetString(), out var externalUserId))
            return null;

        var firstNames = user.TryGetProperty("firstNames", out var fn) ? fn.GetString() ?? "" : "";
        var paternal = user.TryGetProperty("paternalLastName", out var pl) ? pl.GetString() ?? "" : "";
        var maternal = user.TryGetProperty("maternalLastName", out var ml) ? ml.GetString() ?? "" : "";
        var name = string.Join(' ', new[] { firstNames, paternal, maternal }.Where(s => !string.IsNullOrWhiteSpace(s)));
        if (string.IsNullOrWhiteSpace(name)) name = "Usuario TecNM";

        var googleEmail = user.TryGetProperty("googleEmail", out var ge) ? ge.GetString() : null;
        var microsoftEmail = user.TryGetProperty("microsoftEmail", out var me) ? me.GetString() : null;
        var institutionalId = microsoftEmail ?? googleEmail ?? externalUserId.ToString();
        var role = await userAccessService.ResolveRoleAsync(new[] { microsoftEmail, googleEmail }, ct);

        return new ExchangeResult(name, role, institutionalId, externalUserId);
    }

    private sealed record ExchangeResult(string Name, string Role, string InstitutionalId, Guid ExternalUserId);
}
