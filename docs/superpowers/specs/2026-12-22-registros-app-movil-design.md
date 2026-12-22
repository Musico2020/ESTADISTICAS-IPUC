# Registros en la app móvil, asistentes de los cultos y permisos por fila

Fecha: 2026-12-22. Estado: aprobado por el usuario, pendiente de revisar este documento.
Amplía `2026-11-15-cultos-vis-app-movil-design.md` y `2026-11-16-rediseno-y-vis-hogares-design.md`; lo que no se menciona aquí sigue igual.

## Objetivo

- Ver en la app móvil lo que ya se cargó (cultos, hogares BIS, amigos y jornadas de evangelismo) en tablas ordenadas, con su detalle.
- Corregir esos registros desde la app, solo cuando la persona tiene permiso.
- Registrar en cada culto el dueño de la casa y los nombres de los hermanos y amigos que asistieron, con el teléfono opcional de los amigos.
- Que la dirección escrita se dibuje sola en el mapa.
- Que la pantalla y la base de datos usen una sola regla para decidir quién corrige qué.

## Decisiones del usuario

| Tema | Decisión |
|---|---|
| Qué ver | Listas por sección, como tabla ordenada y con buen diseño |
| Qué hacer con un registro | Ver y corregir; eliminar sigue solo en la web |
| Dónde | Pestaña nueva **Registros** en la barra de abajo, con secciones arriba |
| Formato | Filas de tabla: encabezado que ordena, fila de totales, marca ✎ en lo que se puede corregir |
| Quién puede corregir | Lo dice la base de datos en cada fila (campo `editable`); la web también lo usa |
| Asistentes del culto | Nombres de hermanos y amigos; el conteo sale de la lista más un contador «sin nombre» por tipo; niños solo con contador |
| Nombres repetidos | La app sugiere nombres ya usados; no crea fichas de amigo sola |
| Teléfono | Opcional, solo para amigos |

## 1. Base de datos

Una migración nueva: `supabase/migrations/20261222000000_registros_y_asistentes.sql`.

### 1.1 Campo `editable` por fila

- Funciones `editable(cultos)`, `editable(hogares)`, `editable(personas)` y `editable(reportes)`. Son `stable`, devuelven `boolean` y Supabase las entrega como columna calculada cuando se piden en el `select` (`select=*,editable`).
- Cada una devuelve `puede_corregir(zona_id, creado_por)` de la fila, la misma función que usan las políticas de edición.
- En `personas` de tipo `integrante`, `editable` usa la zona y el autor del **hogar**: `puede_corregir(h.zona_id, h.creado_por)`.
- Ejecución: se quita a `public` y `anon`, se da a `authenticated`.

### 1.2 Los integrantes siguen al hogar

- La política `personas_editar` se reemplaza:
  - integrante: puede corregirlo quien puede corregir su hogar;
  - amigo: `puede_corregir(zona_id, creado_por)`, como hoy.
- Así coincide con `personas_quitar_integrante` y con `editable`. Esto arregla el caso en que la ficha de un niño o un integrante agregado por otra persona decía «guardado» sin guardarse.

### 1.3 Asistentes de los cultos

- `cultos` gana:
  - `dueno_casa text` (opcional);
  - `hermanos_sin_nombre int not null check (>= 0)`, sin valor por defecto;
  - `amigos_sin_nombre int not null check (>= 0)`, sin valor por defecto.
- `hermanos` y `amigos` siguen siendo los **totales** (con nombre más sin nombre), para que estadísticas, informes, mapa y web no cambien.
- Los cultos que ya existen se rellenan con `hermanos_sin_nombre = hermanos` y `amigos_sin_nombre = amigos`. La migración agrega las columnas, las rellena y solo después las marca obligatorias.
- Compatibilidad con la APK anterior: si un `insert` en `cultos` llega sin los contadores «sin nombre» (valor nulo), un trigger `before insert` los toma de `hermanos` y `amigos`. PostgreSQL revisa `not null` después de los triggers `before`, así que el `insert` antiguo no falla y las APK instaladas siguen funcionando.
- Tabla nueva `culto_asistentes`:
  - `id uuid` primaria;
  - `culto_id uuid not null references cultos(id) on delete cascade`;
  - `tipo text not null check (tipo in ('hermano','amigo'))`;
  - `nombre text not null check (length(trim(nombre)) > 0)`;
  - `telefono text`, con dos reglas:
    - `check (tipo = 'amigo' or telefono is null)`;
    - el número, sin espacios ni signos, cumple `^(\+?57)?\d{7,10}$`, la misma regla de la app;
  - `creado_en timestamptz not null default now()`;
  - índice por `culto_id`.
- RLS de `culto_asistentes`:
  - leer: existe el culto y el usuario puede verlo;
  - crear, cambiar y borrar: existe el culto y `puede_corregir(c.zona_id, c.creado_por)`.

### 1.4 `guardar_culto(p_culto jsonb, p_asistentes jsonb) returns uuid`

- `security invoker`, como `guardar_hogar`, para que se apliquen las mismas reglas que en un `insert` o `update` directo.
- Sin `id`, crea el culto. Con `id`, lo corrige; si no se actualizó ninguna fila, lanza `42501` («No tiene permiso para corregir este culto»).
- Guarda la lista completa de asistentes: borra la anterior e inserta la recibida.
- Calcula los totales:
  - `hermanos = hermanos con nombre + hermanos_sin_nombre`;
  - `amigos = amigos con nombre + amigos_sin_nombre`.
- El trigger `cultos_proteger` sigue cuidando `creado_por` y `creado_en`.

### 1.5 Dos arreglos que se vuelven visibles al corregir desde la app

- **Visitas de un amigo:** un trigger `after update of zona_id` en `personas` mueve sus visitas a la nueva zona, como ya pasa con los hogares.
- **Quitar un menor y la autorización en el mismo guardado:** `guardar_hogar` borra primero los integrantes quitados y después actualiza el hogar. Con el orden actual, la validación ve al menor todavía presente y rechaza el guardado.

## 2. App móvil: pestaña Registros

### 2.1 Navegación

- La barra de abajo pasa a Inicio · Mapa · **Registros** · BIS niños.
- Registros se crea la primera vez que se abre, como el Mapa.
- Arriba hay cuatro secciones con su color: Cultos, BIS, Amigos, Evangelismo.

### 2.2 Filtros

Van en una franja fija sobre la tabla:

- **Buscador.** Busca en los datos ya cargados, sin tildes ni mayúsculas.
  - Cultos: dirección, dueño y nombres de asistentes.
  - BIS: familia y dirección.
  - Amigos: nombre.
  - Evangelismo: responsable y dirección.
- **Período.** Este mes, Este año (por defecto), Todo, o Rango con dos fechas.
  - Cultos y evangelismo filtran por su fecha.
  - Hogares y amigos filtran por `creado_en` con la hora de Colombia: desde `AAAA-MM-DDT00:00:00-05:00` hasta antes del día siguiente a la misma hora.
- **Zona.** Solo para quien elige zona (administrador, coordinador de sector, cuenta compartida). Ofrece «Todas» y las zonas a su alcance.

### 2.3 La tabla

- Encabezado fijo. Tocar una columna ordena por ella; tocarla otra vez invierte el orden. Por defecto va la fecha más reciente primero.
- Debajo del encabezado hay una fila **TOTAL** del período y los filtros activos.
- La segunda columna lleva dos líneas para caber en 360 px sin desplazarse de lado.
- Cada fila muestra ✎ si `editable` es verdadero. Al tocarla se abre el detalle.

| Sección | Columnas | Totales |
|---|---|---|
| Cultos | Fecha (día abreviado) · Dueño / dirección y zona · Asist. · Ofrenda | cultos, asistencia (hermanos + amigos + niños), ofrenda |
| BIS | Registrado · Familia / dirección y zona · Integr. (niños) · Seguimiento | hogares, integrantes, niños, piden oración |
| Amigos | Registrado · Nombre / zona · Edad · Situación (íconos) | amigos, se entregaron, enfermos, piden oración |
| Evangelismo | Fecha · Responsable / zona · Hogares · Personas | jornadas, hogares, personas, sin manzanas marcadas |

- «Registrado» es la fecha de `creado_en` con la hora de Colombia. «Fecha» es la fecha del culto o de la jornada.
- Si un culto no tiene dueño escrito, la segunda columna muestra solo la dirección.
- Estados de la pantalla:
  - cargando;
  - sin registros, con un texto propio de cada sección;
  - error: «No se pudieron cargar los registros. Revise el internet.», con botón Reintentar.

### 2.4 Datos al día

- Se puede arrastrar hacia abajo para recargar.
- La app escucha en tiempo real la tabla de la sección abierta (`cultos`, `hogares`, `personas` o `reportes`). Recarga un segundo después del último cambio recibido.
- Las filas se piden por lotes de 1000 hasta completar el período, porque Supabase no entrega más de 1000 por consulta.

### 2.5 Piezas de código

- `movil/lib/ui/tabla.dart`: widget genérico de tabla. Cada columna define título, ancho relativo, alineación, el texto de sus líneas y la clave para ordenar. Recibe las filas, los totales y qué hacer al tocar una fila.
- `movil/lib/datos/registros.dart`: configuración de cada sección. Define la consulta, las columnas, el texto de búsqueda y el cálculo de totales. Son funciones puras, que se prueban sin internet.
- `movil/lib/pantallas/registros.dart`: pantalla con las secciones, los filtros y el tiempo real.
- `movil/lib/datos/repositorio.dart`: método `registros(seccion, desde, hasta, zona)` que pide las filas con `editable`, por lotes.

## 3. Registrar un culto: dueño, asistentes y mapa automático

### 3.1 Formulario, en tres pasos como hoy

1. **La casa.** Fecha, zona, **nombre del dueño de la casa** (opcional), dirección y mapa.
2. **Asistencia.**
   - **Hermanos:** campo para escribir un nombre y botón + para agregarlo. Cada nombre agregado se puede quitar con ✕. Debajo, el contador «Hermanos sin nombre».
   - **Amigos:** igual, y cada amigo lleva al lado «Teléfono (opcional)». Debajo, el contador «Amigos sin nombre».
   - El contador de **Niños** y la **ofrenda en pesos** siguen como hoy.
   - El total se calcula solo y se muestra en el título del paso.
3. **Enfermos.** Como hoy. El resumen final muestra dueño, total de personas, ofrenda y zona.

Reglas del formulario:

- Un nombre repetido en la misma lista no se agrega.
- Un teléfono mal escrito se marca con «Escriba un teléfono de 7 a 10 dígitos» antes de guardar.
- Se guarda con `guardar_culto`.

### 3.2 Sugerencias de nombres

- Al abrir el formulario, la app carga:
  - los nombres de asistentes de cultos anteriores de la zona elegida;
  - las fichas de amigos de esa zona, con su teléfono.
- Mientras se escribe, sugiere hasta 8 nombres que contengan lo escrito, sin tildes ni mayúsculas. No repite el mismo nombre.
- Elegir un amigo que tiene ficha llena también su teléfono.
- No se crean fichas de amigo automáticamente.

### 3.3 La dirección se dibuja sola

- Cuando la persona deja de escribir la dirección por un momento (1,5 s) o pasa al siguiente campo, la app la busca con `/api/ubicar-direccion`. Si la encuentra, dibuja la casa en el mapa, igual que el botón actual.
- Solo lo hace si todavía no hay un punto marcado. Si ya se marcó con GPS o tocando el mapa, no lo mueve.
- El botón «Ubicar esta dirección» sigue y siempre busca y mueve el punto.
- Si no se encuentra, se muestra el mensaje de siempre. Si el problema es de internet, se muestra «No se pudo buscar la dirección. Revise el internet.».
- El cambio va en el componente compartido `BotonDireccion` de `movil/lib/ui/campos.dart`, así que aplica también a Hogar BIS y Amigo.

## 4. Detalle y corregir en la app

### 4.1 Detalle

Es una página completa con el color de la sección:

- **Culto:**
  - fecha y día, zona, dueño, dirección y mapa pequeño de la casa;
  - hermanos con nombre, amigos con nombre y teléfono, contadores sin nombre y niños;
  - ofrenda, enfermos, si se oró y observaciones.
- **Hogar BIS:**
  - familia, dirección y mapa, teléfono, quién atendió, necesidad, oración y petición, seguimiento y notas;
  - integrantes con nombre, edad y parentesco;
  - visitas registradas.
- **Amigo:** su ficha completa y sus visitas.
- **Evangelismo:**
  - fecha, responsable, coordinador y manzanas trabajadas en un mapa pequeño;
  - hogares, personas, aceptaron visita y nombres;
  - resultado, niños, receptividad, dificultad, sugerencias y casos especiales.

Si `creado_por` es la persona con la sesión abierta, se muestra «Registrado por usted». No se muestran nombres de otros autores, porque `perfiles` no se puede leer para otros usuarios.

### 4.2 Corregir

- El botón «Corregir» aparece solo si `editable` es verdadero.
- Abre el **mismo formulario por pasos** de registrar, con los datos cargados. Cada formulario (`FormularioCulto`, `FormularioHogar`, `FormularioPersona`, `FormularioReporte`) recibe un registro opcional. Con él, el título dice «Corregir …» y el botón «Guardar corrección».
- Cómo se guarda:

  | Sección | Cómo |
  |---|---|
  | Culto | `guardar_culto` con `id` |
  | Hogar | `guardar_hogar` con `id`, incluidos los integrantes con su `id` |
  | Evangelismo | `guardar_reporte` con `p_id`, con las manzanas y los casos cargados |
  | Amigo | `update` con `select('id')`; si no vuelve ninguna fila, no se guardó |

- Mensajes:
  - si la base de datos rechaza o no guarda nada: «No tiene permiso para corregir este registro.»;
  - si falla el internet: el aviso actual, sin perder lo escrito.
- Al volver, el detalle y la tabla se recargan.
- Si dos personas corrigen lo mismo a la vez, queda lo último que se guardó.
- **Eliminar no está en la app.** Sigue siendo solo del administrador, en la web.

## 5. Web

- **Permisos.** Las páginas de detalle `reportes/[id]`, `cultos/[id]`, `bis/ninos/[id]`, `DetalleHogar` y `DetallePersona` piden `editable` y lo usan para mostrar «Corregir». `puedeCorregir()` sale de `src/lib/roles.ts`; se quedan `zonasPermitidas()` y `eligeZona()`.
- **Ficha del niño.** `guardarFicha` usa `select('id')` después del `update` y, si no vuelve ninguna fila, muestra «No tiene permiso para corregir esta ficha.».
- **Detalle del culto.** Muestra el dueño, los hermanos y amigos con nombre y el teléfono de los amigos.
- **Corrección del culto.** `FormularioCulto` guarda con `guardar_culto` y deja la lista de asistentes como está. Muestra cuántos tienen nombre (solo lectura) y permite corregir los contadores «sin nombre», así el total siempre cuadra con la lista. También permite escribir el dueño.
- **Informes en Excel.**
  - La hoja Cultos gana la columna Dueño.
  - Una hoja nueva, «Asistentes de cultos» (Fecha, Zona, Dueño, Dirección, Tipo, Nombre, Teléfono), sale solo si se marca «incluir datos personales».

## 6. Pruebas

- **Seguridad** (`tests/seguridad/rls.test.ts`):
  - `editable`:
    - el líder ve `true` en lo suyo y `false` en lo de otro líder de su zona;
    - el coordinador de zona y el de sector ven `true` en su alcance;
    - otra zona no ve la fila.
  - `culto_asistentes`:
    - otra zona no lee nombres ni teléfonos;
    - un líder no cambia los asistentes de un culto ajeno;
    - un hermano con teléfono se rechaza;
    - un teléfono inválido se rechaza.
  - `guardar_culto`:
    - calcula los totales;
    - con `id` ajeno lanza `42501`.
  - Los cultos antiguos quedan con totales iguales después de la migración. Un `insert` sin contadores «sin nombre» (APK anterior) los rellena.
  - El autor de un hogar corrige un integrante que agregó su coordinador.
  - Las visitas siguen al amigo cuando cambia de zona.
  - Se puede quitar un menor y la autorización en el mismo `guardar_hogar`.
- **App** (`flutter test`, sin internet):
  - totales, búsqueda y orden de cada sección en `registros.dart`;
  - rangos de período con hora de Colombia;
  - asistentes: no repetir nombres, teléfono válido y totales;
  - la regla de ubicar la dirección solo si no hay punto marcado;
  - un widget test de la tabla: orden al tocar el encabezado, fila de totales y marca ✎.
- **Web** (Vitest): se ajustan las pruebas de `roles.ts`.
- **Integración** (`scripts/probar-movil.mjs`): crear un culto con asistentes, leerlo con `editable` y corregirlo, con cuentas temporales.

## 7. Puesta en marcha

1. Aplicar la migración en Supabase. Las APK instaladas siguen funcionando.
2. Publicar la web enseguida. Hasta entonces, una corrección de culto hecha desde la web antigua cambia los totales sin tocar los contadores «sin nombre».
3. Subir la versión de la app en `movil/pubspec.yaml` de `1.0.2+3` a `1.1.0+4`, compilar la APK con `node scripts/compilar-apk.mjs` y repartirla. Actualizar `movil/README.md` con la pestaña Registros y los asistentes del culto.

## Fuera de alcance

- Eliminar registros desde la app.
- Registrar visitas de seguimiento desde la app.
- Funcionar sin internet.
- Mostrar el nombre de quien registró algo, si no es la propia persona.
- Los demás hallazgos de la revisión del 2026-12-22 (fecha en UTC en la web, bucle de redirección de usuarios desactivados, permisos de casos especiales, reportes sin trigger de protección, dependencias vulnerables). Van en un trabajo aparte.
