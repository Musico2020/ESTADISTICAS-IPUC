import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';
import '../datos/repositorio.dart';
import 'mapa_base.dart';
import 'tema.dart';

const _textoFuente = {
  'microsoft': 'Casa detectada en la imagen satelital',
  'recortada': 'Casa detectada en la imagen satelital (lote de la casa)',
  'osm': 'Casa detectada en el mapa',
  'estimada': 'No hay casa dibujada aquí: se marca el lote aproximado',
};

/// Mapa de un formulario: al marcar el punto muestra la casa que detecta la base de datos,
/// la misma que se guardará con el registro. Tiene botón para ver la imagen satelital.
class MapaConCasa extends StatefulWidget {
  const MapaConCasa({super.key, required this.repo, required this.zonas, required this.marcador, required this.alTocar, this.alto = 260});
  final Repositorio repo;
  final List<Zona> zonas;
  final LatLng? marcador;
  final void Function(LatLng) alTocar;
  final double alto;

  @override
  State<MapaConCasa> createState() => _MapaConCasaState();
}

class _MapaConCasaState extends State<MapaConCasa> {
  List<LatLng>? _casa;
  String? _fuente;
  bool _satelite = false;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void didUpdateWidget(MapaConCasa anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.marcador != widget.marcador) _buscar();
  }

  Future<void> _buscar() async {
    final punto = widget.marcador;
    // Se llama siempre antes de pintar. Mientras no haya respuesta va la marca del punto, no la casa anterior.
    _casa = null;
    _fuente = null;
    if (punto == null) return;
    try {
      final r = await widget.repo.casaEn(punto);
      if (mounted && widget.marcador == punto) setState(() { _casa = r.contorno; _fuente = r.fuente; });
    } catch (_) {
      // Sin conexión: se muestra el punto; la base de datos calculará la casa al guardar.
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(children: [
          // La clave hace que el mapa se centre en la casa cada vez que se mueve el punto.
          MapaBase(
            key: ValueKey('${widget.marcador}|$_satelite'),
            zonas: widget.zonas, marcador: widget.marcador, casaMarcador: _casa, alTocar: widget.alTocar,
            alto: widget.alto, satelite: _satelite,
          ),
          Positioned(
            right: 8, top: 8,
            child: Material(
              color: Colors.white, borderRadius: BorderRadius.circular(10), elevation: 2,
              child: IconButton(
                tooltip: _satelite ? 'Ver mapa' : 'Ver satélite',
                // El botón es blanco en los dos temas: el icono va siempre oscuro.
                color: Colores.navy,
                icon: Icon(_satelite ? Icons.map : Icons.satellite_alt),
                onPressed: () => setState(() => _satelite = !_satelite),
              ),
            ),
          ),
        ]),
        if (_fuente != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Icon(Icons.home, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(child: Text(_textoFuente[_fuente] ?? '', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13))),
            ]),
          ),
      ]);
}
