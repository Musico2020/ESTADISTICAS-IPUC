import 'dart:async';
import 'dart:convert';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_culto.dart';
import 'package:evangelismo_ipuc/pantallas/registros.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/mapa_base.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// Viene con supabase_flutter; aquí solo sirve para la red de mentira.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Respuesta = Future<http.StreamedResponse> Function(http.BaseRequest);

Respuesta contesta(int estado, String cuerpo) => (r) async => http.StreamedResponse(Stream.value(utf8.encode(cuerpo)), estado, request: r);

/// Recibe el pedido y no contesta nunca.
Future<http.StreamedResponse> callada(http.BaseRequest _) => Completer<http.StreamedResponse>().future;

Respuesta falla(Object error) => (_) => Future.error(error);

/// Red de mentira: a lo que se guarda le contesta [alGuardar]; a lo demás, una lista vacía. Nada sale del computador.
class _Red extends http.BaseClient {
  _Red(this.alGuardar);
  Respuesta alGuardar;
  int enviados = 0;
  /// Pedidos a los que la app avisó que ya no espera.
  int cortados = 0;
  /// Las listas de cultos que se pidieron.
  final listas = <Uri>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) {
    if (r.url.path.endsWith('/cultos') && r.method == 'GET') listas.add(r.url);
    if (r.method == 'GET' || r.url.path.endsWith('/casa_en')) return contesta(200, '[]')(r);
    enviados++;
    if (r case http.Abortable(:final abortTrigger?)) abortTrigger.then((_) => cortados++);
    return alGuardar(r);
  }
}

/// El repositorio de verdad, sin el tiempo real.
class _Repo extends Repositorio {
  _Repo(super.db);
  @override
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => db.channel('prueba-$tabla');
  @override
  Future<void> dejarDeEscuchar(RealtimeChannel canal) async {}
}

SupabaseClient _db(http.Client red, {Future<String?> Function()? llave}) => SupabaseClient('http://localhost:1', 'x',
    httpClient: red, accessToken: llave, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false));

final _guardados = <(String, Future<Object?> Function(Repositorio))>[
  ('culto', (r) => r.guardarCulto(const {}, const [])),
  ('hogar', (r) => r.guardarHogar(const {}, const [])),
  ('jornada', (r) => r.guardarReporte(const {}, const [], const [])),
  ('amigo', (r) => r.guardarPersona(const {'nombre': 'x'})),
  ('corregir amigo', (r) => r.corregirPersona('p1', const {'nombre': 'x'})),
];

void main() {
  for (final (nombre, guardar) in _guardados) {
    /// Cómo va el guardado a los 44 y a los 46 segundos.
    Future<(Object?, Object?)> esperar(WidgetTester t, SupabaseClient db) async {
      Object? r = 'esperando';
      unawaited(guardar(Repositorio(db)).then<void>((_) { r = 'guardó'; }, onError: (Object e) { r = e; }));
      await t.pump(const Duration(seconds: 44));
      final antes = r;
      await t.pump(const Duration(seconds: 2));
      return (antes, r);
    }

    testWidgets('$nombre: con la red colgada se deja de esperar a los 45 segundos y se corta el pedido', (t) async {
      final red = _Red(callada);
      final (antes, despues) = await esperar(t, _db(red));
      expect(antes, 'esperando');
      expect(despues, isA<SinRespuesta>());
      // Sin cortarlo podría guardarse después de haberle dicho a la persona que mirara en Registros.
      expect(red.cortados, 1);
    });

    testWidgets('$nombre: separa lo que quedó sin respuesta de lo que seguro no se guardó', (t) async {
      Future<Object?> con(Respuesta respuesta) async => (await esperar(t, _db(_Red(respuesta)))).$1;
      expect(await con(falla(http.ClientException('Connection closed before full header was received'))), isA<SinRespuesta>());
      // Contestó un intermediario y no la base de datos: el registro pudo alcanzar a llegar.
      expect(await con(contesta(504, '<html>Gateway Timeout</html>')), isA<SinRespuesta>());
      expect(await con(contesta(502, '{"message":"An invalid response was received from the upstream server"}')), isA<SinRespuesta>());
      // No salió del celular.
      expect(await con(falla(http.ClientException("SocketException: Failed host lookup: 'x' (OS Error: No address associated with hostname, errno = 7)"))), isA<http.ClientException>());
      final sinRenovar = _db(_Red(contesta(200, '[]')), llave: () async => throw AuthRetryableFetchException());
      expect((await esperar(t, sinRenovar)).$1, isA<AuthRetryableFetchException>());
      // Lo rechazó la base de datos.
      expect(await con(contesta(400, '{"code":"23514","message":"no"}')), isA<PostgrestException>());
      expect(await con(contesta(403, '{"code":"42501","message":"no"}')), isA<SinPermiso>());
    });
  }

  testWidgets('corregir un amigo que no está a su alcance (cero filas) sigue siendo falta de permiso', (t) async {
    await expectLater(Repositorio(_db(_Red(contesta(200, '[]')))).corregirPersona('p1', const {}), throwsA(isA<SinPermiso>()));
  });

  testWidgets('si el celular detuvo la app mientras guardaba, gana la respuesta que ya había llegado', (t) async {
    final respuesta = Completer<http.StreamedResponse>();
    late http.BaseRequest pedido;
    Object? r = 'esperando';
    unawaited(Repositorio(_db(_Red((p) {
      pedido = p;
      return respuesta.future;
    }))).guardarPersona(const {'nombre': 'x'}).then<void>((v) { r = v; }, onError: (Object e) { r = e; }));
    await t.pump();
    // Dos minutos en otra aplicación: al volver, el reloj vencido corre antes de que se lea la respuesta.
    AutomatedTestWidgetsFlutterBinding.instance.elapseBlocking(const Duration(minutes: 2));
    await t.pump(Duration.zero);
    respuesta.complete(await contesta(201, '{"id":"p1"}')(pedido));
    await t.pump();
    expect(r, 'p1');
  });

  const aviso = 'No llegó respuesta y puede que sí se haya guardado. Mire en Registros antes de guardarlo otra vez.';
  final direccion = find.widgetWithText(TextField, 'Dirección de la casa');
  Object? resultado;

  /// Llena un culto y lo guarda con la red colgada, hasta que deja de esperar.
  Future<_Red> cultoSinRespuesta(WidgetTester t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final red = _Red(callada);
    final zona = Zona(id: 'z1', numero: 1, nombre: 'Zona 1', sectorId: null, color: '#1D3A86', area: const [
      [
        [LatLng(10, -74), LatLng(10, -73.99), LatLng(10.01, -73.99), LatLng(10.01, -74)],
      ],
    ]);
    final sesion = Sesion(_Repo(_db(red)), Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona, zonaId: 'z1'), [zona], const [], const []);
    resultado = null;
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => resultado = await Navigator.of(c).push<Object?>(MaterialPageRoute(builder: (_) => FormularioCulto(sesion: sesion))),
          child: const Text('abrir'),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.enterText(direccion, 'Calle 9 # 1-2');
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(const LatLng(10.005, -73.995));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar culto'));
    await t.pump(const Duration(seconds: 44));
    expect(find.text('Guardando...'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    return red;
  }

  /// El formulario sigue con lo escrito y guarda, una sola vez.
  Future<void> guardarDespues(WidgetTester t, _Red red) async {
    expect(find.text(aviso), findsNothing);
    expect(t.widget<TextField>(direccion).controller!.text, 'Calle 9 # 1-2');
    red.alGuardar = contesta(200, '"nuevo"');
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    expect(red.enviados, 2);
    expect(resultado, true);
  }

  testWidgets('sin respuesta, el formulario vuelve a servir con todo lo escrito y pide mirar en Registros', (t) async {
    final red = await cultoSinRespuesta(t);
    expect(find.text(aviso), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    // Un toque donde estaba el botón, de quien esperaba con el dedo listo, no lo cierra sin leer.
    await t.tapAt(const Offset(180, 690));
    await t.pumpAndSettle();
    expect(find.text(aviso), findsOneWidget);
    expect(red.enviados, 1);
    await t.tap(find.text('Entendido'));
    await t.pumpAndSettle();
    await guardarDespues(t, red);
  });

  testWidgets('«Ver Registros» se abre encima: al volver, el formulario sigue como estaba', (t) async {
    final red = await cultoSinRespuesta(t);
    await t.tap(find.text('Ver Registros'));
    await t.pumpAndSettle();
    expect(find.text('No hay cultos registrados en este período.'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('¿Salir sin guardar?'), findsNothing);
    await guardarDespues(t, red);
  });

  testWidgets('lo que abre «Ver Registros» mira todas las fechas; la pestaña sigue en «Este año»', (t) async {
    final red = await cultoSinRespuesta(t);
    await t.tap(find.text('Ver Registros'));
    await t.pumpAndSettle();
    // Un culto de diciembre guardado en enero no puede quedar por fuera.
    expect(red.listas.last.queryParameters.containsKey('fecha'), isFalse);
    final sesion = t.widget<PantallaRegistros>(find.byType(PantallaRegistros)).sesion;
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: temaIpuc(), home: PantallaRegistros(sesion: sesion)));
    await t.pumpAndSettle();
    expect(red.listas.last.queryParameters['fecha'], startsWith('gte.'));
    expect(find.text('Este año'), findsOneWidget);
  });
}
