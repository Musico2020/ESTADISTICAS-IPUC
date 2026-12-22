import 'package:flutter/material.dart';

import '../datos/registros.dart';
import 'tema.dart';

/// Tabla de registros: encabezado fijo que ordena, fila TOTAL y ✎ en lo que se puede corregir.
/// La segunda línea de cada celda va pequeña, para caber en 360 px sin desplazarse de lado.
class TablaRegistros extends StatefulWidget {
  const TablaRegistros({
    super.key,
    required this.columnas,
    required this.filas,
    required this.totales,
    required this.alTocar,
    required this.alRecargar,
    required this.vacio,
    this.color = Colores.navy,
  });
  final List<Columna> columnas;
  final List<Fila> filas;
  final List<(String, String)> totales;
  final void Function(Fila) alTocar;
  final Future<void> Function() alRecargar;
  final String vacio;
  final Color color;

  @override
  State<TablaRegistros> createState() => _TablaRegistrosState();
}

class _TablaRegistrosState extends State<TablaRegistros> {
  // Por defecto, la fecha (primera columna) con lo más reciente primero.
  int _columna = 0;
  bool _descendente = true;

  void _ordenarPor(int i) => setState(() {
        if (i == _columna) {
          _descendente = !_descendente;
        } else {
          _columna = i;
          _descendente = i == 0 || widget.columnas[i].numero;
        }
      });

  @override
  Widget build(BuildContext context) {
    final filas = ordenar(widget.filas, widget.columnas[_columna], descendente: _descendente);
    return Column(children: [
      Material(
        color: widget.color.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            for (var i = 0; i < widget.columnas.length; i++)
              Expanded(
                flex: widget.columnas[i].ancho,
                child: InkWell(
                  onTap: () => _ordenarPor(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: widget.columnas[i].numero ? MainAxisAlignment.end : MainAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(widget.columnas[i].titulo,
                              overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        ),
                        if (i == _columna) Icon(_descendente ? Icons.arrow_downward : Icons.arrow_upward, size: 14),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 22),
          ]),
        ),
      ),
      Container(
        width: double.infinity,
        color: widget.color.withValues(alpha: 0.14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 0.5)),
          for (final (valor, etiqueta) in widget.totales)
            Text.rich(
              TextSpan(children: [TextSpan(text: valor, style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: ' $etiqueta')]),
              style: const TextStyle(fontSize: 12.5),
            ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: widget.alRecargar,
          child: filas.isEmpty
              ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(widget.vacio, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                ])
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: filas.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, n) => _fila(filas[n]),
                ),
        ),
      ),
    ]);
  }

  Widget _fila(Fila f) => InkWell(
        onTap: () => widget.alTocar(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            for (final c in widget.columnas)
              Expanded(flex: c.ancho, child: Padding(padding: const EdgeInsets.only(right: 6), child: _celda(c, c.lineas(f)))),
            SizedBox(
              width: 22,
              child: f['editable'] == true ? Icon(Icons.edit, size: 15, color: widget.color, semanticLabel: 'Se puede corregir') : null,
            ),
          ]),
        ),
      );

  Widget _celda(Columna c, List<String> lineas) => Column(
        crossAxisAlignment: c.numero ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(lineas.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          if (lineas.length > 1)
            Text(lineas[1], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      );
}

/// Aviso de carga fallida con botón para reintentar.
class FalloCarga extends StatelessWidget {
  const FalloCarga({super.key, required this.alReintentar});
  final VoidCallback alReintentar;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.wifi_off, size: 40, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            const Text('No se pudieron cargar los registros. Revise el internet.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: alReintentar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
          ]),
        ),
      );
}
