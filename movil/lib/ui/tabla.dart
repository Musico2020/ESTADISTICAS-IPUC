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
  });
  final List<Columna> columnas;
  final List<Fila> filas;
  final List<(String, String)> totales;
  final void Function(Fila) alTocar;
  final Future<void> Function() alRecargar;
  final String vacio;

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
    final esquema = Theme.of(context).colorScheme;
    return Column(children: [
      Material(
        color: esquema.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            for (var i = 0; i < widget.columnas.length; i++)
              _columnaDe(widget.columnas[i], Padding(padding: const EdgeInsets.only(right: 4), child: _encabezado(i, esquema))),
            const SizedBox(width: 22),
          ]),
        ),
      ),
      Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: esquema.secondaryContainer,
          border: Border(top: BorderSide(color: esquema.outlineVariant), bottom: BorderSide(color: esquema.outlineVariant)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          for (final (valor, etiqueta) in widget.totales)
            Text.rich(
              TextSpan(children: [TextSpan(text: valor, style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: ' $etiqueta')]),
              style: const TextStyle(fontSize: 12.5),
            ),
        ]),
      ),
      Expanded(
        child: ColoredBox(
          color: esquema.surface,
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
      ),
    ]);
  }

  bool _angosta(Columna c) => c.fecha || c.numero || c.ancho < 5;

  Widget _columnaDe(Columna c, Widget hijo) {
    if (!c.fecha) return Expanded(flex: c.ancho, child: hijo);
    // El factor se toma de una letra real: con la letra grande de Android los números grandes casi no crecen.
    return SizedBox(width: MediaQuery.textScalerOf(context).scale(13.5) / 13.5 * 64, child: hijo);
  }

  // El lector de pantalla oye el título, que es un botón y, en la columna que ordena, el sentido.
  Widget _encabezado(int i, ColorScheme esquema) {
    final c = widget.columnas[i];
    final ordena = i == _columna;
    // El título de una columna ancha se parte en la barra («Dueño /» y «dirección»).
    final titulo = Text(_angosta(c) ? c.titulo : c.titulo.replaceFirst(' / ', ' /\n'),
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: ordena ? esquema.primary : esquema.onSurfaceVariant));
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: ordena,
        child: InkWell(
          onTap: () => _ordenarPor(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Si el título y la flecha no caben juntos, la flecha baja.
              Wrap(
                alignment: c.numero ? WrapAlignment.end : WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _entero(c.numero, titulo),
                  if (ordena)
                    Icon(_descendente ? Icons.arrow_downward : Icons.arrow_upward,
                        size: 14, color: esquema.primary, semanticLabel: _descendente ? 'de mayor a menor' : 'de menor a mayor'),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Un título, una fecha o un monto que no cabe se achica: cortado no se entiende.
  Widget _entero(bool derecha, Widget texto) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: derecha ? Alignment.centerRight : Alignment.centerLeft, child: texto);

  Widget _fila(Fila f) => InkWell(
        onTap: () => widget.alTocar(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            for (final c in widget.columnas)
              _columnaDe(c, Padding(padding: const EdgeInsets.only(right: 4), child: _celda(c, c.lineas(f)))),
            SizedBox(
              width: 22,
              child: f['editable'] == true ? Icon(Icons.edit, size: 15, color: Theme.of(context).colorScheme.primary, semanticLabel: 'Se puede corregir') : null,
            ),
          ]),
        ),
      );

  Widget _celda(Columna c, List<String> lineas) {
    // En las columnas anchas (nombres y direcciones) el texto sigue en otro renglón o termina en «…».
    // En las angostas se ve entero: las palabras no se parten y, si no caben, se achican.
    Widget texto(String t, TextStyle estilo) => _angosta(c)
        ? _entero(c.numero, Text(c.numero ? t : _porPalabras(t), style: estilo))
        : Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: estilo);
    final situaciones = [if (c.situacion) for (final s in lineas.first.split(' ')) if (_situaciones[s] != null) _situaciones[s]!];
    // La situación del amigo se ve con íconos: hay celulares sin letra para esos símbolos.
    if (situaciones.isNotEmpty) {
      final primario = Theme.of(context).colorScheme.primary;
      return Wrap(spacing: 3, children: [
        for (final (icono, nombre, color) in situaciones) Icon(icono, size: 17, color: color ?? primario, semanticLabel: nombre),
      ]);
    }
    return Column(
      crossAxisAlignment: c.numero ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        texto(lineas.first, const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        if (lineas.length > 1) texto(lineas[1], TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

// Los símbolos de [situacion], cada uno con su ícono, su nombre y su color (null: el principal).
const _situaciones = <String, (IconData, String, Color?)>{
  '✝': (Icons.favorite, 'Se entregó a Cristo', Colores.amigos),
  '🙏': (Icons.volunteer_activism, 'Pide oración', null),
  '✚': (Icons.healing, 'Enfermo', Colores.casos),
};

// «En seguimiento» va en dos renglones: antes de la última palabra. Los textos cortos y los íconos quedan igual.
String _porPalabras(String t) => t.length > 9 && t.contains(RegExp('[a-z]')) ? t.replaceFirst(RegExp(r' (?=[^ ]*$)'), '\n') : t;

/// Aviso de carga fallida con botón para reintentar.
class FalloCarga extends StatelessWidget {
  const FalloCarga({super.key, required this.alReintentar, this.alVolver});
  final VoidCallback alReintentar;
  /// Con él se ofrece además volver al ingreso.
  final VoidCallback? alVolver;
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
            if (alVolver != null) TextButton(onPressed: alVolver, child: const Text('Volver al ingreso')),
          ]),
        ),
      );
}
