import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/principal.dart';
import 'package:evangelismo_ipuc/pantallas/registrar.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    // La etiqueta de Registrar queda a la altura de las demás, aunque su círculo sea más grande.
    expect(t.getTopLeft(find.text('Registrar')).dy, t.getTopLeft(find.text('Mapa')).dy);
    expect(t.getSize(find.byType(CircleAvatar)), const Size(40, 40));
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

  testWidgets('la hoja de Registrar ofrece las cuatro opciones y cerrarla devuelve false', (t) async {
    final sesion = Sesion(
      Repositorio(SupabaseClient('http://localhost:1', 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false))),
      Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona),
      const [], const [], const [],
    );
    bool? abrio;
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () async => abrio = await abrirRegistrar(c, sesion), child: const Text('abrir')))),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    for (final titulo in ['Culto en casa', 'Hogar BIS', 'Amigo', 'Jornada']) {
      expect(find.text(titulo), findsOneWidget);
    }
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(find.text('Jornada'), findsNothing);
    expect(abrio, isFalse);
  });
}
