import 'package:evangelismo_ipuc/pantallas/principal.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Registrar abre las opciones sin cambiar de pestaña; las demás cambian', (t) async {
    final elegidas = <int>[];
    var registrar = 0;
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: Scaffold(bottomNavigationBar: BarraPrincipal(actual: 2, alElegir: elegidas.add, alRegistrar: () => registrar++)),
    ));
    await t.tap(find.text('Registrar'));
    expect(registrar, 1);
    expect(elegidas, isEmpty);
    await t.tap(find.text('Mapa'));
    await t.tap(find.text('BIS niños'));
    expect(elegidas, [1, 3]);
    // La pestaña 2 (Registros) es el cuarto lugar de la barra, después de Registrar.
    expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
  });

  testWidgets('la barra cabe en un celular angosto con letra grande', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 700), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(bottomNavigationBar: BarraPrincipal(actual: 0, alElegir: (_) {}, alRegistrar: () {})),
      ),
    ));
    expect(t.takeException(), isNull);
  });
}
