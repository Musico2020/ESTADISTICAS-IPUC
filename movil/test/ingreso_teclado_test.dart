import 'package:evangelismo_ipuc/pantallas/ingreso.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Celular corto (360x640) con letra 1.3, barra de estado de 24 y barra de 3 botones de 48.
void main() {
  setUpAll(() async {
    // Con las letras reales, las alturas son las del celular.
    for (final (familia, archivo) in [('HankenGrotesk', 'HankenGrotesk'), ('BricolageGrotesque', 'BricolageGrotesque')]) {
      await (FontLoader(familia)..addFont(rootBundle.load('assets/letras/$archivo.ttf'))).load();
    }
  });

  final boton = find.byType(FilledButton);

  Future<void> abrir(WidgetTester t, [double alto = 640]) async {
    t.view.physicalSize = Size(360, alto);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, hijo) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: hijo!),
      home: PantallaIngreso(alIngresar: (_, _) async => throw Exception('sin red')),
    ));
    await t.runAsync(() => precacheImage(const AssetImage('assets/logo-ipuc.png'), t.element(find.byType(Scaffold))));
    await t.pumpAndSettle();
  }

  Future<void> teclado(WidgetTester t, String campo) async {
    await t.ensureVisible(find.byKey(Key(campo)));
    await t.tap(find.byKey(Key(campo)));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    t.view.padding = const FakeViewPadding(top: 24);
    await t.pumpAndSettle();
  }

  void botonALaVista(WidgetTester t) {
    expect(t.getRect(boton).top, greaterThanOrEqualTo(24));
    expect(t.getRect(boton).bottom, lessThanOrEqualTo(640 - 300));
  }

  for (final campo in ['usuario', 'clave']) {
    testWidgets('con el teclado abierto y el foco en $campo se ve el botón', (t) async {
      await abrir(t);
      await teclado(t, campo);
      botonALaVista(t);
    });
  }

  testWidgets('el botón sigue a la vista cuando aparece un error de dos líneas', (t) async {
    await abrir(t);
    await t.enterText(find.byKey(const Key('usuario')), 'x');
    await t.enterText(find.byKey(const Key('clave')), 'y');
    await teclado(t, 'clave');
    await t.tap(boton);
    await t.pumpAndSettle();
    expect(t.getSize(find.textContaining('Sin conexión')).height, greaterThan(30));
    botonALaVista(t);
  });

  testWidgets('sin teclado, un error de dos líneas no deja el botón bajo la barra de botones', (t) async {
    await abrir(t);
    await t.enterText(find.byKey(const Key('usuario')), 'x');
    await t.enterText(find.byKey(const Key('clave')), 'y');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(t.getSize(find.textContaining('Sin conexión')).height, greaterThan(30));
    expect(t.getRect(boton).bottom, lessThanOrEqualTo(640 - 48));
  });

  for (final brillo in Brightness.values) {
    testWidgets('la barra de navegación del sistema va con la hoja (${brillo.name})', (t) async {
      await t.pumpWidget(MaterialApp(theme: temaIpuc(brillo: brillo), home: PantallaIngreso(alIngresar: (_, _) async {})));
      final region = find.descendant(of: find.byType(PantallaIngreso), matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>));
      final estilo = t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region.first).value;
      expect(estilo.systemNavigationBarColor, temaIpuc(brillo: brillo).colorScheme.surface);
      expect(estilo.systemNavigationBarIconBrightness, brillo == Brightness.light ? Brightness.dark : Brightness.light);
      // La barra de estado queda sobre azul noche en los dos temas: iconos claros.
      expect(estilo.statusBarIconBrightness, Brightness.light);
    });
  }

  // 480 es un celular aún más bajo: ahí el contenido no cabe y hay que desplazarlo.
  for (final alto in [640.0, 480.0]) {
    testWidgets('sin teclado, al final el botón queda sobre la barra de botones (alto $alto)', (t) async {
      await abrir(t, alto);
      await t.drag(find.byType(SingleChildScrollView), const Offset(0, -1000));
      await t.pumpAndSettle();
      expect(t.getRect(boton).bottom, lessThanOrEqualTo(alto - 48));
    });
  }
}
