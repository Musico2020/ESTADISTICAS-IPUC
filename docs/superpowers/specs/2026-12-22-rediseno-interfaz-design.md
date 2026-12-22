# Rediseño de la interfaz: web y app

Fecha: 22 de diciembre de 2026
Estado: diseño aprobado por el usuario (maqueta B, «El barrio encendido»)

## Objetivo

Que la web y la app se vean como un solo producto profesional, que registrar un culto tome el menor número de toques posible y que las tablas sirvan para trabajar: buscar, ordenar y ver totales.

## Problemas de hoy

- La app obliga a pasar por 2 a 4 pasos aun para un registro corto.
- La web muestra un formulario muy largo, con lo opcional mezclado con lo obligatorio.
- Las tablas de la web no se ordenan, casi ninguna muestra totales y la de cultos no tiene búsqueda ni ofrenda.
- El ingreso no tiene identidad propia.
- Los botones cambian de color en cada sección, así que ninguno se reconoce como «la acción principal».

## 1. Estilo común

**Colores**

| Uso | Valor |
|---|---|
| Fondo de trabajo | `#eef1f7` |
| Texto | `#121c3d` |
| Texto tenue | `#5b6685` |
| Línea / línea fuerte | `#e0e5f0` / `#bcc5da` |
| Menú y barras (azul noche) | `#0f1f4d` |
| Texto de menú | `#b9c5e8` |
| Acción principal (dorado) | `#f5b700` con texto `#231a00` |
| Azul de acento | `#1d3a86` |
| Fondo suave | `#e6ebf8` |
| Fila señalada en tablas | `#fff8e1` |

El dorado se usa solo en dos lugares: la acción principal de cada pantalla y la sección activa del menú (con el botón **Registrar** de la app como acción principal de esa barra).

El color de sección (verde de cultos, naranja de BIS, rosa de amigos…) queda solo en puntos del mapa, gráficas e indicadores numéricos.

La web conserva el modo oscuro según el equipo, con estos mismos colores adaptados. La app sigue en modo claro u oscuro como hoy.

**Letra:** «Bricolage Grotesque» en títulos (500 a 700) y «Hanken Grotesk» en el resto (400 a 700). La app las lleva incluidas, para que funcionen sin internet.

**Botones:** tres tipos.

- Principal: dorado, texto oscuro. Uno por pantalla.
- Secundario: borde azul, texto azul.
- Peligro: rojo.

En celular miden al menos 48 puntos de alto; en el computador, 42.

**Forma:** esquinas de 12 en campos y botones, 14 en tablas y tarjetas.

## 2. Ingreso y menú

- **Ingreso:** un plano del barrio de noche con algunas casas encendidas en dorado. En la web ocupa toda la pantalla y la tarjeta blanca va a la derecha (centrada en celular), con la frase «Cada casa con culto enciende el barrio.» abajo a la izquierda. En la app el plano va arriba y el formulario sobre una hoja blanca.
- El plano es un **dibujo generado**. No usa ni pide datos reales, porque esa página es pública. Una prueba verifica que siempre sale igual.
- La contraseña tiene botón **Mostrar / Ocultar**.
- **Web:** menú lateral azul noche, sección activa en dorado. En celular, barra superior azul noche y barra inferior como hoy.
- **App:** conserva sus pestañas (Inicio, Mapa, Registros, BIS niños) y suma un botón dorado **Registrar** siempre visible, que abre las cuatro opciones: culto, hogar BIS, amigo y jornada.

## 3. Formularios en una sola pantalla

Vale para culto, hogar BIS, amigo y jornada, en la web y en la app.

- **Una línea de contexto** arriba: «Hoy, martes 22 de diciembre · Zona 3» con **Cambiar**. La fecha es la de Colombia, no la UTC. Hogar y amigo no guardan fecha, así que en ellos la línea muestra solo la zona. Si la persona no tiene zona fija, los campos salen abiertos.
- **Casas recientes** (solo culto nuevo): hasta 8 casas donde ya hubo culto en la zona elegida, la más reciente primero y sin repetir dirección. Tocar una llena dirección, dueño y punto del mapa. Lee los cultos que la persona ya puede ver; no cambia la base de datos.
- **Contadores grandes** con − y +; el número también se puede escribir.
- **Lo opcional va plegado** con su nombre y un resumen («Nombres de asistentes: 4»). Se abre solo si ya tiene datos o si tiene un error.
- **Guardar siempre visible** en una barra fija abajo, con un resumen corto («20 personas»).
- **Si falta algo**, al guardar la pantalla baja hasta el primer campo con error y lo marca.
- **Guardar y registrar otro**: guarda, limpia el formulario y conserva fecha y zona. Solo en registros nuevos, no al corregir.

Qué queda a la vista y qué plegado:

| Formulario | A la vista | Plegado |
|---|---|---|
| Culto | Casas recientes, dirección, mapa, contadores (hermanos, amigos, niños), ofrenda | Dueño de la casa, nombres de asistentes, enfermos y observaciones |
| Hogar BIS | Familia, dirección, mapa, integrantes (nombre, edad, parentesco), autorización de menores si aplica | Contacto del hogar, más datos de cada integrante, necesidad y seguimiento |
| Amigo | Nombre, edad, teléfono | Dirección y mapa, necesidades y oración, seguimiento |
| Jornada | Manzanas, contadores, resultado, receptividad, dificultad | Responsable y coordinador, visitas y dirección, casos especiales, niños, sugerencias |

La **web** no registra nombres de asistentes: igual que hoy, solo cuenta. Al corregir un culto que ya tiene nombres, los respeta. Los nombres se registran en la app.

En la jornada, responsable y coordinador salen llenos con el nombre de la persona; por eso van plegados.

## 4. Tablas

**Web:** una sola tabla común para cultos, hogares BIS, BIS niños, amigos, reportes, casos y usuarios.

- Se ordena tocando el encabezado: ascendente, descendente.
- Búsqueda donde haya texto para buscar; ignora tildes y mayúsculas.
- Encabezado fijo al bajar.
- Fila de totales donde haya números que sumar.
- En pantallas de menos de 700 px, cada fila es una tarjeta con sus etiquetas.
- Cultos muestra: fecha, casa (dirección y dueño), zona, hermanos, amigos, niños, total y ofrenda, con búsqueda «Buscar por dirección, dueño o asistente».
- La búsqueda y el orden se hacen sobre lo ya cargado: hasta 1000 registros según los filtros, mostrados de 50 en 50. Si se llega a ese tope, la tabla lo avisa para que se use un filtro.

**App:** las tablas de Registros toman el mismo estilo: encabezado blanco, total en banda azul suave, texto en azul noche.

Excel sigue saliendo de **Informes** con sus permisos actuales. Las tablas no tienen botón de descarga.

## 5. Qué no cambia

La base de datos, los permisos, las funciones que guardan (`guardar_culto`, `guardar_hogar`, `guardar_reporte`), los datos guardados ni las reglas de validación.

Única corrección incluida: «hoy» en la web se calcula en hora de Colombia. Hoy usa UTC, y después de las 7 p. m. propone el día siguiente.

## 6. Accesibilidad

- Contraste de texto de al menos 4,5:1; el dorado nunca se usa como color de texto sobre fondo claro.
- Foco visible con teclado. Encabezados de tabla con `aria-sort`.
- Se respeta «reducir movimiento».
- La app sigue siendo usable con letra del sistema grande (hasta 1,3×).

## 7. Pruebas

- Web: pruebas de las reglas nuevas (fecha de Colombia, casas recientes, orden y búsqueda de tablas, plano), `tsc` y ESLint sin errores nuevos (hoy hay 4 conocidos), y revisión visual con capturas en computador y celular.
- App: `flutter test` con las pruebas actuales más las nuevas; `flutter analyze` sin avisos nuevos (hoy hay 4).
- Las pruebas que escriben en producción (`test:seguridad`, `probar-movil`) solo se corren con permiso del usuario.

## 8. Orden de entrega

1. Estilo, ingreso y menú.
2. Formularios.
3. Tablas.

Cada parte se prueba antes de seguir. La web y la APK nueva (1.2.0) se publican cuando el usuario lo apruebe.

## Fuera de alcance

Guardar borradores, trabajar sin internet, cambiar permisos y exportar desde las tablas.
