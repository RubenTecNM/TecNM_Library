namespace TecNM.Api.Features.RemoteAuth;

public sealed class RemoteAuthOptions
{
    public const string SectionName = "LoginControl";

    public string? ModuleId { get; set; }
    public string? ApiKey { get; set; }
    public string? AuthorizeUrl { get; set; }
    public string? ExchangeUrl { get; set; }
    public string? ValidateSessionUrl { get; set; }
    public string? PortalUrl { get; set; }
    public string? FrontendUrl { get; set; }
    public string? SessionSecret { get; set; }

    public static bool TryGetValidUri(string? value, bool allowHttpLocalhost, out Uri uri)
    {
        uri = default!;

        if (string.IsNullOrWhiteSpace(value))
        {
            return false;
        }

        if (!Uri.TryCreate(value.Trim(), UriKind.Absolute, out var parsed))
        {
            return false;
        }

        if (parsed.Scheme.Equals(Uri.UriSchemeHttps, StringComparison.OrdinalIgnoreCase))
        {
            uri = parsed;
            return true;
        }

        if (allowHttpLocalhost
            && parsed.Scheme.Equals(Uri.UriSchemeHttp, StringComparison.OrdinalIgnoreCase)
            && parsed.IsLoopback)
        {
            uri = parsed;
            return true;
        }

        return false;
    }
}
