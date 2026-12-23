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

/// Ficha de un amigo alcanzado en un culto o en evangelismo.
class FormularioPersona extends StatefulWidget {
  const FormularioPersona({super.key, required this.sesion, this.registro, this.gps = ubicacionActual});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
  /// Cómo pedir la ubicación; las pruebas la reemplazan.
  final Future<(LatLng?, int?, String?)> Function() gps;
  @override
  State<FormularioPersona> createState() => _FormularioPersonaState();
}

class _FormularioPersonaState extends State<FormularioPersona> {
  final _c = {for (final k in ['nombre', 'edad', 'telefono', 'familia', 'direccion', 'calamidad', 'peticion', 'notas']) k: TextEditingController()};
  late String? _zona = widget.sesion.perfil.zonaId;
  final _focoDireccion = FocusNode();
  LatLng? _ubicacion;
  // Solo para mostrarla: la ficha no guarda la precisión.
  int? _precision;
  /// El último punto cambió la zona, y la persona no la ha elegido después.
  bool _zonaPorPunto = false;
  bool _enfermo = false;
  bool _oracion = false;
  bool _entrego = false;
  String _estado = 'nuevo';
  bool _gps = false;
  bool _enviando = false;
  Map<String, String> _errores = {};
  int _vuelta = 0;
  // Sube cuando la persona cambia de punto o zona: lo que responda tarde (GPS o dirección) se descarta.
  final _vigencia = ValueNotifier(0);

  bool get _corrigiendo => widget.registro != null;

  @override
  void initState() {
    super.initState();
    _vigencia.addListener(_soltarGps);
    final r = widget.registro;
    if (r == null) return;
    for (final k in ['nombre', 'telefono', 'familia', 'direccion', 'calamidad', 'peticion', 'notas']) {
      _c[k]!.text = (r[k] as String?) ?? '';
    }
    _c['edad']!.text = r['edad'] == null ? '' : '${r['edad']}';
    _zona = r['zona_id'] as String;
    if (r['lat'] != null) _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
    _enfermo = r['enfermo'] == true;
    _oracion = r['pide_oracion'] == true;
    _entrego = r['entrego_vida'] == true;
    _estado = r['estado_seguimiento'] as String;
  }

  @override
  void dispose() {
    _vigencia.dispose();
    _focoDireccion.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();
  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  /// Lo que se puede cambiar: si difiere de como se abrió, al salir se pregunta.
  String _foto() => jsonEncode([_zona, for (final c in _c.values) c.text, _ubicacion?.latitude, _ubicacion?.longitude, _enfermo, _oracion, _entrego, _estado]);

  /// Deja el formulario listo para otra ficha de la misma zona.
  void _limpiar() {
    _vigencia.value++;
    FocusManager.instance.primaryFocus?.unfocus();
    for (final c in _c.values) {
      c.clear();
    }
    setState(() {
      _ubicacion = null;
      _precision = null;
      _enfermo = _oracion = _entrego = _zonaPorPunto = false;
      _estado = 'nuevo';
      _errores = {};
      _vuelta++;
    });
  }

  void _ubicar(LatLng p, [int? precision]) {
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
    final e = validarPersona(zonaId: _zona, nombre: _t('nombre'), edad: _t('edad'), telefono: _t('telefono'), pideOracion: _oracion, peticion: _t('peticion'));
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
      final fila = {
        'zona_id': _zona, 'nombre': _t('nombre'),
        'edad': _t('edad').isEmpty ? null : int.parse(_t('edad')), 'telefono': o('telefono'), 'direccion': o('direccion'),
        'lat': _ubicacion?.latitude, 'lon': _ubicacion?.longitude, 'familia': o('familia'),
        'calamidad': o('calamidad'), 'enfermo': _enfermo, 'pide_oracion': _oracion, 'peticion': _oracion ? o('peticion') : null,
        'entrego_vida': _entrego, 'estado_seguimiento': _estado, 'notas': o('notas'),
      };
      if (_corrigiendo) {
        await widget.sesion.repo.corregirPersona(widget.registro!['id'] as String, fila);
      } else {
        await widget.sesion.repo.guardarPersona({'tipo': 'amigo', ...fila});
      }
      if (!mounted) return;
      if (otro) {
        avisar(context, 'Ficha guardada. Ya puede registrar la siguiente.');
        _limpiar();
      } else {
        avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Ficha del amigo guardada.');
        Navigator.of(context).pop(true);
      }
    } on SinPermiso {
      if (mounted) avisar(context, _corrigiendo ? 'No tiene permiso para corregir este registro.' : 'No tiene permiso para guardar esta ficha.', error: true);
    } catch (e) {
      if (mounted) avisarFalla(context, e, nuevo: !_corrigiendo, registros: PantallaRegistros(sesion: widget.sesion, seccion: SeccionRegistro.amigos, periodo: Periodo.todo));
    }
    if (mounted) setState(() => _enviando = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final r = widget.registro;
    final zona = s.nombreZona(_zona);
    Campo campo(String k, String etiqueta, {bool numero = false, int lineas = 1, String? ayuda, TextInputType? teclado, FocusNode? foco}) =>
        Campo(etiqueta, _c[k]!, numero: numero, lineas: lineas, ayuda: ayuda, teclado: teclado, foco: foco, error: _errores[k], alCambiar: () => _quitar(k));
    bool tiene(List<String> k) => r != null && k.any((c) => _t(c).isNotEmpty);
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir amigo' : 'Nuevo amigo',
      resumen: _t('nombre').isEmpty ? 'Ficha del amigo' : _t('nombre'),
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar amigo',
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
        Seccion('Datos del amigo', [
          campo('nombre', 'Nombre completo'),
          campo('edad', 'Edad (opcional)', numero: true),
          campo('telefono', 'Teléfono (opcional)', teclado: TextInputType.phone, ayuda: 'Ej: 300 123 4567'),
        ]),
        Plegable(
          titulo: 'Dirección y familia',
          resumen: _t('direccion').isEmpty ? 'Opcional' : _t('direccion'),
          abierto: tiene(['direccion', 'familia']) || (r != null && _ubicacion != null),
          hijos: [
            campo('direccion', 'Dirección', ayuda: 'Ej: Calle 17 # 20-15', foco: _focoDireccion),
            BotonDireccion(direccion: _c['direccion']!, buscar: s.repo.ubicarDireccion, punto: _ubicacion, foco: _focoDireccion, vigencia: _vigencia, alUbicar: _ubicar),
            BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, opcional: true),
            MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) { _vigencia.value++; _ubicar(p); }, alto: 200),
            if (_zonaPorPunto) Aviso(avisoCambioZona(zona), bien: false),
            const SizedBox(height: 14),
            campo('familia', 'Familia', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Necesidades y oración',
          resumen: _oracion ? 'Pide oración' : _enfermo ? 'Enfermo' : 'Opcional',
          abierto: tiene(['calamidad', 'peticion']) || _enfermo || _oracion,
          conError: _errores.containsKey('peticion'),
          hijos: [
            campo('calamidad', 'Necesidad', lineas: 2),
            SiNo('¿Está enfermo?', _enfermo, (v) => setState(() => _enfermo = v)),
            SiNo('¿Pide oración?', _oracion, (v) => setState(() {
              _oracion = v;
              if (!v) _errores.remove('peticion');
            })),
            if (_oracion) campo('peticion', 'Petición de oración', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Seguimiento',
          resumen: _entrego ? 'Se entregó' : estadosSeguimiento[_estado] ?? 'Opcional',
          abierto: tiene(['notas']) || _entrego || _estado != 'nuevo',
          hijos: [
            SiNo('¿Se entregó a Cristo?', _entrego, (v) => setState(() => _entrego = v)),
            Desplegable('Estado del seguimiento', _estado, estadosSeguimiento, (v) => setState(() => _estado = v ?? 'nuevo')),
            campo('notas', 'Notas', lineas: 2),
          ],
        ),
      ],
    );
  }
}
