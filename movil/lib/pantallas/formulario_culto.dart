import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/reglas.dart';
import '../datos/registros.dart';
import '../datos/repositorio.dart';
import '../ui/campos.dart';
import '../ui/formulario.dart';
import '../ui/mapa_casa.dart';
import 'registros.dart';
import 'sesion.dart';

/// Culto en casa. Con [registro] (la fila del detalle, con sus asistentes) corrige ese culto.
class FormularioCulto extends StatefulWidget {
  const FormularioCulto({super.key, required this.sesion, this.registro, this.gps = ubicacionActual});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
  /// Cómo pedir la ubicación; las pruebas la reemplazan.
  final Future<(LatLng?, int?, String?)> Function() gps;
  @override
  State<FormularioCulto> createState() => _FormularioCultoState();
}

class _FormularioCultoState extends State<FormularioCulto> {
  final _direccion = TextEditingController();
  final _focoDireccion = FocusNode();
  final _dueno = TextEditingController();
  // Contadores de hermanos y amigos sin nombre; los de la lista se suman aparte.
  final _hermanos = TextEditingController(text: '0');
  final _amigos = TextEditingController(text: '0');
  final _ninos = TextEditingController(text: '0');
  final _ofrenda = TextEditingController();
  final _observaciones = TextEditingController();
  // El nombre que se está escribiendo: vive aquí para no perderse al plegar y para agregarlo al guardar.
  final _nuevoHermano = TextEditingController();
  final _nuevoAmigo = TextEditingController();
  final _focoHermano = FocusNode();
  final _focoAmigo = FocusNode();
  final _asistentes = <Asistente>[];
  ({List<Sugerencia> hermanos, List<Sugerencia> amigos}) _conocidos = (hermanos: const [], amigos: const []);
  late String? _zona = widget.sesion.perfil.zonaId;
  String _fecha = hoyIso();
  LatLng? _ubicacion;
  int? _precision;
  bool _enfermos = false;
  bool _seOro = false;
  bool _gps = false;
  bool _enviando = false;
  Map<String, String> _errores = {};
  List<CasaReciente> _casas = const [];
  /// El último punto cambió la zona, y la persona no la ha elegido después.
  bool _zonaPorPunto = false;
  /// La casa reciente de donde salió el punto, hasta que se marque otro.
  CasaReciente? _casaDelPunto;
  /// El dueño que puso una casa reciente (no la persona).
  String? _duenoDeCasa;
  int _vuelta = 0;
  // Sube al agregar nombres solo: la lista se abre para que se vean.
  int _aperturaNombres = 0;
  // Sube cuando la persona cambia de casa, punto o zona: lo que responda tarde (GPS o dirección) se descarta.
  final _vigencia = ValueNotifier(0);

  bool get _corrigiendo => widget.registro != null;

  /// Lo que se puede cambiar: si difiere de como se abrió, al salir se pregunta.
  String _foto() => jsonEncode([
        _zona, _fecha, _direccion.text, _dueno.text, _hermanos.text, _amigos.text, _ninos.text, _ofrenda.text, _observaciones.text,
        _nuevoHermano.text.trim(), _nuevoAmigo.text.trim(), _enfermos, _seOro, _ubicacion?.latitude, _ubicacion?.longitude, _precision,
        for (final a in _asistentes) [a.tipo, a.nombre, a.telefono],
      ]);

  /// Se cambió la dirección de la casa elegida y el punto sigue siendo el de esa casa.
  String? get _avisoCasa {
    final casa = _casaDelPunto;
    String igual(String t) => normalizar(t.trim()).replaceAll(RegExp(r'\s+'), ' ');
    if (casa == null || igual(_direccion.text) == igual(casa.direccion)) return null;
    return 'El punto es de ${casa.direccion}. Verifique que sea la casa.';
  }

  /// Se calcula al pintar para que siga a la zona y al punto, vengan de donde vengan.
  String? get _aviso {
    final punto = _ubicacion, s = widget.sesion;
    if (punto == null || zonaDePunto(s.misZonas, punto)?.id == _zona && _zona != null) return null;
    final nombre = s.nombreZona(_zona);
    return 'La ubicación queda fuera de ${nombre.isEmpty ? 'sus zonas' : nombre}. Verifique el punto antes de guardar.';
  }

  @override
  void initState() {
    super.initState();
    _vigencia.addListener(_soltarGps);
    // Los totales cuentan también el nombre que se está escribiendo.
    for (final c in [_nuevoHermano, _nuevoAmigo]) {
      c.addListener(() => setState(() {}));
    }
    final r = widget.registro;
    if (r != null) {
      _zona = r['zona_id'] as String;
      _fecha = r['fecha'] as String;
      _dueno.text = (r['dueno_casa'] as String?) ?? '';
      _direccion.text = r['direccion'] as String;
      _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
      _precision = (r['precision_m'] as num?)?.toInt();
      _hermanos.text = '${r['hermanos_sin_nombre']}';
      _amigos.text = '${r['amigos_sin_nombre']}';
      _ninos.text = '${r['ninos']}';
      _ofrenda.text = '${r['ofrenda']}';
      _enfermos = r['hubo_enfermos'] == true;
      _seOro = r['se_oro_enfermos'] == true;
      _observaciones.text = (r['observaciones'] as String?) ?? '';
      for (final a in (r['culto_asistentes'] as List? ?? const [])) {
        _asistentes.add(Asistente(a['tipo'] as String, a['nombre'] as String, telefono: (a['telefono'] as String?) ?? ''));
      }
    }
    _cargarConocidos();
    _cargarCasas();
  }

  @override
  void dispose() {
    _vigencia.dispose();
    for (final f in [_focoDireccion, _focoHermano, _focoAmigo]) {
      f.dispose();
    }
    for (final c in [_direccion, _dueno, _hermanos, _amigos, _ninos, _ofrenda, _observaciones, _nuevoHermano, _nuevoAmigo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargarConocidos() async {
    final zona = _zona;
    if (zona == null) return;
    try {
      final c = await widget.sesion.repo.nombresConocidos(zona);
      if (mounted && zona == _zona) setState(() => _conocidos = c);
    } catch (_) {
      // Sin sugerencias: los nombres se pueden escribir igual.
    }
  }

  Future<void> _cargarCasas() async {
    final zona = _zona;
    if (zona == null || _corrigiendo) return;
    try {
      final c = await widget.sesion.repo.casasDeCultos(zona);
      if (mounted && zona == _zona) setState(() => _casas = c);
    } catch (_) {
      // Sin conexión: la dirección se escribe igual.
    }
  }

  void _elegirCasa(CasaReciente c) {
    _direccion.text = c.direccion;
    // Una casa sin dueño no borra el que se escribió, pero sí el que había puesto otra casa.
    if (c.dueno.isNotEmpty) {
      _dueno.text = _duenoDeCasa = c.dueno;
    } else if (_dueno.text == _duenoDeCasa) {
      _dueno.clear();
    }
    _vigencia.value++;
    setState(() {
      _casaDelPunto = c;
      _zonaPorPunto = false;
      _ubicacion = c.punto;
      _precision = null;
      _errores = {..._errores}..remove('direccion')..remove('ubicacion');
    });
  }

  /// Deja el formulario listo para otro culto con la misma fecha y zona.
  void _limpiar() {
    _vigencia.value++;
    FocusManager.instance.primaryFocus?.unfocus();
    for (final c in [_direccion, _dueno, _ofrenda, _observaciones, _nuevoHermano, _nuevoAmigo]) {
      c.clear();
    }
    for (final c in [_hermanos, _amigos, _ninos]) {
      c.text = '0';
    }
    setState(() {
      _asistentes.clear();
      _ubicacion = null;
      _precision = null;
      _casaDelPunto = null;
      _duenoDeCasa = null;
      _enfermos = _seOro = _zonaPorPunto = false;
      _errores = {};
      _vuelta++;
    });
    _cargarCasas();
    _cargarConocidos();
  }

  void _soltarGps() {
    if (mounted && _gps) setState(() => _gps = false);
  }

  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  void _cambiarZona(String? z) {
    if (z == _zona) return;
    setState(() { _zona = z; _zonaPorPunto = false; _casas = const []; _errores.remove('zona'); });
    _cargarConocidos();
    _cargarCasas();
  }

  void _ubicar(LatLng p, int? precision) {
    final s = widget.sesion;
    final zona = zonaDePunto(s.misZonas, p);
    final cambia = s.eligeZona && zona != null && zona.id != _zona;
    if (cambia) _cambiarZona(zona.id);
    setState(() {
      _zonaPorPunto = cambia;
      _casaDelPunto = null;
      _ubicacion = p;
      _precision = precision;
      _errores = {..._errores}..remove('ubicacion');
    });
  }

  Future<void> _usarGps() async {
    final turno = ++_vigencia.value;
    setState(() => _gps = true);
    final (punto, precision, error) = await widget.gps();
    if (!mounted || turno != _vigencia.value) return;
    setState(() => _gps = false);
    if (punto != null) {
      _ubicar(punto, precision);
    } else {
      avisar(context, error!, error: true);
    }
  }

  void _agregar(String tipo, String nombre, String telefono) {
    if (!agregarAsistente(_asistentes, Asistente(tipo, nombre, telefono: telefono))) {
      if (nombre.trim().isNotEmpty) avisar(context, 'Ese nombre ya está en la lista.');
      return;
    }
    setState(() {});
  }

  /// Lo escrito sin tocar +: entra a la lista al guardar, con la misma regla de repetidos.
  void _agregarPendientes() {
    var habia = false;
    for (final (tipo, control) in [('hermano', _nuevoHermano), ('amigo', _nuevoAmigo)]) {
      if (control.text.trim().isEmpty) continue;
      agregarAsistente(_asistentes, Asistente(tipo, control.text));
      control.clear();
      habia = true;
    }
    if (habia) setState(() => _aperturaNombres++);
  }

  void _quitarAsistente(Asistente a) => setState(() {
        _asistentes.remove(a);
        // Los errores de teléfono se numeran por posición: se recalculan al seguir.
        _errores.removeWhere((k, _) => claveAsistente.hasMatch(k));
      });

  bool _validar() {
    final e = validarCulto(zonaId: _zona, fecha: _fecha, direccion: _direccion.text, ubicacion: _ubicacion,
        hermanosSinNombre: _hermanos.text, amigosSinNombre: _amigos.text, ninos: _ninos.text, ofrenda: _ofrenda.text, asistentes: _asistentes);
    setState(() => _errores = e);
    if (e.isNotEmpty) irAlPrimerError(context);
    return e.isEmpty;
  }

  Future<void> _guardar({bool otro = false}) async {
    if (_enviando) return;
    _agregarPendientes();
    if (!_validar()) return;
    String? o(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    setState(() => _enviando = true);
    try {
      await widget.sesion.repo.guardarCulto({
        if (_corrigiendo) 'id': widget.registro!['id'],
        'zona_id': _zona, 'fecha': _fecha, 'direccion': _direccion.text.trim(), 'dueno_casa': o(_dueno),
        'lat': _ubicacion!.latitude, 'lon': _ubicacion!.longitude, 'precision_m': _precision,
        'hermanos_sin_nombre': int.parse(_hermanos.text.trim()), 'amigos_sin_nombre': int.parse(_amigos.text.trim()),
        'ninos': int.parse(_ninos.text.trim()), 'ofrenda': pesos(_ofrenda.text) ?? 0,
        'hubo_enfermos': _enfermos, 'se_oro_enfermos': _enfermos && _seOro, 'observaciones': o(_observaciones),
      }, [for (final a in _asistentes) a.aFila()]);
      if (!mounted) return;
      if (otro) {
        avisar(context, 'Culto guardado. Ya puede registrar el siguiente.');
        _limpiar();
      } else {
        avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Culto guardado. Ya aparece en el mapa.');
        Navigator.of(context).pop(true);
      }
    } on SinPermiso {
      if (mounted) avisar(context, _corrigiendo ? 'No tiene permiso para corregir este registro.' : 'No tiene permiso para guardar este culto.', error: true);
    } catch (e) {
      if (mounted) avisarFalla(context, e, nuevo: !_corrigiendo, registros: PantallaRegistros(sesion: widget.sesion, seccion: SeccionRegistro.cultos, periodo: Periodo.todo));
    }
    if (mounted) setState(() => _enviando = false);
  }

  /// La lista como se va a guardar: con los nombres escritos que faltan por agregar.
  List<Asistente> get _porGuardar {
    final lista = [..._asistentes];
    agregarAsistente(lista, Asistente('hermano', _nuevoHermano.text));
    agregarAsistente(lista, Asistente('amigo', _nuevoAmigo.text));
    return lista;
  }

  ({int hermanos, int amigos}) get _totales => totalesCulto(_porGuardar, _hermanos.text, _amigos.text);
  int get _total => _totales.hermanos + _totales.amigos + (int.tryParse(_ninos.text.trim()) ?? 0);

  String _cuantos(int n, String cosa) => '$n ${n == 1 ? cosa : '${cosa}s'}';

  /// Los nombres no reemplazan a los contadores: se dice con números para que nadie quede contado dos veces.
  Widget _suma(String tipo, int total) {
    final con = _porGuardar.where((a) => a.tipo == tipo).length;
    if (con == 0) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text('Se suman a los números de arriba: ${total - con} sin nombre + $con con nombre = ${_cuantos(total, tipo)}.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }

  Widget _filaAsistente(Asistente a) {
    final n = _asistentes.indexOf(a);
    final error = _errores['a$n.telefono'];
    // La clave va por fuera: al quitar un nombre, los demás conservan lo escrito.
    return PuntoError(
      error,
      key: ObjectKey(a),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.person, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(a.nombre, style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close), onPressed: () => _quitarAsistente(a)),
          ]),
          if (a.tipo == 'amigo')
            TextFormField(
              initialValue: a.telefono,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: 'Teléfono (opcional)', isDense: true, errorText: error, errorMaxLines: 2),
              onChanged: (v) { a.telefono = v; if (_errores.containsKey('a$n.telefono')) _quitar('a$n.telefono'); },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final hermanos = _asistentes.where((a) => a.tipo == 'hermano').toList();
    final amigos = _asistentes.where((a) => a.tipo == 'amigo').toList();
    final zona = s.nombreZona(_zona);
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir culto' : 'Nuevo culto',
      resumen: _cuantos(_total, 'persona'),
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar culto',
      enviando: _enviando,
      vuelta: _vuelta,
      foto: _foto,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(
          texto: '${textoFecha(_fecha)}, ${zona.isEmpty ? 'elija la zona' : zona.replaceAll(' ', '\u00a0')}',
          abierta: _zona == null,
          conError: _errores.containsKey('fecha') || _errores.containsKey('zona'),
          hijos: [
            SelectorFecha(etiqueta: 'Fecha del culto', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
            SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: (z) { _vigencia.value++; _cambiarZona(z); }),
          ],
        ),
        Seccion('La casa', [
          CasasRecientes(casas: _casas, elegida: _direccion.text, alElegir: _elegirCasa),
          Campo('Dirección de la casa', _direccion, foco: _focoDireccion, error: _errores['direccion'], ayuda: 'Ej: Calle 18B # 19-30', alCambiar: () => _quitar('direccion')),
          // El hueco está siempre: si apareciera y desapareciera, lo de abajo se crearía de nuevo.
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_avisoCasa != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso(_avisoCasa!, bien: false)),
          ]),
          BotonDireccion(direccion: _direccion, buscar: s.repo.ubicarDireccion, punto: _ubicacion, foco: _focoDireccion, vigencia: _vigencia, alUbicar: (p) => _ubicar(p, null)),
          BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, error: _errores['ubicacion']),
          MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) { _vigencia.value++; _ubicar(p, null); }, alto: 200),
          if (_aviso != null) Aviso(_aviso!, bien: false) else if (_zonaPorPunto) Aviso(avisoCambioZona(zona), bien: false),
        ]),
        Seccion('Asistencia y ofrenda', detalle: _asistentes.isEmpty ? null : 'Total: ${_cuantos(_totales.hermanos, 'hermano')} y ${_cuantos(_totales.amigos, 'amigo')}', [
          Contador(hermanos.isEmpty ? 'Hermanos' : 'Hermanos sin nombre', _hermanos, error: _errores['hermanos'], alCambiar: () => _quitar('hermanos')),
          Contador(amigos.isEmpty ? 'Amigos' : 'Amigos sin nombre', _amigos, error: _errores['amigos'], alCambiar: () => _quitar('amigos')),
          Contador('Niños', _ninos, error: _errores['ninos'], alCambiar: () => _quitar('ninos')),
          const SizedBox(height: 10),
          Campo('Ofrenda (pesos)', _ofrenda, numero: true, ayuda: 'Ej: 50000', error: _errores['ofrenda'], alCambiar: () => _quitar('ofrenda')),
        ]),
        Plegable(
          key: ValueKey('nombres$_aperturaNombres'),
          titulo: 'Nombres de asistentes',
          resumen: _asistentes.isEmpty ? 'Opcional' : '${_asistentes.length}',
          abierto: _asistentes.isNotEmpty,
          conError: _errores.keys.any(claveAsistente.hasMatch),
          hijos: [
            _NuevoNombre(key: const ValueKey('hermano'), etiqueta: 'Nombre del hermano', control: _nuevoHermano, foco: _focoHermano, conocidos: _conocidos.hermanos, excluir: [for (final a in hermanos) a.nombre],
                alAgregar: (nombre, _) => _agregar('hermano', nombre, '')),
            _suma('hermano', _totales.hermanos),
            for (final a in hermanos) _filaAsistente(a),
            _NuevoNombre(key: const ValueKey('amigo'), etiqueta: 'Nombre del amigo', control: _nuevoAmigo, foco: _focoAmigo, conocidos: _conocidos.amigos, excluir: [for (final a in amigos) a.nombre],
                alAgregar: (nombre, telefono) => _agregar('amigo', nombre, telefono)),
            _suma('amigo', _totales.amigos),
            for (final a in amigos) _filaAsistente(a),
          ],
        ),
        Plegable(
          titulo: 'Dueño de la casa',
          resumen: _dueno.text.trim().isEmpty ? 'Opcional' : _dueno.text.trim(),
          abierto: _dueno.text.trim().isNotEmpty,
          hijos: [Campo('Nombre del dueño', _dueno, ayuda: 'Ej: Hna. Rosa Pérez', alCambiar: () => setState(() {}))],
        ),
        Plegable(
          titulo: 'Enfermos y observaciones',
          resumen: _enfermos ? 'Hubo enfermos' : _observaciones.text.trim().isEmpty ? 'Opcional' : 'Con observaciones',
          abierto: _enfermos || _observaciones.text.trim().isNotEmpty,
          hijos: [
            SiNo('¿Hubo personas enfermas?', _enfermos, (v) => setState(() { _enfermos = v; if (!v) _seOro = false; })),
            if (_enfermos) SiNo('¿Se oró por ellas?', _seOro, (v) => setState(() => _seOro = v)),
            Campo('Observaciones', _observaciones, lineas: 3, alCambiar: () => setState(() {})),
          ],
        ),
      ],
    );
  }
}

/// Campo para escribir un nombre, con sugerencias de los ya usados en la zona y botón + para agregarlo.
class _NuevoNombre extends StatelessWidget {
  const _NuevoNombre({super.key, required this.etiqueta, required this.control, required this.foco, required this.conocidos, required this.excluir, required this.alAgregar});
  final String etiqueta;
  final TextEditingController control;
  final FocusNode foco;
  final List<Sugerencia> conocidos;
  final List<String> excluir;
  final void Function(String nombre, String telefono) alAgregar;

  void _agregar(String nombre, [String? telefono]) {
    if (nombre.trim().isEmpty) return;
    alAgregar(nombre.trim(), telefono ?? '');
    // Autocomplete escribe la opción elegida en el campo después de avisar: se limpia en el cuadro siguiente.
    WidgetsBinding.instance.addPostFrameCallback((_) => control.clear());
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Autocomplete<Sugerencia>(
          textEditingController: control,
          focusNode: foco,
          displayStringForOption: (s) => s.nombre,
          optionsBuilder: (v) => sugerir(conocidos, v.text, excluir: excluir),
          onSelected: (s) => _agregar(s.nombre, s.telefono),
          fieldViewBuilder: (context, campo, foco, _) => TextField(
            controller: campo,
            focusNode: foco,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: etiqueta,
              suffixIcon: IconButton(tooltip: 'Agregar', icon: const Icon(Icons.add_circle), onPressed: () => _agregar(campo.text)),
            ),
            onSubmitted: _agregar,
          ),
        ),
      );
}
