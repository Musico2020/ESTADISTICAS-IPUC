import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/ui/tabla.dart';
import 'package:flutter/material.dart';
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
}
