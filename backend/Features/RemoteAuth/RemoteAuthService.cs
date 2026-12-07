using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;

namespace TecNM.Api.Features.RemoteAuth;

public sealed record RemoteAuthExchangeResult(
    LocalSessionUser User,
    string CentralSessionId,
    DateTimeOffset CentralSessionExpiresAt);

public sealed class RemoteAuthService(
    IHttpClientFactory httpClientFactory,
    IOptions<RemoteAuthOptions> options,
    IWebHostEnvironment environment,
    ILogger<RemoteAuthService> logger)
{
    public const string HttpClientName = "LoginControl";

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public string GenerateState()
    {
        var bytes = RandomNumberGenerator.GetBytes(32);
        return Convert.ToHexStringLower(bytes);
    }

    public bool IsValidStateFormat(string? state)
    {
        if (string.IsNullOrEmpty(state) || state.Length < 32 || state.Length > 128)
        {
            return false;
        }

        foreach (var ch in state)
        {
            if (!char.IsAsciiLetterOrDigit(ch) && ch != '-' && ch != '_')
            {
                return false;
            }
        }

        return true;
    }

    public bool ValidateState(string? queryState, string? cookieState)
    {
        if (!IsValidStateFormat(queryState) || !IsValidStateFormat(cookieState))
        {
            return false;
        }

        var queryBytes = Encoding.UTF8.GetBytes(queryState!);
        var cookieBytes = Encoding.UTF8.GetBytes(cookieState!);

        return CryptographicOperations.FixedTimeEquals(queryBytes, cookieBytes);
    }

    public async Task<RemoteAuthExchangeResult?> ExchangeAsync(string code, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(code))
        {
            return null;
        }

        var cfg = options.Value;
        if (string.IsNullOrWhiteSpace(cfg.ModuleId)
            || string.IsNullOrWhiteSpace(cfg.ApiKey)
            || !RemoteAuthOptions.TryGetValidUri(cfg.ExchangeUrl, environment.IsDevelopment(), out var exchangeUri))
        {
            logger.LogWarning("Configuración incompleta o inválida de LoginControl para exchange.");
            return null;
        }

        try
        {
            var client = httpClientFactory.CreateClient(HttpClientName);
            using var request = new HttpRequestMessage(HttpMethod.Post, exchangeUri);
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", cfg.ApiKey.Trim());
            request.Content = JsonContent.Create(new
            {
                moduleId = cfg.ModuleId.Trim(),
                code = code.Trim()
            });

            using var response = await client.SendAsync(request, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                logger.LogWarning("Exchange con LoginControl falló con código HTTP {StatusCode}.", (int)response.StatusCode);
                return null;
            }

            var payload = await response.Content.ReadFromJsonAsync<ExchangeResponseDto>(JsonOptions, cancellationToken);
            if (payload?.User is null
                || payload.Session is null
                || string.IsNullOrWhiteSpace(payload.User.Id)
                || payload.Session.ExpiresAt <= DateTimeOffset.UtcNow)
            {
                logger.LogWarning("Respuesta de exchange de LoginControl inválida o sesión vencida.");
                return null;
            }

            var email = !string.IsNullOrWhiteSpace(payload.User.GoogleEmail)
                ? payload.User.GoogleEmail.Trim()
                : payload.User.MicrosoftEmail?.Trim() ?? string.Empty;

            var nameParts = new[]
            {
                payload.User.FirstNames?.Trim(),
                payload.User.PaternalLastName?.Trim(),
                payload.User.MaternalLastName?.Trim()
            }.Where(part => !string.IsNullOrWhiteSpace(part));

            var fullName = string.Join(" ", nameParts);
            if (string.IsNullOrWhiteSpace(fullName))
            {
                fullName = !string.IsNullOrWhiteSpace(email) ? email : payload.User.Id.Trim();
            }

            var localUser = new LocalSessionUser(
                Id: payload.User.Id.Trim(),
                Name: fullName,
                Email: email,
                Role: "Admin");

            return new RemoteAuthExchangeResult(
                User: localUser,
                CentralSessionId: payload.Session.Id?.Trim() ?? string.Empty,
                CentralSessionExpiresAt: payload.Session.ExpiresAt);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            logger.LogWarning(ex, "Error al ejecutar exchange con LoginControl.");
            return null;
        }
    }

    private sealed record ExchangeResponseDto(
        ExchangeUserDto? User,
        ExchangeSessionDto? Session);

    private sealed record ExchangeUserDto(
        string? Id,
        string? FirstNames,
        string? PaternalLastName,
        string? MaternalLastName,
        string? GoogleEmail,
        string? MicrosoftEmail);

    private sealed record ExchangeSessionDto(
        string? Id,
        DateTimeOffset ExpiresAt);
}
