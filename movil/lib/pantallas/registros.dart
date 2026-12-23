import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../datos/registros.dart';
import '../ui/tabla.dart';
import '../ui/tema.dart';
import 'detalle.dart';
import 'sesion.dart';

/// Lo que ya se cargó, por sección, en tablas con filtros. Se actualiza en tiempo real.
class PantallaRegistros extends StatefulWidget {
  const PantallaRegistros({super.key, required this.sesion, this.seccion = SeccionRegistro.cultos, this.vuelta = 0, this.periodo = Periodo.anio});
  final Sesion sesion;
  /// La que se ve al abrir.
  final SeccionRegistro seccion;
  /// Al cambiar se vuelve a cargar, con la misma sección, búsqueda y filtros.
  final int vuelta;
  /// El que está elegido al abrir.
  final Periodo periodo;
  @override
  State<PantallaRegistros> createState() => _PantallaRegistrosState();
}

const sinCoincidencias = 'Ningún registro coincide con la búsqueda.';

const _periodos = {Periodo.mes: 'Este mes', Periodo.anio: 'Este año', Periodo.todo: 'Todo', Periodo.rango: 'Rango...'};

class _PantallaRegistrosState extends State<PantallaRegistros> {
  late var _seccion = widget.seccion;
  late var _periodo = widget.periodo;
  String? _desde, _hasta, _zona;
  final _buscar = TextEditingController();
  List<Fila>? _filas;
  bool _error = false;
  RealtimeChannel? _canal;
  Timer? _espera;
  // Descarta las respuestas de pedidos viejos (cambio de sección o de filtros a mitad de carga).
  int _pedido = 0;

  ConfigSeccion get _config => configDe(_seccion);

  @override
  void initState() {
    super.initState();
    _escuchar();
    _cargar();
  }

  @override
  void didUpdateWidget(PantallaRegistros anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.vuelta != widget.vuelta) _cargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    if (_canal != null) widget.sesion.repo.dejarDeEscuchar(_canal!);
    _buscar.dispose();
    super.dispose();
  }

  void _escuchar() {
    if (_canal != null) widget.sesion.repo.dejarDeEscuchar(_canal!);
    _canal = widget.sesion.repo.escuchar(_config.tabla, (_) {
      // Recarga un segundo después del último cambio recibido.
      _espera?.cancel();
      _espera = Timer(const Duration(seconds: 1), _cargar);
    });
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final r = rangoDe(_periodo, hoyColombia(), desde: _desde, hasta: _hasta);
    try {
      final filas = await widget.sesion.repo.registros(_config, desde: r.desde, hasta: r.hasta, zona: _zona);
      if (mounted && pedido == _pedido) setState(() { _filas = filas; _error = false; });
    } catch (_) {
      if (!mounted || pedido != _pedido) return;
      // Si ya hay una tabla (recarga en tiempo real o al deslizar), se conserva y solo se avisa.
      if (_filas != null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudieron cargar los registros. Revise el internet.')));
      } else {
        setState(() => _error = true);
      }
    }
  }

  void _cambiarSeccion(SeccionRegistro s) {
    if (s == _seccion) return;
    setState(() { _seccion = s; _filas = null; _error = false; });
    _escuchar();
    _cargar();
  }

  void _recargarConFiltros() {
    setState(() { _filas = null; _error = false; });
    _cargar();
  }

  Future<void> _elegirPeriodo(Periodo p) async {
    if (p == Periodo.rango) {
      final hoy = hoyColombia();
      final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(hoy.year, hoy.month, hoy.day));
      if (!mounted) return;
      if (r == null) return;
      String iso(DateTime d) => d.toIso8601String().substring(0, 10);
      _desde = iso(r.start);
      _hasta = iso(r.end);
    }
    _periodo = p;
    _recargarConFiltros();
  }

  Future<void> _abrir(Fila fila) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PantallaDetalle(sesion: widget.sesion, seccion: _seccion, id: fila['id'] as String)));
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion, c = _config;
    final filas = _filas == null ? null : buscar(_filas!, _buscar.text, c.textoBusqueda);
    final textoPeriodo = _periodo == Periodo.rango && _desde != null ? '${fechaCorta(_desde!)} – ${fechaCorta(_hasta!)}' : _periodos[_periodo]!;
    return Scaffold(
      appBar: AppBar(title: const Text('Registros')),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: [
            for (final x in SeccionRegistro.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  // La elegida cambia el punto de color por el visto bueno: encima del punto no se distinguía.
                  avatar: x == _seccion ? null : CircleAvatar(backgroundColor: colorSeccion(x), radius: 6),
                  label: Text(configDe(x).titulo),
                  selected: x == _seccion,
                  selectedColor: Theme.of(context).colorScheme.secondaryContainer,
                  onSelected: (_) => _cambiarSeccion(x),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(children: [
            TextField(
              controller: _buscar,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search),
                // BIS es una sigla: va en mayúsculas.
                hintText: 'Buscar en ${_seccion == SeccionRegistro.bis ? c.titulo : c.titulo.toLowerCase()}',
                suffixIcon: _buscar.text.isEmpty
                    ? null
                    : IconButton(tooltip: 'Borrar', icon: const Icon(Icons.clear), onPressed: () => setState(_buscar.clear)),
              ),
            ),
            const SizedBox(height: 6),
            // Con un rango de fechas o letra grande no caben en una línea: la zona baja a la siguiente.
            SizedBox(
              width: double.infinity,
              child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.date_range, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  DropdownButton<Periodo>(
                    value: _periodo,
                    underline: const SizedBox(),
                    selectedItemBuilder: (_) => [for (final _ in Periodo.values) Center(child: Text(textoPeriodo))],
                    items: [for (final p in Periodo.values) DropdownMenuItem(value: p, child: Text(_periodos[p]!))],
                    onChanged: (p) { if (p != null) _elegirPeriodo(p); },
                  ),
                ]),
                if (s.eligeZona)
                  DropdownButton<String?>(
                    value: _zona,
                    underline: const SizedBox(),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todas las zonas')),
                      for (final z in s.misZonas) DropdownMenuItem(value: z.id, child: Text(z.nombre)),
                    ],
                    onChanged: (z) { _zona = z; _recargarConFiltros(); },
                  ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: _error
              ? FalloCarga(alReintentar: _recargarConFiltros)
              : filas == null
                  ? const Center(child: CircularProgressIndicator())
                  : TablaRegistros(
                      key: ValueKey(_seccion),
                      columnas: c.columnas,
                      filas: filas,
                      totales: c.totales(filas),
                      // Con búsqueda o zona elegida, que no salga nada no quiere decir que el período esté vacío.
                      vacio: _buscar.text.trim().isNotEmpty
                          ? sinCoincidencias
                          : _zona == null
                              ? c.vacio
                              : c.vacio.replaceFirst('en este período', 'en esta zona en este período'),
                      alTocar: _abrir,
                      alRecargar: _cargar,
                    ),
        ),
      ]),
    );
  }
}
