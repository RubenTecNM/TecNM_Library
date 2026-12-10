using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;
using TecNM.Api.Features.Auth;

namespace TecNM.Api.Features.Audit;

public interface IAuditService
{
    Task<AuditListDto> ListAsync(AuditQuery query, CancellationToken cancellationToken = default);
}

public sealed class AuditService(TecNMDbContext db, ILoginUserDirectory userDirectory) : IAuditService
{
    // IDs del catálogo Role (ver specs/authorization.spec.md).
    private const int AdminRoleId = 1;
    private const int LibrarianRoleId = 2;

    private sealed record AccessFallback(int Id, string Email, int RoleId, bool Active);
    private static readonly Dictionary<string, string> TableLabels = new(StringComparer.OrdinalIgnoreCase)
    {
        ["book"] = "Libros",
        ["loan"] = "Préstamos",
        ["visit"] = "Visitas",
        ["user_access"] = "Accesos",
        ["bookstatus"] = "Estados de libro",
        ["shelf"] = "Estantes",
        ["topic"] = "Temas",
        ["author"] = "Autores",
        ["major"] = "Carreras",
        ["service"] = "Servicios",
        ["role"] = "Roles",
        ["book_author"] = "Libro-Autor",
        ["book_topic"] = "Libro-Tema"
    };

    private static readonly HashSet<string> ExcludedFields = new(StringComparer.OrdinalIgnoreCase)
    {
        "id", "idusercreate", "datecreate", "iduserupdate", "dateupdate", "iduserdelete", "datedelete"
    };

    public async Task<AuditListDto> ListAsync(AuditQuery query, CancellationToken cancellationToken = default)
    {
        var page = Math.Max(1, query.Page);
        var pageSize = Math.Clamp(query.PageSize, 1, 100);

        var from = query.From;
        var toExclusive = query.ToExclusive;
        if (from is null && toExclusive is null)
        {
            toExclusive = GetCampusLocalNowUnspecified().Date.AddDays(1);
            from = toExclusive.Value.AddDays(-30);
        }

        IQueryable<AuditLog> rows = db.AuditLogs.AsNoTracking();

        if (from.HasValue)
        {
            rows = rows.Where(a => a.OperationDate >= from.Value);
        }

        if (toExclusive.HasValue)
        {
            rows = rows.Where(a => a.OperationDate < toExclusive.Value);
        }

        if (!string.IsNullOrWhiteSpace(query.Table))
        {
            var table = query.Table.Trim().ToLowerInvariant();
            rows = rows.Where(a => a.TableName == table);
        }

        if (!string.IsNullOrWhiteSpace(query.Operation))
        {
            var operation = query.Operation.Trim().ToUpperInvariant();
            rows = rows.Where(a => a.Operation == operation);
        }

        if (!string.IsNullOrWhiteSpace(query.Actor))
        {
            var pattern = $"%{query.Actor.Trim()}%";
            rows = rows.Where(a =>
                EF.Functions.ILike(a.ActorId ?? string.Empty, pattern)
                || EF.Functions.ILike(a.ActorName ?? string.Empty, pattern)
                || EF.Functions.ILike(a.ActorEmail ?? string.Empty, pattern));
        }

        var total = await rows.CountAsync(cancellationToken);

        var entries = await rows
            .OrderByDescending(a => a.OperationDate)
            .ThenByDescending(a => a.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);

        var items = new List<AuditEntryDto>(entries.Count);
        if (entries.Count > 0)
        {
            var accesses = await LoadAccessFallbacksAsync(cancellationToken);
            var roleNames = await db.Roles
                .AsNoTracking()
                .ToDictionaryAsync(role => role.Id, role => role.Name, cancellationToken);
            var byEmail = new Dictionary<string, LoginControlUser?>(StringComparer.OrdinalIgnoreCase);
            var byId = new Dictionary<Guid, LoginControlUser?>();
            foreach (var entry in entries)
            {
                items.Add(await ToDtoAsync(entry, accesses, roleNames, byEmail, byId, cancellationToken));
            }
        }

        return new AuditListDto(items, total, page, pageSize);
    }

    private async Task<IReadOnlyList<AccessFallback>> LoadAccessFallbacksAsync(CancellationToken cancellationToken)
    {
        return await db.UserAccesses
            .AsNoTracking()
            .IgnoreQueryFilters()
            .OrderBy(a => a.Id)
            .Select(a => new AccessFallback(a.Id, a.Email, a.RoleId, a.IdStatus))
            .ToListAsync(cancellationToken);
    }

    private async Task<AuditEntryDto> ToDtoAsync(
        AuditLog entry,
        IReadOnlyList<AccessFallback> accesses,
        IReadOnlyDictionary<int, string> roleNames,
        Dictionary<string, LoginControlUser?> byEmail,
        Dictionary<Guid, LoginControlUser?> byId,
        CancellationToken cancellationToken)
    {
        var dto = ToDto(entry);
        var oldData = Parse(entry.OldData);
        var newData = Parse(entry.NewData);

        var actorId = dto.ActorId;
        var actorName = dto.ActorName;
        var actorEmail = dto.ActorEmail;

        // 1) Visita: el registro guarda al bibliotecario responsable (GUID de LoginControl).
        var librarianExternalId = FirstString(newData ?? oldData, "librarian_external_id");
        if (string.Equals(entry.TableName, "visit", StringComparison.OrdinalIgnoreCase)
            && Guid.TryParse(librarianExternalId, out var librarianGuid)
            && (!IsEmail(actorEmail) || string.IsNullOrWhiteSpace(actorName)))
        {
            var librarian = await ResolveByIdAsync(librarianGuid, byId, cancellationToken);
            ApplyResolvedUser(librarian, ref actorId, ref actorName, ref actorEmail);
        }

        // Nota: el campo "responsible" del préstamo NO se usa aquí porque puede estar
        // fijo en datos antiguos y no corresponder al correo resuelto. Solo se usa
        // como último recurso al final, si no hay correo/nombre de LoginControl.

        // 2) Sin correo de actor: derivarlo de user_access según el rol del área
        //    (operación = Bibliotecario; accesos/roles = Admin). Cubre movimientos
        //    anteriores a la captura de sesión, donde el ID heredado no identifica al autor.
        if (!IsEmail(actorEmail))
        {
            if (Guid.TryParse(actorEmail ?? actorId, out var actorGuid))
            {
                var resolved = await ResolveByIdAsync(actorGuid, byId, cancellationToken);
                ApplyResolvedUser(resolved, ref actorId, ref actorName, ref actorEmail);
            }

            if (!IsEmail(actorEmail))
            {
                var fallback = ResolveFallbackAccess(entry, accesses);
                if (fallback is not null)
                {
                    actorEmail = fallback.Email;
                    actorId = string.IsNullOrWhiteSpace(actorId) ? fallback.Email : actorId;
                    // El nombre previo no necesariamente corresponde a este correo:
                    // se limpia para resolver el nombre correcto de este correo (paso 3).
                    actorName = null;
                }
            }
        }

        // 3) Nombre de la persona vía LoginControl a partir del correo (user_access).
        //    Es el nombre que se muestra arriba del correo y siempre corresponde a ese correo.
        //    La interfaz muestra el nombre arriba y el correo debajo.
        if (string.IsNullOrWhiteSpace(actorName) && IsEmail(actorEmail))
        {
            var resolved = await ResolveByEmailAsync(actorEmail!, byEmail, cancellationToken);
            ApplyResolvedUser(resolved, ref actorId, ref actorName, ref actorEmail);
        }

        // 4) Último recurso: nombre guardado en el registro (préstamo), solo si no hay
        //    correo resuelto ni nombre de LoginControl. Nunca se muestra encima de un
        //    correo distinto, para no atribuir un nombre ajeno a ese correo.
        if (string.IsNullOrWhiteSpace(actorName)
            && !IsEmail(actorEmail)
            && string.Equals(entry.TableName, "loan", StringComparison.OrdinalIgnoreCase))
        {
            actorName = FirstString(newData ?? oldData, "responsible");
        }

        // Rol del actor según user_access (por su correo ya resuelto).
        string? actorRole = null;
        if (IsEmail(actorEmail))
        {
            var access = accesses.FirstOrDefault(a =>
                string.Equals(a.Email, actorEmail, StringComparison.OrdinalIgnoreCase));
            if (access is not null && roleNames.TryGetValue(access.RoleId, out var roleName))
            {
                actorRole = roleName;
            }
        }

        return dto with
        {
            ActorId = actorId,
            ActorName = actorName,
            ActorEmail = actorEmail,
            ActorRole = actorRole
        };
    }

    private static AccessFallback? ResolveFallbackAccess(AuditLog entry, IReadOnlyList<AccessFallback> accesses)
    {
        var desiredRoleId = entry.TableName is "user_access" or "role" ? AdminRoleId : LibrarianRoleId;

        var byInstitutionalId = accesses.FirstOrDefault(a =>
            a.Id == entry.InstitutionalUserId && a.RoleId == desiredRoleId);
        if (byInstitutionalId is not null)
        {
            return byInstitutionalId;
        }

        return accesses
            .Where(a => a.RoleId == desiredRoleId)
            .OrderByDescending(a => a.Active)
            .ThenBy(a => a.Id)
            .FirstOrDefault();
    }

    private async Task<LoginControlUser?> ResolveByEmailAsync(
        string email,
        Dictionary<string, LoginControlUser?> cache,
        CancellationToken cancellationToken)
    {
        if (cache.TryGetValue(email, out var cached))
        {
            return cached;
        }

        var user = await userDirectory.GetByEmailAsync(email, cancellationToken);
        cache[email] = user;
        return user;
    }

    private async Task<LoginControlUser?> ResolveByIdAsync(
        Guid id,
        Dictionary<Guid, LoginControlUser?> cache,
        CancellationToken cancellationToken)
    {
        if (cache.TryGetValue(id, out var cached))
        {
            return cached;
        }

        var user = await userDirectory.GetByIdAsync(id, cancellationToken);
        cache[id] = user;
        return user;
    }

    private static void ApplyResolvedUser(
        LoginControlUser? user,
        ref string? actorId,
        ref string? actorName,
        ref string? actorEmail)
    {
        if (user is null)
        {
            return;
        }

        actorId = user.Id.ToString();
        if (!string.IsNullOrWhiteSpace(user.FullName))
        {
            actorName = user.FullName;
        }

        if (!string.IsNullOrWhiteSpace(user.Email))
        {
            actorEmail = user.Email;
        }
    }

    private static bool IsEmail(string? value)
    {
        return !string.IsNullOrWhiteSpace(value) && value.Contains('@');
    }

    private static AuditEntryDto ToDto(AuditLog entry)
    {
        var oldData = Parse(entry.OldData);
        var newData = Parse(entry.NewData);
        var operationLabel = ResolveOperationLabel(entry.Operation, oldData, newData);

        return new AuditEntryDto(
            entry.Id,
            entry.OperationDate,
            entry.TableName,
            TableLabels.TryGetValue(entry.TableName, out var label) ? label : entry.TableName,
            entry.Operation,
            operationLabel,
            entry.RecordId,
            entry.ActorId,
            entry.ActorName,
            entry.ActorEmail,
            entry.InstitutionalUserId,
            BuildSummary(entry, oldData, newData),
            BuildChanges(oldData, newData));
    }

    private static string ResolveOperationLabel(string operation, JsonElement? oldData, JsonElement? newData)
    {
        if (string.Equals(operation, "UPDATE", StringComparison.OrdinalIgnoreCase)
            && IsSoftDelete(oldData, newData))
        {
            return "Baja lógica";
        }

        return operation.ToUpperInvariant() switch
        {
            "INSERT" => "Alta",
            "UPDATE" => "Edición",
            "DELETE" => "Eliminación",
            _ => operation
        };
    }

    private static bool IsSoftDelete(JsonElement? oldData, JsonElement? newData)
    {
        return GetBoolean(oldData, "idstatus") == true && GetBoolean(newData, "idstatus") == false;
    }

    private static string BuildSummary(AuditLog entry, JsonElement? oldData, JsonElement? newData)
    {
        var source = newData ?? oldData;
        var title = FirstString(source, "title", "loan_folio", "visitor_name", "email", "name");
        if (!string.IsNullOrWhiteSpace(title))
        {
            return title;
        }

        var folio = FirstString(source, "folio");
        if (!string.IsNullOrWhiteSpace(folio))
        {
            return folio;
        }

        return entry.RecordId.HasValue ? $"Registro #{entry.RecordId.Value}" : "Sin referencia";
    }

    private static IReadOnlyList<AuditChangeDto> BuildChanges(JsonElement? oldData, JsonElement? newData)
    {
        if (oldData is null || newData is null)
        {
            return [];
        }

        var changes = new List<AuditChangeDto>();
        var keys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        if (oldData.Value.ValueKind == JsonValueKind.Object)
        {
            foreach (var property in oldData.Value.EnumerateObject())
            {
                keys.Add(property.Name);
            }
        }

        if (newData.Value.ValueKind == JsonValueKind.Object)
        {
            foreach (var property in newData.Value.EnumerateObject())
            {
                keys.Add(property.Name);
            }
        }

        foreach (var key in keys.OrderBy(k => k, StringComparer.OrdinalIgnoreCase))
        {
            if (ExcludedFields.Contains(key))
            {
                continue;
            }

            var oldValue = FormatValue(GetProperty(oldData, key));
            var newValue = FormatValue(GetProperty(newData, key));
            if (!string.Equals(oldValue, newValue, StringComparison.Ordinal))
            {
                changes.Add(new AuditChangeDto(key, oldValue, newValue));
            }
        }

        return changes;
    }

    private static JsonElement? Parse(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
        {
            return null;
        }

        try
        {
            using var document = JsonDocument.Parse(json);
            return document.RootElement.Clone();
        }
        catch (JsonException)
        {
            return null;
        }
    }

    private static JsonElement? GetProperty(JsonElement? data, string propertyName)
    {
        if (data is null || data.Value.ValueKind != JsonValueKind.Object)
        {
            return null;
        }

        return data.Value.TryGetProperty(propertyName, out var value) ? value : null;
    }

    private static string? FirstString(JsonElement? data, params string[] keys)
    {
        foreach (var key in keys)
        {
            var value = GetProperty(data, key);
            var text = FormatValue(value);
            if (!string.IsNullOrWhiteSpace(text))
            {
                return text;
            }
        }

        return null;
    }

    private static bool? GetBoolean(JsonElement? data, string key)
    {
        var value = GetProperty(data, key);
        if (value is null)
        {
            return null;
        }

        return value.Value.ValueKind switch
        {
            JsonValueKind.True => true,
            JsonValueKind.False => false,
            JsonValueKind.String when bool.TryParse(value.Value.GetString(), out var parsed) => parsed,
            _ => null
        };
    }

    private static string? FormatValue(JsonElement? value)
    {
        if (value is null || value.Value.ValueKind == JsonValueKind.Null || value.Value.ValueKind == JsonValueKind.Undefined)
        {
            return null;
        }

        return value.Value.ValueKind == JsonValueKind.String
            ? value.Value.GetString()
            : value.Value.GetRawText();
    }

    private static DateTime GetCampusLocalNowUnspecified()
    {
        try
        {
            var tz = TimeZoneInfo.FindSystemTimeZoneById(
                OperatingSystem.IsWindows() ? "Central Standard Time (Mexico)" : "America/Monterrey");
            return DateTime.SpecifyKind(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, tz), DateTimeKind.Unspecified);
        }
        catch (TimeZoneNotFoundException)
        {
            return DateTime.SpecifyKind(DateTime.UtcNow.AddHours(-6), DateTimeKind.Unspecified);
        }
    }
}