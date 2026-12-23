import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/main.dart' as app;
import 'package:evangelismo_ipuc/pantallas/ingreso.dart';
import 'package:evangelismo_ipuc/pantallas/principal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// Viene con supabase_flutter; aquí solo sirve para la red de mentira.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lo que entrega Supabase al entrar o al renovar.
Map<String, dynamic> _sesion(String id) {
  String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final vence = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return {
    'access_token': '${b({'alg': 'HS256', 'typ': 'JWT'})}.${b({'sub': id, 'exp': vence, 'role': 'authenticated'})}.x',
    'token_type': 'bearer', 'expires_in': 3600, 'refresh_token': 'r',
    'user': {'id': id, 'aud': 'authenticated', 'app_metadata': <String, dynamic>{}, 'user_metadata': <String, dynamic>{}, 'created_at': '2026-01-01T00:00:00Z'},
  };
}

/// Red de mentira con dos cuentas, Ana (u1) y Luis (u2). Nada sale del computador.
class _Red extends http.BaseClient {
  bool sinCobertura = false;
  /// Recibe todo y no contesta nada.
  bool callada = false;
  bool activo = true;
  /// El servidor contesta que la sesión venció (reloj del celular atrasado).
  bool vencida = false;
  /// Cuántas veces se cargó el perfil.
  int perfiles = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    if (sinCobertura) throw http.ClientException("SocketException: Failed host lookup: 'x'");
    if (callada) return Completer<http.StreamedResponse>().future;
    if (vencida && r.url.path.contains('/rest/')) {
      return http.StreamedResponse(Stream.value(utf8.encode('{"code":"PGRST303","message":"JWT expired"}')), 401, request: r);
    }
    Object cuerpo = const [];
    if (r.url.path.endsWith('/token')) {
      cuerpo = _sesion((r as http.Request).body.contains('luis') ? 'u2' : 'u1');
    } else if (r.url.path.endsWith('/perfiles')) {
      perfiles++;
      final id = r.url.queryParameters['id']!.replaceFirst('eq.', '');
      cuerpo = [
        {'id': id, 'nombre_completo': id == 'u2' ? 'Luis Gil' : 'Ana Ruiz', 'rol': 'lider_zona', 'activo': activo, 'zona_id': 'z1', 'sector_id': null},
      ];
    }
    return http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(cuerpo))), 200, request: r, headers: const {'content-type': 'application/json; charset=utf-8'});
  }
}

/// Sin el aviso en tiempo real, que abre su propia conexión.
class _Repo extends Repositorio {
  _Repo(super.db);
  @override
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => db.channel('prueba-$tabla');
  @override
  Future<void> dejarDeEscuchar(RealtimeChannel canal) async {}
}

void main() {
  // Con la letra de prueba todo mide de más: se usan las de la app.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in ['HankenGrotesk', 'BricolageGrotesque']) {
      await (FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/letras/$f.ttf').readAsBytesSync())))).load();
    }
  });

  late _Red red;
  late SupabaseClient db;
  setUp(() => red = _Red());

  /// La app con la sesión de Ana ya guardada en el celular.
  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    db = SupabaseClient('http://localhost:1', 'x', httpClient: red, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false));
    await db.auth.setInitialSession(jsonEncode(_sesion('u1')));
    await t.pumpWidget(app.AppEvangelismo(repo: _Repo(db)));
  }

  Future<void> segundos(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(seconds: 1));
    }
  }

  /// En Registros, sección BIS, con una búsqueda escrita.
  Future<void> irARegistros(WidgetTester t) async {
    await t.pumpAndSettle();
    await t.tap(find.text('Registros'));
    await t.pumpAndSettle();
    await t.tap(find.text('BIS'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'ruiz');
    await t.pumpAndSettle();
  }

  void sigueEnRegistros(WidgetTester t) {
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
    final buscador = t.widget<TextField>(find.byType(TextField));
    expect(buscador.controller!.text, 'ruiz');
    expect(buscador.decoration!.hintText, 'Buscar en BIS');
    expect(red.perfiles, 1);
  }

  testWidgets('renovar la sesión, cada hora, no saca a la persona de donde está', (t) async {
    await abrir(t);
    await irARegistros(t);
    await db.auth.refreshSession();
    await t.pumpAndSettle();
    sigueEnRegistros(t);
  });

  testWidgets('quedarse sin cobertura cuando toca renovar tampoco la saca', (t) async {
    await abrir(t);
    await irARegistros(t);
    red.sinCobertura = true;
    Object? error;
    unawaited(db.auth.refreshSession().then<void>((_) {}, onError: (Object e) { error = e; }));
    // La librería insiste unos segundos antes de rendirse.
    await segundos(t, 30);
    expect(error, isA<AuthRetryableFetchException>());
    sigueEnRegistros(t);
  });

  testWidgets('al abrir sin cobertura dice que no pudo cargar y deja reintentar, sin hablar de la cuenta', (t) async {
    red.sinCobertura = true;
    await abrir(t);
    await segundos(t, 12);
    expect(find.text('Volver al ingreso'), findsNothing);
    expect(find.textContaining('no está activa'), findsNothing);
    expect(find.text('Reintentar'), findsOneWidget);
    red.sinCobertura = false;
    await t.tap(find.text('Reintentar'));
    await t.pumpAndSettle();
    expect(find.byType(PantallaPrincipal), findsOneWidget);
  });

  testWidgets('al abrir con la red colgada deja de esperar', (t) async {
    red.callada = true;
    await abrir(t);
    await t.pump(const Duration(seconds: 29));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Volver al ingreso'), findsNothing);
  });

  testWidgets('si el servidor contesta con un error, además de reintentar se puede volver al ingreso', (t) async {
    red.vencida = true;
    await abrir(t);
    t.view.physicalSize = const Size(360, 640);
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    final reintentar = find.text('Reintentar'), volver = find.text('Volver al ingreso');
    expect(reintentar, findsOneWidget);
    expect(t.getCenter(volver).dy, greaterThan(t.getCenter(reintentar).dy));
    expect(t.getCenter(volver).dx, 180);
    await t.tap(volver);
    await t.pumpAndSettle();
    expect(find.byType(PantallaIngreso), findsOneWidget);
  });

  testWidgets('una cuenta sin perfil activo solo ofrece volver al ingreso', (t) async {
    red.activo = false;
    await abrir(t);
    await t.pumpAndSettle();
    expect(find.text('Su cuenta no está activa.'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
    await t.tap(find.text('Volver al ingreso'));
    await t.pumpAndSettle();
    expect(find.byType(PantallaIngreso), findsOneWidget);
  });

  testWidgets('salir y entrar, con otra cuenta o con la misma, carga de nuevo a la persona', (t) async {
    await abrir(t);
    await t.pumpAndSettle();
    expect(find.text('¡Hola, Ana!'), findsOneWidget);
    for (final (usuario, saludo) in [('luis', '¡Hola, Luis!'), ('ana', '¡Hola, Ana!'), ('ana', '¡Hola, Ana!')]) {
      await t.tap(find.byTooltip('Cerrar sesión'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('usuario')), usuario);
      await t.enterText(find.byKey(const Key('clave')), 'x');
      await t.tap(find.text('Iniciar sesión'));
      await t.pumpAndSettle();
      expect(find.text(saludo), findsOneWidget);
    }
    expect(red.perfiles, 4);
  });

  testWidgets('la app se queda vertical: acostada, el teclado tapaba lo que se escribe', (t) async {
    final pedidos = <MethodCall>[];
    final mensajero = t.binding.defaultBinaryMessenger;
    mensajero.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      pedidos.add(c);
      return null;
    });
    addTearDown(() => mensajero.setMockMethodCallHandler(SystemChannels.platform, null));
    await app.main();
    await t.pump();
    expect([for (final p in pedidos) if (p.method == 'SystemChrome.setPreferredOrientations') p.arguments], [['DeviceOrientation.portraitUp']]);
  });
}
