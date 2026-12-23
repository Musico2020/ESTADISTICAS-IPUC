import 'dart:async';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_hogar.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_persona.dart';
import 'package:evangelismo_ipuc/pantallas/formulario_reporte.dart';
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
  Completer<({LatLng? punto, String mensaje})>? busqueda;
  Object? falla;
  Map<String, dynamic>? fila;
  List<Map<String, dynamic>>? integrantes;
  List<String>? elegidas;
  List<Map<String, String>>? casos;
  String? id;
  int guardados = 0;
  int enviados = 0;
  /// Con valor, el guardado queda en espera hasta completarlo.
  Completer<void>? guardando;

  Future<void> _guardar() async {
    enviados++;
    await guardando?.future;
    if (falla != null) throw falla!;
    guardados++;
  }

  @override
  Future<List<Fila>> registros(ConfigSeccion c, {String? desde, String? hasta, String? zona}) async => [];
  @override
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => db.channel('prueba-$tabla');
  @override
  Future<void> dejarDeEscuchar(RealtimeChannel canal) async {}
  @override
  Future<({List<LatLng>? contorno, String fuente})> casaEn(LatLng p) async => (contorno: null, fuente: 'estimada');
  @override
  Future<({LatLng? punto, String mensaje})> ubicarDireccion(String texto) => (busqueda = Completer()).future;
  @override
  Future<String> guardarHogar(Map<String, dynamic> hogar, List<Map<String, dynamic>> i) async {
    await _guardar();
    fila = hogar;
    integrantes = i;
    return 'h';
  }
  @override
  Future<String> guardarPersona(Map<String, dynamic> f) async {
    await _guardar();
    fila = f;
    return 'p';
  }
  @override
  Future<void> corregirPersona(String i, Map<String, dynamic> f) async {
    await _guardar();
    id = i;
    fila = f;
  }
  @override
  Future<String> guardarReporte(Map<String, dynamic> r, List<String> m, List<Map<String, String>> c, {String? id}) async {
    await _guardar();
    fila = r;
    elegidas = m;
    casos = c;
    this.id = id;
    return 'r';
  }
}

/// Cuadrado de 0,01 grados con la esquina suroeste en (10, lon).
Area _area(double lon, [double lado = 0.01]) => [
      [
        [LatLng(10, lon), LatLng(10, lon + lado), LatLng(10 + lado, lon + lado), LatLng(10 + lado, lon)],
      ],
    ];
Zona _zona(String id, int n, double lon) => Zona(id: id, numero: n, nombre: 'Zona $n', sectorId: null, color: '#1D3A86', area: _area(lon));
Manzana _manzana(String id, String zona, String codigo, double lon) => Manzana(id: id, zonaId: zona, codigo: codigo, area: _area(lon, 0.002), activa: true);

const _enZona1 = LatLng(10.005, -73.995);
const _enZona2 = LatLng(10.005, -73.895);
const _enM1 = LatLng(10.001, -73.999);
const _enM2 = LatLng(10.001, -73.996);

const _integranteVacio = {
  'id': null, 'telefono': null, 'enfermo': false, 'pide_oracion': false, 'peticion': null, 'entrego_vida': false, 'estado_seguimiento': 'nuevo',
  'colegio': null, 'grado': null, 'salud': null, 'talla': null, 'escuela_dominical': false,
};

Map<String, dynamic> _hogar({List<Map<String, dynamic>>? personas, Map<String, dynamic> extra = const {}}) => {
      'id': 'h1', 'zona_id': 'z1', 'familia': 'Familia Ruiz', 'direccion': 'Calle 1 # 2-3', 'lat': 10.005, 'lon': -73.995, 'precision_m': 6,
      'telefono': null, 'atendio': null, 'calamidad': null, 'pide_oracion': false, 'peticion': null, 'autorizacion_menores': false,
      'estado_seguimiento': 'nuevo', 'notas': null,
      'personas': personas ?? [{'id': 'p1', 'nombre': 'Ana Ruiz', 'edad': 40, 'parentesco': 'Madre', 'estado_seguimiento': 'nuevo'}],
      ...extra,
    };

Map<String, dynamic> _persona([Map<String, dynamic> extra = const {}]) => {
      'id': 'p9', 'zona_id': 'z1', 'nombre': 'Luis Gil', 'edad': null, 'telefono': null, 'direccion': null, 'lat': null, 'lon': null, 'familia': null,
      'calamidad': null, 'enfermo': false, 'pide_oracion': false, 'peticion': null, 'entrego_vida': false, 'estado_seguimiento': 'nuevo', 'notas': null,
      ...extra,
    };

Map<String, dynamic> _reporte([Map<String, dynamic> extra = const {}]) => {
      'id': 'r1', 'zona_id': 'z1', 'fecha_jornada': '2026-12-16', 'responsable_nombre': 'Ana Ruiz', 'coordinador_nombre': 'Luis Gil', 'direccion': null,
      'hogares_visitados': 3, 'personas_contactadas': 5, 'personas_aceptan_visita': 1, 'nombres_visita': null, 'resultado_espiritual': 'Bien',
      'evangelismo_ninos': false, 'ninos_alcanzados': null, 'receptividad': 4, 'dificultad': 'ninguna', 'dificultad_otra': null, 'sugerencias': null,
      'reporte_manzanas': [{'manzana_id': 'm1'}], 'casos_especiales': <Map<String, dynamic>>[],
      ...extra,
    };

void main() {
  late _Repo repo;
  Completer<(LatLng?, int?, String?)>? gps;
  Object? resultado;

  setUp(() {
    resultado = 'sin cerrar';
    repo = _Repo();
    gps = null;
  });

  Future<(LatLng?, int?, String?)> pedirGps() => (gps = Completer()).future;

  Future<void> abrir(WidgetTester t, Widget Function(Sesion) formulario, {Rol rol = Rol.administrador, String? zona = 'z1', double letra = 1}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: rol, zonaId: zona), [_zona('z1', 1, -74), _zona('z2', 2, -73.9)], const [],
        [_manzana('m1', 'z1', 'Z01-001', -74), _manzana('m2', 'z1', 'Z01-002', -73.997)]);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: h!),
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () async => resultado = await Navigator.of(c).push<Object?>(MaterialPageRoute(builder: (_) => formulario(sesion))),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
  }

  Widget hogar(Sesion s, [Map<String, dynamic>? r]) => FormularioHogar(sesion: s, registro: r, gps: pedirGps);
  Widget amigo(Sesion s, [Map<String, dynamic>? r]) => FormularioPersona(sesion: s, registro: r, gps: pedirGps);
  Widget jornada(Sesion s, [Map<String, dynamic>? r]) => FormularioReporte(sesion: s, registro: r);

  Future<void> tocar(WidgetTester t, Object que, [int n = 0]) async {
    final f = que is Finder ? que : find.text(que as String);
    await t.ensureVisible(f.at(n));
    await t.pumpAndSettle();
    await t.tap(f.at(n));
    await t.pumpAndSettle();
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextField, etiqueta);
  String texto(WidgetTester t, String etiqueta, [int n = 0]) => t.widget<TextField>(campo(etiqueta).at(n)).controller!.text;
  Future<void> escribir(WidgetTester t, String etiqueta, String valor, [int n = 0]) async {
    await t.enterText(campo(etiqueta).at(n), valor);
    await t.pump();
  }

  Future<void> contar(WidgetTester t, String etiqueta, String valor) async {
    await t.enterText(find.descendant(of: find.byWidgetPredicate((w) => w is Contador && w.etiqueta == etiqueta), matching: find.byType(TextField)), valor);
    t.widget<Contador>(find.byWidgetPredicate((w) => w is Contador && w.etiqueta == etiqueta)).alCambiar!();
    await t.pump();
  }

  Future<void> siNo(WidgetTester t, String pregunta, [int n = 0, bool v = true]) async {
    t.widget<SiNo>(find.byWidgetPredicate((w) => w is SiNo && w.pregunta == pregunta).at(n)).alCambiar(v);
    await t.pumpAndSettle();
  }

  Future<void> casilla(WidgetTester t, String parte, [bool v = true]) async {
    t.widget<Casilla>(find.byWidgetPredicate((w) => w is Casilla && w.texto.contains(parte))).alCambiar(v);
    await t.pumpAndSettle();
  }

  Future<void> elegir(WidgetTester t, String etiqueta, String? valor, [int n = 0]) async {
    t.widget<Desplegable>(find.byWidgetPredicate((w) => w is Desplegable && w.etiqueta == etiqueta).at(n)).alCambiar(valor);
    await t.pumpAndSettle();
  }

  LatLng? marcado(WidgetTester t) => t.widget<BotonUbicacion>(find.byType(BotonUbicacion)).ubicacion;
  Future<void> tocarMapa(WidgetTester t, LatLng p) async {
    t.widget<MapaBase>(find.byType(MapaBase)).alTocar!(p);
    await t.pumpAndSettle();
  }

  Future<void> cerrar(WidgetTester t) async {
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
  }

  Future<void> esperarAviso(WidgetTester t) async {
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  }

  /// Cada cambio, solo, sobre el formulario recién abierto: al cerrar tiene que preguntar.
  Future<void> preguntaCadaCambio(WidgetTester t, Widget Function(Sesion) formulario, Map<String, Future<void> Function()> cambios) async {
    for (final MapEntry(key: nombre, value: cambiar) in cambios.entries) {
      await abrir(t, formulario);
      await cambiar();
      await t.pumpAndSettle();
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsOneWidget, reason: 'cambiar solo «$nombre»');
      await tocar(t, 'Salir');
    }
  }

  Future<void> cambiarZona(WidgetTester t) async {
    await tocar(t, 'Cambiar');
    t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z2');
    await t.pumpAndSettle();
  }

  /// Guarda uno nuevo, ya lleno, y [corregir] sin que llegue respuesta: solo el nuevo pide mirar en Registros. Se mira
  /// en [seccion] y, al volver, el formulario sigue como estaba y guarda [escrito].
  Future<void> sinRespuesta(WidgetTester t, String boton, String seccion, Map<String, dynamic> escrito, Widget Function(Sesion) corregir) async {
    repo.falla = const SinRespuesta();
    await tocar(t, boton);
    expect(find.text('No llegó respuesta y puede que sí se haya guardado. Mire en Registros antes de guardarlo otra vez.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tocar(t, 'Entendido');
    expect(find.text('Entendido'), findsNothing);
    await tocar(t, boton);
    await tocar(t, 'Ver Registros');
    expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, seccion)).selected, isTrue);
    // Atrás del celular: vuelve sin el cuadro y sin preguntar si sale sin guardar.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    repo.falla = null;
    await tocar(t, boton);
    expect(repo.fila, escrito);
    expect(repo.enviados, 3);
    expect(resultado, true);
    repo.falla = const SinRespuesta();
    await abrir(t, corregir);
    await tocar(t, 'Guardar corrección');
    expect(find.text('No se pudo guardar. Revise el internet; lo escrito no se ha perdido.'), findsOneWidget);
    expect(find.text('Entendido'), findsNothing);
  }

  /// Con el formulario lleno: si el punto cambia la zona se dice debajo del mapa, hasta que deja de ser así.
  Future<void> avisaCambioDeZona(WidgetTester t, Future<void> Function() abrirMapa) async {
    final cambio = find.textContaining('La casa queda en');
    void volverAMano() => t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z1');
    await abrirMapa();
    await tocarMapa(t, _enZona1);
    expect(cambio, findsNothing);
    await tocarMapa(t, _enZona2);
    expect(find.text('La casa queda en Zona 2: se guardará en esa zona.'), findsOneWidget);
    expect(t.getRect(cambio).top, greaterThan(t.getRect(find.byType(MapaBase)).bottom));
    await tocarMapa(t, const LatLng(10.006, -73.895));
    expect(cambio, findsNothing);
    await tocar(t, 'Cambiar');
    volverAMano();
    await tocarMapa(t, _enZona2);
    expect(cambio, findsOneWidget);
    volverAMano();
    await t.pumpAndSettle();
    expect(cambio, findsNothing);
    await tocarMapa(t, _enZona2);
    expect(cambio, findsOneWidget);
    await tocar(t, 'Guardar y registrar otro');
    expect(repo.fila!['zona_id'], 'z2');
    await abrirMapa();
    expect(cambio, findsNothing);
  }

  /// Quien no elige la zona la ve como texto, sin un «Cambiar» que no cambia nada. Si no tiene, el error se ve.
  Future<void> zonaFija(WidgetTester t, Widget Function(Sesion) formulario, String boton) async {
    await abrir(t, formulario, rol: Rol.liderZona);
    expect(find.text('Cambiar'), findsNothing);
    expect(find.text('Zona 1').hitTestable(), findsOneWidget);
    await cerrar(t);
    await abrir(t, formulario, rol: Rol.liderZona, zona: null);
    expect(find.text('Sin zona'), findsOneWidget);
    await tocar(t, boton);
    expect(repo.enviados, 0);
    expect(find.text('Elija la zona').hitTestable(), findsOneWidget);
  }

  /// Dos toques antes del siguiente cuadro.
  Future<void> dosToques(WidgetTester t, String boton) async {
    repo.guardando = Completer();
    await t.ensureVisible(find.text(boton));
    await t.pumpAndSettle();
    await t.tap(find.text(boton));
    await t.tap(find.text(boton));
    expect(repo.enviados, 1);
    repo.guardando!.complete();
    await t.pumpAndSettle();
    expect(repo.guardados, 1);
    expect(resultado, true);
  }

  group('hogar', () {
    Future<void> minimo(WidgetTester t, {String edad = '30'}) async {
      await escribir(t, 'Familia', 'Familia Pérez');
      await escribir(t, 'Dirección', 'Calle 17 # 20-15');
      await escribir(t, 'Nombre completo', 'Rosa Pérez');
      await escribir(t, 'Edad', edad);
      await elegir(t, 'Parentesco', 'Madre');
    }

    const hogarMinimo = {
      'zona_id': 'z1', 'familia': 'Familia Pérez', 'direccion': 'Calle 17 # 20-15', 'lat': null, 'lon': null, 'precision_m': null,
      'telefono': null, 'atendio': null, 'calamidad': null, 'pide_oracion': false, 'peticion': null, 'autorizacion_menores': false,
      'estado_seguimiento': 'nuevo', 'notas': null,
    };
    const unico = {..._integranteVacio, 'nombre': 'Rosa Pérez', 'edad': 30, 'parentesco': 'Madre'};

    Future<void> llenarTodo(WidgetTester t) async {
      await minimo(t);
      await tocar(t, 'Usar mi ubicación (opcional)');
      gps!.complete((_enZona1, 5, null));
      await t.pumpAndSettle();
      await tocar(t, 'Más datos');
      await escribir(t, 'Teléfono', '3001112233');
      await siNo(t, '¿Está enfermo?');
      await siNo(t, '¿Pide oración?');
      await escribir(t, 'Petición de oración', 'Salud');
      await siNo(t, '¿Se entregó a Cristo?');
      await elegir(t, 'Seguimiento', 'en_seguimiento');
      await tocar(t, 'Agregar integrante');
      await escribir(t, 'Nombre completo', 'Juan Pérez', 1);
      await escribir(t, 'Edad', '9', 1);
      await elegir(t, 'Parentesco', 'Hijo', 1);
      await tocar(t, 'Más datos', 1);
      await escribir(t, 'Colegio', 'Colegio Central');
      await escribir(t, 'Grado', '3°');
      await escribir(t, 'Talla de ropa', '10');
      await escribir(t, 'Salud o cuidados', 'Asma');
      await siNo(t, '¿Va a la escuela dominical?');
      await casilla(t, 'autorizó');
      await tocar(t, 'Contacto del hogar');
      await escribir(t, 'Teléfono del hogar', '3009998877');
      await escribir(t, 'Quién recibió la visita', 'La abuela');
      await tocar(t, 'Necesidad y seguimiento');
      await escribir(t, 'Calamidad o necesidad', 'Creciente');
      await siNo(t, '¿El hogar pide oración?');
      await escribir(t, 'Petición del hogar', 'Vivienda');
      await elegir(t, 'Seguimiento del hogar', 'congregado');
      await escribir(t, 'Notas', 'Volver');
    }

    testWidgets('envía el hogar completo y, al registrar otro, el segundo no hereda nada', (t) async {
      await abrir(t, hogar);
      await llenarTodo(t);
      expect(find.text('2 integrantes (1 menor)'), findsOneWidget);
      await tocar(t, 'Guardar y registrar otro');
      expect(repo.fila, {
        ...hogarMinimo, 'lat': _enZona1.latitude, 'lon': _enZona1.longitude, 'precision_m': 5, 'telefono': '3009998877', 'atendio': 'La abuela',
        'calamidad': 'Creciente', 'pide_oracion': true, 'peticion': 'Vivienda', 'autorizacion_menores': true, 'estado_seguimiento': 'congregado', 'notas': 'Volver',
      });
      expect(repo.integrantes, [
        {...unico, 'telefono': '3001112233', 'enfermo': true, 'pide_oracion': true, 'peticion': 'Salud', 'entrego_vida': true, 'estado_seguimiento': 'en_seguimiento'},
        {..._integranteVacio, 'nombre': 'Juan Pérez', 'edad': 9, 'parentesco': 'Hijo', 'colegio': 'Colegio Central', 'grado': '3°', 'salud': 'Asma', 'talla': '10', 'escuela_dominical': true},
      ]);
      expect(find.text('Hogar guardado. Ya puede registrar el siguiente.'), findsOneWidget);
      expect(texto(t, 'Familia'), isEmpty);
      expect(find.text('1 integrante'), findsOneWidget);
      expect(campo('Teléfono del hogar'), findsNothing);
      expect(marcado(t), isNull);
      await esperarAviso(t);
      await minimo(t);
      await tocar(t, 'Guardar hogar');
      expect(repo.fila, hogarMinimo);
      expect(repo.integrantes, [unico]);
      expect(find.text('Hogar guardado con 1 integrante.'), findsOneWidget);
      expect(resultado, true);
    });

    testWidgets('corregir abre lo que tiene datos y envía el id', (t) async {
      final r = _hogar(personas: [
        {'id': 'p1', 'nombre': 'Ana Ruiz', 'edad': 40, 'parentesco': 'Madre', 'estado_seguimiento': 'sin_contacto'},
        {'id': 'p2', 'nombre': 'Leo Ruiz', 'edad': 8, 'parentesco': 'Hijo', 'estado_seguimiento': 'nuevo', 'grado': '2°'},
      ], extra: {'autorizacion_menores': true, 'estado_seguimiento': 'en_seguimiento', 'atendio': 'Ana'});
      await abrir(t, (s) => hogar(s, r));
      expect(find.text('Guardar y registrar otro'), findsNothing);
      expect(find.byWidgetPredicate((w) => w is Desplegable && w.etiqueta == 'Seguimiento'), findsNWidgets(2));
      expect(campo('Grado'), findsOneWidget);
      expect(campo('Quién recibió la visita'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Desplegable && w.etiqueta == 'Seguimiento del hogar'), findsOneWidget);
      expect(find.textContaining('±6 m'), findsOneWidget);
      await tocar(t, 'Guardar corrección');
      expect(repo.fila, {
        ...hogarMinimo, 'id': 'h1', 'familia': 'Familia Ruiz', 'direccion': 'Calle 1 # 2-3', 'lat': 10.005, 'lon': -73.995, 'precision_m': 6,
        'atendio': 'Ana', 'autorizacion_menores': true, 'estado_seguimiento': 'en_seguimiento',
      });
      expect(repo.integrantes, [
        {..._integranteVacio, 'id': 'p1', 'nombre': 'Ana Ruiz', 'edad': 40, 'parentesco': 'Madre', 'estado_seguimiento': 'sin_contacto'},
        {..._integranteVacio, 'id': 'p2', 'nombre': 'Leo Ruiz', 'edad': 8, 'parentesco': 'Hijo', 'grado': '2°'},
      ]);
      expect(resultado, true);
    });

    testWidgets('al fallar se abren los plegados con error y se muestra el primero', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await tocar(t, 'Más datos');
      await escribir(t, 'Teléfono', '12');
      await tocar(t, 'Más datos');
      await tocar(t, 'Contacto del hogar');
      await escribir(t, 'Teléfono del hogar', '34');
      await tocar(t, 'Contacto del hogar');
      await tocar(t, 'Necesidad y seguimiento');
      await siNo(t, '¿El hogar pide oración?');
      await tocar(t, 'Necesidad y seguimiento');
      await tocar(t, 'Guardar hogar');
      expect(repo.guardados, 0);
      expect(find.text('Teléfono de 7 a 10 dígitos').hitTestable(), findsOneWidget);
      expect(find.text('Escriba un teléfono de 7 a 10 dígitos'), findsOneWidget);
      expect(find.text('Escriba la petición de oración'), findsOneWidget);
    });

    testWidgets('quitar un integrante guardado pide confirmación y no mezcla a los demás', (t) async {
      final r = _hogar(personas: [
        {'id': 'p1', 'nombre': 'Ana', 'edad': 40, 'parentesco': 'Madre', 'estado_seguimiento': 'nuevo'},
        {'id': 'p2', 'nombre': 'Beto', 'edad': 41, 'parentesco': 'Padre', 'estado_seguimiento': 'nuevo', 'telefono': '3001112233'},
      ]);
      await abrir(t, (s) => hogar(s, r));
      await tocar(t, find.byTooltip('Quitar integrante 1'));
      expect(find.text('¿Quitar a Ana?'), findsOneWidget);
      await tocar(t, 'Cancelar');
      expect(campo('Nombre completo'), findsNWidgets(2));
      await tocar(t, find.byTooltip('Quitar integrante 1'));
      await tocar(t, 'Quitar');
      expect(texto(t, 'Nombre completo'), 'Beto');
      expect(t.widget<DropdownButton<String>>(find.byType(DropdownButton<String>).first).value, 'Padre');
      // El plegado abierto de Beto sigue siendo el suyo.
      expect(texto(t, 'Teléfono'), '3001112233');
      await tocar(t, 'Guardar corrección');
      expect(repo.integrantes!.single['id'], 'p2');
      expect(repo.integrantes!.single['parentesco'], 'Padre');
    });

    testWidgets('salir pregunta solo si cambió algo, también dentro de un integrante', (t) async {
      await abrir(t, hogar);
      await cerrar(t);
      expect(resultado, isNull);
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await abrir(t, (s) => hogar(s, _hogar()));
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await abrir(t, (s) => hogar(s, _hogar()));
      await tocar(t, 'Más datos');
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await abrir(t, (s) => hogar(s, _hogar()));
      await tocar(t, 'Más datos');
      await siNo(t, '¿Está enfermo?');
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    });

    testWidgets('cada dato que se puede cambiar, solo, hace que salir pregunte', (t) async {
      final r = _hogar(personas: [
        {'id': 'p1', 'nombre': 'Leo Ruiz', 'edad': 8, 'parentesco': 'Hijo', 'estado_seguimiento': 'nuevo', 'telefono': '3001112233', 'pide_oracion': true,
          'peticion': 'Salud', 'colegio': 'Central', 'grado': '2°', 'salud': 'Asma', 'talla': '8'},
      ], extra: {
        'telefono': '3009998877', 'atendio': 'Ana', 'calamidad': 'Creciente', 'pide_oracion': true, 'peticion': 'Vivienda', 'autorizacion_menores': true, 'notas': 'Volver',
      });
      Future<void> gpsEn(LatLng p, int precision) async {
        await tocar(t, 'Usar mi ubicación (opcional)');
        gps!.complete((p, precision, null));
      }

      await preguntaCadaCambio(t, (s) => hogar(s, r), {
        'zona': () => cambiarZona(t),
        for (final etiqueta in ['Familia', 'Dirección', 'Teléfono del hogar', 'Quién recibió la visita', 'Calamidad o necesidad', 'Petición del hogar', 'Notas',
          'Nombre completo', 'Teléfono', 'Petición de oración', 'Colegio', 'Grado', 'Talla de ropa', 'Salud o cuidados'])
          etiqueta: () => escribir(t, etiqueta, '7'),
        'edad': () => escribir(t, 'Edad', '7'),
        'pide oración del hogar': () => siNo(t, '¿El hogar pide oración?', 0, false),
        'autorización': () => casilla(t, 'autorizó', false),
        'seguimiento del hogar': () => elegir(t, 'Seguimiento del hogar', 'congregado'),
        'precisión': () => gpsEn(const LatLng(10.005, -73.995), 9),
        'parentesco': () => elegir(t, 'Parentesco', 'Nieto'),
        'enfermo': () => siNo(t, '¿Está enfermo?'),
        'pide oración': () => siNo(t, '¿Pide oración?', 0, false),
        'se entregó': () => siNo(t, '¿Se entregó a Cristo?'),
        'seguimiento': () => elegir(t, 'Seguimiento', 'congregado'),
        'escuela dominical': () => siNo(t, '¿Va a la escuela dominical?'),
        'otro integrante': () => tocar(t, 'Agregar integrante'),
      });
      // Tocar el mapa borra la precisión del GPS: sin ella guardada, solo las coordenadas pueden delatar el cambio.
      await preguntaCadaCambio(t, (s) => hogar(s, {...r, 'precision_m': null}), {
        'latitud': () => tocarMapa(t, const LatLng(10.006, -73.995)),
        'longitud': () => tocarMapa(t, const LatLng(10.005, -73.994)),
      });
    });

    testWidgets('al pasar de menor a mayor de edad la ficha del niño va vacía y no se pide autorización', (t) async {
      await abrir(t, hogar);
      await minimo(t, edad: '9');
      await tocar(t, 'Más datos');
      await escribir(t, 'Colegio', 'Central');
      await escribir(t, 'Grado', '3°');
      await escribir(t, 'Talla de ropa', '10');
      await escribir(t, 'Salud o cuidados', 'Asma');
      await siNo(t, '¿Va a la escuela dominical?');
      expect(find.text('Autorización para los menores'), findsOneWidget);
      await escribir(t, 'Edad', '30');
      await t.pumpAndSettle();
      expect(find.text('Autorización para los menores'), findsNothing);
      expect(campo('Colegio'), findsNothing);
      await tocar(t, 'Guardar hogar');
      expect(repo.integrantes, [unico]);
      expect(repo.fila, hogarMinimo);
    });

    testWidgets('volver «pide oración» a No quita el error y el plegado se puede cerrar', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await tocar(t, 'Más datos');
      await siNo(t, '¿Pide oración?');
      await tocar(t, 'Necesidad y seguimiento');
      await siNo(t, '¿El hogar pide oración?');
      await tocar(t, 'Guardar hogar');
      expect(find.textContaining('Escriba la petición'), findsNWidgets(2));
      await siNo(t, '¿Pide oración?', 0, false);
      await siNo(t, '¿El hogar pide oración?', 0, false);
      expect(find.textContaining('Escriba la petición'), findsNothing);
      await tocar(t, 'Más datos');
      await tocar(t, 'Necesidad y seguimiento');
      await escribir(t, 'Familia', 'Otra');
      await t.pumpAndSettle();
      expect(campo('Teléfono'), findsNothing);
      expect(campo('Calamidad o necesidad'), findsNothing);
    });

    testWidgets('los controles de un integrante quitado o dejado atrás se desechan', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await tocar(t, 'Agregar integrante');
      final quitado = t.widget<TextField>(campo('Nombre completo').at(1)).controller!;
      await tocar(t, find.byTooltip('Quitar integrante 2'));
      expect(() => quitado.addListener(() {}), throwsFlutterError);
      final dejado = t.widget<TextField>(campo('Nombre completo')).controller!;
      await tocar(t, 'Guardar y registrar otro');
      expect(() => dejado.addListener(() {}), throwsFlutterError);
      expect(t.takeException(), isNull);
    });

    testWidgets('lo que llega tarde del GPS o de la dirección no pisa el mapa, la zona ni el formulario nuevo', (t) async {
      await abrir(t, hogar);
      await tocar(t, 'Usar mi ubicación (opcional)');
      await tocarMapa(t, _enZona1);
      expect(find.text('Buscando ubicación...'), findsNothing);
      gps!.complete((_enZona2, 5, null));
      await t.pumpAndSettle();
      expect(marcado(t), _enZona1);

      await escribir(t, 'Dirección', 'Calle 9 # 1-2');
      await tocar(t, 'Ubicar esta dirección');
      await tocarMapa(t, _enZona1);
      repo.busqueda!.complete((punto: _enZona2, mensaje: 'Ubicada tarde'));
      await t.pumpAndSettle();
      expect(marcado(t), _enZona1);
      expect(find.text('Ubicada tarde'), findsNothing);

      await tocar(t, 'Usar mi ubicación (opcional)');
      await tocar(t, 'Cambiar');
      t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z2');
      await t.pumpAndSettle();
      expect(find.text('Buscando ubicación...'), findsNothing);
      gps!.complete((_enZona2, 5, null));
      await t.pumpAndSettle();
      expect(marcado(t), _enZona1);

      await minimo(t);
      await tocar(t, 'Usar mi ubicación (opcional)');
      final viejo = gps!;
      await tocar(t, 'Guardar y registrar otro');
      viejo.complete((_enZona2, 5, null));
      await t.pumpAndSettle();
      expect(marcado(t), isNull);
      expect(find.text('Buscando ubicación...'), findsNothing);

      await tocar(t, 'Usar mi ubicación (opcional)');
      await cerrar(t);
      gps!.complete((_enZona1, 5, null));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('si el punto cambia la zona, lo dice', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await avisaCambioDeZona(t, () async {});
    });

    testWidgets('con zona fija la muestra como texto', (t) => zonaFija(t, hogar, 'Guardar hogar'));

    testWidgets('sin respuesta al crear pide mirar en Registros; al corregir, el aviso de siempre', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await sinRespuesta(t, 'Guardar hogar', 'BIS', hogarMinimo, (s) => hogar(s, _hogar()));
    });

    testWidgets('dos toques antes del siguiente cuadro guardan una sola vez', (t) async {
      await abrir(t, hogar);
      await minimo(t);
      await dosToques(t, 'Guardar hogar');
    });

    testWidgets('sin permiso, solo habla de corregir al corregir', (t) async {
      repo.falla = const SinPermiso();
      await abrir(t, hogar);
      await minimo(t);
      await tocar(t, 'Guardar hogar');
      expect(find.text('No tiene permiso para guardar este hogar.'), findsOneWidget);
      await esperarAviso(t);
      await cerrar(t);
      await tocar(t, 'Salir');
      await abrir(t, (s) => hogar(s, _hogar()));
      await tocar(t, 'Guardar corrección');
      expect(find.text('No tiene permiso para corregir este registro.'), findsOneWidget);
    });
  });

  group('amigo', () {
    const amigoMinimo = {
      'tipo': 'amigo', 'zona_id': 'z1', 'nombre': 'Luis Gil', 'edad': null, 'telefono': null, 'direccion': null, 'lat': null, 'lon': null, 'familia': null,
      'calamidad': null, 'enfermo': false, 'pide_oracion': false, 'peticion': null, 'entrego_vida': false, 'estado_seguimiento': 'nuevo', 'notas': null,
    };

    testWidgets('envía la ficha completa y, al registrar otro, la segunda no hereda nada', (t) async {
      await abrir(t, amigo);
      expect(find.text('Ficha del amigo'), findsOneWidget);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await escribir(t, 'Edad (opcional)', '33');
      await escribir(t, 'Teléfono (opcional)', '3001112233');
      await tocar(t, 'Dirección y familia');
      await escribir(t, 'Dirección', 'Calle 5 # 6-7');
      await tocar(t, 'Usar mi ubicación (opcional)');
      gps!.complete((_enZona1, 4, null));
      await t.pumpAndSettle();
      expect(find.textContaining('±4 m'), findsOneWidget);
      await escribir(t, 'Familia', 'Vive con su mamá');
      await tocar(t, 'Necesidades y oración');
      await escribir(t, 'Necesidad', 'Empleo');
      await siNo(t, '¿Está enfermo?');
      await siNo(t, '¿Pide oración?');
      await escribir(t, 'Petición de oración', 'Trabajo');
      await tocar(t, 'Seguimiento');
      await siNo(t, '¿Se entregó a Cristo?');
      await elegir(t, 'Estado del seguimiento', 'congregado');
      await escribir(t, 'Notas', 'Llamar');
      await tocar(t, 'Guardar y registrar otro');
      expect(repo.fila, {
        ...amigoMinimo, 'edad': 33, 'telefono': '3001112233', 'direccion': 'Calle 5 # 6-7', 'lat': _enZona1.latitude, 'lon': _enZona1.longitude,
        'familia': 'Vive con su mamá', 'calamidad': 'Empleo', 'enfermo': true, 'pide_oracion': true, 'peticion': 'Trabajo', 'entrego_vida': true,
        'estado_seguimiento': 'congregado', 'notas': 'Llamar',
      });
      expect(find.text('Ficha guardada. Ya puede registrar la siguiente.'), findsOneWidget);
      expect(texto(t, 'Nombre completo'), isEmpty);
      expect(campo('Dirección'), findsNothing);
      await esperarAviso(t);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await tocar(t, 'Guardar amigo');
      expect(repo.fila, amigoMinimo);
      expect(resultado, true);
    });

    testWidgets('corregir abre lo que tiene datos, también un seguimiento distinto de nuevo', (t) async {
      await abrir(t, (s) => amigo(s, _persona({'familia': 'Los Gil', 'estado_seguimiento': 'sin_contacto', 'enfermo': true})));
      expect(campo('Familia'), findsOneWidget);
      expect(campo('Necesidad'), findsOneWidget);
      expect(campo('Notas'), findsOneWidget);
      await tocar(t, 'Guardar corrección');
      final esperada = Map.of(amigoMinimo)..remove('tipo');
      expect(repo.id, 'p9');
      expect(repo.fila, {...esperada, 'familia': 'Los Gil', 'enfermo': true, 'estado_seguimiento': 'sin_contacto'});
      expect(resultado, true);
    });

    testWidgets('al fallar se abre la oración y se muestra el primer error', (t) async {
      await abrir(t, amigo);
      await tocar(t, 'Necesidades y oración');
      await siNo(t, '¿Pide oración?');
      await tocar(t, 'Necesidades y oración');
      await tocar(t, 'Guardar amigo');
      expect(repo.guardados, 0);
      expect(find.text('Escriba el nombre').hitTestable(), findsOneWidget);
      expect(find.text('Escriba la petición de oración'), findsOneWidget);
    });

    testWidgets('salir pregunta solo si cambió algo', (t) async {
      await abrir(t, amigo);
      await cerrar(t);
      expect(resultado, isNull);
      await abrir(t, (s) => amigo(s, _persona()));
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await abrir(t, amigo);
      await tocar(t, 'Seguimiento');
      await siNo(t, '¿Se entregó a Cristo?');
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    });

    testWidgets('cada dato que se puede cambiar, solo, hace que salir pregunte', (t) async {
      final r = _persona({
        'edad': 30, 'telefono': '3001112233', 'direccion': 'Calle 1 # 2-3', 'lat': 10.005, 'lon': -73.995, 'familia': 'Los Gil', 'calamidad': 'Empleo',
        'pide_oracion': true, 'peticion': 'Trabajo', 'notas': 'Llamar',
      });
      await preguntaCadaCambio(t, (s) => amigo(s, r), {
        'zona': () => cambiarZona(t),
        for (final etiqueta in ['Nombre completo', 'Teléfono (opcional)', 'Dirección', 'Familia', 'Necesidad', 'Petición de oración', 'Notas'])
          etiqueta: () => escribir(t, etiqueta, '7'),
        'edad': () => escribir(t, 'Edad (opcional)', '7'),
        'latitud': () => tocarMapa(t, const LatLng(10.006, -73.995)),
        'longitud': () => tocarMapa(t, const LatLng(10.005, -73.994)),
        'enfermo': () => siNo(t, '¿Está enfermo?'),
        'pide oración': () => siNo(t, '¿Pide oración?', 0, false),
        'se entregó': () => siNo(t, '¿Se entregó a Cristo?'),
        'estado': () => elegir(t, 'Estado del seguimiento', 'congregado'),
      });
    });

    testWidgets('volver «pide oración» a No quita el error y el plegado se puede cerrar', (t) async {
      await abrir(t, amigo);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await tocar(t, 'Necesidades y oración');
      await siNo(t, '¿Pide oración?');
      await tocar(t, 'Guardar amigo');
      expect(find.text('Escriba la petición de oración'), findsOneWidget);
      await siNo(t, '¿Pide oración?', 0, false);
      await tocar(t, 'Necesidades y oración');
      await escribir(t, 'Nombre completo', 'Luis');
      await t.pumpAndSettle();
      expect(campo('Necesidad'), findsNothing);
    });

    testWidgets('el GPS tardío no pisa el mapa ni el formulario nuevo', (t) async {
      await abrir(t, amigo);
      await tocar(t, 'Dirección y familia');
      await tocar(t, 'Usar mi ubicación (opcional)');
      await tocarMapa(t, _enZona1);
      expect(find.text('Buscando ubicación...'), findsNothing);
      gps!.complete((_enZona2, 5, null));
      await t.pumpAndSettle();
      expect(marcado(t), _enZona1);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await tocar(t, 'Usar mi ubicación (opcional)');
      final viejo = gps!;
      await tocar(t, 'Guardar y registrar otro');
      viejo.complete((_enZona2, 5, null));
      await t.pumpAndSettle();
      await tocar(t, 'Dirección y familia');
      expect(marcado(t), isNull);
      expect(find.text('Buscando ubicación...'), findsNothing);
    });

    testWidgets('si el punto cambia la zona, lo dice', (t) async {
      await abrir(t, amigo);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await avisaCambioDeZona(t, () => tocar(t, 'Dirección y familia'));
    });

    testWidgets('con zona fija la muestra como texto', (t) => zonaFija(t, amigo, 'Guardar amigo'));

    testWidgets('sin respuesta al crear pide mirar en Registros; al corregir, el aviso de siempre', (t) async {
      await abrir(t, amigo);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await sinRespuesta(t, 'Guardar amigo', 'Amigos', amigoMinimo, (s) => amigo(s, _persona()));
    });

    testWidgets('dos toques antes del siguiente cuadro guardan una sola vez', (t) async {
      await abrir(t, amigo);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await dosToques(t, 'Guardar amigo');
    });

    testWidgets('sin permiso al crear no habla de corregir', (t) async {
      repo.falla = const SinPermiso();
      await abrir(t, amigo);
      await escribir(t, 'Nombre completo', 'Luis Gil');
      await tocar(t, 'Guardar amigo');
      expect(find.text('No tiene permiso para guardar esta ficha.'), findsOneWidget);
    });
  });

  group('jornada', () {
    const jornadaMinima = {
      'zona_id': 'z1', 'responsable_nombre': 'Prueba', 'coordinador_nombre': 'Prueba', 'direccion': null, 'hogares_visitados': 0,
      'personas_contactadas': 0, 'personas_aceptan_visita': 0, 'nombres_visita': null, 'resultado_espiritual': 'Bien', 'evangelismo_ninos': false,
      'ninos_alcanzados': null, 'receptividad': 3, 'dificultad': 'ninguna', 'dificultad_otra': null, 'sugerencias': null,
    };

    const contadores = ['Hogares visitados', 'Personas contactadas', 'Aceptaron otra visita'];

    Future<void> minimo(WidgetTester t, {bool contar0 = true}) async {
      await tocarMapa(t, _enM1);
      if (contar0) {
        for (final etiqueta in contadores) {
          await contar(t, etiqueta, '0');
        }
      }
      await escribir(t, 'Resultado espiritual', 'Bien');
      await tocar(t, find.widgetWithText(OutlinedButton, '3'));
      await elegir(t, 'Dificultades', 'ninguna');
    }

    testWidgets('envía la jornada completa y, al registrar otra, la segunda no hereda nada', (t) async {
      await abrir(t, jornada);
      await minimo(t);
      await tocarMapa(t, _enM2);
      expect(find.text('Elegidas: Z01-001, Z01-002'), findsOneWidget);
      expect(find.text('2 manzanas'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tocar(t, find.bySemanticsLabel('Sumar uno a Hogares visitados'));
      }
      await contar(t, 'Hogares visitados', '7');
      await tocar(t, find.bySemanticsLabel('Sumar uno a Personas contactadas'));
      await tocar(t, find.bySemanticsLabel('Sumar uno a Aceptaron otra visita'));
      await elegir(t, 'Dificultades', 'otra');
      await escribir(t, 'Describa la dificultad', 'Perros');
      await tocar(t, 'Responsable y coordinador');
      await escribir(t, 'Nombre del responsable', 'Ana');
      await escribir(t, 'Nombre del coordinador de zona', 'Luis');
      await tocar(t, 'Visitas y dirección');
      await escribir(t, 'Nombres de quienes aceptaron visita', 'Doña Marta');
      await escribir(t, 'Dirección o referencia', 'Calle 16');
      await tocar(t, 'Casos especiales');
      await casilla(t, 'enferma');
      expect(find.text('1 marcado'), findsOneWidget);
      await casilla(t, 'sorda');
      await casilla(t, 'Consejería');
      expect(find.text('3 marcados'), findsOneWidget);
      await escribir(t, 'Describa brevemente el caso', 'Visitar');
      await tocar(t, 'Evangelismo a niños');
      await casilla(t, 'evangelismo a niños');
      expect(find.text('Falta'), findsOneWidget);
      await tocar(t, find.bySemanticsLabel('Sumar uno a Niños alcanzados (aproximado)'));
      expect(find.text('1 niño'), findsOneWidget);
      await contar(t, 'Niños alcanzados (aproximado)', '12');
      expect(find.text('12 niños'), findsOneWidget);
      await tocar(t, 'Sugerencias');
      await escribir(t, 'Sugerencias', 'Volver pronto');
      await tocar(t, 'Guardar y registrar otro');
      expect(repo.fila, {
        ...jornadaMinima, 'fecha_jornada': hoyIso(), 'responsable_nombre': 'Ana', 'coordinador_nombre': 'Luis', 'direccion': 'Calle 16',
        'hogares_visitados': 7, 'personas_contactadas': 1, 'personas_aceptan_visita': 1, 'nombres_visita': 'Doña Marta', 'evangelismo_ninos': true,
        'ninos_alcanzados': 12, 'dificultad': 'otra', 'dificultad_otra': 'Perros', 'sugerencias': 'Volver pronto',
      });
      expect(repo.elegidas, ['m1', 'm2']);
      expect(repo.casos, [for (final tipo in ['enfermo', 'sordo', 'consejeria']) {'tipo': tipo, 'descripcion': 'Visitar'}]);
      expect(repo.id, isNull);
      expect(find.text('Jornada guardada. Ya puede registrar la siguiente.'), findsOneWidget);
      expect(find.text('0 manzanas'), findsOneWidget);
      expect(t.widget<MapaBase>(find.byType(MapaBase)).seleccion, isEmpty);
      await esperarAviso(t);
      await minimo(t);
      await tocar(t, 'Guardar jornada');
      expect(repo.fila, {...jornadaMinima, 'fecha_jornada': hoyIso()});
      expect(repo.elegidas, ['m1']);
      expect(repo.casos, isEmpty);
      expect(find.text('Jornada guardada. Las manzanas ya están en verde.'), findsOneWidget);
      expect(resultado, true);
    });

    testWidgets('un contador olvidado no se guarda como 0, y un cero de verdad es un solo toque', (t) async {
      await abrir(t, jornada);
      await minimo(t, contar0: false);
      await contar(t, 'Hogares visitados', '4');
      await tocar(t, find.bySemanticsLabel('Restar uno a Personas contactadas'));
      await tocar(t, 'Guardar jornada');
      expect(repo.guardados, 0);
      expect(find.text('Escriba un número entero, sin decimales').hitTestable(), findsOneWidget);
      await tocar(t, find.bySemanticsLabel('Restar uno a Aceptaron otra visita'));
      await tocar(t, 'Guardar y registrar otro');
      expect(repo.fila, {...jornadaMinima, 'fecha_jornada': hoyIso(), 'hogares_visitados': 4});
      for (final etiqueta in contadores) {
        expect(t.widget<Contador>(find.byWidgetPredicate((w) => w is Contador && w.etiqueta == etiqueta)).control.text, isEmpty, reason: etiqueta);
      }
    });

    testWidgets('sin respuesta al crear pide mirar en Registros; al corregir, el aviso de siempre', (t) async {
      await abrir(t, jornada);
      await minimo(t);
      await sinRespuesta(t, 'Guardar jornada', 'Evangelismo', {...jornadaMinima, 'fecha_jornada': hoyIso()}, (s) => jornada(s, _reporte()));
    });

    testWidgets('dos toques antes del siguiente cuadro guardan una sola vez', (t) async {
      await abrir(t, jornada);
      await minimo(t);
      await dosToques(t, 'Guardar jornada');
    });

    testWidgets('en la cuenta compartida responsable y coordinador empiezan vacíos, también al registrar otra', (t) async {
      await abrir(t, jornada, rol: Rol.usuario);
      Future<void> vacios() async {
        expect(texto(t, 'Nombre del responsable'), isEmpty);
        expect(texto(t, 'Nombre del coordinador de zona'), isEmpty);
      }

      await vacios();
      await minimo(t);
      await escribir(t, 'Nombre del responsable', 'Ana');
      await escribir(t, 'Nombre del coordinador de zona', 'Luis');
      await tocar(t, 'Guardar y registrar otro');
      expect(repo.fila!['responsable_nombre'], 'Ana');
      await vacios();
    });

    testWidgets('con otro rol responsable y coordinador traen su nombre, también al registrar otra', (t) async {
      await abrir(t, jornada, rol: Rol.liderZona);
      for (var vuelta = 0; vuelta < 2; vuelta++) {
        expect(campo('Nombre del responsable'), findsNothing);
        await minimo(t);
        await tocar(t, 'Guardar y registrar otro');
        expect(repo.fila!['responsable_nombre'], 'Prueba');
        expect(repo.fila!['coordinador_nombre'], 'Prueba');
        await esperarAviso(t);
      }
    });

    testWidgets('cada dato que se puede cambiar, solo, hace que salir pregunte', (t) async {
      final r = _reporte({
        'direccion': 'Calle 16', 'nombres_visita': 'Marta', 'sugerencias': 'Volver', 'evangelismo_ninos': true, 'ninos_alcanzados': 6,
        'dificultad': 'otra', 'dificultad_otra': 'Perros', 'casos_especiales': [{'tipo': 'sordo', 'descripcion': 'Señas'}],
      });
      Future<void> abrirResponsables() => tocar(t, 'Responsable y coordinador');
      await preguntaCadaCambio(t, (s) => jornada(s, r), {
        'fecha': () async {
          await tocar(t, 'Cambiar');
          t.widget<SelectorFecha>(find.byType(SelectorFecha)).alCambiar('2026-12-15');
        },
        for (final etiqueta in ['Nombre del responsable', 'Nombre del coordinador de zona'])
          etiqueta: () async {
            await abrirResponsables();
            await escribir(t, etiqueta, '7');
          },
        for (final etiqueta in ['Dirección o referencia', 'Nombres de quienes aceptaron visita', 'Resultado espiritual', 'Describa brevemente el caso',
          'Describa la dificultad', 'Sugerencias'])
          etiqueta: () => escribir(t, etiqueta, '7'),
        for (final etiqueta in ['Hogares visitados', 'Personas contactadas', 'Aceptaron otra visita', 'Niños alcanzados (aproximado)'])
          etiqueta: () => contar(t, etiqueta, '7'),
        'manzanas': () => tocarMapa(t, _enM2),
        'enferma': () => casilla(t, 'enferma'),
        'sorda': () => casilla(t, 'sorda', false),
        'consejería': () => casilla(t, 'Consejería'),
        'evangelismo a niños': () => casilla(t, 'evangelismo a niños', false),
        'receptividad': () => tocar(t, find.widgetWithText(OutlinedButton, '2')),
        'dificultad': () => elegir(t, 'Dificultades', 'clima'),
      });
      // La zona solo se puede cambiar en una jornada nueva.
      await preguntaCadaCambio(t, jornada, {'zona': () => cambiarZona(t)});
    });

    testWidgets('con evangelismo a niños marcado y sin número no se guarda «0 niños»', (t) async {
      await abrir(t, jornada);
      await minimo(t);
      await tocar(t, 'Evangelismo a niños');
      await casilla(t, 'evangelismo a niños');
      expect(t.widget<Contador>(find.byWidgetPredicate((w) => w is Contador && w.etiqueta.startsWith('Niños'))).control.text, isEmpty);
      await tocar(t, 'Evangelismo a niños');
      await tocar(t, 'Guardar jornada');
      expect(repo.guardados, 0);
      expect(find.text('Escriba un número entero, sin decimales').hitTestable(), findsOneWidget);
    });

    testWidgets('al fallar se abren los plegados con error y se muestra el primero', (t) async {
      await abrir(t, jornada);
      await tocar(t, 'Casos especiales');
      await casilla(t, 'sorda');
      await tocar(t, 'Casos especiales');
      await tocar(t, 'Responsable y coordinador');
      await escribir(t, 'Nombre del responsable', '');
      await tocar(t, 'Responsable y coordinador');
      await tocar(t, 'Guardar jornada');
      expect(repo.guardados, 0);
      expect(find.text('Toque en el mapa al menos una manzana').hitTestable(), findsOneWidget);
      expect(find.text('Escriba el nombre del responsable'), findsOneWidget);
      expect(find.text('Describa brevemente el caso'), findsWidgets);
    });

    testWidgets('corregir deja la zona fija, abre lo que tiene datos y envía el id', (t) async {
      await abrir(t, (s) => jornada(s, _reporte({
            'direccion': 'Calle 16', 'sugerencias': 'Más tratados', 'evangelismo_ninos': true, 'ninos_alcanzados': 6,
            'casos_especiales': [{'tipo': 'sordo', 'descripcion': 'Señas'}],
          })));
      expect(campo('Dirección o referencia'), findsOneWidget);
      expect(campo('Sugerencias'), findsOneWidget);
      expect(campo('Describa brevemente el caso'), findsOneWidget);
      expect(find.text('6 niños'), findsOneWidget);
      expect(campo('Nombre del responsable'), findsNothing);
      await tocar(t, 'Cambiar');
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget); // solo dificultades
      await tocar(t, 'Guardar corrección');
      expect(repo.id, 'r1');
      expect(repo.fila, {
        ...jornadaMinima, 'fecha_jornada': '2026-12-16', 'responsable_nombre': 'Ana Ruiz', 'coordinador_nombre': 'Luis Gil', 'direccion': 'Calle 16',
        'hogares_visitados': 3, 'personas_contactadas': 5, 'personas_aceptan_visita': 1, 'evangelismo_ninos': true, 'ninos_alcanzados': 6, 'receptividad': 4,
        'sugerencias': 'Más tratados',
      });
      expect(repo.elegidas, ['m1']);
      expect(repo.casos, [{'tipo': 'sordo', 'descripcion': 'Señas'}]);
      expect(resultado, true);
    });

    testWidgets('cambiar de zona quita las manzanas y encuadra el mapa de nuevo', (t) async {
      await abrir(t, jornada);
      await tocarMapa(t, _enM1);
      final antes = t.element(find.byType(MapaBase));
      await tocar(t, 'Cambiar');
      t.widget<SelectorZona>(find.byType(SelectorZona)).alCambiar('z2');
      await t.pumpAndSettle();
      expect(find.text('0 manzanas'), findsOneWidget);
      expect(t.element(find.byType(MapaBase)), isNot(same(antes)));
    });

    testWidgets('arrastrar sobre el mapa baja la pantalla', (t) async {
      await abrir(t, jornada);
      final antes = t.getTopLeft(find.byType(MapaBase)).dy;
      await t.drag(find.byType(MapaBase), const Offset(0, -200));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.byType(MapaBase)).dy, lessThan(antes - 100));
    });

    testWidgets('salir pregunta solo si cambió algo', (t) async {
      await abrir(t, jornada);
      await cerrar(t);
      expect(resultado, isNull);
      await abrir(t, (s) => jornada(s, _reporte()));
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await abrir(t, jornada);
      await tocarMapa(t, _enM1);
      await cerrar(t);
      expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    });

    testWidgets('sin permiso, solo habla de corregir al corregir', (t) async {
      repo.falla = const SinPermiso();
      await abrir(t, jornada);
      await minimo(t);
      await tocar(t, 'Guardar jornada');
      expect(find.text('No tiene permiso para guardar esta jornada.'), findsOneWidget);
    });
  });

  testWidgets('a 360 px con la letra a 1,3 la autorización no queda en una columna angosta', (t) async {
    await abrir(t, hogar, letra: 1.3);
    await t.enterText(campo('Edad'), '8');
    await t.pumpAndSettle();
    expect(t.getSize(find.textContaining('autorizó que la iglesia')).width, greaterThan(235));
  });

  testWidgets('los tres caben a 360 px con la letra a 1,3', (t) async {
    final r = _hogar(personas: [
      {'id': 'p1', 'nombre': 'María Fernanda de los Ángeles Rodríguez', 'edad': 8, 'parentesco': 'Nieta', 'estado_seguimiento': 'en_seguimiento', 'telefono': '3001112233', 'grado': '3°'},
    ]);
    final formularios = <Widget Function(Sesion)>[
      hogar, (s) => hogar(s, r), amigo,
      (s) => amigo(s, _persona({'familia': 'Los Gil', 'calamidad': 'Empleo', 'notas': 'x'})),
      jornada, (s) => jornada(s, _reporte({'evangelismo_ninos': true, 'ninos_alcanzados': 120, 'casos_especiales': [{'tipo': 'sordo', 'descripcion': 'x'}]})),
    ];
    for (final f in formularios) {
      await abrir(t, f, letra: 1.3);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Cerrar'));
      await t.pumpAndSettle();
    }
    await abrir(t, jornada, letra: 1.3);
    await tocar(t, find.textContaining('Guardar jornada'));
    expect(t.takeException(), isNull);
  });
}
