import * as signalR from '@microsoft/signalr'

interface RealtimePayload {
  message?: string
}

const EVENT_FALLBACKS: Record<string, string> = {
  inventoryUpdated: 'El inventario se actualizó.',
  circulationUpdated: 'Circulación se actualizó.',
  attendanceUpdated: 'El registro de asistencia se actualizó.',
}

/** Conecta al hub SignalR del módulo (cookie de sesión) y avisa cada evento recibido. */
export function startLibraryRealtime(onMessage: (message: string) => void): () => void {
  const connection = new signalR.HubConnectionBuilder()
    .withUrl('/hubs/library', { withCredentials: true })
    .withAutomaticReconnect()
    .configureLogging(signalR.LogLevel.Warning)
    .build()

  for (const [event, fallback] of Object.entries(EVENT_FALLBACKS)) {
    connection.on(event, (payload?: RealtimePayload) => {
      onMessage(payload?.message?.trim() ? payload.message : fallback)
    })
  }

  void connection.start().catch(() => {
    // Sin conexión en tiempo real la app sigue operando por REST.
  })

  return () => {
    void connection.stop().catch(() => undefined)
  }
}
