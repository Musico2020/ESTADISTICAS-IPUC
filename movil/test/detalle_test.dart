import 'dart:async';

import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:evangelismo_ipuc/datos/repositorio.dart';
import 'package:evangelismo_ipuc/pantallas/detalle.dart';
import 'package:evangelismo_ipuc/pantallas/sesion.dart';
import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Repositorio de mentira con un culto que cambia al corregirlo. Nada sale a la red.
class _Repo extends Repositorio {
  _Repo() : super(SupabaseClient('http://localhost:1', 'x', authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit, autoRefreshToken: false)));
  final guardado = <String, dynamic>{
    'id': 'c1', 'zona_id': 'z1', 'zonas': {'nombre': 'Zona 1'}, 'fecha': '2026-12-16', 'dia_semana': 3, 'dueno_casa': null, 'direccion': 'Calle 1 # 2-3',
    'lat': 10.005, 'lon': -73.995, 'precision_m': 7, 'hermanos': 6, 'amigos': 3, 'hermanos_sin_nombre': 6, 'amigos_sin_nombre': 3, 'ninos': 2, 'ofrenda': 30000,
    'hubo_enfermos': false, 'se_oro_enfermos': false, 'observaciones': null, 'culto_asistentes': <Map<String, dynamic>>[], 'editable': true,
  };
  /// Con true, cada carga del detalle queda en [cargas] hasta que la prueba la conteste.
  bool enEspera = false;
  final cargas = <Completer<Fila?>>[];

  @override
  Future<Fila?> registro(SeccionRegistro s, String id) {
    if (!enEspera) return Future.value({...guardado});
    cargas.add(Completer());
    return cargas.last.future;
  }
  @override
  Future<String> guardarCulto(Map<String, dynamic> c, List<Map<String, dynamic>> a) async {
    guardado['ninos'] = c['ninos'];
    return 'c1';
  }
  @override
  Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> nombresConocidos(String zona) async => (hermanos: <Sugerencia>[], amigos: <Sugerencia>[]);
  @override
  Future<({List<LatLng>? contorno, String fuente})> casaEn(LatLng p) async => (contorno: null, fuente: 'estimada');
}

void main() {
  late _Repo repo;
  setUp(() => repo = _Repo());

  final ninos = find.descendant(of: find.byWidgetPredicate((w) => w is Contador && w.etiqueta == 'Niños'), matching: find.byType(TextField));

  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final zona = Zona(id: 'z1', numero: 1, nombre: 'Zona 1', sectorId: null, color: '#1D3A86', area: const [
      [
        [LatLng(10, -74), LatLng(10, -73.99), LatLng(10.01, -73.99), LatLng(10.01, -74)],
      ],
    ]);
    final sesion = Sesion(repo, Perfil(id: '1', nombre: 'Prueba', rol: Rol.liderZona, zonaId: 'z1'), [zona], const [], const []);
    await t.pumpWidget(MaterialApp(theme: temaIpuc(), home: PantallaDetalle(sesion: sesion, seccion: SeccionRegistro.cultos, id: 'c1')));
    await t.pumpAndSettle();
  }

  /// Pasa los niños de 2 a 25 y guarda. Desde aquí las cargas quedan en espera.
  Future<void> corregir(WidgetTester t) async {
    repo.enEspera = true;
    await t.tap(find.text('Corregir'));
    await t.pumpAndSettle();
    await t.ensureVisible(ninos);
    await t.enterText(ninos, '25');
    await t.tap(find.text('Guardar corrección'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(repo.guardado['ninos'], 25);
  }

  testWidgets('con la corrección guardada no se puede corregir otra vez desde lo viejo', (t) async {
    await abrir(t);
    await corregir(t);
    expect(find.text('Corregir'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.cargas.single.complete({...repo.guardado});
    await t.pumpAndSettle();
    await t.tap(find.text('Corregir'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(ninos).controller!.text, '25');
  });

  testWidgets('si después de corregir no se puede recargar, ofrece reintentar en vez de lo viejo', (t) async {
    await abrir(t);
    await corregir(t);
    repo.cargas.single.completeError(Exception('sin red'));
    await t.pumpAndSettle();
    expect(find.text('Corregir'), findsNothing);
    repo.enEspera = false;
    await t.tap(find.text('Reintentar'));
    await t.pumpAndSettle();
    expect(find.text('Corregir'), findsOneWidget);
  });

  testWidgets('al reintentar se ve que está cargando, sin botón para tocar dos veces', (t) async {
    await abrir(t);
    repo.enEspera = true;
    unawaited(t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh());
    repo.cargas.single.completeError(Exception('sin red'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reintentar'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
    repo.cargas.last.complete({...repo.guardado});
    await t.pumpAndSettle();
    expect(find.text('Corregir'), findsOneWidget);
  });

  testWidgets('una recarga lenta de antes de corregir no vuelve a poner lo viejo', (t) async {
    await abrir(t);
    final viejo = {...repo.guardado};
    repo.enEspera = true;
    unawaited(t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh());
    await corregir(t);
    repo.cargas.first.complete(viejo);
    await t.pump();
    expect(find.text('Corregir'), findsNothing);
    repo.cargas.last.complete({...repo.guardado});
    await t.pumpAndSettle();
    expect(find.text('Corregir'), findsOneWidget);
  });

  testWidgets('cerrar sin corregir deja el detalle a la vista mientras se actualiza', (t) async {
    await abrir(t);
    repo.enEspera = true;
    await t.tap(find.text('Corregir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(find.text('Corregir'), findsOneWidget);
    expect(repo.cargas, hasLength(1));
  });
}
