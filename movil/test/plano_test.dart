import 'package:evangelismo_ipuc/ui/plano.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dibuja el mismo barrio que la web', () {
    final p = casasDelPlano();
    expect([p.manzanas.length, p.apagadas.length, p.encendidas.length], [88, 755, 125]);
  });
}
