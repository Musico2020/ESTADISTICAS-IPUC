import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';

const verde = Color(0xFF22C55E);
const rojo = Color(0xFFEF4444);
const azul = Color(0xFF2563EB);
const morado = Color(0xFF9333EA);

Color colorHex(String hex) => Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

class PuntoMapa {
  const PuntoMapa(this.posicion, this.color, this.titulo, this.detalle, {this.casa});
  final LatLng posicion;
  final Color color;
  final String titulo;
  final String detalle;
  /// Contorno de la casa del registro; se pinta con el color del tipo.
  final List<LatLng>? casa;
}

/// Mapa con zonas, manzanas, casas y puntos. Tocar un punto o una casa muestra su resumen.
/// [satelite] cambia el fondo a la imagen satelital; [porZona] pinta cada manzana con el color de su zona
/// en vez del verde (alcanzada) y rojo (sin predicar).
class MapaBase extends StatelessWidget {
  const MapaBase({
    super.key,
    required this.zonas,
    this.manzanas = const [],
    this.alcanzadas = const {},
    this.seleccion = const {},
    this.puntos = const [],
    this.marcador,
    this.casaMarcador,
    this.alTocar,
    this.controlador,
    this.alto = 320,
    this.satelite = false,
    this.porZona = false,
    this.arrastrar = true,
  });

  final List<Zona> zonas;
  final List<Manzana> manzanas;
  final Set<String> alcanzadas;
  final Set<String> seleccion;
  final List<PuntoMapa> puntos;
  final LatLng? marcador;
  final List<LatLng>? casaMarcador;
  final void Function(LatLng)? alTocar;
  final MapController? controlador;
  final double alto;
  final bool satelite;
  final bool porZona;
  /// En false, un dedo desplaza la pantalla y no el mapa: se mueve y se acerca con dos. Para mapas dentro de un formulario.
  final bool arrastrar;

  void _verResumen(BuildContext context, PuntoMapa p) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 14, height: 14, decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 8),
              Expanded(child: Text(p.titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 8),
            Text(p.detalle),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bordes = [for (final z in zonas) for (final p in z.area) p.first];
    final todos = bordes.expand((a) => a).toList();
    final colorZona = {for (final z in zonas) z.id: colorHex(z.color)};
    Color relleno(Manzana m) => porZona
        ? (colorZona[m.zonaId] ?? Colors.grey)
        : (seleccion.contains(m.id) || alcanzadas.contains(m.id) ? verde : rojo);
    return SizedBox(
      height: alto,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FlutterMap(
          mapController: controlador,
          options: MapOptions(
            initialCenter: marcador ?? const LatLng(10.4625, -73.2585),
            initialZoom: marcador != null ? 18 : 15,
            maxZoom: 20,
            interactionOptions: InteractionOptions(flags: arrastrar ? InteractiveFlag.all : InteractiveFlag.all & ~InteractiveFlag.drag & ~InteractiveFlag.flingAnimation),
            initialCameraFit: marcador == null && todos.length > 2
                ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(todos), padding: const EdgeInsets.all(16))
                : null,
            onTap: (_, punto) {
              // Tocar dentro de una casa abre su resumen; si no, el formulario recibe el punto.
              for (final p in puntos) {
                if (p.casa != null && _dentro(punto, p.casa!)) return _verResumen(context, p);
              }
              alTocar?.call(punto);
            },
          ),
          children: [
            satelite
                ? TileLayer(
                    urlTemplate: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                    userAgentPackageName: 'co.ipucdangond.evangelismo_ipuc', maxNativeZoom: 19)
                : TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'co.ipucdangond.evangelismo_ipuc', maxNativeZoom: 19),
            PolygonLayer(polygons: [
              for (final m in manzanas.where((m) => m.activa))
                for (final p in m.area)
                  Polygon(
                    points: p.first,
                    color: relleno(m).withValues(alpha: satelite ? 0.30 : 0.42),
                    borderColor: seleccion.contains(m.id) ? const Color(0xFF1D4ED8) : (porZona ? relleno(m) : const Color(0xFF475569)),
                    borderStrokeWidth: seleccion.contains(m.id) ? 3 : 1,
                  ),
              for (final z in zonas)
                for (final p in z.area) Polygon(points: p.first, borderColor: colorHex(z.color), borderStrokeWidth: 3),
              // La casa de cada registro, como en la web: el cuadrito de la casa con el color del tipo.
              for (final p in puntos)
                if (p.casa != null) Polygon(points: p.casa!, color: p.color.withValues(alpha: 0.8), borderColor: Color.lerp(p.color, Colors.black, 0.35)!, borderStrokeWidth: 2),
              if (casaMarcador != null) Polygon(points: casaMarcador!, color: verde.withValues(alpha: 0.75), borderColor: const Color(0xFF166534), borderStrokeWidth: 2.5),
            ]),
            MarkerLayer(markers: [
              for (final p in puntos)
                Marker(
                  point: p.posicion,
                  width: p.casa == null ? 26 : 14,
                  height: p.casa == null ? 26 : 14,
                  child: GestureDetector(onTap: () => _verResumen(context, p), child: _Circulo(color: p.color, borde: Colors.white)),
                ),
              if (marcador != null && casaMarcador == null)
                Marker(point: marcador!, width: 30, height: 30, child: const _Circulo(color: verde, borde: Color(0xFF1D4ED8))),
            ]),
            RichAttributionWidget(attributions: [TextSourceAttribution(satelite ? 'Imágenes © Esri, Maxar' : '© OpenStreetMap')]),
          ],
        ),
      ),
    );
  }
}

bool _dentro(LatLng p, List<LatLng> anillo) {
  var dentro = false;
  for (var i = 0, j = anillo.length - 1; i < anillo.length; j = i++) {
    final a = anillo[i], b = anillo[j];
    if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
        p.longitude < (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
      dentro = !dentro;
    }
  }
  return dentro;
}

class _Circulo extends StatelessWidget {
  const _Circulo({required this.color, this.borde = Colors.white});
  final Color color;
  final Color borde;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: borde, width: 2.5)),
      );
}
