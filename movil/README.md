# App móvil Evangelismo IPUC (Flutter)

App de Android para los líderes y coordinadores. Usa la misma base de datos de Supabase que el sitio web. Lo que se registra aquí aparece al instante en el panel web.

## Qué hace

- Ingreso con usuario y contraseña, los mismos del sitio web.
- **Culto en casa:** ubicación con el GPS o escribiendo la dirección, que se dibuja sola en el mapa; dueño de la casa; hermanos y amigos con nombre (con teléfono opcional para los amigos) más los contados sin nombre; niños, ofrenda y enfermos. La app sugiere nombres ya usados en la zona.
- **Registros:** lo que ya se cargó, por sección (cultos, BIS, amigos y evangelismo), en tablas que se ordenan tocando el encabezado, con buscador, período, zona y una fila de totales. Tocar una fila abre el detalle. Si la base de datos lo permite (✎), se puede corregir con el mismo formulario. Eliminar sigue siendo solo del administrador en la web.
- **BIS:** el hogar visitado con cada integrante de la familia. Si hay menores, se exige la autorización del adulto responsable.
- **Amigo:** entregas, enfermos y peticiones de oración.
- **Evangelismo:** jornada por manzanas, tocándolas en el mapa.
- **Mapa:** manzanas con vista de avance o por zona, el contorno de cada casa (culto, hogar BIS, amigo), vista satelital y avisos en tiempo real.
- **BIS niños:** los niños de los hogares visitados con su ficha (colegio, grado, salud, escuela dominical).

Los formularios van por pasos, con botones grandes para el dedo y el color de cada sección.

Cada persona ve y registra solo dentro de su alcance. Esa regla la aplica la base de datos, no la app.

## Compilar el `.apk`

Desde la raíz del repositorio:

```
node scripts/compilar-apk.mjs
```

El script toma la URL y la clave pública de Supabase de `.env.local` y deja el archivo `Evangelismo-IPUC-<versión>.apk` en el Escritorio. Antes de compilar una actualización, suba la versión en `pubspec.yaml`, por ejemplo de `1.0.0+1` a `1.0.1+2`.

### Llave de firma

Android solo instala una actualización si está firmada con la misma llave que la versión anterior. La llave **no está en el repositorio**. Vive en `C:\Users\Usuario\Desktop\LLAVES-APP-IPUC`, y `movil/android/key.properties` apunta a ella. Haga una copia de esa carpeta en un lugar seguro: si se pierde, los celulares no aceptarán nuevas versiones.

## Pruebas

```
cd movil
flutter test test/reglas_test.dart test/registros_test.dart test/tabla_test.dart test/ingreso_test.dart
```

Las pruebas de integración contra Supabase crean y borran cuentas temporales. Se ejecutan desde la raíz:

```
node scripts/probar-movil.mjs
```
