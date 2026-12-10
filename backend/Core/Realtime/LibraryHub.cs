using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace TecNM.Api.Core.Realtime;

/// <summary>
/// Canal en tiempo real del módulo. Solo usuarios autenticados (sesión LoginControl);
/// el servidor emite avisos tras mutaciones exitosas de inventario, circulación y asistencia.
/// </summary>
[Authorize]
public sealed class LibraryHub : Hub
{
}
