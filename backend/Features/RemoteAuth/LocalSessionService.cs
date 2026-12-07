using System.Buffers.Text;
using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;

namespace TecNM.Api.Features.RemoteAuth;

public sealed record LocalSessionUser(
    string Id,
    string Name,
    string Email,
    string Role);

public sealed record LocalSessionPayload(
    LocalSessionUser User,
    DateTimeOffset ExpiresAt);

public sealed class LocalSessionService
{
    public const string CookieName = "tecnm_session";

    private static readonly TimeSpan DefaultSessionDuration = TimeSpan.FromHours(8);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    private readonly byte[] _signingKey;
    private readonly ConcurrentDictionary<string, DateTimeOffset> _revokedTokens = new(StringComparer.Ordinal);

    public LocalSessionService(IOptions<RemoteAuthOptions> options)
    {
        var configuredSecret = options.Value.SessionSecret;
        _signingKey = string.IsNullOrWhiteSpace(configuredSecret)
            ? RandomNumberGenerator.GetBytes(32)
            : SHA256.HashData(Encoding.UTF8.GetBytes(configuredSecret.Trim()));
    }

    public string CreateToken(LocalSessionUser user, out DateTimeOffset localExpiresAt)
    {
        localExpiresAt = DateTimeOffset.UtcNow.Add(DefaultSessionDuration);
        return CreateToken(user, localExpiresAt);
    }

    public string CreateToken(LocalSessionUser user, DateTimeOffset expiresAt)
    {
        var payload = new LocalSessionPayload(user, expiresAt);
        var payloadBytes = JsonSerializer.SerializeToUtf8Bytes(payload, JsonOptions);
        var payloadEncoded = Base64Url.EncodeToString(payloadBytes);
        var signatureBytes = ComputeSignature(payloadEncoded);
        var signatureEncoded = Base64Url.EncodeToString(signatureBytes);

        return $"{payloadEncoded}.{signatureEncoded}";
    }

    public LocalSessionPayload? ValidateToken(string? token)
    {
        if (string.IsNullOrWhiteSpace(token))
        {
            return null;
        }

        var trimmed = token.Trim();
        var tokenKey = ComputeTokenKey(trimmed);
        if (_revokedTokens.TryGetValue(tokenKey, out var revokedUntil))
        {
            if (revokedUntil > DateTimeOffset.UtcNow)
            {
                return null;
            }

            _revokedTokens.TryRemove(tokenKey, out _);
        }

        var separatorIndex = trimmed.IndexOf('.');
        if (separatorIndex <= 0 || separatorIndex == trimmed.Length - 1)
        {
            return null;
        }

        if (trimmed.IndexOf('.', separatorIndex + 1) >= 0)
        {
            return null;
        }

        var payloadEncoded = trimmed[..separatorIndex];
        var signatureEncoded = trimmed[(separatorIndex + 1)..];

        byte[] providedSignature;
        byte[] payloadBytes;
        try
        {
            providedSignature = Base64Url.DecodeFromChars(signatureEncoded);
            payloadBytes = Base64Url.DecodeFromChars(payloadEncoded);
        }
        catch (FormatException)
        {
            return null;
        }

        var expectedSignature = ComputeSignature(payloadEncoded);
        if (!CryptographicOperations.FixedTimeEquals(providedSignature, expectedSignature))
        {
            return null;
        }

        LocalSessionPayload? payload;
        try
        {
            payload = JsonSerializer.Deserialize<LocalSessionPayload>(payloadBytes, JsonOptions);
        }
        catch (JsonException)
        {
            return null;
        }

        if (payload?.User is null
            || string.IsNullOrWhiteSpace(payload.User.Id)
            || payload.ExpiresAt <= DateTimeOffset.UtcNow)
        {
            return null;
        }

        return payload;
    }

    public void Revoke(string? token)
    {
        if (string.IsNullOrWhiteSpace(token))
        {
            return;
        }

        PruneExpiredRevocations();

        var trimmed = token.Trim();
        var validated = ValidateToken(trimmed);
        var revokeUntil = validated?.ExpiresAt ?? DateTimeOffset.UtcNow.Add(DefaultSessionDuration);

        _revokedTokens[ComputeTokenKey(trimmed)] = revokeUntil;
    }

    private byte[] ComputeSignature(string payloadEncoded)
    {
        var data = Encoding.UTF8.GetBytes(payloadEncoded);
        return HMACSHA256.HashData(_signingKey, data);
    }

    private static string ComputeTokenKey(string token)
    {
        var hash = SHA256.HashData(Encoding.UTF8.GetBytes(token));
        return Convert.ToHexStringLower(hash);
    }

    private void PruneExpiredRevocations()
    {
        var now = DateTimeOffset.UtcNow;
        foreach (var entry in _revokedTokens)
        {
            if (entry.Value <= now)
            {
                _revokedTokens.TryRemove(entry.Key, out _);
            }
        }
    }
}
