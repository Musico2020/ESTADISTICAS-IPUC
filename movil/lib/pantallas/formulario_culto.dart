import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/reglas.dart';
import '../datos/repositorio.dart';
import '../ui/campos.dart';
import '../ui/mapa_casa.dart';
import '../ui/pasos.dart';
import '../ui/tema.dart';
import 'sesion.dart';

/// Culto en casa. Con [registro] (la fila del detalle, con sus asistentes) corrige ese culto.
class FormularioCulto extends StatefulWidget {
  const FormularioCulto({super.key, required this.sesion, this.registro});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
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
  String? _aviso;
  Map<String, String> _errores = {};

  bool get _corrigiendo => widget.registro != null;

  @override
  void initState() {
    super.initState();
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
  }

  @override
  void dispose() {
    _focoDireccion.dispose();
    for (final c in [_direccion, _dueno, _hermanos, _amigos, _ninos, _ofrenda, _observaciones]) {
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

  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  void _cambiarZona(String? z) {
    if (z == _zona) return;
    setState(() { _zona = z; _errores.remove('zona'); });
    _cargarConocidos();
  }

  void _ubicar(LatLng p, int? precision) {
    final s = widget.sesion;
    final zona = zonaDePunto(s.misZonas, p);
    if (s.eligeZona && zona != null) _cambiarZona(zona.id);
    setState(() {
      _ubicacion = p;
      _precision = precision;
      _aviso = zona?.id == _zona ? null : 'La ubicación queda fuera de ${s.nombreZona(_zona).isEmpty ? 'sus zonas' : s.nombreZona(_zona)}. Verifique el punto antes de guardar.';
      _errores = {..._errores}..remove('ubicacion');
    });
  }

  Future<void> _usarGps() async {
    setState(() => _gps = true);
    final (punto, precision, error) = await ubicacionActual();
    if (!mounted) return;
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

  void _quitarAsistente(Asistente a) => setState(() {
        _asistentes.remove(a);
        // Los errores de teléfono se numeran por posición: se recalculan al seguir.
        _errores.removeWhere((k, _) => claveAsistente.hasMatch(k));
      });

  Map<String, String> _validar([Set<String>? campos]) {
    final e = validarCulto(zonaId: _zona, fecha: _fecha, direccion: _direccion.text, ubicacion: _ubicacion,
        hermanosSinNombre: _hermanos.text, amigosSinNombre: _amigos.text, ninos: _ninos.text, ofrenda: _ofrenda.text, asistentes: _asistentes);
    // Solo se marcan los errores del paso que se está revisando.
    setState(() => _errores = campos == null ? e : {for (final k in e.keys) if (campos.contains(k)) k: e[k]!});
    return e;
  }

  Future<void> _guardar() async {
    if (_validar().isNotEmpty) {
      avisar(context, 'Revise los campos marcados', error: true);
      return;
    }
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
      avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Culto guardado. Ya aparece en el mapa.');
      Navigator.of(context).pop(true);
    } on SinPermiso {
      if (mounted) avisar(context, 'No tiene permiso para corregir este registro.', error: true);
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo guardar. Revise el internet; lo escrito no se ha perdido.', error: true);
    }
    if (mounted) setState(() => _enviando = false);
  }

  ({int hermanos, int amigos}) get _totales => totalesCulto(_asistentes, _hermanos.text, _amigos.text);
  int get _total => _totales.hermanos + _totales.amigos + (int.tryParse(_ninos.text.trim()) ?? 0);

  Widget _filaAsistente(Asistente a) {
    final n = _asistentes.indexOf(a);
    return Padding(
      key: ObjectKey(a),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(top: 12), child: Icon(Icons.person, size: 18)),
        const SizedBox(width: 8),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(a.nombre, style: const TextStyle(fontWeight: FontWeight.w600)))),
        if (a.tipo == 'amigo')
          SizedBox(
            width: 150,
            child: TextFormField(
              initialValue: a.telefono,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: 'Teléfono (opcional)', isDense: true, errorText: _errores['a$n.telefono'], errorMaxLines: 2),
              onChanged: (v) { a.telefono = v; if (_errores.containsKey('a$n.telefono')) _quitar('a$n.telefono'); },
            ),
          ),
        IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close), onPressed: () => _quitarAsistente(a)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final hermanos = _asistentes.where((a) => a.tipo == 'hermano').toList();
    final amigos = _asistentes.where((a) => a.tipo == 'amigo').toList();
    return ConSeccion(
      Colores.cultos,
      FormularioPorPasos(
        titulo: _corrigiendo ? 'Corregir culto' : 'Culto en casa',
        textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar culto',
        enviando: _enviando,
        validar: _validar,
        guardar: _guardar,
        pasos: [
          Paso('La casa', campos: const {'fecha', 'zona', 'direccion', 'ubicacion'}, () => [
                Seccion('¿Dónde fue el culto?', icono: Icons.home, [
                  SelectorFecha(etiqueta: 'Fecha del culto', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
                  SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: _cambiarZona),
                  Campo('Nombre del dueño de la casa (opcional)', _dueno, icono: Icons.person, ayuda: 'Ej: Hna. Rosa Pérez'),
                  Campo('Dirección de la casa', _direccion, icono: Icons.place, foco: _focoDireccion, error: _errores['direccion'],
                      ayuda: 'Ej: Calle 18B # 19-30', alCambiar: () => _quitar('direccion')),
                  BotonDireccion(direccion: _direccion, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion,
                      alUbicar: (p) => _ubicar(p, null)),
                  BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, error: _errores['ubicacion']),
                  MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) => _ubicar(p, null)),
                  if (_aviso != null) Aviso(_aviso!, bien: false),
                ]),
              ]),
          Paso('Asistencia · $_total', campos: {'hermanos', 'amigos', 'ninos', 'ofrenda', for (var n = 0; n < _asistentes.length; n++) 'a$n.telefono'}, () => [
                if (_ubicacion != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso('Casa ubicada · ${_direccion.text.trim()}')),
                Seccion('Hermanos', icono: Icons.people, detalle: 'Con nombre: ${hermanos.length} · Total: ${_totales.hermanos}', [
                  _NuevoNombre(etiqueta: 'Nombre del hermano', conocidos: _conocidos.hermanos, excluir: [for (final a in hermanos) a.nombre],
                      alAgregar: (nombre, _) => _agregar('hermano', nombre, '')),
                  for (final a in hermanos) _filaAsistente(a),
                  Contador('Hermanos sin nombre', _hermanos, error: _errores['hermanos'], alCambiar: () { _quitar('hermanos'); setState(() {}); }),
                ]),
                Seccion('Amigos', icono: Icons.emoji_people, detalle: 'Con nombre: ${amigos.length} · Total: ${_totales.amigos}', [
                  _NuevoNombre(etiqueta: 'Nombre del amigo', conocidos: _conocidos.amigos, excluir: [for (final a in amigos) a.nombre],
                      alAgregar: (nombre, telefono) => _agregar('amigo', nombre, telefono)),
                  for (final a in amigos) _filaAsistente(a),
                  Contador('Amigos sin nombre', _amigos, error: _errores['amigos'], alCambiar: () { _quitar('amigos'); setState(() {}); }),
                ]),
                Seccion('Niños y ofrenda', icono: Icons.child_care, [
                  Contador('Niños', _ninos, error: _errores['ninos'], alCambiar: () { _quitar('ninos'); setState(() {}); }),
                  Campo('Ofrenda (pesos)', _ofrenda, numero: true, icono: Icons.payments, ayuda: 'Ej: 50000', error: _errores['ofrenda'], alCambiar: () => _quitar('ofrenda')),
                ]),
              ]),
          Paso('Enfermos', () => [
                Seccion('Enfermos y observaciones', icono: Icons.healing, [
                  SiNo('¿Hubo personas enfermas?', _enfermos, (v) => setState(() { _enfermos = v; if (!v) _seOro = false; })),
                  if (_enfermos) SiNo('¿Se oró por ellas?', _seOro, (v) => setState(() => _seOro = v)),
                  Campo('Observaciones (opcional)', _observaciones, lineas: 3),
                ]),
                Resumen([
                  ('Dueño', _dueno.text.trim().isEmpty ? '-' : _dueno.text.trim()),
                  ('Personas', '$_total'),
                  ('Ofrenda', formatoPesos(pesos(_ofrenda.text) ?? 0)),
                  ('Zona', s.nombreZona(_zona)),
                ]),
              ]),
        ],
      ),
    );
  }
}

/// Campo para escribir un nombre, con sugerencias de los ya usados en la zona y botón + para agregarlo.
class _NuevoNombre extends StatefulWidget {
  const _NuevoNombre({required this.etiqueta, required this.conocidos, required this.excluir, required this.alAgregar});
  final String etiqueta;
  final List<Sugerencia> conocidos;
  final List<String> excluir;
  final void Function(String nombre, String telefono) alAgregar;
  @override
  State<_NuevoNombre> createState() => _NuevoNombreState();
}

class _NuevoNombreState extends State<_NuevoNombre> {
  TextEditingController? _campo;

  void _agregar(String nombre, [String? telefono]) {
    if (nombre.trim().isEmpty) return;
    widget.alAgregar(nombre.trim(), telefono ?? '');
    // Autocomplete escribe la opción elegida en el campo después de avisar: se limpia en el cuadro siguiente.
    WidgetsBinding.instance.addPostFrameCallback((_) => _campo?.clear());
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Autocomplete<Sugerencia>(
          displayStringForOption: (s) => s.nombre,
          optionsBuilder: (v) => sugerir(widget.conocidos, v.text, excluir: widget.excluir),
          onSelected: (s) => _agregar(s.nombre, s.telefono),
          fieldViewBuilder: (context, campo, foco, _) {
            _campo = campo;
            return TextField(
              controller: campo,
              focusNode: foco,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.etiqueta,
                prefixIcon: const Icon(Icons.person_add_alt),
                suffixIcon: IconButton(tooltip: 'Agregar', icon: const Icon(Icons.add_circle), onPressed: () => _agregar(campo.text)),
              ),
              onSubmitted: _agregar,
            );
          },
        ),
      );
}
