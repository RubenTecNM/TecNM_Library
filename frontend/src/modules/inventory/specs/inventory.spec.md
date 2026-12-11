# Inventario: reactivar ejemplares en proceso de baja

## Comportamiento

- El botón **Dar de Baja** (modal existente) pone el ejemplar en estatus
  `baja` (id 4, “En proceso de baja”) mediante `PUT /api/books/{id}/status`.
  El ejemplar sigue visible en el inventario con su insignia roja actual.
- Un ejemplar en proceso de baja **sí puede cambiar de estado**: desde la ficha
  del ejemplar, el botón **Cambiar Estado** abre el modal existente con las
  opciones Disponible, En reparación y En catálogo (por defecto Disponible).
  Al aplicar, el backend actualiza el estatus; el ejemplar deja de estar en baja.
- El select de estatus en **Editar Ficha** también está habilitado para
  ejemplares en baja (mismos estilos/clases que para el resto).
- Se mantienen los bloqueos existentes: un ejemplar **prestado** no puede
  cambiar de estado ni darse de baja desde Inventario, y el destino
  **Prestado** nunca se fija manualmente (solo vía Circulación).
- **Copias del mismo libro:** ISBN, Dewey, Cutter, título, autor, estante y
  demás datos bibliográficos pueden repetirse entre ejemplares (otra copia
  del mismo libro). El **único campo único es el folio**, que el sistema
  asigna o valida sin duplicados.
- Un ejemplar **Disponible** no puede pasar a **En catálogo** (estatus de
  ejemplares recién llegados): la opción no aparece en Cambiar Estado ni en
  Editar Ficha, y el backend rechaza el cambio. En catálogo sigue disponible
  al registrar un ejemplar nuevo y como filtro/contador del inventario.
- Un ejemplar **en proceso de baja** tampoco puede pasar a En catálogo: en
  Cambiar Estado y Editar Ficha solo se le ofrecen Disponible y En reparación
  (además de su estatus actual en Editar Ficha), y el backend lo rechaza.
- **Varios temas por libro:** al registrar un ejemplar se pueden seleccionar
  uno o más temas (relación N:M `Book_Topic`); el alta envía `topicIds` con
  todos los seleccionados y al editar se conservan todos los temas actuales
  del ejemplar.

## Criterios de aceptación

- Dado un ejemplar en “En proceso de baja”, Cambiar Estado → Disponible
  (o En reparación) lo devuelve a ese estatus y se refleja en tarjeta y ficha.
- Guardar Editar Ficha con un estatus distinto en un ejemplar en baja lo reactiva.
- Los colores, insignias y estructura de los modales no cambian.
