using System.Data.Common;
using System.Security.Claims;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace TecNM.Api.Core.Identity;

/// <summary>
/// Al iniciar la transacción de cada guardado, fija el actor de la sesión como
/// variables locales de esa transacción en su misma conexión, para que el trigger
/// de <c>AuditLog</c> registre a la persona que inició sesión (cada bibliotecario
/// con su correo/nombre, nunca uno fijo). Complementa a <see cref="AuditActorMiddleware"/>.
/// </summary>
public sealed class AuditActorTransactionInterceptor(IHttpContextAccessor httpContextAccessor) : DbTransactionInterceptor
{
    public override async ValueTask<DbTransaction> TransactionStartedAsync(
        DbConnection connection,
        TransactionEndEventData eventData,
        DbTransaction transaction,
        CancellationToken cancellationToken = default)
    {
        await ApplyActorAsync(transaction, cancellationToken);
        return transaction;
    }

    private async Task ApplyActorAsync(DbTransaction transaction, CancellationToken cancellationToken)
    {
        var connection = transaction.Connection;
        if (connection is null)
        {
            return;
        }

        var user = httpContextAccessor.HttpContext?.User;
        var actorId = user?.FindFirstValue("external_user_id") ?? user?.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;
        var actorName = user?.FindFirstValue(ClaimTypes.Name) ?? string.Empty;
        var actorEmail = user?.FindFirstValue("institutional_id") ?? string.Empty;

        await using var command = connection.CreateCommand();
        command.Transaction = transaction;
        command.CommandText = """
            SELECT set_config('app.actor_id', @actor_id, true),
                   set_config('app.actor_name', @actor_name, true),
                   set_config('app.actor_email', @actor_email, true)
            """;
        AddParameter(command, "actor_id", actorId);
        AddParameter(command, "actor_name", actorName);
        AddParameter(command, "actor_email", actorEmail);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }

    private static void AddParameter(DbCommand command, string name, string value)
    {
        var parameter = command.CreateParameter();
        parameter.ParameterName = name;
        parameter.Value = value;
        command.Parameters.Add(parameter);
    }
}
