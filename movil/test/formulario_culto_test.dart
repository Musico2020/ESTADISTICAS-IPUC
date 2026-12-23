import 'dart:async';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_culto.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/mapa_base.dart';
import 'package:evangelismo_ipuc/ui/mapa_casa.dart';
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
  int busquedas = 0;
  /// Con valor, el guardado queda en espera hasta completarlo.
  Completer<void>? guardando;
  int enviados = 0;
  Object? falla;
  Map<String, dynamic>? culto;
  List<Map<String, dynamic>>? asistentes;

  @override
  Future<List<CasaReciente>> casasDeCultos(String zona) async => casas;
  @override
  Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> nombresConocidos(String zona) async => (hermanos: <Sugerencia>[], amigos: <Sugerencia>[]);
  /// Cómo contesta la búsqueda de la casa de un punto. Sin valor, ninguna casa dibujada.
  Future<({List<LatLng>? contorno, String fuente})> Function(LatLng)? casa;
  @override
  Future<({List<LatLng>? contorno, String fuente})> casaEn(LatLng p) => casa?.call(p) ?? Future.value((contorno: null, fuente: 'estimada'));
  @override
  Future<({LatLng? punto, String mensaje})> ubicarDireccion(String texto) {
    busquedas++;
    return (busqueda = Completer()).future;
  }
  @override
  Future<String> guardarCulto(Map<String, dynamic> c, List<Map<String, dynamic>> a) async {
    enviados++;
    if (falla != null) throw falla!;
    culto = c;
    asistentes = a;
    await guardando?.future;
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

  Object? resultado;

  setUp(() {
    resultado = 'sin cerrar';
    repo = _Repo()..casas = [_casa1, _casa2];
    gps = null;
  });

  Future<void> abrir(WidgetTester t, {Rol rol = Rol.administrador, Map<String, dynamic>? registro, double letra = 1}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final zonas = [_zona('z1', 1, -74), _zona('z2', 2, -73.9)];
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: rol, zonaId: 'z1'), zonas, const [], const []);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: h!),
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => resultado = await Navigator.of(c).push<Object?>(MaterialPageRoute(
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

  testWidgets('un contador vacío muestra raya, no un cero; restar lo pone en cero', (t) async {
    final c = TextEditingController();
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: Scaffold(body: Contador('Niños', c))));
    expect(t.widget<TextField>(find.byType(TextField)).decoration!.hintText, '—');
    await t.tap(find.bySemanticsLabel('Restar uno a Niños'));
    expect(c.text, '0');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Restar uno a Niños'));
    expect(c.text, '0');
    c.clear();
    await t.pump();
    await t.tap(find.bySemanticsLabel('Sumar uno a Niños'));
    expect(c.text, '1');
  });

  const pregunta = '¿Salir sin guardar?';
  Future<void> atras(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  Future<void> cerrar(WidgetTester t) async {
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
  }

  Future<void> escribir(WidgetTester t, Finder f, String texto) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.enterText(f, texto);
    await t.pump();
  }

  Future<void> pulsar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('sin cambios se sale sin preguntar, también al corregir', (t) async {
    await abrir(t);
    await cerrar(t);
    expect(find.text(pregunta), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
    await abrir(t, registro: _registro);
    await atras(t);
    expect(find.text(pregunta), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('con cambios pregunta una sola vez; «Seguir aquí» se queda y «Salir» sale', (t) async {
    await abrir(t);
    await escribir(t, campo('Dirección de la casa'), 'Calle 9');
    await atras(t);
    expect(find.text(pregunta), findsOneWidget);
    expect(find.text('Se perderá lo que escribió.'), findsOneWidget);
    await pulsar(t, find.text('Seguir aquí'));
    expect(find.text(pregunta), findsNothing);
    expect(find.text('Calle 9'), findsOneWidget);
    await cerrar(t);
    // Atrás con la pregunta abierta solo la cierra.
    await atras(t);
    expect(find.text(pregunta), findsNothing);
    expect(find.text('abrir'), findsNothing);
    await cerrar(t);
    await pulsar(t, find.text('Salir'));
    expect(find.text('abrir'), findsOneWidget);
    expect(resultado, isNull);
  });

  testWidgets('un punto marcado en el mapa cuenta como cambio', (t) async {
    await abrir(t, registro: _registro);
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(_enZona2);
    await t.pump();
    await cerrar(t);
    expect(find.text(pregunta), findsOneWidget);
  });

  testWidgets('después de guardar sale derecho con true', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(find.text(pregunta), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
    expect(resultado, true);
  });

  testWidgets('mientras guarda no se puede salir ni cambiar nada', (t) async {
    repo.guardando = Completer();
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await t.showKeyboard(campo('Dirección de la casa'));
    await t.tap(find.text('Guardar culto'));
    await t.pump();
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse);
    await t.tap(find.text('Cerrar'));
    await t.pump();
    expect(find.text(pregunta), findsNothing);
    expect(find.textContaining('Se está guardando'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.text('Guardando...'), findsOneWidget);
    await t.tap(find.text('Carrera 21 # 17-08'), warnIfMissed: false);
    await t.pump();
    expect(marcado(t), _enZona1);
    repo.guardando!.complete();
    await t.pumpAndSettle();
    expect(resultado, true);
  });

  testWidgets('registrar otro deja todo limpio: el segundo culto no hereda nada y salir no pregunta', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    for (var n = 0; n < 3; n++) {
      await escribir(t, find.descendant(of: find.byType(Contador).at(n), matching: find.byType(TextField)), '${n + 2}');
    }
    await escribir(t, campo('Ofrenda (pesos)'), '5000');
    await pulsar(t, find.text('Nombres de asistentes'));
    await escribir(t, campo('Nombre del hermano'), 'Ana Ruiz');
    await pulsar(t, find.byTooltip('Agregar').first);
    await escribir(t, campo('Nombre del amigo'), 'Luis Gil');
    await pulsar(t, find.byTooltip('Agregar').last);
    await escribir(t, campo('Teléfono (opcional)'), '3001112233');
    await pulsar(t, find.text('Dueño de la casa'));
    await escribir(t, campo('Nombre del dueño'), 'Don José');
    await pulsar(t, find.text('Enfermos y observaciones'));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Hubo personas enfermas\?: Sí')));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Se oró por ellas\?: Sí')));
    await escribir(t, campo('Observaciones'), 'Algo');
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    expect(repo.culto!['ofrenda'], 5000);
    expect(repo.asistentes, hasLength(2));
    await cerrar(t);
    expect(find.text(pregunta), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
    // Otra vez, ahora guardando el segundo (cuando ya se fue el aviso del primero).
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    repo.culto = null;
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await escribir(t, campo('Ofrenda (pesos)'), '5000');
    await pulsar(t, find.text('Enfermos y observaciones'));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Hubo personas enfermas\?: Sí')));
    await escribir(t, campo('Observaciones'), 'Algo');
    await pulsar(t, find.text('Nombres de asistentes'));
    await escribir(t, campo('Nombre del hermano'), 'Ana Ruiz');
    await pulsar(t, find.byTooltip('Agregar').first);
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    await tocar(t, 'Carrera 21 # 17-08');
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(repo.culto, {
      'zona_id': 'z1', 'fecha': hoyIso(), 'direccion': 'Carrera 21 # 17-08', 'dueno_casa': null, 'lat': _enZona2.latitude, 'lon': _enZona2.longitude,
      'precision_m': null, 'hermanos_sin_nombre': 0, 'amigos_sin_nombre': 0, 'ninos': 0, 'ofrenda': 0, 'hubo_enfermos': false, 'se_oro_enfermos': false,
      'observaciones': null,
    });
    expect(repo.asistentes, isEmpty);
  });

  testWidgets('si cambia el texto, la respuesta de la búsqueda anterior se descarta', (t) async {
    await abrir(t);
    await escribir(t, campo('Dirección de la casa'), 'Calle 9 # 1-2');
    await tocar(t, 'Ubicar esta dirección');
    await escribir(t, campo('Dirección de la casa'), 'Calle 9 # 1-25');
    expect(find.text('Buscando...'), findsNothing);
    repo.busqueda!.complete((punto: _enZona2, mensaje: 'Ubicada tarde'));
    await t.pump();
    expect(marcado(t), isNull);
    expect(find.text('Ubicada tarde'), findsNothing);
    await t.pump(const Duration(seconds: 2));
    expect(repo.busquedas, 2);
  });

  testWidgets('una búsqueda automática descartada se puede repetir con el mismo texto', (t) async {
    await abrir(t);
    await escribir(t, campo('Dirección de la casa'), 'Calle 9 # 1-2');
    await t.pump(const Duration(seconds: 2));
    expect(repo.busquedas, 1);
    await tocar(t, 'Cambiar');
    await t.pumpAndSettle();
    t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z2');
    await t.pump();
    // Al salir del campo vuelve a buscar.
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    expect(repo.busquedas, 2);
  });

  testWidgets('si cambia la dirección de una casa reciente, avisa de dónde es el punto', (t) async {
    const aviso = 'El punto es de Calle 18B # 19-30. Verifique que sea la casa.';
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    expect(find.text(aviso), findsNothing);
    await escribir(t, campo('Dirección de la casa'), 'Calle 18B # 19-40');
    expect(find.text(aviso), findsOneWidget);
    expect(marcado(t), _enZona1);
    await escribir(t, campo('Dirección de la casa'), 'calle 18b # 19-30');
    expect(find.text(aviso), findsNothing);
    await escribir(t, campo('Dirección de la casa'), 'Otra');
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(_enZona1);
    await t.pump();
    expect(find.text(aviso), findsNothing);
  });

  testWidgets('una casa sin dueño no borra el dueño escrito, pero sí el que puso otra casa', (t) async {
    String dueno() => t.widget<TextField>(campo('Nombre del dueño')).controller!.text;
    await abrir(t);
    await pulsar(t, find.text('Dueño de la casa'));
    await escribir(t, campo('Nombre del dueño'), 'Don José');
    await pulsar(t, find.text('Carrera 21 # 17-08'));
    expect(dueno(), 'Don José');
    await pulsar(t, find.text('Calle 18B # 19-30'));
    expect(dueno(), 'Hna. Rosa');
    await pulsar(t, find.text('Carrera 21 # 17-08'));
    expect(dueno(), '');
  });

  testWidgets('lectores de pantalla: casa elegida y encabezados separados del contenido', (t) async {
    final semantica = t.ensureSemantics();
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    expect(t.getSemantics(find.text('Calle 18B # 19-30').first), isSemantics(isSelected: true, isButton: true));
    await t.ensureVisible(find.text('Dueño de la casa'));
    await t.pumpAndSettle();
    expect(t.getSemantics(find.text('Dueño de la casa')), isSemantics(isButton: true, label: 'Dueño de la casa\nHna. Rosa'));
    expect(t.getSemantics(find.text('Niños')).label, 'Niños');
    semantica.dispose();
  });

  testWidgets('con zona fija y sin zona en el perfil, el error de zona se ve', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona), const [], const [], const []);
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: FormularioCulto(sesion: sesion)));
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(find.text('Elija la zona').hitTestable(), findsOneWidget);
  });

  testWidgets('el culto completo cabe en 360 px con letra 1.3', (t) async {
    await abrir(t, letra: 1.3, registro: _registro);
    expect(t.takeException(), isNull);
    await tocar(t, 'Guardar corrección');
    await t.pumpAndSettle();
    await escribir(t, find.widgetWithText(TextFormField, '12'), '123');
    await cerrar(t);
    expect(t.takeException(), isNull);
    await pulsar(t, find.text('Salir'));
    await abrir(t, letra: 1.3);
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    await tocar(t, 'Calle 18B # 19-30');
    await escribir(t, campo('Dirección de la casa'), 'Otra dirección bien larga para el aviso # 19-40');
    await pulsar(t, find.text('Nombres de asistentes'));
    await pulsar(t, find.text('Dueño de la casa'));
    await pulsar(t, find.text('Enfermos y observaciones'));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Hubo personas enfermas\?: Sí')));
    expect(t.takeException(), isNull);
  });


  testWidgets('en el mismo formulario, registrar otro no hereda nada de lo llenado', (t) async {
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    for (var n = 0; n < 3; n++) {
      await escribir(t, find.descendant(of: find.byType(Contador).at(n), matching: find.byType(TextField)), '${n + 2}');
    }
    await escribir(t, campo('Ofrenda (pesos)'), '5000');
    await pulsar(t, find.text('Nombres de asistentes'));
    await escribir(t, campo('Nombre del hermano'), 'Ana Ruiz');
    await pulsar(t, find.byTooltip('Agregar').first);
    await escribir(t, campo('Nombre del amigo'), 'Luis Gil');
    await pulsar(t, find.byTooltip('Agregar').last);
    await escribir(t, campo('Teléfono (opcional)'), '3001112233');
    await pulsar(t, find.text('Dueño de la casa'));
    await escribir(t, campo('Nombre del dueño'), 'Don José');
    await pulsar(t, find.text('Enfermos y observaciones'));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Hubo personas enfermas\?: Sí')));
    await pulsar(t, find.bySemanticsLabel(RegExp(r'Se oró por ellas\?: Sí')));
    await escribir(t, campo('Observaciones'), 'Algo');
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    expect(repo.culto, containsPair('se_oro_enfermos', true));
    expect(repo.asistentes, hasLength(2));
    repo.culto = null;
    await pulsar(t, find.text('Carrera 21 # 17-08'));
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(repo.culto, {
      'zona_id': 'z1', 'fecha': hoyIso(), 'direccion': 'Carrera 21 # 17-08', 'dueno_casa': null, 'lat': _enZona2.latitude, 'lon': _enZona2.longitude,
      'precision_m': null, 'hermanos_sin_nombre': 0, 'amigos_sin_nombre': 0, 'ninos': 0, 'ofrenda': 0, 'hubo_enfermos': false, 'se_oro_enfermos': false,
      'observaciones': null,
    });
    expect(repo.asistentes, isEmpty);
  });

  testWidgets('quitar el aviso de la casa no crea de nuevo los botones ni el mapa', (t) async {
    await abrir(t);
    await tocar(t, 'Carrera 21 # 17-08');
    await escribir(t, campo('Dirección de la casa'), 'Otra');
    final antes = [for (final tipo in [BotonDireccion, MapaConCasa]) t.state(find.byType(tipo))];
    final boton = t.element(find.byType(BotonUbicacion));
    // Un punto dentro de la zona quita a la vez los dos avisos.
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(_enZona1);
    await t.pumpAndSettle();
    expect(find.textContaining('El punto es de'), findsNothing);
    expect(find.textContaining('fuera de'), findsNothing);
    expect([for (final tipo in [BotonDireccion, MapaConCasa]) t.state(find.byType(tipo))], antes);
    expect(t.element(find.byType(BotonUbicacion)), same(boton));
  });

  Future<void> escribirNombres(WidgetTester t) async {
    await pulsar(t, find.text('Nombres de asistentes'));
    await escribir(t, campo('Nombre del hermano'), ' Ana Ruiz ');
    await escribir(t, campo('Nombre del amigo'), 'Luis Gil');
  }

  testWidgets('un nombre escrito sin agregar cuenta como cambio y no se pierde al plegar', (t) async {
    await abrir(t);
    await escribirNombres(t);
    await pulsar(t, find.text('Nombres de asistentes'));
    expect(find.byType(TextField).evaluate().length, lessThan(8));
    await cerrar(t);
    expect(find.text(pregunta), findsOneWidget);
    await pulsar(t, find.text('Seguir aquí'));
    await pulsar(t, find.text('Nombres de asistentes'));
    expect(t.widget<TextField>(campo('Nombre del amigo')).controller!.text, 'Luis Gil');
  });

  testWidgets('al guardar se agregan los nombres escritos, sin repetir, y quedan a la vista si falla', (t) async {
    await abrir(t);
    await escribirNombres(t);
    await pulsar(t, find.byTooltip('Agregar').first);
    await escribir(t, campo('Nombre del hermano'), 'ana ruiz');
    await pulsar(t, find.text('Nombres de asistentes'));
    // Falta la dirección: no guarda, pero el amigo ya está en la lista (una vez) y la parte abierta.
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(repo.culto, isNull);
    expect(find.text('Ana Ruiz'), findsOneWidget);
    expect(find.text('Luis Gil'), findsOneWidget);
    expect(find.textContaining('ya está en la lista'), findsNothing);
    expect(t.widget<TextField>(campo('Nombre del hermano')).controller!.text, isEmpty);
    expect(t.widget<TextField>(campo('Nombre del amigo')).controller!.text, isEmpty);
    await pulsar(t, find.text('Calle 18B # 19-30'));
    await escribir(t, campo('Nombre del amigo'), 'Marta Paz');
    await tocar(t, 'Guardar y registrar otro');
    await t.pumpAndSettle();
    expect(repo.asistentes, [
      {'tipo': 'hermano', 'nombre': 'Ana Ruiz', 'telefono': null},
      {'tipo': 'amigo', 'nombre': 'Luis Gil', 'telefono': null},
      {'tipo': 'amigo', 'nombre': 'Marta Paz', 'telefono': null},
    ]);
    await pulsar(t, find.text('Nombres de asistentes'));
    expect(t.widget<TextField>(campo('Nombre del amigo')).controller!.text, isEmpty);
    await cerrar(t);
    expect(find.text(pregunta), findsNothing);
  });


  void marcar(WidgetTester t, LatLng p) => t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(p);

  testWidgets('si el punto cambia la zona se dice debajo del mapa, hasta que deja de ser así', (t) async {
    final cambio = find.textContaining('La casa queda en');
    await abrir(t);
    marcar(t, _enZona1);
    await t.pumpAndSettle();
    expect(cambio, findsNothing);
    Future<void> pasarALaZona2() async {
      marcar(t, _enZona2);
      await t.pumpAndSettle();
      expect(find.text('La casa queda en Zona 2: se guardará en esa zona.'), findsOneWidget);
      expect(find.textContaining('fuera de'), findsNothing);
    }

    Future<void> volverAMano() async {
      t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z1');
      await t.pumpAndSettle();
      expect(cambio, findsNothing);
      expect(find.textContaining('fuera de Zona 1'), findsOneWidget);
    }

    await pasarALaZona2();
    expect(t.getRect(cambio).top, greaterThan(t.getRect(find.byType(MapaBase)).bottom));
    // Otro punto de la misma zona ya no la cambia.
    marcar(t, const LatLng(10.006, -73.895));
    await t.pumpAndSettle();
    expect(cambio, findsNothing);
    await pulsar(t, find.text('Cambiar'));
    await volverAMano();
    await pasarALaZona2();
    await volverAMano();
    await pasarALaZona2();
    await pulsar(t, find.text('Carrera 21 # 17-08'));
    expect(cambio, findsNothing);
    await volverAMano();
    await pasarALaZona2();
    await pulsar(t, find.text('Guardar y registrar otro'));
    expect(repo.culto!['zona_id'], 'z2');
    expect(cambio, findsNothing);
  });

  testWidgets('con zona fija, un punto de otra zona solo avisa que queda fuera', (t) async {
    await abrir(t, rol: Rol.liderZona);
    marcar(t, _enZona2);
    await t.pumpAndSettle();
    expect(find.textContaining('La casa queda en'), findsNothing);
    expect(find.textContaining('fuera de Zona 1'), findsOneWidget);
  });

  testWidgets('junto a los nombres se ve la suma, y los totales cuentan el nombre escrito sin agregar', (t) async {
    await abrir(t);
    await escribir(t, find.descendant(of: find.byType(Contador).first, matching: find.byType(TextField)), '10');
    await pulsar(t, find.text('Nombres de asistentes'));
    expect(find.textContaining('Se suman a los números'), findsNothing);
    await escribir(t, campo('Nombre del hermano'), 'Ana Ruiz');
    expect(find.text('Se suman a los números de arriba: 10 sin nombre + 1 con nombre = 11 hermanos.'), findsOneWidget);
    expect(find.text('11 personas'), findsOneWidget);
    await pulsar(t, find.byTooltip('Agregar').first);
    expect(find.text('11 personas'), findsOneWidget);
    // Repetido: al guardar no entra, así que tampoco cuenta.
    await escribir(t, campo('Nombre del hermano'), 'ana ruiz');
    expect(find.text('11 personas'), findsOneWidget);
    await escribir(t, campo('Nombre del hermano'), 'Beto Paz');
    await escribir(t, campo('Nombre del amigo'), 'Luis Gil');
    expect(find.text('Se suman a los números de arriba: 10 sin nombre + 2 con nombre = 12 hermanos.'), findsOneWidget);
    expect(find.text('Se suman a los números de arriba: 0 sin nombre + 1 con nombre = 1 amigo.'), findsOneWidget);
    expect(find.text('Total: 12 hermanos y 1 amigo'), findsOneWidget);
    expect(find.text('13 personas'), findsOneWidget);
    await pulsar(t, find.text('Calle 18B # 19-30'));
    await pulsar(t, find.text('Guardar culto'));
    expect(repo.culto!['hermanos_sin_nombre'], 10);
    expect(repo.asistentes, hasLength(3));
  });

  testWidgets('«Ubicada como» se quita al escribir otra dirección, elegir otra casa o mover el punto', (t) async {
    const ubicada = 'Ubicada como «Calle 9 # 1-2».';
    Future<void> ubicar() async {
      await escribir(t, campo('Dirección de la casa'), 'Calle 9 # 1-2');
      await pulsar(t, find.text('Ubicar esta dirección'));
      repo.busqueda!.complete((punto: _enZona1, mensaje: ubicada));
      await t.pumpAndSettle();
      expect(find.text(ubicada), findsOneWidget);
    }

    await abrir(t);
    await ubicar();
    await escribir(t, campo('Dirección de la casa'), 'Calle 9 # 1-25');
    expect(find.text(ubicada), findsNothing);
    await ubicar();
    await pulsar(t, find.text('Carrera 21 # 17-08'));
    expect(find.text(ubicada), findsNothing);
    await ubicar();
    marcar(t, const LatLng(10.006, -73.994));
    await t.pump();
    expect(find.text(ubicada), findsNothing);
  });

  for (final (caso, respuesta) in [
    ('tarda', (LatLng _) => Completer<({List<LatLng>? contorno, String fuente})>().future),
    ('falla', (LatLng _) => Future<({List<LatLng>? contorno, String fuente})>.error(Exception('sin red'))),
  ]) {
    testWidgets('si la búsqueda de la casa $caso, no queda resaltada la del punto anterior', (t) async {
      MapaBase mapa() => t.widget<MapaBase>(find.byType(MapaBase));
      repo.casa = (_) async => (contorno: const [LatLng(10.0049, -73.9951), LatLng(10.0049, -73.9949), LatLng(10.0051, -73.9949)], fuente: 'microsoft');
      await abrir(t);
      marcar(t, _enZona1);
      await t.pumpAndSettle();
      expect(mapa().casaMarcador, isNotNull);
      expect(find.textContaining('Casa detectada'), findsOneWidget);
      repo.casa = respuesta;
      marcar(t, const LatLng(10.006, -73.994));
      await t.pumpAndSettle();
      // Sin casa, el mapa pinta la marca del punto.
      expect(mapa().casaMarcador, isNull);
      expect(mapa().marcador, const LatLng(10.006, -73.994));
      expect(find.textContaining('Casa detectada'), findsNothing);
    });
  }

  for (final (nombre, segundo) in [('dos toques en «Guardar culto»', 'Guardar culto'), ('un toque en cada botón de guardar', 'Guardar y registrar otro')]) {
    testWidgets('$nombre antes del siguiente cuadro guardan una sola vez', (t) async {
      repo.guardando = Completer();
      await abrir(t);
      await tocar(t, 'Calle 18B # 19-30');
      await t.tap(find.text('Guardar culto'));
      await t.tap(find.text(segundo));
      expect(repo.enviados, 1);
      repo.guardando!.complete();
      await t.pumpAndSettle();
      expect(repo.enviados, 1);
      expect(resultado, true);
    });
  }

  const noSePudo = 'No se pudo guardar. Revise el internet; lo escrito no se ha perdido.';

  testWidgets('sin respuesta al corregir, el aviso de siempre: repetir una corrección no duplica nada', (t) async {
    repo.falla = const SinRespuesta();
    await abrir(t, registro: {..._registro, 'culto_asistentes': const []});
    await tocar(t, 'Guardar corrección');
    await t.pumpAndSettle();
    expect(find.text(noSePudo), findsOneWidget);
    expect(find.text('Entendido'), findsNothing);
  });

  testWidgets('lo que seguro no se guardó lleva el aviso de siempre, también al crear', (t) async {
    repo.falla = Exception('sin red');
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(find.text(noSePudo), findsOneWidget);
    expect(find.text('Entendido'), findsNothing);
  });

  testWidgets('sin permiso, solo habla de corregir al corregir', (t) async {
    repo.falla = const SinPermiso();
    await abrir(t);
    await tocar(t, 'Calle 18B # 19-30');
    await tocar(t, 'Guardar culto');
    await t.pumpAndSettle();
    expect(find.text('No tiene permiso para guardar este culto.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    await tocar(t, 'Salir');
    await t.pumpAndSettle();
    await abrir(t, registro: {..._registro, 'culto_asistentes': const []});
    await tocar(t, 'Guardar corrección');
    await t.pumpAndSettle();
    expect(find.text('No tiene permiso para corregir este registro.'), findsOneWidget);
  });
}
