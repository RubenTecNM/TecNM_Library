using Microsoft.AspNetCore.Authentication;
using Microsoft.EntityFrameworkCore;
using Microsoft.OpenApi;
using TecNM.Api.Core.Identity;
using TecNM.Api.Core.RealTime;
using TecNM.Api.Data;
using TecNM.Api.Features.Attendance;
using TecNM.Api.Features.Books;
using TecNM.Api.Features.Circulation;
using TecNM.Api.Features.Dashboard;
using TecNM.Api.Features.RemoteAuth;

const string FrontendCors = "Frontend";

AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

LoadDotEnv();

var builder = WebApplication.CreateBuilder(args);
var configuration = builder.Configuration;

var connectionString = configuration.GetConnectionString("DefaultConnection");
if (string.IsNullOrWhiteSpace(connectionString))
{
    throw new InvalidOperationException(
        "Falta ConnectionStrings__DefaultConnection en la configuración.");
}

var allowedOrigins = (configuration["Cors:AllowedOrigins"] ?? configuration["Cors:AllowedOrigin"])
    ?.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
    .Select(origin => origin.TrimEnd('/'))
    .ToArray();

if (allowedOrigins is null || allowedOrigins.Length == 0)
{
    if (builder.Environment.IsDevelopment())
    {
        allowedOrigins = ["https://localhost:6050", "http://localhost:6050"];
    }
    else
    {
        throw new InvalidOperationException(
            "Cors__AllowedOrigin o Cors__AllowedOrigins es obligatorio en producción.");
    }
}

foreach (var origin in allowedOrigins)
{
    if (!Uri.TryCreate(origin, UriKind.Absolute, out var originUri)
        || (!builder.Environment.IsDevelopment() && originUri.Scheme != Uri.UriSchemeHttps))
    {
        throw new InvalidOperationException(
            builder.Environment.IsDevelopment()
                ? $"El origen CORS '{origin}' debe ser una URI absoluta válida."
                : $"El origen CORS '{origin}' debe ser un origen HTTPS absoluto.");
    }
}

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    options.AddSecurityDefinition(MockBearerAuthenticationHandler.SchemeName, new OpenApiSecurityScheme
    {
        Name = "Authorization",
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "Token",
        In = ParameterLocation.Header,
        Description = "Tokens Mock de TecNM_LoginControl: admin-token | librarian-token | reader-token"
    });

    options.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference(MockBearerAuthenticationHandler.SchemeName, document)] = []
    });
});
builder.Services.Configure<RemoteAuthOptions>(
    configuration.GetSection(RemoteAuthOptions.SectionName));
builder.Services.AddHttpClient(RemoteAuthService.HttpClientName, client =>
{
    client.Timeout = TimeSpan.FromSeconds(15);
});
builder.Services.AddSingleton<LocalSessionService>();
builder.Services.AddScoped<RemoteAuthService>();
builder.Services.AddSingleton<IIdentityProvider, MockIdentityProvider>();
builder.Services
    .AddAuthentication(MockBearerAuthenticationHandler.SchemeName)
    .AddScheme<AuthenticationSchemeOptions, MockBearerAuthenticationHandler>(
        MockBearerAuthenticationHandler.SchemeName,
        null);
builder.Services.AddAuthorization();
builder.Services.AddSignalR();
builder.Services.AddDbContext<TecNMDbContext>(options => options.UseNpgsql(connectionString));
builder.Services.AddScoped<IBookService, BookService>();
builder.Services.AddScoped<IStudentDataProvider, MockStudentDataProvider>();
builder.Services.AddScoped<ICirculationService, CirculationService>();
builder.Services.AddScoped<IBooksService, BooksService>();
builder.Services.AddScoped<IAttendanceService, AttendanceService>();
builder.Services.AddScoped<IDashboardService, DashboardService>();
builder.Services.AddCors(options => options.AddPolicy(FrontendCors, policy =>
    policy.WithOrigins(allowedOrigins).AllowAnyHeader().AllowAnyMethod().AllowCredentials()));

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseHttpsRedirection();
}
app.UseCors(FrontendCors);
app.UseSwagger();
app.UseSwaggerUI();
// Autenticación pausada temporalmente para pruebas libres de módulos
app.MapGet("/api/health", () => Results.Ok(new { status = "ok" }));
app.MapHub<NotificationHub>("/hubs/notifications");
app.MapControllers();

app.Run();

static void LoadDotEnv()
{
    var searchDir = new DirectoryInfo(Directory.GetCurrentDirectory());
    DirectoryInfo? backendDir = null;

    if (File.Exists(Path.Combine(searchDir.FullName, "TecNM.Api.csproj")))
    {
        backendDir = searchDir;
    }
    else if (Directory.Exists(Path.Combine(searchDir.FullName, "backend")))
    {
        backendDir = new DirectoryInfo(Path.Combine(searchDir.FullName, "backend"));
    }
    else
    {
        var baseDir = new DirectoryInfo(AppContext.BaseDirectory);
        while (baseDir != null)
        {
            if (File.Exists(Path.Combine(baseDir.FullName, "TecNM.Api.csproj")))
            {
                backendDir = baseDir;
                break;
            }

            baseDir = baseDir.Parent;
        }
    }

    if (backendDir == null)
    {
        return;
    }

    var envPath = Path.Combine(backendDir.FullName, ".env");
    if (!File.Exists(envPath))
    {
        return;
    }

    foreach (var rawLine in File.ReadAllLines(envPath))
    {
        var line = rawLine.Trim();
        if (string.IsNullOrWhiteSpace(line) || line.StartsWith('#'))
        {
            continue;
        }

        var separatorIndex = line.IndexOf('=');
        if (separatorIndex <= 0)
        {
            continue;
        }

        var key = line[..separatorIndex].Trim();
        var value = line[(separatorIndex + 1)..].Trim().Trim('"', '\'');

        if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable(key)))
        {
            Environment.SetEnvironmentVariable(key, value);
        }
    }
}
