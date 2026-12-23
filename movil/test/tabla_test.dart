import 'dart:io';

import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/ui/tabla.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final columnas = [
    Columna('Nombre', ancho: 3, lineas: (f) => [f['nombre'] as String, 'zona'], orden: (f) => f['nombre'] as String),
    Columna('Edad', numero: true, lineas: (f) => ['${f['edad']}'], orden: (f) => f['edad'] as int),
  ];
  final filas = <Fila>[
    {'id': '1', 'nombre': 'Ana', 'edad': 30, 'editable': true},
    {'id': '2', 'nombre': 'Beto', 'edad': 20, 'editable': false},
  ];
  double y(WidgetTester t, String texto) => t.getTopLeft(find.text(texto)).dy;

  Future<void> montar(WidgetTester t, List<Fila> filas, void Function(Fila) alTocar) => t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TablaRegistros(columnas: columnas, filas: filas, totales: const [('2', 'amigos')], vacio: 'No hay amigos.',
              alTocar: alTocar, alRecargar: () async {}),
        ),
      ));

  testWidgets('ordena al tocar el encabezado, muestra TOTAL y ✎ solo en lo editable', (t) async {
    Fila? tocada;
    await montar(t, filas, (f) => tocada = f);
    // Por defecto: la primera columna, de mayor a menor.
    expect(y(t, 'Beto'), lessThan(y(t, 'Ana')));
    await t.tap(find.text('Nombre'));
    await t.pump();
    expect(y(t, 'Ana'), lessThan(y(t, 'Beto')));
    // Una columna numérica empieza de mayor a menor; tocarla otra vez invierte.
    await t.tap(find.text('Edad'));
    await t.pump();
    expect(y(t, 'Ana'), lessThan(y(t, 'Beto')));
    await t.tap(find.text('Edad'));
    await t.pump();
    expect(y(t, 'Beto'), lessThan(y(t, 'Ana')));

    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    await t.tap(find.text('Ana'));
    expect(tocada?['id'], '1');
  });

  testWidgets('sin filas muestra el texto de la sección', (t) async {
    await montar(t, const [], (_) {});
    expect(find.text('No hay amigos.'), findsOneWidget);
  });

  Future<void> angosto(WidgetTester t, List<Columna> columnas, List<Fila> filas) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: h!),
      home: Scaffold(
        body: TablaRegistros(columnas: columnas, filas: filas, totales: const [('2', 'amigos')], vacio: '', alTocar: (_) {}, alRecargar: () async {}),
      ),
    ));
  }

  testWidgets('cabe en un celular angosto con letra grande', (t) async {
    await angosto(t, columnas, filas);
    expect(t.takeException(), isNull);
    // El encabezado se puede tocar con el dedo.
    expect(t.getSize(find.ancestor(of: find.text('Nombre'), matching: find.byType(InkWell)).first).height, greaterThanOrEqualTo(44));
  });

  testWidgets('el lector de pantalla sabe por qué columna y en qué sentido está ordenada', (t) async {
    final semantica = t.ensureSemantics();
    await montar(t, filas, (_) {});
    expect(t.getSemantics(find.text('Nombre')), isSemantics(label: 'Nombre\nde mayor a menor', isButton: true, isSelected: true, hasTapAction: true));
    expect(t.getSemantics(find.text('Edad')), isSemantics(label: 'Edad', isButton: true, isSelected: false, hasTapAction: true));
    await t.tap(find.text('Nombre'));
    await t.pump();
    expect(t.getSemantics(find.text('Nombre')), isSemantics(label: 'Nombre\nde menor a mayor', isSelected: true));
    semantica.dispose();
  });

  testWidgets('los montos grandes y las fechas se ven enteros en un celular angosto con letra grande', (t) async {
    final filas = <Fila>[
      {'id': '1', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Carrera 4 Bis # 18D-25 apartamento 302, barrio Dangond', 'dueno_casa': 'María de los Ángeles Villalobos',
        'hermanos': 110, 'amigos': 12, 'ninos': 30, 'ofrenda': 123456000, 'editable': true, 'zonas': {'nombre': 'Zona 1'}},
    ];
    final c = configDe(SeccionRegistro.cultos);
    await angosto(t, c.columnas, filas);
    expect(t.takeException(), isNull);
    // Ni el monto, ni la fecha, ni los títulos cortos quedan con puntos suspensivos.
    for (final texto in [r'$ 123.456.000', '18/12/26', '152', 'Fecha', 'Asist.', 'Ofrenda']) {
      final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text(texto), matching: find.byType(RichText)));
      expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5), reason: texto);
    }
  });

  testWidgets('con la letra real, en 360 px y letra grande, nada queda en letra diminuta ni con palabras partidas', (t) async {
    final letra = FontLoader('HankenGrotesk')..addFont(Future.value(ByteData.sublistView(File('assets/letras/HankenGrotesk.ttf').readAsBytesSync())));
    await t.runAsync(letra.load);
    // Cuánto se achicó un texto: 1 es su tamaño normal.
    double escala(String texto) => t.getRect(find.text(texto)).width / t.getSize(find.text(texto)).width;

    await angosto(t, configDe(SeccionRegistro.cultos).columnas, [
      {'id': '1', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Calle 1', 'dueno_casa': 'Ana', 'hermanos': 1, 'amigos': 0, 'ninos': 0,
        'ofrenda': 123456000, 'editable': true, 'zonas': {'nombre': 'Zona 1'}},
    ]);
    expect(escala('18/12/26'), greaterThan(0.99));
    // Un monto de cientos de millones se achica, sin bajar de unos 11 puntos en pantalla.
    expect(escala(r'$ 123.456.000'), greaterThan(0.65));

    await angosto(t, configDe(SeccionRegistro.bis).columnas, [
      {'id': '1', 'creado_en': '2026-12-19T15:00:00+00:00', 'familia': 'Ruiz', 'direccion': 'Calle 1', 'estado_seguimiento': 'en_seguimiento',
        'editable': true, 'zonas': {'nombre': 'Zona 1'}, 'personas': []},
    ]);
    expect(escala('19/12/26'), greaterThan(0.99));
    expect(escala('Fecha'), greaterThan(0.95));
    // Las palabras quedan enteras, una por renglón.
    expect(escala('En\nseguimiento'), greaterThan(0.75));

    await angosto(t, configDe(SeccionRegistro.evangelismo).columnas, [
      {'id': '1', 'fecha_jornada': '2026-12-12', 'responsable_nombre': 'Ana', 'hogares_visitados': 6, 'personas_contactadas': 10, 'editable': true, 'zonas': {'nombre': 'Zona 1'}},
    ]);
    // Al ordenar por una columna angosta, la flecha baja de renglón en vez de achicar el título.
    await t.tap(find.text('Personas'));
    await t.pump();
    expect(escala('Personas'), greaterThan(0.75));
    expect(escala('Responsable /\nzona'), greaterThan(0.75));
  });
}
