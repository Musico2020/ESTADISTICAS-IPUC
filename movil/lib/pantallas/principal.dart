import 'package:flutter/material.dart';

import '../ui/tema.dart';
import 'inicio.dart';
import 'mapa_zona.dart';
import 'ninos.dart';
import 'registrar.dart';
import 'registros.dart';
import 'sesion.dart';

/// Pantalla principal: Inicio, Mapa, Registros y BIS niños, con el botón Registrar en el centro.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _actual = 0;
  // Al volver de registrar, el inicio se crea de nuevo para actualizar sus números.
  int _vuelta = 0;
  // Los niños también, y además cuando se registró desde las tarjetas del inicio.
  int _vueltaNinos = 0;
  // Registros se actualiza solo, menos lo que pasó sin señal. Ahí se mira si un guardado sin respuesta quedó:
  // se vuelve a cargar al volver de registrar y cada vez que se entra.
  int _vueltaRegistros = 0;
  // Mapa, Registros y niños se crean al visitarlos la primera vez, para no cargar todo al entrar.
  final _visitadas = <int>{0};

  Future<void> _registrar() async {
    final abrio = await abrirRegistrar(context, widget.sesion);
    if (abrio && mounted) setState(() { _vuelta++; _vueltaNinos++; _vueltaRegistros++; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _actual, children: [
          PantallaInicio(key: ValueKey(_vuelta), sesion: widget.sesion, alRegistrar: () => setState(() => _vueltaNinos++)),
          _visitadas.contains(1) ? PantallaMapa(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(2) ? PantallaRegistros(sesion: widget.sesion, vuelta: _vueltaRegistros) : const SizedBox(),
          _visitadas.contains(3) ? PantallaNinos(key: ValueKey('ninos$_vueltaNinos'), sesion: widget.sesion) : const SizedBox(),
        ]),
        bottomNavigationBar: BarraPrincipal(
          actual: _actual,
          alElegir: (i) => setState(() { _actual = i; _visitadas.add(i); if (i == 2) _vueltaRegistros++; }),
          alRegistrar: _registrar,
        ),
      );
}

/// Barra inferior. Registrar va en el tercer lugar y no es una pestaña: abre las opciones.
class BarraPrincipal extends StatelessWidget {
  const BarraPrincipal({super.key, required this.actual, required this.alElegir, required this.alRegistrar});
  final int actual;
  final ValueChanged<int> alElegir;
  final VoidCallback alRegistrar;

  static const _registrar = 2;

  @override
  Widget build(BuildContext context) => NavigationBar(
        selectedIndex: actual < _registrar ? actual : actual + 1,
        onDestinationSelected: (i) => i == _registrar ? alRegistrar() : alElegir(i < _registrar ? i : i - 1),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
          NavigationDestination(
            // El círculo sobresale hacia arriba: ocupa el alto de un ícono normal para que su etiqueta no baje.
            icon: SizedBox(
              width: 40,
              height: 32,
              child: OverflowBox(
                maxHeight: 40,
                alignment: Alignment.bottomCenter,
                child: CircleAvatar(radius: 20, backgroundColor: Colores.oro, child: Icon(Icons.add, color: Colores.oroTexto, size: 26)),
              ),
            ),
            label: 'Registrar',
          ),
          NavigationDestination(icon: Icon(Icons.table_rows_outlined), selectedIcon: Icon(Icons.table_rows), label: 'Registros'),
          NavigationDestination(icon: Icon(Icons.child_care_outlined), selectedIcon: Icon(Icons.child_care), label: 'BIS niños'),
        ],
      );
}
