import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';
import '../datos/reglas.dart';
import '../datos/registros.dart';
import '../datos/repositorio.dart';
import '../ui/campos.dart';
import '../ui/formulario.dart';
import '../ui/mapa_base.dart';
import 'registros.dart';
import 'sesion.dart';

/// Reporte de una jornada de evangelismo: se tocan en el mapa las manzanas trabajadas.
class FormularioReporte extends StatefulWidget {
  const FormularioReporte({super.key, required this.sesion, this.registro});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
  @override
  State<FormularioReporte> createState() => _FormularioReporteState();
}

class _FormularioReporteState extends State<FormularioReporte> {
  late final _c = {
    for (final k in ['responsable', 'coordinador', 'direccion', 'hogares', 'personas', 'aceptan', 'nombres', 'resultado', 'caso', 'ninos', 'dificultad_otra', 'sugerencias'])
      k: TextEditingController(text: _inicial(k)),
  };
  late String? _zona = widget.sesion.perfil.zonaId;
  String _fecha = hoyIso();
  final _manzanas = <String>{};
  bool _enfermo = false, _sordo = false, _consejeria = false, _evangelismoNinos = false, _enviando = false;
  String? _receptividad, _dificultad;
  Map<String, String> _errores = {};

  int _vuelta = 0;

  bool get _corrigiendo => widget.registro != null;

  /// Cómo empieza cada campo en una jornada nueva. Los contadores empiezan vacíos: uno olvidado no se guarda como 0.
  String _inicial(String k) => switch (k) {
        // La cuenta compartida no es de una persona: como en la web, escribe quién fue.
        'responsable' || 'coordinador' => widget.sesion.perfil.rol == Rol.usuario ? '' : widget.sesion.perfil.nombre,
        _ => '',
      };

  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    if (r == null) return;
    String t(Object? v) => v == null ? '' : '$v';
    _c['responsable']!.text = t(r['responsable_nombre']);
    _c['coordinador']!.text = t(r['coordinador_nombre']);
    _c['direccion']!.text = t(r['direccion']);
    _c['hogares']!.text = t(r['hogares_visitados']);
    _c['personas']!.text = t(r['personas_contactadas']);
    _c['aceptan']!.text = t(r['personas_aceptan_visita']);
    _c['nombres']!.text = t(r['nombres_visita']);
    _c['resultado']!.text = t(r['resultado_espiritual']);
    _c['ninos']!.text = t(r['ninos_alcanzados']);
    _c['dificultad_otra']!.text = t(r['dificultad_otra']);
    _c['sugerencias']!.text = t(r['sugerencias']);
    _zona = r['zona_id'] as String;
    _fecha = r['fecha_jornada'] as String;
    _manzanas.addAll([for (final m in (r['reporte_manzanas'] as List? ?? const [])) m['manzana_id'] as String]);
    final casos = (r['casos_especiales'] as List? ?? const []).cast<Map<String, dynamic>>();
    final tipos = {for (final c in casos) c['tipo']};
    _enfermo = tipos.contains('enfermo');
    _sordo = tipos.contains('sordo');
    _consejeria = tipos.contains('consejeria');
    if (casos.isNotEmpty) _c['caso']!.text = t(casos.first['descripcion']);
    _evangelismoNinos = r['evangelismo_ninos'] == true;
    _receptividad = r['receptividad'] == null ? null : '${r['receptividad']}';
    _dificultad = r['dificultad'] as String?;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();
  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  void _tocarMapa(LatLng p) {
    final m = widget.sesion.manzanas.where((m) => m.zonaId == _zona && m.activa && contiene(m.area, p)).firstOrNull;
    if (m == null) return;
    setState(() {
      _manzanas.contains(m.id) ? _manzanas.remove(m.id) : _manzanas.add(m.id);
      _errores = {..._errores}..remove('manzanas');
    });
  }

  /// Lo que se puede cambiar: si difiere de como se abrió, al salir se pregunta.
  String _foto() => jsonEncode([
        _zona, _fecha, for (final c in _c.values) c.text, _manzanas.toList()..sort(), _enfermo, _sordo, _consejeria, _evangelismoNinos, _receptividad, _dificultad,
      ]);

  /// Deja el formulario listo para otra jornada con la misma fecha y zona.
  void _limpiar() {
    FocusManager.instance.primaryFocus?.unfocus();
    for (final e in _c.entries) {
      e.value.text = _inicial(e.key);
    }
    setState(() {
      _manzanas.clear();
      _enfermo = _sordo = _consejeria = _evangelismoNinos = false;
      _receptividad = _dificultad = null;
      _errores = {};
      _vuelta++;
    });
  }

  bool _validar() {
    final hayCaso = _enfermo || _sordo || _consejeria;
    final e = validarReporte(zonaId: _zona, responsable: _t('responsable'), coordinador: _t('coordinador'), fecha: _fecha,
        hogares: _t('hogares'), personas: _t('personas'), aceptan: _t('aceptan'), resultado: _t('resultado'),
        receptividad: _receptividad, dificultad: _dificultad, dificultadOtra: _t('dificultad_otra'),
        evangelismoNinos: _evangelismoNinos, ninos: _t('ninos'), hayCaso: hayCaso, descripcionCaso: _t('caso'), manzanas: _manzanas.length);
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
      await widget.sesion.repo.guardarReporte({
        'zona_id': _zona, 'responsable_nombre': _t('responsable'), 'coordinador_nombre': _t('coordinador'), 'fecha_jornada': _fecha,
        'direccion': o('direccion'), 'hogares_visitados': int.parse(_t('hogares')), 'personas_contactadas': int.parse(_t('personas')),
        'personas_aceptan_visita': int.parse(_t('aceptan')), 'nombres_visita': o('nombres'), 'resultado_espiritual': _t('resultado'),
        'evangelismo_ninos': _evangelismoNinos, 'ninos_alcanzados': _evangelismoNinos ? int.parse(_t('ninos')) : null,
        'receptividad': int.parse(_receptividad!), 'dificultad': _dificultad,
        'dificultad_otra': _dificultad == 'otra' ? _t('dificultad_otra') : null, 'sugerencias': o('sugerencias'),
      }, _manzanas.toList(), [
        for (final (marcado, tipo) in [(_enfermo, 'enfermo'), (_sordo, 'sordo'), (_consejeria, 'consejeria')])
          if (marcado) {'tipo': tipo, 'descripcion': _t('caso')},
      ], id: widget.registro?['id'] as String?);
      if (!mounted) return;
      if (otro) {
        avisar(context, 'Jornada guardada. Ya puede registrar la siguiente.');
        _limpiar();
      } else {
        avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Jornada guardada. Las manzanas ya están en verde.');
        Navigator.of(context).pop(true);
      }
    } on SinPermiso {
      if (mounted) avisar(context, _corrigiendo ? 'No tiene permiso para corregir este registro.' : 'No tiene permiso para guardar esta jornada.', error: true);
    } catch (e) {
      if (mounted) avisarFalla(context, e, nuevo: !_corrigiendo, registros: PantallaRegistros(sesion: widget.sesion, seccion: SeccionRegistro.evangelismo, periodo: Periodo.todo));
    }
    if (mounted) setState(() => _enviando = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final r = widget.registro;
    final esquema = Theme.of(context).colorScheme;
    Campo campo(String k, String etiqueta, {int lineas = 1, String? ayuda}) =>
        Campo(etiqueta, _c[k]!, lineas: lineas, ayuda: ayuda, error: _errores[k], alCambiar: () => _quitar(k));
    Contador contador(String k, String etiqueta) => Contador(etiqueta, _c[k]!, error: _errores[k], alCambiar: () => _quitar(k));
    final zona = s.misZonas.where((z) => z.id == _zona).toList();
    final nombreZona = s.nombreZona(_zona);
    final elegidas = s.manzanas.where((m) => _manzanas.contains(m.id)).map((m) => m.codigo).toList();
    final casos = [_enfermo, _sordo, _consejeria].where((c) => c).length;
    final ninos = int.tryParse(_t('ninos'));
    bool falta(List<String> k) => k.any(_errores.containsKey);
    bool tiene(List<String> k) => r != null && k.any((c) => _t(c).isNotEmpty);
    Widget mensaje(String c) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(_errores[c]!, style: TextStyle(color: esquema.error)));
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir jornada' : 'Nueva jornada',
      resumen: '${_manzanas.length} ${_manzanas.length == 1 ? 'manzana' : 'manzanas'}',
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar jornada',
      enviando: _enviando,
      vuelta: _vuelta,
      foto: _foto,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(
          texto: '${textoFecha(_fecha)}, ${nombreZona.isEmpty ? 'elija la zona' : nombreZona.replaceAll(' ', '\u00a0')}',
          abierta: _zona == null,
          conError: falta(['fecha', 'zona']),
          hijos: [
            SelectorFecha(etiqueta: 'Fecha de la jornada', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
            SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona && !_corrigiendo, error: _errores['zona'],
                alCambiar: (z) {
                  if (z == _zona) return;
                  setState(() { _zona = z; _manzanas.clear(); _errores.remove('zona'); });
                }),
          ],
        ),
        Seccion('Manzanas trabajadas', detalle: 'Toque en el mapa las manzanas evangelizadas. Acerque con dos dedos.', [
          PuntoError(
            _errores['manzanas'],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (zona.isEmpty)
                const Text('Primero elija la zona, arriba en «Cambiar».')
              else
                // La clave encuadra de nuevo al cambiar de zona. Un dedo sobre el mapa sigue desplazando la pantalla.
                MapaBase(key: ValueKey(_zona), zonas: zona, manzanas: s.manzanas.where((m) => m.zonaId == _zona).toList(), seleccion: _manzanas, alTocar: _tocarMapa, alto: 300, arrastrar: false),
              if (elegidas.isNotEmpty) Aviso('${elegidas.length == 1 ? 'Elegida' : 'Elegidas'}: ${elegidas.join(', ')}'),
              if (_errores['manzanas'] != null) mensaje('manzanas'),
            ]),
          ),
        ]),
        Seccion('Resultado', [
          contador('hogares', 'Hogares visitados'),
          contador('personas', 'Personas contactadas'),
          contador('aceptan', 'Aceptaron otra visita'),
          const SizedBox(height: 10),
          campo('resultado', 'Resultado espiritual', lineas: 3),
          PuntoError(
            _errores['receptividad'],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Etiqueta('Receptividad del sector (1 baja, 5 alta)'),
              Row(children: [
                for (var n = 1; n <= 5; n++) ...[
                  if (n > 1) const SizedBox(width: 8),
                  Expanded(
                    child: MergeSemantics(
                      child: Semantics(
                        selected: _receptividad == '$n',
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: _receptividad == '$n' ? esquema.primary : null,
                            foregroundColor: _receptividad == '$n' ? esquema.onPrimary : null,
                          ),
                          onPressed: () => setState(() { _receptividad = '$n'; _errores.remove('receptividad'); }),
                          child: Text('$n', style: const TextStyle(fontSize: 18)),
                        ),
                      ),
                    ),
                  ),
                ],
              ]),
              if (_errores['receptividad'] != null) mensaje('receptividad'),
            ]),
          ),
          const SizedBox(height: 14),
          Desplegable('Dificultades', _dificultad, dificultades, (v) => setState(() { _dificultad = v; _errores..remove('dificultad')..remove('dificultad_otra'); }), error: _errores['dificultad']),
          if (_dificultad == 'otra') campo('dificultad_otra', 'Describa la dificultad'),
        ]),
        Plegable(
          titulo: 'Responsable y coordinador',
          resumen: _t('responsable').isEmpty ? 'Falta' : _t('responsable'),
          abierto: _t('responsable').isEmpty || _t('coordinador').isEmpty,
          conError: falta(['responsable', 'coordinador']),
          hijos: [campo('responsable', 'Nombre del responsable'), campo('coordinador', 'Nombre del coordinador de zona')],
        ),
        Plegable(
          titulo: 'Visitas y dirección',
          resumen: _t('nombres').isNotEmpty ? _t('nombres') : _t('direccion').isNotEmpty ? _t('direccion') : 'Opcional',
          abierto: tiene(['nombres', 'direccion']),
          hijos: [campo('nombres', 'Nombres de quienes aceptaron visita', lineas: 2), campo('direccion', 'Dirección o referencia')],
        ),
        Plegable(
          titulo: 'Casos especiales',
          resumen: casos == 0 ? 'Opcional' : '$casos ${casos == 1 ? 'marcado' : 'marcados'}',
          abierto: casos > 0,
          conError: falta(['caso']),
          hijos: [
            Casilla('Persona enferma que requiere visita', _enfermo, (v) => setState(() => _enfermo = v)),
            Casilla('Persona sorda', _sordo, (v) => setState(() => _sordo = v)),
            Casilla('Consejería o visitación especial', _consejeria, (v) => setState(() => _consejeria = v)),
            if (casos > 0) campo('caso', 'Describa brevemente el caso', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Evangelismo a niños',
          resumen: !_evangelismoNinos ? 'Opcional' : ninos == null ? 'Falta' : '$ninos ${ninos == 1 ? 'niño' : 'niños'}',
          abierto: _evangelismoNinos,
          conError: falta(['ninos']),
          hijos: [
            Casilla('Se realizó evangelismo a niños', _evangelismoNinos, (v) => setState(() { _evangelismoNinos = v; _errores.remove('ninos'); })),
            if (_evangelismoNinos) contador('ninos', 'Niños alcanzados (aproximado)'),
          ],
        ),
        Plegable(
          titulo: 'Sugerencias',
          resumen: _t('sugerencias').isEmpty ? 'Opcional' : _t('sugerencias'),
          abierto: tiene(['sugerencias']),
          hijos: [campo('sugerencias', 'Sugerencias', lineas: 2)],
        ),
      ],
    );
  }
}
