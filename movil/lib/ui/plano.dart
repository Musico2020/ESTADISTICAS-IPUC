import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tema.dart';

/// Plano de un barrio de noche con algunas casas encendidas. Es un dibujo: no usa casas ni datos reales.
/// Es el mismo de la web (src/lib/plano.ts).
({List<Rect> manzanas, List<Rect> apagadas, List<Rect> encendidas}) casasDelPlano() {
  var k = 7;
  double azar() => (k = (k * 16807) % 2147483647) / 2147483647;
  final manzanas = <Rect>[], apagadas = <Rect>[], encendidas = <Rect>[];
  for (var y = -120.0; y < 700; y += 78) {
    for (var x = -120.0; x < 740; x += 122) {
      manzanas.add(Rect.fromLTWH(x, y, 106, 62));
      for (var i = 0; i < 5; i++) {
        for (var j = 0; j < 2; j++) {
          (azar() < 0.13 ? encendidas : apagadas).add(Rect.fromLTWH(x + 6 + i * 19.5, y + 7 + j * 26, 15, 21));
        }
      }
    }
  }
  return (manzanas: manzanas, apagadas: apagadas, encendidas: encendidas);
}

final _plano = casasDelPlano();

class Plano extends CustomPainter {
  const Plano();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(Colores.navy, BlendMode.src);
    final escala = math.max(size.width / 600, size.height / 560);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(escala)
      ..rotate(-14 * math.pi / 180)
      ..translate(-300, -280);
    void dibujar(List<Rect> cajas, Color color) {
      final ruta = Path();
      for (final c in cajas) {
        ruta.addRRect(RRect.fromRectAndRadius(c, const Radius.circular(2)));
      }
      canvas.drawPath(ruta, Paint()..color = color);
    }

    dibujar(_plano.manzanas, Colores.navy2.withValues(alpha: 0.5));
    dibujar(_plano.apagadas, const Color(0xFF233A80));
    dibujar(_plano.encendidas, Colores.oro);
  }

  @override
  bool shouldRepaint(Plano anterior) => false;
}
