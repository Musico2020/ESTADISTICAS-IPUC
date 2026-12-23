import 'dart:io';

import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/ui/tabla.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Como Android 14: las letras pequeñas crecen y las medidas grandes casi no.
class _NoLineal extends TextScaler {
  const _NoLineal();
  @override
  double scale(double fontSize) => fontSize <= 30 ? fontSize * 1.3 : fontSize;
  @override
  double get textScaleFactor => 1.3;
}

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

  Future<void> angosto(WidgetTester t, List<Columna> columnas, List<Fila> filas, {TextScaler letra = const TextScaler.linear(1.3)}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: letra), child: h!),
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

  Future<void> letraReal(WidgetTester t) async {
    final letra = FontLoader('HankenGrotesk')..addFont(Future.value(ByteData.sublistView(File('assets/letras/HankenGrotesk.ttf').readAsBytesSync())));
    await t.runAsync(letra.load);
  }

  // Cuánto se achicó un texto: 1 es su tamaño normal.
  double escala(WidgetTester t, String texto) => t.getRect(find.text(texto).first).width / t.getSize(find.text(texto).first).width;

  Fila culto(int ofrenda) => {'id': '1', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Calle 1', 'dueno_casa': 'Ana', 'hermanos': 110, 'amigos': 12, 'ninos': 30,
        'ofrenda': ofrenda, 'editable': true, 'zonas': {'nombre': 'Zona 1'}};
  final registros = <SeccionRegistro, Fila>{
    SeccionRegistro.cultos: culto(123456000),
    SeccionRegistro.bis: {'id': '1', 'creado_en': '2026-12-19T15:00:00+00:00', 'familia': 'Ruiz', 'direccion': 'Calle 1', 'estado_seguimiento': 'en_seguimiento',
      'editable': true, 'zonas': {'nombre': 'Zona 1'}, 'personas': []},
    SeccionRegistro.amigos: {'id': '1', 'creado_en': '2026-12-19T15:00:00+00:00', 'nombre': 'Ana', 'edad': 104, 'entrego_vida': true, 'pide_oracion': true, 'enfermo': true,
      'editable': true, 'zonas': {'nombre': 'Zona 1'}},
    SeccionRegistro.evangelismo: {'id': '1', 'fecha_jornada': '2026-12-12', 'responsable_nombre': 'Ana', 'hogares_visitados': 1250, 'personas_contactadas': 3480,
      'editable': true, 'zonas': {'nombre': 'Zona 1'}},
  };

  testWidgets('con la letra real, en 360 px, con letra grande nada se ve más pequeño que con la normal', (t) async {
    await letraReal(t);
    final fallos = <String>[];
    for (final MapEntry(key: seccion, value: fila) in registros.entries) {
      final c = configDe(seccion).columnas;
      // Las columnas angostas, con su título; cada una se mide ordenada y sin ordenar.
      final titulos = [for (final x in c.skip(2)) x.titulo, c.first.titulo];
      final montos = [if (seccion == SeccionRegistro.cultos) r'$ 123.456.000'];
      Future<Map<String, double>> puntos(double letra) async {
        await t.pumpWidget(const SizedBox());
        await angosto(t, c, [fila], letra: TextScaler.linear(letra));
        final m = <String, double>{for (final x in montos) x: 13.5 * letra * escala(t, x)};
        for (final x in titulos) {
          m[x] = 13 * letra * escala(t, x);
          await t.tap(find.text(x));
          await t.pump();
          m['$x (ordenada)'] = 13 * letra * escala(t, x);
        }
        return m;
      }

      final normal = await puntos(1), grande = await puntos(1.3);
      for (final k in grande.keys) {
        final piso = montos.contains(k) ? 12.0 : 11.0;
        if (grande[k]! < piso || grande[k]! < normal[k]! - 0.05) {
          fallos.add('${seccion.name} $k: ${grande[k]!.toStringAsFixed(1)} (normal ${normal[k]!.toStringAsFixed(1)})');
        }
      }
    }
    expect(fallos, isEmpty);
  });

  testWidgets('la fecha se ve entera y las palabras no se parten', (t) async {
    await letraReal(t);
    await angosto(t, configDe(SeccionRegistro.cultos).columnas, [culto(20000)]);
    expect(escala(t, '18/12/26'), greaterThan(0.99));
    await angosto(t, configDe(SeccionRegistro.bis).columnas, [registros[SeccionRegistro.bis]!]);
    expect(escala(t, '19/12/26'), greaterThan(0.99));
    expect(escala(t, 'En\nseguimiento'), greaterThan(0.75));
    await angosto(t, configDe(SeccionRegistro.evangelismo).columnas, [registros[SeccionRegistro.evangelismo]!]);
    expect(escala(t, 'Responsable /\nzona'), greaterThan(0.75));
  });

  testWidgets('con la letra no lineal de Android la fecha tampoco se achica', (t) async {
    await letraReal(t);
    await angosto(t, configDe(SeccionRegistro.cultos).columnas, [culto(20000)], letra: const _NoLineal());
    expect(escala(t, '18/12/26'), greaterThan(0.99));
    expect(escala(t, 'Fecha'), greaterThan(0.95));
  });

  testWidgets('la situación del amigo se ve con íconos que el lector de pantalla nombra', (t) async {
    final semantica = t.ensureSemantics();
    await angosto(t, configDe(SeccionRegistro.amigos).columnas, [registros[SeccionRegistro.amigos]!]);
    for (final (icono, nombre) in [(Icons.favorite, 'Se entregó a Cristo'), (Icons.volunteer_activism, 'Pide oración'), (Icons.healing, 'Enfermo')]) {
      expect(t.widget<Icon>(find.byIcon(icono)).semanticLabel, nombre);
    }
    expect(find.bySemanticsLabel(RegExp('Se entregó a Cristo')), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('un nombre con símbolos se ve completo: solo la columna Situación usa íconos', (t) async {
    await angosto(t, configDe(SeccionRegistro.amigos).columnas, [
      {...registros[SeccionRegistro.amigos]!, 'nombre': 'María ✝', 'entrego_vida': false, 'enfermo': false},
    ]);
    expect(find.text('María ✝'), findsOneWidget);
    expect(find.byIcon(Icons.volunteer_activism), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNothing);
    await angosto(t, configDe(SeccionRegistro.bis).columnas, [
      {...registros[SeccionRegistro.bis]!, 'familia': 'Familia 🙏'},
    ]);
    expect(find.text('Familia 🙏'), findsOneWidget);
    expect(find.byIcon(Icons.volunteer_activism), findsNothing);
  });
}
