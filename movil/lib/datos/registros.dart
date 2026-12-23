import 'reglas.dart';

/// Secciones de la pestaña Registros y lo que cada una muestra. Todo es puro: se prueba sin internet.
enum SeccionRegistro { cultos, bis, amigos, evangelismo }

enum Periodo { mes, anio, todo, rango }

typedef Fila = Map<String, dynamic>;

/// Una columna de la tabla: título, ancho relativo, si es numérica (va a la derecha),
/// el texto de sus líneas (una o dos) y la clave para ordenar.
class Columna {
  const Columna(this.titulo, {required this.lineas, required this.orden, this.ancho = 1, this.numero = false, this.fecha = false, this.situacion = false});
  final String titulo;
  final int ancho;
  final bool numero;
  /// Columna de fecha: ancho fijo según la letra, sin repartir, para que la fecha se vea entera.
  final bool fecha;
  /// Sus símbolos de [situacion] se muestran como íconos; en las demás columnas son parte del texto.
  final bool situacion;
  final List<String> Function(Fila) lineas;
  final Comparable<dynamic> Function(Fila) orden;
}

class ConfigSeccion {
  const ConfigSeccion({
    required this.seccion, required this.titulo, required this.singular, required this.tabla, required this.select,
    required this.detalle, required this.campoFecha, required this.columnas, required this.textoBusqueda,
    required this.totales, required this.vacio, this.porCreado = false, this.tipo,
  });
  final SeccionRegistro seccion;
  final String titulo;
  final String singular;
  final String tabla;
  /// Columnas de la lista, con editable y la zona.
  final String select;
  /// Columnas del detalle, con lo que necesita el formulario para corregir.
  final String detalle;
  final String campoFecha;
  /// Filtra por creado_en con la hora de Colombia en vez de una fecha del registro.
  final bool porCreado;
  /// Valor de personas.tipo, solo para amigos.
  final String? tipo;
  final List<Columna> columnas;
  final String Function(Fila) textoBusqueda;
  /// (valor, etiqueta) de la fila TOTAL.
  final List<(String, String)> Function(List<Fila>) totales;
  final String vacio;
}

int aEntero(Object? v) => (v as num?)?.toInt() ?? 0;
// Copia modificable: quien la reciba puede ordenarla sin romper la lista vacía constante.
List<Fila> _lista(Object? v) => List<Fila>.of((v as List? ?? const []).cast<Fila>());
String zonaDe(Fila f) => ((f['zonas'] as Map?)?['nombre'] as String?) ?? '';

const diasCortos = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// "2026-12-18" → "18/12/26".
String fechaCorta(String iso) => '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(2, 4)}';

/// Fecha en Colombia (UTC-5, sin horario de verano) de un instante guardado por la base de datos.
String fechaColombia(String instante) =>
    DateTime.parse(instante).toUtc().subtract(const Duration(hours: 5)).toIso8601String().substring(0, 10);

/// Hoy en Colombia (UTC-5 fijo): un DateTime cuyo año, mes y día son los de Colombia, sin importar la zona del teléfono.
DateTime hoyColombia([DateTime? ahora]) => (ahora ?? DateTime.now()).toUtc().subtract(const Duration(hours: 5));

String inicioColombia(String fecha) => '${fecha}T00:00:00-05:00';

/// Inicio del día siguiente en Colombia: el límite se usa con «menor que».
String finColombia(String fecha) {
  final d = DateTime.utc(int.parse(fecha.substring(0, 4)), int.parse(fecha.substring(5, 7)), int.parse(fecha.substring(8, 10)))
      .add(const Duration(days: 1));
  return '${d.toIso8601String().substring(0, 10)}T00:00:00-05:00';
}

/// Fechas del período, incluidas. null = sin límite.
({String? desde, String? hasta}) rangoDe(Periodo p, DateTime hoy, {String? desde, String? hasta}) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return switch (p) {
    Periodo.mes => (desde: '${hoy.year}-${dos(hoy.month)}-01', hasta: null),
    Periodo.anio => (desde: '${hoy.year}-01-01', hasta: null),
    Periodo.todo => (desde: null, hasta: null),
    Periodo.rango => (desde: desde, hasta: hasta),
  };
}

List<Fila> buscar(List<Fila> filas, String texto, String Function(Fila) textoDe) {
  final t = normalizar(texto.trim());
  return t.isEmpty ? filas : filas.where((f) => normalizar(textoDe(f)).contains(t)).toList();
}

List<Fila> ordenar(List<Fila> filas, Columna c, {required bool descendente}) {
  final r = [...filas]..sort((a, b) => c.orden(a).compareTo(c.orden(b)));
  return descendente ? r.reversed.toList() : r;
}

int _asistencia(Fila f) => aEntero(f['hermanos']) + aEntero(f['amigos']) + aEntero(f['ninos']);
int _ninos(Fila f) => _lista(f['personas']).where((p) => p['edad'] != null && aEntero(p['edad']) < 18).length;
String _plural(int n, String uno, String varios) => n == 1 ? uno : varios;
int _cuantos(List<Fila> filas, String campo) => filas.where((f) => f[campo] == true).length;

/// Íconos de la situación de un amigo: ✝ se entregó, 🙏 pide oración, ✚ enfermo.
String situacion(Fila f) =>
    [if (f['entrego_vida'] == true) '✝', if (f['pide_oracion'] == true) '🙏', if (f['enfermo'] == true) '✚'].join(' ');

// «Registro»: es la fecha en que se registró, no la de un hecho.
Columna _registrado() => Columna('Registro', fecha: true,
    lineas: (f) => [fechaCorta(fechaColombia(f['creado_en'] as String))], orden: (f) => f['creado_en'] as String);

final _cultos = ConfigSeccion(
  seccion: SeccionRegistro.cultos, titulo: 'Cultos', singular: 'Culto en casa', tabla: 'cultos', campoFecha: 'fecha',
  select: 'id,zona_id,creado_por,fecha,dia_semana,direccion,dueno_casa,hermanos,amigos,ninos,ofrenda,editable,zonas(nombre),culto_asistentes(nombre)',
  detalle: '*,editable,zonas(nombre),culto_asistentes(id,tipo,nombre,telefono)',
  vacio: 'No hay cultos registrados en este período.',
  columnas: [
    Columna('Fecha', fecha: true, lineas: (f) => [diasCortos[aEntero(f['dia_semana'])], fechaCorta(f['fecha'] as String)], orden: (f) => f['fecha'] as String),
    Columna('Dueño / dirección', ancho: 5, lineas: (f) {
      final dueno = (f['dueno_casa'] as String?)?.trim() ?? '';
      final dir = f['direccion'] as String;
      return dueno.isEmpty ? [dir, zonaDe(f)] : [dueno, '$dir · ${zonaDe(f)}'];
    }, orden: (f) {
      final dueno = (f['dueno_casa'] as String?)?.trim() ?? '';
      return normalizar(dueno.isEmpty ? f['direccion'] as String : dueno);
    }),
    Columna('Asist.', ancho: 2, numero: true, lineas: (f) => ['${_asistencia(f)}'], orden: _asistencia),
    Columna('Ofrenda', ancho: 5, numero: true, lineas: (f) => [formatoPesos(aEntero(f['ofrenda']))], orden: (f) => aEntero(f['ofrenda'])),
  ],
  textoBusqueda: (f) => [f['direccion'], f['dueno_casa'], for (final a in _lista(f['culto_asistentes'])) a['nombre']].whereType<String>().join(' '),
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'culto', 'cultos')),
    ('${filas.fold(0, (s, f) => s + _asistencia(f))}', 'asistentes'),
    (formatoPesos(filas.fold(0, (s, f) => s + aEntero(f['ofrenda']))), 'ofrenda'),
  ],
);

final _bis = ConfigSeccion(
  seccion: SeccionRegistro.bis, titulo: 'BIS', singular: 'Hogar BIS', tabla: 'hogares', campoFecha: 'creado_en', porCreado: true,
  select: 'id,zona_id,creado_por,creado_en,familia,direccion,pide_oracion,estado_seguimiento,editable,zonas(nombre),personas(edad)',
  detalle: '*,editable,zonas(nombre),visitas(fecha,notas),'
      'personas(id,nombre,edad,parentesco,telefono,enfermo,pide_oracion,peticion,entrego_vida,estado_seguimiento,colegio,grado,salud,talla,escuela_dominical)',
  vacio: 'No hay hogares registrados en este período.',
  columnas: [
    _registrado(),
    Columna('Familia / dirección', ancho: 5, lineas: (f) => [f['familia'] as String, '${f['direccion']} · ${zonaDe(f)}'],
        orden: (f) => normalizar(f['familia'] as String)),
    Columna('Integr.', ancho: 2, numero: true, lineas: (f) => ['${_lista(f['personas']).length} (${_ninos(f)})'],
        orden: (f) => _lista(f['personas']).length),
    Columna('Seguimiento', ancho: 4, lineas: (f) => [estadosSeguimiento[f['estado_seguimiento']] ?? '${f['estado_seguimiento']}'],
        orden: (f) => f['estado_seguimiento'] as String),
  ],
  textoBusqueda: (f) => '${f['familia']} ${f['direccion']}',
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'hogar', 'hogares')),
    ('${filas.fold(0, (s, f) => s + _lista(f['personas']).length)}', 'integrantes'),
    ('${filas.fold(0, (s, f) => s + _ninos(f))}', 'niños'),
    ('${_cuantos(filas, 'pide_oracion')}', 'piden oración'),
  ],
);

final _amigos = ConfigSeccion(
  seccion: SeccionRegistro.amigos, titulo: 'Amigos', singular: 'Amigo', tabla: 'personas', tipo: 'amigo', campoFecha: 'creado_en', porCreado: true,
  select: 'id,zona_id,creado_por,creado_en,nombre,edad,enfermo,pide_oracion,entrego_vida,editable,zonas(nombre)',
  detalle: '*,editable,zonas(nombre),visitas(fecha,notas)',
  vacio: 'No hay amigos registrados en este período.',
  columnas: [
    _registrado(),
    Columna('Nombre / zona', ancho: 5, lineas: (f) => [f['nombre'] as String, zonaDe(f)], orden: (f) => normalizar(f['nombre'] as String)),
    Columna('Edad', ancho: 2, numero: true, lineas: (f) => [f['edad'] == null ? '-' : '${f['edad']}'], orden: (f) => aEntero(f['edad'])),
    Columna('Situación', ancho: 3, situacion: true, lineas: (f) => [situacion(f)],
        orden: (f) => [f['entrego_vida'], f['pide_oracion'], f['enfermo']].where((v) => v == true).length),
  ],
  textoBusqueda: (f) => f['nombre'] as String,
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'amigo', 'amigos')),
    ('${_cuantos(filas, 'entrego_vida')}', 'se entregaron'),
    ('${_cuantos(filas, 'enfermo')}', 'enfermos'),
    ('${_cuantos(filas, 'pide_oracion')}', 'piden oración'),
  ],
);

final _evangelismo = ConfigSeccion(
  seccion: SeccionRegistro.evangelismo, titulo: 'Evangelismo', singular: 'Jornada de evangelismo', tabla: 'reportes', campoFecha: 'fecha_jornada',
  select: 'id,zona_id,creado_por,fecha_jornada,responsable_nombre,direccion,hogares_visitados,personas_contactadas,editable,zonas(nombre),reporte_manzanas(manzana_id)',
  detalle: '*,editable,zonas(nombre),reporte_manzanas(manzana_id),casos_especiales(tipo,descripcion)',
  vacio: 'No hay jornadas registradas en este período.',
  columnas: [
    Columna('Fecha', fecha: true, lineas: (f) => [fechaCorta(f['fecha_jornada'] as String)], orden: (f) => f['fecha_jornada'] as String),
    Columna('Responsable / zona', ancho: 5, lineas: (f) => [f['responsable_nombre'] as String, zonaDe(f)],
        orden: (f) => normalizar(f['responsable_nombre'] as String)),
    Columna('Hogares', ancho: 3, numero: true, lineas: (f) => ['${aEntero(f['hogares_visitados'])}'], orden: (f) => aEntero(f['hogares_visitados'])),
    Columna('Personas', ancho: 3, numero: true, lineas: (f) => ['${aEntero(f['personas_contactadas'])}'], orden: (f) => aEntero(f['personas_contactadas'])),
  ],
  textoBusqueda: (f) => '${f['responsable_nombre']} ${f['direccion'] ?? ''}',
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'jornada', 'jornadas')),
    ('${filas.fold(0, (s, f) => s + aEntero(f['hogares_visitados']))}', 'hogares'),
    ('${filas.fold(0, (s, f) => s + aEntero(f['personas_contactadas']))}', 'personas'),
    ('${filas.where((f) => _lista(f['reporte_manzanas']).isEmpty).length}', 'sin manzanas marcadas'),
  ],
);

ConfigSeccion configDe(SeccionRegistro s) => switch (s) {
      SeccionRegistro.cultos => _cultos,
      SeccionRegistro.bis => _bis,
      SeccionRegistro.amigos => _amigos,
      SeccionRegistro.evangelismo => _evangelismo,
    };
