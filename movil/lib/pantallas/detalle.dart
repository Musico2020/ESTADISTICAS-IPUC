import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';
import '../datos/registros.dart';
import '../datos/reglas.dart';
import '../ui/campos.dart';
import '../ui/mapa_base.dart';
import '../ui/tabla.dart';
import 'formulario_culto.dart';
import 'formulario_hogar.dart';
import 'formulario_persona.dart';
import 'formulario_reporte.dart';
import 'sesion.dart';

/// Detalle de un registro, en página completa.
class PantallaDetalle extends StatefulWidget {
  const PantallaDetalle({super.key, required this.sesion, required this.seccion, required this.id});
  final Sesion sesion;
  final SeccionRegistro seccion;
  final String id;
  @override
  State<PantallaDetalle> createState() => _PantallaDetalleState();
}

const _casos = {'enfermo': 'Enfermo', 'sordo': 'Persona sorda', 'consejeria': 'Consejería'};

String _siNo(Object? v) => v == true ? 'Sí' : 'No';
String _o(Object? v) => (v is String && v.trim().isNotEmpty) ? v : '-';
// Copia modificable: se ordena en el sitio y la lista vacía constante no lo permite.
List<Fila> _lista(Object? v) => List<Fila>.of((v as List? ?? const []).cast<Fila>());

class _PantallaDetalleState extends State<PantallaDetalle> {
  Fila? _r;
  bool _cargado = false;
  bool _error = false;
  // Descarta las respuestas de cargas anteriores: una de antes de corregir traería los datos viejos.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    try {
      final r = await widget.sesion.repo.registro(widget.seccion, widget.id);
      if (mounted && pedido == _pedido) setState(() { _r = r; _cargado = true; _error = false; });
    } catch (_) {
      if (mounted && pedido == _pedido) setState(() { _cargado = true; _error = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = configDe(widget.seccion);
    return Scaffold(
      appBar: AppBar(title: Text(c.singular)),
      body: !_cargado
          ? const Center(child: CircularProgressIndicator())
          : _error
              ? FalloCarga(alReintentar: () {
                  // Con el círculo a la vista no hay qué tocar dos veces.
                  setState(() => _cargado = false);
                  _cargar();
                })
              : _r == null
                  ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Este registro no existe o no tiene permiso para verlo.')))
                  : RefreshIndicator(
                      onRefresh: _cargar,
                      child: ListView(
                        // La última tarjeta queda por encima de los botones del celular.
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                        children: [..._encabezado(_r!), ..._contenido(_r!)],
                      ),
                    ),
    );
  }

  Future<void> _corregir(Fila r) async {
    final s = widget.sesion;
    final Widget formulario = switch (widget.seccion) {
      SeccionRegistro.cultos => FormularioCulto(sesion: s, registro: r),
      SeccionRegistro.bis => FormularioHogar(sesion: s, registro: r),
      SeccionRegistro.amigos => FormularioPersona(sesion: s, registro: r),
      SeccionRegistro.evangelismo => FormularioReporte(sesion: s, registro: r),
    };
    final corregido = await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => formulario));
    if (!mounted) return;
    // Lo que se ve ya es viejo: corregir otra vez desde ahí borraría lo recién guardado.
    if (corregido == true) setState(() => _cargado = false);
    _cargar();
  }

  List<Widget> _encabezado(Fila r) => [
        if (r['creado_por'] == widget.sesion.perfil.id) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso('Registrado por usted')),
        if (r['editable'] == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(onPressed: () => _corregir(r), icon: const Icon(Icons.edit), label: const Text('Corregir')),
          ),
      ];

  List<Widget> _contenido(Fila r) => switch (widget.seccion) {
        SeccionRegistro.cultos => _culto(r),
        SeccionRegistro.bis => _hogar(r),
        SeccionRegistro.amigos => _amigo(r),
        SeccionRegistro.evangelismo => _jornada(r),
      };

  List<Zona> _zonaDe(Fila r) => widget.sesion.zonas.where((z) => z.id == r['zona_id']).toList();

  Widget _mapa(Fila r) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MapaBase(
          zonas: _zonaDe(r),
          marcador: LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble()),
          casaMarcador: anilloDe(r['casa']),
          alto: 200,
        ),
      );

  Widget _visitas(Fila r) {
    final v = _lista(r['visitas'])..sort((a, b) => (b['fecha'] as String).compareTo(a['fecha'] as String));
    return Seccion('Visitas', icono: Icons.event_available, [
      if (v.isEmpty) const Text('Sin visitas registradas.'),
      for (final x in v) _Dato(fechaCorta(x['fecha'] as String), _o(x['notas'])),
    ]);
  }

  List<Widget> _culto(Fila r) {
    final lista = _lista(r['culto_asistentes'])..sort((a, b) => normalizar(a['nombre'] as String).compareTo(normalizar(b['nombre'] as String)));
    final total = aEntero(r['hermanos']) + aEntero(r['amigos']) + aEntero(r['ninos']);
    return [
      _mapa(r),
      Seccion('La casa', icono: Icons.home, [
        _Dato('Fecha', '${dias[aEntero(r['dia_semana'])]} ${fechaCorta(r['fecha'] as String)}'),
        _Dato('Zona', zonaDe(r)),
        _Dato('Dueño', _o(r['dueno_casa'])),
        _Dato('Dirección', r['direccion'] as String),
      ]),
      Seccion('Asistencia', icono: Icons.groups, detalle: 'Total: $total', [
        _Dato('Hermanos', '${r['hermanos']}'),
        for (final a in lista.where((a) => a['tipo'] == 'hermano')) _Dato('', a['nombre'] as String),
        _Dato('Sin nombre', '${r['hermanos_sin_nombre']}'),
        const Divider(),
        _Dato('Amigos', '${r['amigos']}'),
        for (final a in lista.where((a) => a['tipo'] == 'amigo'))
          _Dato('', a['telefono'] == null ? a['nombre'] as String : '${a['nombre']} · ${a['telefono']}'),
        _Dato('Sin nombre', '${r['amigos_sin_nombre']}'),
        const Divider(),
        _Dato('Niños', '${r['ninos']}'),
        _Dato('Ofrenda', formatoPesos(aEntero(r['ofrenda']))),
      ]),
      Seccion('Enfermos y observaciones', icono: Icons.healing, [
        _Dato('Hubo enfermos', _siNo(r['hubo_enfermos'])),
        if (r['hubo_enfermos'] == true) _Dato('Se oró por ellos', _siNo(r['se_oro_enfermos'])),
        _Dato('Observaciones', _o(r['observaciones'])),
      ]),
    ];
  }

  List<Widget> _hogar(Fila r) => [
        if (r['lat'] != null) _mapa(r),
        Seccion('El hogar', icono: Icons.family_restroom, [
          _Dato('Familia', r['familia'] as String),
          _Dato('Dirección', r['direccion'] as String),
          _Dato('Zona', zonaDe(r)),
          _Dato('Teléfono', _o(r['telefono'])),
          _Dato('Recibió la visita', _o(r['atendio'])),
          _Dato('Registrado', fechaCorta(fechaColombia(r['creado_en'] as String))),
        ]),
        Seccion('Integrantes', icono: Icons.people, [
          for (final p in _lista(r['personas']))
            _Dato(p['nombre'] as String, [if (p['edad'] != null) '${p['edad']} años', if (p['parentesco'] != null) p['parentesco']].join(' · ')),
        ]),
        Seccion('Necesidad y oración', icono: Icons.volunteer_activism, [
          _Dato('Necesidad', _o(r['calamidad'])),
          _Dato('Pide oración', r['pide_oracion'] == true ? _o(r['peticion']) : 'No'),
          _Dato('Seguimiento', estadosSeguimiento[r['estado_seguimiento']] ?? '${r['estado_seguimiento']}'),
          _Dato('Notas', _o(r['notas'])),
        ]),
        _visitas(r),
      ];

  List<Widget> _amigo(Fila r) => [
        if (r['lat'] != null) _mapa(r),
        Seccion('Datos del amigo', icono: Icons.person, [
          _Dato('Nombre', r['nombre'] as String),
          _Dato('Edad', r['edad'] == null ? '-' : '${r['edad']} años'),
          _Dato('Teléfono', _o(r['telefono'])),
          _Dato('Familia', _o(r['familia'])),
          _Dato('Dirección', _o(r['direccion'])),
          _Dato('Zona', zonaDe(r)),
          _Dato('Registrado', fechaCorta(fechaColombia(r['creado_en'] as String))),
        ]),
        Seccion('Situación', icono: Icons.favorite, [
          _Dato('Necesidad', _o(r['calamidad'])),
          _Dato('Enfermo', _siNo(r['enfermo'])),
          _Dato('Pide oración', r['pide_oracion'] == true ? _o(r['peticion']) : 'No'),
          _Dato('Se entregó a Cristo', _siNo(r['entrego_vida'])),
          _Dato('Seguimiento', estadosSeguimiento[r['estado_seguimiento']] ?? '${r['estado_seguimiento']}'),
          _Dato('Notas', _o(r['notas'])),
        ]),
        _visitas(r),
      ];

  List<Widget> _jornada(Fila r) {
    final ids = {for (final m in _lista(r['reporte_manzanas'])) m['manzana_id'] as String};
    final manzanas = widget.sesion.manzanas.where((m) => m.zonaId == r['zona_id']).toList();
    final codigos = manzanas.where((m) => ids.contains(m.id)).map((m) => m.codigo).join(', ');
    final dificultad = r['dificultad'] == 'otra' ? _o(r['dificultad_otra']) : (dificultades[r['dificultad']] ?? '-');
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MapaBase(zonas: _zonaDe(r), manzanas: manzanas, alcanzadas: ids, seleccion: ids, alto: 220),
      ),
      Seccion('La jornada', icono: Icons.campaign, [
        _Dato('Fecha', fechaCorta(r['fecha_jornada'] as String)),
        _Dato('Responsable', r['responsable_nombre'] as String),
        _Dato('Coordinador', _o(r['coordinador_nombre'])),
        _Dato('Zona', zonaDe(r)),
        _Dato('Dirección', _o(r['direccion'])),
        _Dato('Manzanas', codigos.isEmpty ? 'Sin manzanas marcadas' : codigos),
      ]),
      Seccion('Resultados', icono: Icons.insights, [
        _Dato('Hogares visitados', '${r['hogares_visitados']}'),
        _Dato('Personas contactadas', '${r['personas_contactadas']}'),
        _Dato('Aceptaron visita', '${r['personas_aceptan_visita']}'),
        _Dato('Nombres', _o(r['nombres_visita'])),
        _Dato('Resultado espiritual', _o(r['resultado_espiritual'])),
        _Dato('Niños', r['evangelismo_ninos'] == true ? '${r['ninos_alcanzados'] ?? 0}' : 'No'),
        _Dato('Receptividad', r['receptividad'] == null ? '-' : '${r['receptividad']} de 5'),
        _Dato('Dificultad', dificultad),
        _Dato('Sugerencias', _o(r['sugerencias'])),
      ]),
      Seccion('Casos especiales', icono: Icons.support, [
        if (_lista(r['casos_especiales']).isEmpty) const Text('Ninguno.'),
        for (final c in _lista(r['casos_especiales'])) _Dato(_casos[c['tipo']] ?? '${c['tipo']}', _o(c['descripcion'])),
      ]),
    ];
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta;
  final String valor;
  @override
  // Un lector de pantalla lee el dato junto con su etiqueta.
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 130, child: Text(etiqueta, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13))),
            Expanded(child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        ),
      );
}
