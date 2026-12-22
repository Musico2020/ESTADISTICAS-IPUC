import 'dart:async';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_culto.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/mapa_base.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Repositorio de mentira: nada sale a la red.
class _Repo extends Repositorio {
  _Repo() : super(SupabaseClient('http://localhost:1', 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false)));
  List<CasaReciente> casas = const [];
  Completer<({LatLng? punto, String mensaje})>? busqueda;
  Map<String, dynamic>? culto;
  List<Map<String, dynamic>>? asistentes;

  @override
  Future<List<CasaReciente>> casasDeCultos(String zona) async => casas;
  @override
  Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> nombresConocidos(String zona) async => (hermanos: <Sugerencia>[], amigos: <Sugerencia>[]);
  @override
  Future<({List<LatLng>? contorno, String fuente})> casaEn(LatLng p) async => (contorno: null, fuente: 'estimada');
  @override
  Future<({LatLng? punto, String mensaje})> ubicarDireccion(String texto) => (busqueda = Completer()).future;
  @override
  Future<String> guardarCulto(Map<String, dynamic> c, List<Map<String, dynamic>> a) async {
    culto = c;
    asistentes = a;
    return 'nuevo';
  }
}

/// Cuadrado de 0,01 grados con la esquina suroeste en (10, lon).
Zona _zona(String id, int n, double lon) => Zona(id: id, numero: n, nombre: 'Zona $n', sectorId: null, color: '#1D3A86', area: [
      [
        [LatLng(10, lon), LatLng(10, lon + 0.01), LatLng(10.01, lon + 0.01), LatLng(10.01, lon)],
      ],
    ]);

const _enZona1 = LatLng(10.005, -73.995);
const _enZona2 = LatLng(10.005, -73.895);
const _casa1 = (direccion: 'Calle 18B # 19-30', dueno: 'Hna. Rosa', punto: _enZona1);
const _casa2 = (direccion: 'Carrera 21 # 17-08', dueno: '', punto: _enZona2);

final _registro = <String, dynamic>{
  'id': 'c1', 'zona_id': 'z1', 'fecha': '2026-12-16', 'dueno_casa': 'Hna. Rosa', 'direccion': 'Calle 1 # 2-3', 'lat': 10.005, 'lon': -73.995,
  'precision_m': 7, 'hermanos_sin_nombre': 4, 'amigos_sin_nombre': 1, 'ninos': 2, 'ofrenda': 30000, 'hubo_enfermos': true, 'se_oro_enfermos': true,
  'observaciones': 'Todo bien', 'culto_asistentes': [
    {'tipo': 'hermano', 'nombre': 'Ana Ruiz', 'telefono': null},
    {'tipo': 'amigo', 'nombre': 'Luis Gil', 'telefono': '3001112233'},
    {'tipo': 'amigo', 'nombre': 'Marta Paz', 'telefono': '12'},
  ],
};

void main() {
  late _Repo repo;
  Completer<(LatLng?, int?, String?)>? gps;

  setUp(() {
    repo = _Repo()..casas = [_casa1, _casa2];
    gps = null;
  });

  Future<void> abrir(WidgetTester t, {Rol rol = Rol.administrador, Map<String, dynamic>? registro}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final zonas = [_zona('z1', 1, -74), _zona('z2', 2, -73.9)];
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: rol, zonaId: 'z1'), zonas, const [], const []);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(
              builder: (_) => FormularioCulto(sesion: sesion, registro: registro, gps: () => (gps = Completer()).future))),
          child: const Text('abrir'),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.ensureVisible(find.text(texto));
    await t.pumpAndSettle();
    await t.tap(find.text(texto));
    await t.pump();
  }

  LatLng? marcado(WidgetTester t) => t.widget<BotonUbicacion>(find.byType(BotonUbicacion)).ubicacion;
  Finder campo(String etiqueta) => find.widgetWithText(TextField, etiqueta);

  testWidgets('una respuesta tardía del GPS no pisa la casa reciente elegida', (t) async {
    await abrir(t);
    await tocar(t, 'Usar mi ubicación');
    await tocar(t, 'Calle 18B # 19-30');
    expect(find.text('Buscando ubicación...'), findsNothing);
    gps!.complete((_enZona2, 5, null));
    await t.pumpAndSettle();
    expect(marcado(t), _enZona1);
  });

  testWidgets('el GPS que sí llega marca el punto y muestra la precisión', (t) async {
    await abrir(t);
    await tocar(t, 'Usar mi ubicación');
    gps!.complete((_enZona1, 5, null));
    await t.pumpAndSettle();
    expect(marcado(t), _enZona1);
    expect(find.textContaining('±5 m'), findsOneWidget);
  });

  testWidgets('una búsqueda de dirección tardía no pisa el punto tocado en el mapa', (t) async {
    await abrir(t);
    await t.enterText(campo('Dirección de la casa'), 'Calle 9 # 1-2');
    await tocar(t, 'Ubicar esta dirección');
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(_enZona1);
    await t.pump();
    expect(find.text('Buscando...'), findsNothing);
    repo.busqueda!.complete((punto: _enZona2, mensaje: 'Ubicada tarde'));
    await t.pumpAndSettle();
    expect(marcado(t), _enZona1);
    expect(find.text('Ubicada tarde'), findsNothing);
  });

  testWidgets('cambiar de zona anula la búsqueda y rehace el aviso de fuera de la zona', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    expect(find.textContaining('fuera de'), findsNothing);
    await tocar(t, 'Carrera 21 # 17-08');
    await t.pumpAndSettle();
    expect(find.textContaining('fuera de Zona 1'), findsOneWidget);
    await tocar(t, 'Cambiar');
    await t.pumpAndSettle();
    await tocar(t, 'Usar mi ubicación');
    t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z2');
    await t.pumpAndSettle();
    expect(find.textContaining('fuera de'), findsNothing);
    expect(find.text('Buscando ubicación...'), findsNothing);
    gps!.complete((_enZona1, 5, null));
    await t.pumpAndSettle();
    expect(marcado(t), _enZona2);
  });

  testWidgets('al registrar otro, lo que llegue tarde no cae en el formulario nuevo', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await tocar(t, 'Usar mi ubicación');
    final viejo = gps!;
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    expect(repo.culto, isNotNull);
    viejo.complete((_enZona2, 5, null));
    await t.pumpAndSettle();
    expect(marcado(t), isNull);
    expect(find.text('Buscando ubicación...'), findsNothing);
    expect(t.widget<TextField>(campo('Dirección de la casa')).controller!.text, isEmpty);
  });

  testWidgets('cerrar con el GPS pendiente no da error', (t) async {
    await abrir(t);
    await tocar(t, 'Usar mi ubicación');
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    gps!.complete((_enZona1, 5, null));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('guardar sin datos marca y muestra el primer campo que falta', (t) async {
    await abrir(t);
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(repo.culto, isNull);
    expect(find.text('Escriba la dirección de la casa').hitTestable(), findsOneWidget);
  });

  testWidgets('con el teclado abierto, lo que falta queda sobre la barra de guardar', (t) async {
    await abrir(t);
    await t.showKeyboard(campo('Dirección de la casa'));
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(FilledButton)).bottom, lessThanOrEqualTo(700 - 300));
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    final error = find.text('Escriba la dirección de la casa');
    expect(error.hitTestable(), findsOneWidget);
    expect(t.getRect(error).bottom, lessThan(t.getRect(find.text('0 personas')).top));
  });

  testWidgets('el aviso de guardado no tapa los botones', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    expect(find.textContaining('Culto guardado'), findsOneWidget);
    expect(t.getRect(find.byType(SnackBar)).bottom, lessThanOrEqualTo(t.getRect(find.text('0 personas')).top));
    expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
  });

  testWidgets('el nuevo culto envía los mismos datos de siempre', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await t.ensureVisible(find.bySemanticsLabel('Sumar uno a Hermanos'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Sumar uno a Hermanos'));
    await t.pump();
    expect(find.text('1 persona'), findsOneWidget);
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(repo.culto, {
      'zona_id': 'z1', 'fecha': hoyIso(), 'direccion': 'Calle 18B # 19-30', 'dueno_casa': 'Hna. Rosa', 'lat': _enZona1.latitude, 'lon': _enZona1.longitude,
      'precision_m': null, 'hermanos_sin_nombre': 1, 'amigos_sin_nombre': 0, 'ninos': 0, 'ofrenda': 0, 'hubo_enfermos': false, 'se_oro_enfermos': false,
      'observaciones': null,
    });
    expect(repo.asistentes, isEmpty);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('al corregir abre lo que tiene datos; quitar un nombre no mezcla los demás', (t) async {
    await abrir(t, registro: _registro);
    expect(find.text('Guardar y registrar otro'), findsNothing);
    expect(find.text('Casas recientes'), findsNothing);
    expect(t.widget<TextField>(campo('Nombre del dueño')).controller!.text, 'Hna. Rosa');
    expect(t.widget<TextField>(campo('Observaciones')).controller!.text, 'Todo bien');
    expect(find.text('10 personas'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Quitar').at(1));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Quitar').at(1));
    await t.pumpAndSettle();
    expect(find.text('Luis Gil'), findsNothing);
    expect(find.text('3001112233'), findsNothing);
    expect(find.text('12'), findsOneWidget);
    // Con la parte cerrada, un teléfono malo la vuelve a abrir al guardar.
    await tocar(t, 'Nombres de asistentes');
    await t.pumpAndSettle();
    await tocar(t, 'Guardar corrección');
    await t.pumpAndSettle();
    expect(find.text('Escriba un teléfono de 7 a 10 dígitos').hitTestable(), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, '12'), '3009998877');
    await tocar(t, 'Guardar corrección');
    await t.pumpAndSettle();
    expect(repo.culto, {
      'id': 'c1', 'zona_id': 'z1', 'fecha': '2026-12-16', 'direccion': 'Calle 1 # 2-3', 'dueno_casa': 'Hna. Rosa', 'lat': 10.005, 'lon': -73.995,
      'precision_m': 7, 'hermanos_sin_nombre': 4, 'amigos_sin_nombre': 1, 'ninos': 2, 'ofrenda': 30000, 'hubo_enfermos': true, 'se_oro_enfermos': true,
      'observaciones': 'Todo bien',
    });
    expect(repo.asistentes, [
      {'tipo': 'hermano', 'nombre': 'Ana Ruiz', 'telefono': null},
      {'tipo': 'amigo', 'nombre': 'Marta Paz', 'telefono': '3009998877'},
    ]);
  });

  testWidgets('un contador vacío muestra raya, no un cero', (t) async {
    final c = TextEditingController();
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: Scaffold(body: Contador('Niños', c))));
    expect(t.widget<TextField>(find.byType(TextField)).decoration!.hintText, '—');
    await t.tap(find.bySemanticsLabel('Restar uno a Niños'));
    expect(c.text, '');
    await t.tap(find.bySemanticsLabel('Sumar uno a Niños'));
    expect(c.text, '1');
  });
}
