import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/formulario.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Formulario de prueba: un campo arriba, mucho espacio y uno opcional plegado al final.
class _Prueba extends StatefulWidget {
  const _Prueba({this.alGuardar});
  final VoidCallback? alGuardar;
  @override
  State<_Prueba> createState() => _PruebaState();
}

class _PruebaState extends State<_Prueba> {
  final _telefono = TextEditingController(text: 'x');
  String? _error;
  int _vuelta = 0;

  void _guardar({bool otro = false}) {
    if (_telefono.text == 'x') {
      setState(() => _error = 'Teléfono de 7 a 10 dígitos');
      irAlPrimerError(context);
      return;
    }
    widget.alGuardar?.call();
    if (otro) setState(() { _vuelta++; _telefono.clear(); });
  }

  @override
  Widget build(BuildContext context) => FormularioUnico(
        foto: () => _telefono.text,
        titulo: 'Prueba', resumen: '20 personas', textoGuardar: 'Guardar culto', enviando: false, vuelta: _vuelta,
        guardar: _guardar, guardarOtro: () => _guardar(otro: true),
        hijos: [
          const SizedBox(height: 1200),
          Plegable(titulo: 'Contacto', conError: _error != null, hijos: [
            Campo('Teléfono', _telefono, error: _error, alCambiar: () => setState(() => _error = null)),
          ]),
        ],
      );
}

void main() {
  Future<void> montar(WidgetTester t, Widget w, {double letra = 1}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: h!),
      home: w,
    ));
  }

  testWidgets('al faltar algo abre lo plegado y baja hasta el campo', (t) async {
    await montar(t, const _Prueba());
    expect(find.text('Teléfono'), findsNothing);
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    expect(find.text('Teléfono de 7 a 10 dígitos').hitTestable(), findsOneWidget);
    // Al corregirlo se quita el error y la parte sigue abierta.
    await t.enterText(find.byType(TextField), '3001234567');
    await t.pumpAndSettle();
    expect(find.text('Teléfono de 7 a 10 dígitos'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('guardar y registrar otro vuelve arriba con las partes cerradas', (t) async {
    var guardados = 0;
    await montar(t, _Prueba(alGuardar: () => guardados++));
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '3001234567');
    await t.pump();
    await t.tap(find.text('Guardar y registrar otro'));
    await t.pumpAndSettle();
    expect(guardados, 1);
    expect(find.byType(TextField), findsNothing);
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, 0);
  });

  testWidgets('cabe en un celular angosto con letra grande', (t) async {
    await montar(t, const _Prueba(), letra: 1.3);
    expect(t.takeException(), isNull);
  });

  testWidgets('el contador suma, resta sin bajar de cero y deja escribir', (t) async {
    final c = TextEditingController(text: '0');
    await montar(t, Scaffold(body: Contador('Hermanos', c)), letra: 1.3);
    await t.tap(find.bySemanticsLabel('Sumar uno a Hermanos'));
    await t.pump();
    expect(c.text, '1');
    await t.enterText(find.byType(TextField), '12');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Restar uno a Hermanos'));
    expect(c.text, '11');
    expect(t.takeException(), isNull);
  });

  testWidgets('un aviso nuevo reemplaza a los que esperan: la falla se dice enseguida', (t) async {
    late BuildContext contexto;
    await montar(t, Scaffold(body: Builder(builder: (c) { contexto = c; return const SizedBox(); })));
    avisar(contexto, 'Culto guardado.');
    // Los del mapa en tiempo real hacen la misma fila.
    for (var n = 1; n <= 3; n++) {
      ScaffoldMessenger.of(contexto).showSnackBar(SnackBar(content: Text('Nuevo culto en Zona $n')));
    }
    await t.pumpAndSettle();
    avisar(contexto, 'No se pudo guardar.', error: true);
    await t.pumpAndSettle();
    expect(find.text('No se pudo guardar.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('el texto de los avisos se lee (4,5:1) en los dos temas', (t) async {
    double contraste(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final brillo in Brightness.values) {
      final tema = temaIpuc(brillo: brillo);
      for (final bien in [true, false]) {
        await t.pumpWidget(MaterialApp(theme: tema, themeAnimationDuration: Duration.zero, home: Scaffold(body: Aviso('Texto', bien: bien))));
        final texto = t.widget<Text>(find.text('Texto')).style!.color!;
        final tinte = (t.widget<Container>(find.ancestor(of: find.text('Texto'), matching: find.byType(Container)).first).decoration! as BoxDecoration).color!;
        // El aviso va en tarjetas y también sobre el fondo de la pantalla (detalle).
        for (final (donde, fondo) in [('tarjeta', tema.colorScheme.surface), ('fondo', tema.scaffoldBackgroundColor)]) {
          final c = contraste(texto, Color.alphaBlend(tinte, fondo));
          debugPrint('Aviso ${brillo.name} ${bien ? 'verde' : 'naranja'} $donde: ${c.toStringAsFixed(2)}:1');
          expect(c, greaterThanOrEqualTo(4.5), reason: '${brillo.name} bien=$bien $donde');
        }
      }
    }
  });

}
