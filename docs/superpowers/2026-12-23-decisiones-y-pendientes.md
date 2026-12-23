# Rediseño de la web y la app: decisiones y pendientes

23 de diciembre de 2026. Web publicada ese día y app 1.2.0.

Durante el trabajo hubo que decidir detalles que el diseño aprobado no decía. Aquí están todos, en orden, con lo que cuesta cambiarlos si usted los prefería de otra manera. Al final está lo que quedó pendiente.

## Las que más se notan

Si alguna no le gusta, dígalo por su número:

- **44 y 19.** Los contadores de la jornada empiezan vacíos y hay que llenarlos, aunque sea con cero. Así un conteo olvidado no se guarda como 0.
- **46.** La app solo funciona en vertical.
- **47 y 50.** Un guardado espera 45 segundos como máximo. Si no llega respuesta, se avisa que el registro pudo quedar guardado.
- **23.** Al salir de un formulario con cambios se pregunta «¿Salir sin guardar?».
- **27.** En la jornada, con la cuenta compartida, el responsable y el coordinador se escriben a mano.
- **42.** Un registro todavía puede repetirse si se guardó pero la respuesta se perdió. Para evitarlo del todo hay que cambiar la base de datos.

## Todas las decisiones

| N.º | Decisión y motivo | Si no era lo que quería |
|---|---|---|
| 1 | Web: la pantalla de usuarios también tiene buscador por nombre, porque el diseño pide buscar donde haya texto. | Sobra un campo en esa pantalla. |
| 2 | Se trabajó en esta misma carpeta, en una rama aparte, sin tocar la versión publicada. | Nada. |
| 3 | El historial de cambios dice qué modelo escribió cada uno. | Es solo un dato del historial. |
| 4 | El dorado al presionar queda solo en el botón principal, como pide el diseño. | Nada. |
| 5 | Web: se ajustaron también unas etiquetas y botones que el plan no nombraba. | Un cambio visual pequeño en tres pantallas. |
| 6 | Web: el botón «Mostrar» de la contraseña y la imagen del ingreso siguen la forma recomendada hoy, no la del plan. | Nada. |
| 7 | Web: «Mostrar» conserva su propia esquina redondeada. | Dos píxeles. |
| 8 | App: el texto secundario usa un color que se lee bien de día y de noche. | Nada. |
| 9 | App: cancelar «Registrar» no vuelve a cargar el inicio. | Nada. |
| 10 | App: los números de color del inicio se quedan. | Un contraste un poco menor en tres números. |
| 11 | App: en el ingreso nada queda debajo de las barras del celular. | Nada. |
| 12 | App: el dibujo del inicio va suave y la fecha en blanco, para que se lea. | Cambiar un número. |
| 13 | Web: los detalles menores de los controles se corrigieron junto con los importantes. | Una ronda de trabajo más larga. |
| 14 | Web: se quitó una pieza interna que ya no hacía falta en las casas recientes. | Nada. |
| 15 | Web: una respuesta tardía del buscador de direcciones ya no cambia lo escrito. | Nada. |
| 16 | Si falla el guardado, se abren todas las secciones con error y no solo la primera. | Nada. |
| 17 | Web: «Cancelar» al corregir un amigo pasó al encabezado. | La posición de un botón. |
| 18 | Web: lo mismo al corregir un culto o una jornada. | La posición de un botón. |
| 19 | El conteo de niños de la jornada empieza vacío: hay que poner el número. | Un toque más. |
| 20 | Web en celular: el mapa de la jornada ocupa casi media pantalla y no toda, para poder seguir bajando. | Un mapa más pequeño. |
| 21 | Web: «Editar Reporte» ahora dice «Corregir jornada». | Dos textos. |
| 22 | Web: los detalles menores de la jornada entraron en la misma ronda. | Una ronda de trabajo más larga. |
| 23 | App: salir con cambios pregunta «¿Salir sin guardar?», y los campos se bloquean mientras se guarda. | Una pregunta más al salir. |
| 24 | Si se cambia la dirección después de elegir una casa reciente, el punto se queda y un aviso pide revisarlo. El dueño que ya se escribió no se borra. | Un aviso. |
| 25 | App: un nombre escrito sin tocar «+» se agrega al guardar, porque mucha gente olvida el «+». | Un nombre a medias, que se ve y se corrige. |
| 26 | Los avisos verdes y naranjas son más oscuros, para que se lean bien. | Nada. |
| 27 | App: en la jornada, con la cuenta compartida, responsable y coordinador empiezan vacíos. Antes quedaba el nombre de la cuenta. | Escribir dos nombres. |
| 28 | App: si falta permiso para un culto nuevo, el aviso habla de guardar y no de corregir. | Nada. |
| 29 | Web en celular: las tarjetas de las tablas son más compactas. | Solo apariencia. |
| 30 | App: si la búsqueda no encuentra nada, lo dice. BIS niños tiene «Reintentar». | Nada. |
| 31 | App: en BIS y Amigos la columna de la fecha se llama «Registro», porque es el día en que se registró. | Una palabra. |
| 32 | Web: en Casos y Usuarios, si la base no permite un cambio, la página lo dice. | Un mensaje. |
| 33 | App: si una zona no tiene registros, el aviso nombra la zona. | Una frase. |
| 34 | Un arreglo de la app se hizo al mismo tiempo que otro de la web. | Repetir una prueba. |
| 35 | Web: los detalles menores de «¿Salir sin guardar?» entraron en la misma ronda. | Una ronda de trabajo más larga. |
| 36 | Web: quedó una prueba automática de «¿Salir sin guardar?», que es la parte más delicada. | Un archivo de pruebas por mantener. |
| 37 | Unas pruebas empezaron antes de que terminaran otras. | Repetir una comprobación. |
| 38 | Web: si cancela una corrección mientras se guarda y corrige otra vez, la segunda parte de los datos anteriores. | En ese caso raro, la segunda reemplaza a la primera. En un hogar también quita los integrantes que agregó la primera. |
| 39 | La revisión final se hizo por separado, web y app. | Alguna diferencia entre las dos que nadie notó. |
| 40 | Web: dos casos raros del botón Atrás entraron en la segunda ronda. | Una ronda de trabajo más larga. |
| 41 | Web: si acepta salir y justo llega la respuesta, puede abrirse el registro guardado en vez de la página elegida. | Un toque más. |
| 42 | No se cambió la base de datos para reconocer registros repetidos, porque no estaba autorizado. | Un registro repetido de vez en cuando. Se ve, y el administrador puede borrarlo en la web. |
| 43 | Los arreglos finales de la web y la app se hicieron al mismo tiempo. | Alguna diferencia de palabras. |
| 44 | Los contadores principales de la jornada empiezan vacíos, en la web y en la app. El botón «−» pone 0. | Un toque más para un cero de verdad. |
| 45 | Si no llega respuesta al guardar, se avisa que el registro pudo quedar guardado y que conviene revisar antes de repetirlo. | Una revisión que no hacía falta. |
| 46 | App: solo en vertical. Acostada y con el teclado abierto no se ve lo que se escribe. | Quien la usaba acostada debe girar el celular. |
| 47 | App: un guardado espera 45 segundos como máximo. | Con internet muy lento, un guardado a punto de terminar queda en duda. |
| 48 | Web: tres ajustes de una línea en «¿Salir sin guardar?» para iPhone y Firefox antiguos. | Una comprobación más. |
| 49 | Web: una respuesta tardía puede abrir el registro guardado encima de un formulario nuevo que sigue en blanco. | Abrir otra vez el formulario. |
| 50 | Web: también espera 45 segundos como máximo. | Lo mismo que en la 47. |
| 51 | Web: antes de cortar la espera se lee lo que ya había llegado. | Nada. |
| 52 | Web: con internet muy lento puede abrirse el registro guardado en vez de la página elegida mientras tanto. | Un toque más. |
| 53 | App: si no llega respuesta, el aviso tiene un botón «Ver Registros» para revisar sin perder lo escrito. | Sobra un botón. |
| 54 | Web: en un Chrome anterior a 2022, dos Atrás seguidos mientras guarda dejan el formulario abierto con el aviso. | Un registro repetido si no se hace caso del aviso. |
| 55 | App: tres detalles menores se corrigieron antes de repartir la APK. | Unos minutos más de trabajo. |

## Pendientes

Nada de esto impide usar la web ni la app.

### Lo primero que conviene hacer

1. **Reconocer registros repetidos.** Que cada registro lleve una marca propia y la base rechace el segundo. Necesita un cambio en la base de datos.
2. **App: tiempo límite al cargar listas.** Con la señal colgada, la lista se queda cargando sin decir nada.
3. **Web: persona desactivada.** Si se desactiva a alguien que tiene la sesión abierta, la página le da vueltas entre el ingreso y el mapa.
4. **Web: página de error propia.** Hoy un fallo inesperado muestra un mensaje en inglés.

### Web

- La lista de cultos abre en el año actual: en enero hay que cambiar el período para ver los de diciembre.
- Las listas pierden la búsqueda y los filtros al volver de un registro.
- Los filtros de zona muestran las 12 zonas también a quien solo ve algunas.
- El buscador se pone lento con unos 1000 registros. Las listas muestran los 1000 más recientes.
- Cada cambio en vivo recarga la lista completa.
- Se dice «Editar» en unas partes y «Corregir» en otras.
- Faltan mejoras para quien usa teclado o lector de pantalla: nombre del campo de dirección, mapas y carga de archivos.
- Algunos textos tienen poco contraste, como el ejemplo dentro de los campos, y algunos botones son pequeños.
- «Guardar ficha» de un niño no tiene tiempo límite.
- Al guardar mientras busca la ubicación, el registro queda sin punto y no lo avisa. Pasa también en la app.
- Si dos personas corrigen el mismo registro, queda lo que guardó la última, sin aviso.
- Una respuesta tardía del buscador de direcciones puede cambiar un punto puesto a mano.
- La librería que lee y crea los Excel (exceljs) ya no recibe mejoras.

### App

- Un culto se puede guardar con 0 personas y $0 en dos toques. Falta decidir si debe preguntar.
- Para corregir una jornada importada hay que marcar al menos una manzana. En la web no.
- La app no puede borrar registros; se borran en la web.
- Un cambio de rol, de zona o de estado se nota al volver a abrir la app. La base aplica las reglas de inmediato.
- Con los tres botones de Android, la última línea del resumen de una casa en el mapa queda tapada.
- Las sugerencias de nombres pueden abrirse encima del botón de guardar.
- El mapa no muestra lo que se guardó mientras el celular estaba sin internet hasta que se recarga.
- Si la sesión falla y el servidor sí contestó, el aviso sigue hablando del internet. Ahí sirve «Volver al ingreso».

### Sin probar en un celular de verdad

Todo se probó con programas de prueba y en Edge. Falta ver en un celular:

- instalar la 1.2.0 encima de la 1.1.0 y seguir con la sesión abierta;
- perder la señal en medio de un guardado;
- el teclado, el GPS y la letra grande;
- la web en un iPhone. Ahí el navegador no deja preguntar al cerrar o recargar la pestaña.
