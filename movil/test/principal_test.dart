import 'dart:io';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/principal.dart';
import 'package:evangelismo_ipuc/pantallas/registrar.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Repositorio de mentira: nada sale a la red.
class _Repo extends Repositorio {
  _Repo() : super(SupabaseClient('http://localhost:1', 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false)));
  List<Map<String, dynamic>> listaNinos = [];
  List<Fila> listaCultos = [];
  @override
  Future<List<Map<String, dynamic>>> ninos() async => listaNinos;
  @override
  Future<List<Fila>> registros(ConfigSeccion c, {String? desde, String? hasta, String? zona}) async => listaCultos;
  // Sin señal: ningún cambio llega en tiempo real.
  @override
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => db.channel('prueba-$tabla');
  @override
  Future<void> dejarDeEscuchar(RealtimeChannel canal) async {}
  @override
  Future<Set<String>> manzanasAlcanzadas(String desde, String hasta) async => {};
  @override
  Future<List<Map<String, dynamic>>> cultos(String desde, String hasta) async => [];
  @override
  Future<List<Map<String, dynamic>>> hogares({bool soloConUbicacion = true}) async => [];
}

void main() {
  for (final desde in ['Registrar', 'Inicio']) {
    testWidgets('BIS niños muestra al niño recién registrado desde $desde', (t) async {
      // Con la letra de prueba todo mide de más: se usan las de la app.
      for (final f in ['HankenGrotesk', 'BricolageGrotesque']) {
        await (FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/letras/$f.ttf').readAsBytesSync())))).load();
      }
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final repo = _Repo();
      final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona), const [], const [], const []);
      await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: PantallaPrincipal(sesion: sesion)));
      await t.pumpAndSettle();
      await t.tap(find.text('BIS niños'));
      await t.pumpAndSettle();
      expect(find.textContaining('Todavía no hay niños'), findsOneWidget);
      await t.tap(find.text(desde));
      await t.pumpAndSettle();
      await t.tap(find.text('Hogar BIS'));
      await t.pumpAndSettle();
      expect(find.text('Nuevo hogar BIS'), findsOneWidget);
      // Lo que hace el formulario al guardar.
      repo.listaNinos = [{'id': 'n1', 'zona_id': 'z1', 'nombre': 'Juan Pérez', 'edad': 9}];
      t.state<NavigatorState>(find.byType(Navigator)).pop(true);
      await t.pumpAndSettle();
      // El título de la pantalla dice lo mismo: se toca el de la barra.
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('BIS niños')));
      await t.pumpAndSettle();
      expect(find.text('Juan Pérez'), findsOneWidget);
    });
  }

  // Donde se manda a mirar cuando un guardado queda sin respuesta: lo que pasó sin señal no llegó en tiempo real.
  testWidgets('Registros se vuelve a cargar al volver de registrar y al entrar, sin perder la búsqueda', (t) async {
    t.view.physicalSize = const Size(1200, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Fila culto(String id, String direccion) => {'id': id, 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': direccion, 'zonas': {'nombre': 'Zona 1'}};
    Future<void> tocar(String pestana) async {
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(pestana)));
      await t.pumpAndSettle();
    }

    final repo = _Repo()..listaCultos = [culto('1', 'Carrera 5 # 1-1')];
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona), const [], const [], const []);
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: PantallaPrincipal(sesion: sesion)));
    await t.pumpAndSettle();
    await tocar('Registros');
    await t.enterText(find.byType(TextField), 'calle 9');
    await t.pumpAndSettle();
    expect(find.text('Calle 9 # 1-2'), findsNothing);
    await tocar('Registrar');
    await t.tap(find.text('Culto en casa'));
    await t.pumpAndSettle();
    expect(find.text('Nuevo culto'), findsOneWidget);
    // Quedó guardado sin que llegara la respuesta, y la persona salió del formulario a mirar.
    repo.listaCultos = [...repo.listaCultos, culto('2', 'Calle 9 # 1-2')];
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await t.pumpAndSettle();
    expect(find.text('Calle 9 # 1-2'), findsOneWidget);
    await tocar('Inicio');
    repo.listaCultos = [...repo.listaCultos, culto('3', 'Calle 9 # 3-4')];
    await tocar('Registros');
    expect(find.text('Calle 9 # 3-4'), findsOneWidget);
    expect(find.text('Carrera 5 # 1-1'), findsNothing);
  });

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
