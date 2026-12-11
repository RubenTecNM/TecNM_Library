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
- **Editorial normalizada (no en la nota):** la editorial vive en su catálogo
  `Publisher` (nombre único) y el libro guarda `publisher_id` (FK obligatoria).
  En el modal de registro y en Editar Ficha es un campo **obligatorio**: se
  elige del catálogo (`GET /api/books/publishers`) o se teclea una nueva, que
  el backend crea si no existe (`POST /api/books/publishers`, sin duplicar por
  nombre normalizado). `note` queda solo para volumen/observaciones. La barra
  de acciones del inventario incluye además el botón **+ Registrar Editorial**.
  En el modal de registro, la editorial se captura como los temas: buscador
  con chips del catálogo y una sola pastilla seleccionada (quitable con ×);
  si se teclea un nombre nuevo y se presiona Enter, se toma como editorial
  nueva. Ese botón (mismo diseño que Estante/Temas) abre un modal para dar de alta
  editoriales en el catálogo y ver las ya registradas antes de capturarlas en
  un libro.
- **Edición obligatoria y filtrable:** `edition` es un campo propio del libro
  (texto, p. ej. «8va Edición»), **obligatorio** al registrar y al editar
  (validado en UI y en backend). Ya no se guarda dentro de `note` y sí se
  puede encontrar desde el buscador general del inventario (y por campo
  `editorial`/`edicion`), igual que título o autor.
- **Datos existentes:** al aplicar la migración, cada libro recibe editorial y
  ninguno queda huérfano ni con marcador: las que ya venían explícitas en su
  registro histórico se asignan a su `Publisher` real, y al resto del acervo
  de prueba se le asigna una editorial del catálogo de forma determinista por
  folio (hash reproducible). La edición se extrae de la nota cuando esta la
  contenía; si no, queda «Sin edición registrada» hasta corregirla en Editar
  Ficha.

## Criterios de aceptación

- Dado un ejemplar en “En proceso de baja”, Cambiar Estado → Disponible
  (o En reparación) lo devuelve a ese estatus y se refleja en tarjeta y ficha.
- Guardar Editar Ficha con un estatus distinto en un ejemplar en baja lo reactiva.
- Los colores, insignias y estructura de los modales no cambian.
- Registrar un libro sin editorial o sin edición muestra error y no guarda;
  con una editorial nueva tecleada, el libro se guarda y la editorial aparece
  en el catálogo para los siguientes registros.
- Buscar «8va edición» o el nombre de una editorial en el buscador encuentra
  los ejemplares con esa edición/editorial.
