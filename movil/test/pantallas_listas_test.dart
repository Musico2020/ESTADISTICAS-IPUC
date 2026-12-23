import 'dart:io';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/detalle.dart';
import 'package:evangelismo_ipuc/pantallas/inicio.dart';
import 'package:evangelismo_ipuc/pantallas/ninos.dart';
import 'package:evangelismo_ipuc/pantallas/registros.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _db = SupabaseClient('http://localhost:1', 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false));

/// Repositorio de mentira: nada sale a la red.
class _Repo extends Repositorio {
  _Repo() : super(_db);
  bool falla = false;
  List<Fila> cultosLista = [];

  @override
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => _db.channel('prueba-$tabla');
  @override
  Future<void> dejarDeEscuchar(RealtimeChannel canal) async {}
  @override
  Future<List<Fila>> registros(ConfigSeccion c, {String? desde, String? hasta, String? zona}) async => zona == null ? cultosLista : [];
  @override
  Future<Fila?> registro(SeccionRegistro s, String id) async => {
        'id': 'h1', 'zona_id': 'z1', 'familia': 'Ruiz', 'direccion': 'Calle 1', 'creado_en': '2026-12-19T15:00:00+00:00', 'lat': null,
        'personas': [for (var i = 0; i < 12; i++) {'nombre': 'Persona $i', 'edad': 20}], 'visitas': [],
      };
  @override
  Future<List<Map<String, dynamic>>> ninos() async {
    if (falla) throw Exception('sin red');
    return [
      {'id': 'n1', 'zona_id': 'z1', 'nombre': 'María José Ángel', 'edad': 8, 'salud': 'Asma', 'enfermo': false, 'escuela_dominical': true},
      {'id': 'n2', 'zona_id': 'z1', 'nombre': 'Leo', 'edad': 5, 'enfermo': true},
    ];
  }
  @override
  Future<Set<String>> manzanasAlcanzadas(String desde, String hasta) async => {};
  @override
  Future<List<Map<String, dynamic>>> cultos(String desde, String hasta) async => [];
  @override
  Future<List<Map<String, dynamic>>> hogares({bool soloConUbicacion = true}) async => [];
}

Zona _zona(String id, String nombre) => Zona(id: id, numero: 1, nombre: nombre, sectorId: null, color: '#000000', area: const []);

void main() {
  // Con la letra de prueba todo mide de más: se usa la de la app.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('HankenGrotesk')..addFont(Future.value(ByteData.sublistView(File('assets/letras/HankenGrotesk.ttf').readAsBytesSync())))).load();
  });
  late _Repo repo;
  late Sesion sesion;
  setUp(() {
    repo = _Repo();
    sesion = Sesion(repo, Perfil(id: 'u', nombre: 'Prueba', rol: Rol.administrador), [_zona('z1', 'Zona 1')], const [], const []);
  });

  /// Un celular con 32 px de barra arriba y 40 de botones abajo.
  Future<void> abrir(WidgetTester t, Widget pantalla, {double alto = 844}) async {
    t.view.physicalSize = Size(390, alto);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 32, bottom: 40);
    t.view.viewPadding = const FakeViewPadding(top: 32, bottom: 40);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: pantalla));
    await t.pumpAndSettle();
  }

  const sinCoincidencias = 'Ningún registro coincide con la búsqueda.';

  testWidgets('Registros: buscar o filtrar sin resultados no dice que el período está vacío', (t) async {
    repo.cultosLista = [
      {'id': '1', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Calle 1', 'zonas': {'nombre': 'Zona 1'}},
    ];
    await abrir(t, PantallaRegistros(sesion: sesion));
    await t.enterText(find.byType(TextField), 'nadie');
    await t.pump();
    expect(find.text(sinCoincidencias), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.tap(find.text('Todas las zonas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Zona 1').last);
    await t.pumpAndSettle();
    const zonaVacia = 'No hay cultos registrados en esta zona en este período.';
    expect(find.text(zonaVacia), findsOneWidget);
    expect(find.text(sinCoincidencias), findsNothing);
    // Buscar dentro de la zona sí es una búsqueda sin resultados; unos espacios no.
    await t.enterText(find.byType(TextField), 'nadie');
    await t.pump();
    expect(find.text(sinCoincidencias), findsOneWidget);
    await t.enterText(find.byType(TextField), '   ');
    await t.pump();
    expect(find.text(zonaVacia), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.ensureVisible(find.text('Evangelismo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Evangelismo'));
    await t.pumpAndSettle();
    expect(find.text('No hay jornadas registradas en esta zona en este período.'), findsOneWidget);
  });

  for (final letra in [1.0, 1.3]) {
    testWidgets('Registros: a 360 px caben el rango de fechas y la zona, con letra $letra', (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: temaIpuc(),
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: h!),
        home: PantallaRegistros(sesion: sesion),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Este año'));
      await t.pumpAndSettle();
      await t.tap(find.text('Rango...').last);
      await t.pumpAndSettle();
      // Lo que devuelve el calendario al elegir dos días.
      t.state<NavigatorState>(find.byType(Navigator)).pop(DateTimeRange(start: DateTime(2026, 11, 28), end: DateTime(2026, 12, 22)));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (final texto in [find.textContaining('–'), find.text('Todas las zonas')]) {
        expect(t.getRect(texto).left, greaterThanOrEqualTo(12));
        expect(t.getRect(texto).right, lessThanOrEqualTo(360 - 12));
      }
    });
  }

  testWidgets('Registros: sin búsqueda ni filtro, el texto de la sección', (t) async {
    await abrir(t, PantallaRegistros(sesion: sesion));
    expect(find.text('No hay cultos registrados en este período.'), findsOneWidget);
  });

  testWidgets('BIS niños: la búsqueda no mira tildes ni mayúsculas, y sin resultados lo dice', (t) async {
    await abrir(t, PantallaNinos(sesion: sesion));
    await t.enterText(find.byType(TextField), 'maria jose angel');
    await t.pump();
    expect(find.text('María José Ángel'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'nadie');
    await t.pump();
    expect(find.text(sinCoincidencias), findsOneWidget);
    expect(find.textContaining('Todavía no hay niños'), findsNothing);
  });

  testWidgets('BIS niños: si falla la carga se puede reintentar con un botón', (t) async {
    repo.falla = true;
    await abrir(t, PantallaNinos(sesion: sesion));
    final boton = find.widgetWithText(FilledButton, 'Reintentar');
    expect(t.getSize(boton).height, greaterThanOrEqualTo(48));
    repo.falla = false;
    await t.tap(boton);
    await t.pumpAndSettle();
    expect(find.text('Leo'), findsOneWidget);
  });

  testWidgets('BIS niños: los íconos de la lista tienen nombre para el lector de pantalla', (t) async {
    await abrir(t, PantallaNinos(sesion: sesion));
    for (final nombre in ['Salud o cuidados', 'Enfermo', 'Escuela dominical']) {
      expect(find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == nombre), findsOneWidget, reason: nombre);
    }
  });

  testWidgets('BIS niños: el final de la ficha queda por encima de los botones del celular', (t) async {
    // Bajita, para que la ficha no quepa y haya que desplazarla.
    await abrir(t, PantallaNinos(sesion: sesion), alto: 560);
    await t.tap(find.text('Leo'));
    await t.pumpAndSettle();
    final ficha = find.byType(ListView).last;
    for (var i = 0; i < 3; i++) {
      await t.drag(ficha, const Offset(0, -600));
      await t.pumpAndSettle();
    }
    expect(t.getRect(find.textContaining('La ficha se corrige')).bottom, lessThanOrEqualTo(560 - 40));
  });

  testWidgets('el detalle termina por encima de los botones del celular', (t) async {
    await abrir(t, PantallaDetalle(sesion: sesion, seccion: SeccionRegistro.bis, id: 'h1'));
    for (var i = 0; i < 4; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -700));
      await t.pumpAndSettle();
    }
    expect(t.getRect(find.byType(Seccion).last).bottom, lessThanOrEqualTo(844 - 40));
  });

  testWidgets('Inicio: la rueda de recargar sale debajo de la barra de estado', (t) async {
    await abrir(t, PantallaInicio(sesion: sesion));
    final rueda = t.widget<RefreshIndicator>(find.byType(RefreshIndicator));
    expect(rueda.edgeOffset, 32);
    await rueda.onRefresh();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
