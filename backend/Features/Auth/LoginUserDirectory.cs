using System.Collections.Concurrent;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace TecNM.Api.Features.Auth;

public sealed record LoginControlStudent(
    string EnrollmentNumber,
    Guid? CareerId,
    string? CareerName,
    int? Semester);

public sealed record LoginControlUser(
    Guid Id,
    string FirstNames,
    string? PaternalLastName,
    string? MaternalLastName,
    string? GoogleEmail,
    string? MicrosoftEmail,
    LoginControlStudent? Student)
{
    public string FullName
    {
        get
        {
            var parts = new[] { FirstNames, PaternalLastName, MaternalLastName }
                .Where(part => !string.IsNullOrWhiteSpace(part));
            var name = string.Join(' ', parts).Trim();
            return string.IsNullOrWhiteSpace(name) ? "Usuario TecNM" : name;
        }
    }

    public string? Email => !string.IsNullOrWhiteSpace(MicrosoftEmail) ? MicrosoftEmail : GoogleEmail;
    public string? Enrollment => Student?.EnrollmentNumber;
    public string? CareerName => Student?.CareerName;
    public int? Semester => Student?.Semester;
    public bool IsStudent => Student is not null;
}

/// <summary>
/// Consulta usuarios registrados en LoginControl (servidor a servidor) para enriquecer
/// préstamos y visitas con los datos institucionales reales.
/// </summary>
public interface ILoginUserDirectory
{
    Task<LoginControlUser?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default);
    Task<LoginControlUser?> GetByEmailAsync(string email, CancellationToken cancellationToken = default);
    Task<LoginControlUser?> GetByEnrollmentAsync(string enrollment, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<LoginControlUser>> SearchAsync(
        string? id = null,
        string? email = null,
        string? enrollment = null,
        string? fullName = null,
        CancellationToken cancellationToken = default);
}

public sealed class LoginUserDirectory(
    IConfiguration configuration,
    IHttpClientFactory httpClientFactory,
    ILogger<LoginUserDirectory> logger) : ILoginUserDirectory
{
    private static readonly TimeSpan CacheTtl = TimeSpan.FromMinutes(5);
    private readonly ConcurrentDictionary<Guid, CacheEntry> _cache = new();

    private sealed record CacheEntry(LoginControlUser User, DateTimeOffset ExpiresAt);

    public async Task<LoginControlUser?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default)
    {
        if (id == Guid.Empty)
        {
            return null;
        }

        if (TryGetCached(id, out var cached))
        {
            return cached;
        }

        var user = await SendForUserAsync($"api/modules/users/{id}", cancellationToken);
        if (user is not null)
        {
            Store(user);
        }

        return user;
    }

    public async Task<LoginControlUser?> GetByEmailAsync(string email, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(email))
        {
            return null;
        }

        var encoded = Uri.EscapeDataString(email.Trim());
        var user = await SendForUserAsync($"api/modules/users/by-email?email={encoded}", cancellationToken);
        if (user is not null)
        {
            Store(user);
        }

        return user;
    }

    public async Task<LoginControlUser?> GetByEnrollmentAsync(string enrollment, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(enrollment))
        {
            return null;
        }

        var encoded = Uri.EscapeDataString(enrollment.Trim());
        var user = await SendForUserAsync($"api/modules/users/by-enrollment/{encoded}", cancellationToken);
        if (user is not null)
        {
            Store(user);
        }

        return user;
    }

    public async Task<IReadOnlyList<LoginControlUser>> SearchAsync(
        string? id = null,
        string? email = null,
        string? enrollment = null,
        string? fullName = null,
        CancellationToken cancellationToken = default)
    {
        var filters = new List<string>();
        if (!string.IsNullOrWhiteSpace(id)) filters.Add($"id={Uri.EscapeDataString(id.Trim())}");
        if (!string.IsNullOrWhiteSpace(email)) filters.Add($"email={Uri.EscapeDataString(email.Trim())}");
        if (!string.IsNullOrWhiteSpace(enrollment)) filters.Add($"enrollment={Uri.EscapeDataString(enrollment.Trim())}");
        if (!string.IsNullOrWhiteSpace(fullName)) filters.Add($"fullName={Uri.EscapeDataString(fullName.Trim())}");

        if (filters.Count == 0)
        {
            return [];
        }

        var users = await SendForListAsync($"api/modules/users?{string.Join('&', filters)}", cancellationToken);
        foreach (var user in users)
        {
            Store(user);
        }

        return users;
    }

    private bool TryGetCached(Guid id, out LoginControlUser? user)
    {
        if (_cache.TryGetValue(id, out var entry) && entry.ExpiresAt > DateTimeOffset.UtcNow)
        {
            user = entry.User;
            return true;
        }

        _cache.TryRemove(id, out _);
        user = null;
        return false;
    }

    private void Store(LoginControlUser user) =>
        _cache[user.Id] = new CacheEntry(user, DateTimeOffset.UtcNow.Add(CacheTtl));

    private async Task<LoginControlUser?> SendForUserAsync(string relativePath, CancellationToken cancellationToken)
    {
        using var request = TryBuildRequest(relativePath, out var client);
        if (request is null || client is null)
        {
            return null;
        }

        try
        {
            using var response = await client.SendAsync(request, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                return null;
            }

            await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
            var dto = await JsonSerializer.DeserializeAsync<UserDto>(stream, JsonOptions, cancellationToken);
            return dto is null ? null : ToUser(dto);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            logger.LogWarning(ex, "No fue posible consultar {Path} en LoginControl.", relativePath);
            return null;
        }
    }

    private async Task<IReadOnlyList<LoginControlUser>> SendForListAsync(string relativePath, CancellationToken cancellationToken)
    {
        using var request = TryBuildRequest(relativePath, out var client);
        if (request is null || client is null)
        {
            return [];
        }

        try
        {
            using var response = await client.SendAsync(request, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                return [];
            }

            await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
            var payload = await JsonSerializer.DeserializeAsync<UserListDto>(stream, JsonOptions, cancellationToken);
            return payload?.Users.Select(ToUser).ToList() ?? [];
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            logger.LogWarning(ex, "No fue posible consultar {Path} en LoginControl.", relativePath);
            return [];
        }
    }

    private HttpRequestMessage? TryBuildRequest(string relativePath, out HttpClient? client)
    {
        client = null;

        var moduleId = configuration["ModuleAccess:ModuleId"];
        var apiKey = configuration["ModuleAccess:ApiKey"];
        var baseUrl = ResolveBaseUrl();

        if (string.IsNullOrWhiteSpace(moduleId) || string.IsNullOrWhiteSpace(apiKey) || string.IsNullOrWhiteSpace(baseUrl))
        {
            return null;
        }

        client = httpClientFactory.CreateClient("logincontrol");
        var request = new HttpRequestMessage(HttpMethod.Get, $"{baseUrl}/{relativePath}");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
        request.Headers.Add("X-Module-Id", moduleId);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        return request;
    }

    private string? ResolveBaseUrl()
    {
        var configured = configuration["ModuleAccess:BaseUrl"];
        if (!string.IsNullOrWhiteSpace(configured))
        {
            return configured.TrimEnd('/');
        }

        var exchangeUrl = configuration["ModuleAccess:ExchangeUrl"];
        if (string.IsNullOrWhiteSpace(exchangeUrl) || !Uri.TryCreate(exchangeUrl, UriKind.Absolute, out var uri))
        {
            return null;
        }

        return $"{uri.Scheme}://{uri.Authority}";
    }

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        PropertyNameCaseInsensitive = true
    };

    private static LoginControlUser ToUser(UserDto dto) => new(
        dto.Id,
        dto.FirstNames ?? string.Empty,
        dto.PaternalLastName,
        dto.MaternalLastName,
        dto.GoogleEmail,
        dto.MicrosoftEmail,
        dto.Student is null
            ? null
            : new LoginControlStudent(
                dto.Student.EnrollmentNumber ?? string.Empty,
                dto.Student.CareerId,
                dto.Student.CareerName ?? dto.Student.Career,
                dto.Student.Semester));

    private sealed record UserListDto(
        [property: JsonPropertyName("users")] List<UserDto> Users);

    private sealed record UserDto(
        [property: JsonPropertyName("id")] Guid Id,
        [property: JsonPropertyName("firstNames")] string? FirstNames,
        [property: JsonPropertyName("paternalLastName")] string? PaternalLastName,
        [property: JsonPropertyName("maternalLastName")] string? MaternalLastName,
        [property: JsonPropertyName("googleEmail")] string? GoogleEmail,
        [property: JsonPropertyName("microsoftEmail")] string? MicrosoftEmail,
        [property: JsonPropertyName("student")] StudentDto? Student);

    private sealed record StudentDto(
        [property: JsonPropertyName("enrollmentNumber")] string? EnrollmentNumber,
        [property: JsonPropertyName("careerId")] Guid? CareerId,
        [property: JsonPropertyName("careerName")] string? CareerName,
        [property: JsonPropertyName("career")] string? Career,
        [property: JsonPropertyName("semester")] int? Semester);
}
