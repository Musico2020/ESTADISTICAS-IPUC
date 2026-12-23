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

/// BIS: registro del hogar visitado con toda su familia.
class FormularioHogar extends StatefulWidget {
  const FormularioHogar({super.key, required this.sesion, this.registro, this.gps = ubicacionActual});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
  /// Cómo pedir la ubicación; las pruebas la reemplazan.
  final Future<(LatLng?, int?, String?)> Function() gps;
  @override
  State<FormularioHogar> createState() => _FormularioHogarState();
}

class _FormularioHogarState extends State<FormularioHogar> {
  final _c = {for (final k in ['familia', 'direccion', 'telefono', 'atendio', 'calamidad', 'peticion', 'notas']) k: TextEditingController()};
  // Cada integrante tiene sus controles de texto; se guardan aparte para que no se pierdan al redibujar.
  final _integrantes = <Integrante>[Integrante()];
  final _textos = <Map<String, TextEditingController>>[_controles()];
  late String? _zona = widget.sesion.perfil.zonaId;
  final _focoDireccion = FocusNode();
  LatLng? _ubicacion;
  int? _precision;
  /// El último punto cambió la zona, y la persona no la ha elegido después.
  bool _zonaPorPunto = false;
  bool _oracion = false;
  bool _autorizacion = false;
  String _estado = 'nuevo';
  bool _gps = false;
  bool _enviando = false;
  Map<String, String> _errores = {};
  int _vuelta = 0;
  // Sube cuando la persona cambia de punto o zona: lo que responda tarde (GPS o dirección) se descarta.
  final _vigencia = ValueNotifier(0);

  static Map<String, TextEditingController> _controles() => {for (final k in ['nombre', 'edad', 'telefono', 'peticion', 'colegio', 'grado', 'salud', 'talla']) k: TextEditingController()};

  bool get _corrigiendo => widget.registro != null;

  @override
  void initState() {
    super.initState();
    _vigencia.addListener(_soltarGps);
    final r = widget.registro;
    if (r == null) return;
    String t(Object? v) => (v as String?) ?? '';
    for (final k in ['familia', 'direccion', 'telefono', 'atendio', 'calamidad', 'peticion', 'notas']) {
      _c[k]!.text = t(r[k]);
    }
    _zona = r['zona_id'] as String;
    if (r['lat'] != null) _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
    _precision = (r['precision_m'] as num?)?.round();
    _oracion = r['pide_oracion'] == true;
    _autorizacion = r['autorizacion_menores'] == true;
    _estado = r['estado_seguimiento'] as String;
    _integrantes.clear();
    _textos.clear();
    for (final p in (r['personas'] as List? ?? const [])) {
      _integrantes.add(Integrante(
        id: p['id'] as String, nombre: t(p['nombre']), edad: p['edad'] == null ? '' : '${p['edad']}', parentesco: p['parentesco'] as String?,
        telefono: t(p['telefono']), peticion: t(p['peticion']), enfermo: p['enfermo'] == true, pideOracion: p['pide_oracion'] == true,
        entregoVida: p['entrego_vida'] == true, estado: (p['estado_seguimiento'] as String?) ?? 'nuevo',
        colegio: t(p['colegio']), grado: t(p['grado']), salud: t(p['salud']), talla: t(p['talla']), escuelaDominical: p['escuela_dominical'] == true,
      ));
      final c = _controles();
      for (final k in c.keys) {
        c[k]!.text = switch (k) { 'edad' => p['edad'] == null ? '' : '${p['edad']}', _ => t(p[k]) };
      }
      _textos.add(c);
    }
    if (_integrantes.isEmpty) { _integrantes.add(Integrante()); _textos.add(_controles()); }
  }

  @override
  void dispose() {
    _vigencia.dispose();
    _focoDireccion.dispose();
    for (final c in [..._c.values, for (final t in _textos) ...t.values]) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();
  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  void _sincronizar() {
    for (var n = 0; n < _integrantes.length; n++) {
      final i = _integrantes[n], t = _textos[n];
      i.nombre = t['nombre']!.text;
      i.edad = t['edad']!.text;
      i.telefono = t['telefono']!.text;
      i.peticion = t['peticion']!.text;
      i.colegio = t['colegio']!.text;
      i.grado = t['grado']!.text;
      i.salud = t['salud']!.text;
      i.talla = t['talla']!.text;
    }
  }

  /// Lo que se puede cambiar: si difiere de como se abrió, al salir se pregunta.
  String _foto() {
    _sincronizar();
    return jsonEncode([
      _zona, for (final c in _c.values) c.text, _oracion, _autorizacion, _estado, _ubicacion?.latitude, _ubicacion?.longitude, _precision,
      for (final i in _integrantes)
        [i.id, i.nombre, i.edad, i.parentesco, i.telefono, i.peticion, i.enfermo, i.pideOracion, i.entregoVida, i.estado, i.colegio, i.grado, i.salud, i.talla, i.escuelaDominical],
    ]);
  }

  /// Desecha los controles de quienes salen del formulario, cuando sus campos ya no están.
  void _desechar(List<Map<String, TextEditingController>> textos) {
    final viejos = [for (final t in textos) ...t.values];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in viejos) {
        c.dispose();
      }
    });
  }

  /// Deja el formulario listo para otro hogar de la misma zona.
  void _limpiar() {
    _vigencia.value++;
    FocusManager.instance.primaryFocus?.unfocus();
    for (final c in _c.values) {
      c.clear();
    }
    _desechar(_textos);
    setState(() {
      _integrantes..clear()..add(Integrante());
      _textos..clear()..add(_controles());
      _ubicacion = null;
      _precision = null;
      _oracion = _autorizacion = _zonaPorPunto = false;
      _estado = 'nuevo';
      _errores = {};
      _vuelta++;
    });
  }

  void _agregar() => setState(() {
        _integrantes.add(Integrante());
        _textos.add(_controles());
        _errores.remove('integrantes');
      });

  Future<void> _quitarIntegrante(int n) async {
    final integrante = _integrantes[n];
    // Un integrante ya guardado se borra con su ficha y sus visitas al guardar la corrección: se pregunta antes.
    if (integrante.id != null) {
      final escrito = _textos[n]['nombre']!.text.trim();
      final nombre = escrito.isNotEmpty ? escrito : (integrante.nombre.trim().isNotEmpty ? integrante.nombre.trim() : 'Integrante ${n + 1}');
      final quitar = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('¿Quitar a $nombre?'),
          content: const Text('Al guardar la corrección se borrará su ficha y sus visitas.'),
          actions: [
            TextButton(style: TextButton.styleFrom(minimumSize: const Size(64, 48)), onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancelar')),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(64, 48), foregroundColor: Theme.of(c).colorScheme.error),
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Quitar'),
            ),
          ],
        ),
      );
      if (!mounted || quitar != true) return;
    }
    final i = _integrantes.indexOf(integrante);
    if (i < 0) return;
    setState(() {
      _integrantes.removeAt(i);
      _desechar([_textos.removeAt(i)]);
      // Los errores de integrantes se numeran por posición: se recalculan al guardar.
      _errores.removeWhere((k, _) => k.startsWith('i'));
    });
  }

  void _ubicar(LatLng p, int? precision) {
    final zona = widget.sesion.eligeZona ? zonaDePunto(widget.sesion.misZonas, p) : null;
    setState(() {
      _ubicacion = p;
      _precision = precision;
      _zonaPorPunto = zona != null && zona.id != _zona;
      if (zona != null) {
        _zona = zona.id;
        _errores = {..._errores}..remove('zona');
      }
    });
  }

  void _soltarGps() {
    if (mounted && _gps) setState(() => _gps = false);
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

  bool _validar() {
    _sincronizar();
    final e = validarHogar(zonaId: _zona, familia: _t('familia'), direccion: _t('direccion'), telefono: _t('telefono'),
        pideOracion: _oracion, peticion: _t('peticion'), autorizacion: _autorizacion, integrantes: _integrantes);
    setState(() => _errores = e);
    if (e.isNotEmpty) irAlPrimerError(context);
    return e.isEmpty;
  }

  Future<void> _guardar({bool otro = false}) async {
    if (_enviando) return;
    if (!_validar()) return;
    String? o(String k) => _t(k).isEmpty ? null : _t(k);
    setState(() => _enviando = true);
    try {
      await widget.sesion.repo.guardarHogar({
        if (_corrigiendo) 'id': widget.registro!['id'],
        'zona_id': _zona, 'familia': _t('familia'), 'direccion': _t('direccion'), 'lat': _ubicacion?.latitude, 'lon': _ubicacion?.longitude,
        'precision_m': _precision, 'telefono': o('telefono'), 'atendio': o('atendio'), 'calamidad': o('calamidad'),
        'pide_oracion': _oracion, 'peticion': _oracion ? o('peticion') : null, 'autorizacion_menores': _autorizacion,
        'estado_seguimiento': _estado, 'notas': o('notas'),
      }, [for (final i in _integrantes) i.aFila()]);
      if (!mounted) return;
      if (otro) {
        avisar(context, 'Hogar guardado. Ya puede registrar el siguiente.');
        _limpiar();
      } else {
        final n = _integrantes.length;
        avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Hogar guardado con $n ${n == 1 ? 'integrante' : 'integrantes'}.');
        Navigator.of(context).pop(true);
      }
    } on SinPermiso {
      if (mounted) avisar(context, _corrigiendo ? 'No tiene permiso para corregir este registro.' : 'No tiene permiso para guardar este hogar.', error: true);
    } catch (e) {
      if (mounted) avisarFalla(context, e, nuevo: !_corrigiendo, registros: PantallaRegistros(sesion: widget.sesion, seccion: SeccionRegistro.bis, periodo: Periodo.todo));
    }
    if (mounted) setState(() => _enviando = false);
  }

  Widget _integrante(int n) {
    final i = _integrantes[n], t = _textos[n];
    String? err(String c) => _errores['i$n.$c'];
    void limpiar(String c) => _quitar('i$n.$c');
    // La clave va con la persona: al quitar a alguien, los demás conservan lo escrito y lo abierto.
    return Card(
      key: ObjectKey(i),
      margin: const EdgeInsets.only(bottom: 12),
      color: Theme.of(context).colorScheme.surface,
      semanticContainer: false,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: ListenableBuilder(
                listenable: t['nombre']!,
                builder: (_, _) => Text(t['nombre']!.text.trim().isEmpty ? 'Integrante ${n + 1}' : t['nombre']!.text.trim(),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5), overflow: TextOverflow.ellipsis),
              ),
            ),
            if (_integrantes.length > 1)
              IconButton(tooltip: 'Quitar integrante ${n + 1}', icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error), onPressed: () => _quitarIntegrante(n)),
          ]),
          const SizedBox(height: 10),
          Campo('Nombre completo', t['nombre']!, error: err('nombre'), alCambiar: () => limpiar('nombre')),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 96, child: Campo('Edad', t['edad']!, numero: true, error: err('edad'), alCambiar: () { limpiar('edad'); _quitar('autorizacion'); setState(() => i.edad = t['edad']!.text); })),
            const SizedBox(width: 10),
            Expanded(
              child: Desplegable('Parentesco', i.parentesco, {for (final p in parentescos) p: p}, (v) => setState(() { i.parentesco = v; limpiar('parentesco'); }), error: err('parentesco')),
            ),
          ]),
          Plegable(
            titulo: 'Más datos',
            resumen: i.esMenor ? 'Colegio, salud' : 'Teléfono, oración',
            abierto: i.enfermo || i.pideOracion || i.entregoVida || i.estado != 'nuevo' || i.escuelaDominical ||
                [i.telefono, i.peticion, i.colegio, i.grado, i.salud, i.talla].any((v) => v.trim().isNotEmpty),
            conError: err('telefono') != null || err('peticion') != null,
            hijos: [
              Campo('Teléfono', t['telefono']!, teclado: TextInputType.phone, error: err('telefono'), alCambiar: () => limpiar('telefono')),
              SiNo('¿Está enfermo?', i.enfermo, (v) => setState(() => i.enfermo = v)),
              SiNo('¿Pide oración?', i.pideOracion, (v) => setState(() {
                    i.pideOracion = v;
                    if (!v) _errores.remove('i$n.peticion');
                  })),
              if (i.pideOracion) Campo('Petición de oración', t['peticion']!, error: err('peticion'), alCambiar: () => limpiar('peticion')),
              SiNo('¿Se entregó a Cristo?', i.entregoVida, (v) => setState(() => i.entregoVida = v)),
              Desplegable('Seguimiento', i.estado, estadosSeguimiento, (v) => setState(() => i.estado = v ?? 'nuevo')),
              if (i.esMenor) ...[
                const Etiqueta('Ficha del niño (BIS niños)'),
                Campo('Colegio', t['colegio']!),
                // Uno debajo del otro: en dos columnas las etiquetas se cortaban.
                Campo('Grado', t['grado']!, ayuda: 'Ej: 3°'),
                Campo('Talla de ropa', t['talla']!),
                Campo('Salud o cuidados', t['salud']!, ayuda: 'Ej: asma, necesita lentes'),
                SiNo('¿Va a la escuela dominical?', i.escuelaDominical, (v) => setState(() => i.escuelaDominical = v)),
              ],
            ],
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final r = widget.registro;
    _sincronizar();
    final n = _integrantes.length;
    final menores = _integrantes.where((i) => i.esMenor).length;
    final zona = s.nombreZona(_zona);
    final error = Theme.of(context).colorScheme.error;
    Campo campo(String k, String etiqueta, {int lineas = 1, String? ayuda, TextInputType? teclado, FocusNode? foco}) =>
        Campo(etiqueta, _c[k]!, lineas: lineas, ayuda: ayuda, teclado: teclado, foco: foco, error: _errores[k], alCambiar: () => _quitar(k));
    bool tiene(List<String> k) => r != null && k.any((c) => _t(c).isNotEmpty);
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir hogar' : 'Nuevo hogar BIS',
      resumen: '$n ${n == 1 ? 'integrante' : 'integrantes'}${menores == 0 ? '' : ' ($menores ${menores == 1 ? 'menor' : 'menores'})'}',
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar hogar',
      enviando: _enviando,
      vuelta: _vuelta,
      foto: _foto,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        if (!s.eligeZona)
          ZonaFija(zona, error: _errores['zona'])
        else
          LineaContexto(
            texto: zona.isEmpty ? 'Elija la zona' : zona,
            abierta: _zona == null,
            conError: _errores.containsKey('zona'),
            hijos: [
              SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: true, error: _errores['zona'],
                  alCambiar: (z) { _vigencia.value++; setState(() { _zona = z; _zonaPorPunto = false; _errores.remove('zona'); }); }),
            ],
          ),
        Seccion('El hogar', [
          campo('familia', 'Familia', ayuda: 'Ej: Familia Pérez Gómez'),
          campo('direccion', 'Dirección', ayuda: 'Ej: Calle 17 # 20-15', foco: _focoDireccion),
          BotonDireccion(direccion: _c['direccion']!, buscar: s.repo.ubicarDireccion, punto: _ubicacion, foco: _focoDireccion, vigencia: _vigencia, alUbicar: (p) => _ubicar(p, null)),
          BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, opcional: true),
          MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) { _vigencia.value++; _ubicar(p, null); }, alto: 200),
          if (_zonaPorPunto) Aviso(avisoCambioZona(zona), bien: false),
        ]),
        Seccion('Integrantes de la familia', detalle: 'Todos los que viven en el hogar, incluidos los niños', [
          PuntoError(_errores['integrantes'],
              child: _errores['integrantes'] == null ? const SizedBox() : Text(_errores['integrantes']!, style: TextStyle(color: error))),
          for (var i = 0; i < n; i++) _integrante(i),
          OutlinedButton.icon(onPressed: _agregar, icon: const Icon(Icons.person_add), label: const Text('Agregar integrante')),
        ]),
        if (menores > 0)
          Seccion('Autorización para los menores', detalle: '$menores ${menores == 1 ? 'menor' : 'menores'} de edad en el hogar', [
            PuntoError(_errores['autorizacion'],
                child: Casilla('El adulto responsable autorizó que la iglesia guarde los datos de los menores de este hogar para su acompañamiento espiritual y social (Ley 1581 de 2012).',
                    _autorizacion, (v) => setState(() { _autorizacion = v; _errores.remove('autorizacion'); }))),
            if (_errores['autorizacion'] != null) Text(_errores['autorizacion']!, style: TextStyle(color: error)),
          ]),
        Plegable(
          titulo: 'Contacto del hogar',
          resumen: _t('telefono').isNotEmpty ? _t('telefono') : _t('atendio').isNotEmpty ? _t('atendio') : 'Opcional',
          abierto: tiene(['telefono', 'atendio']),
          conError: _errores.containsKey('telefono'),
          hijos: [campo('telefono', 'Teléfono del hogar', teclado: TextInputType.phone), campo('atendio', 'Quién recibió la visita', ayuda: 'Ej: la abuela, señora Carmen')],
        ),
        Plegable(
          titulo: 'Necesidad y seguimiento',
          resumen: _oracion ? 'Pide oración' : _t('calamidad').isNotEmpty ? _t('calamidad') : 'Opcional',
          abierto: tiene(['calamidad', 'peticion', 'notas']) || _oracion || _estado != 'nuevo',
          conError: _errores.containsKey('peticion'),
          hijos: [
            campo('calamidad', 'Calamidad o necesidad', lineas: 3, ayuda: 'Ej: perdieron la casa en la creciente'),
            SiNo('¿El hogar pide oración?', _oracion, (v) => setState(() {
                  _oracion = v;
                  if (!v) _errores.remove('peticion');
                })),
            if (_oracion) campo('peticion', 'Petición del hogar', lineas: 2),
            Desplegable('Seguimiento del hogar', _estado, estadosSeguimiento, (v) => setState(() => _estado = v ?? 'nuevo')),
            campo('notas', 'Notas', lineas: 2),
          ],
        ),
      ],
    );
  }
}
