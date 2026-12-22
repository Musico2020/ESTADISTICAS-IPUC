import 'package:flutter/material.dart';

import 'inicio.dart';
import 'mapa_zona.dart';
import 'ninos.dart';
import 'registros.dart';
import 'sesion.dart';

/// Pantalla principal con barra inferior: Inicio, Mapa, Registros y BIS niños.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _actual = 0;
  // Mapa, Registros y niños se crean al visitarlos la primera vez, para no cargar todo al entrar.
  final _visitadas = <int>{0};

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _actual, children: [
          PantallaInicio(sesion: widget.sesion),
          _visitadas.contains(1) ? PantallaMapa(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(2) ? PantallaRegistros(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(3) ? PantallaNinos(sesion: widget.sesion) : const SizedBox(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _actual,
          onDestinationSelected: (i) => setState(() { _actual = i; _visitadas.add(i); }),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
            NavigationDestination(icon: Icon(Icons.table_rows_outlined), selectedIcon: Icon(Icons.table_rows), label: 'Registros'),
            NavigationDestination(icon: Icon(Icons.child_care_outlined), selectedIcon: Icon(Icons.child_care), label: 'BIS niños'),
          ],
        ),
      );
}
