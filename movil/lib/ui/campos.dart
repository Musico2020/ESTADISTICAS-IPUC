import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';
import '../datos/reglas.dart';
import 'tema.dart';

/// Marca dónde está un campo que puede tener error, para que [irAlPrimerError] lo encuentre.
class PuntoError extends StatelessWidget {
  const PuntoError(this.error, {super.key, required this.child});
  final String? error;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Baja hasta el primer campo con error dentro de [raiz]. Espera al siguiente cuadro, cuando lo plegado ya se abrió.
void irAlPrimerError(BuildContext raiz) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!raiz.mounted) return;
      // Sin teclado se ve más del formulario.
      FocusManager.instance.primaryFocus?.unfocus();
      Element? primero;
      void buscar(Element e) {
        if (primero != null) return;
        final w = e.widget;
        if (w is PuntoError && w.error != null) {
          primero = e;
        } else {
          e.visitChildren(buscar);
        }
      }

      raiz.visitChildElements(buscar);
      if (primero != null) Scrollable.ensureVisible(primero!, alignment: 0.2, duration: const Duration(milliseconds: 250));
    });

/// Campo de texto con su mensaje de error. Los errores se quitan al escribir (ver alCambiar del formulario).
class Campo extends StatelessWidget {
  const Campo(this.etiqueta, this.control, {super.key, this.error, this.numero = false, this.lineas = 1, this.ayuda, this.alCambiar, this.teclado, this.icono, this.foco});
  final String etiqueta;
  final TextEditingController control;
  final String? error;
  final bool numero;
  final int lineas;
  final String? ayuda;
  final VoidCallback? alCambiar;
  final TextInputType? teclado;
  final IconData? icono;
  final FocusNode? foco;

  @override
  Widget build(BuildContext context) => PuntoError(error, child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: control,
          focusNode: foco,
          keyboardType: teclado ?? (numero ? TextInputType.number : (lineas > 1 ? TextInputType.multiline : TextInputType.text)),
          textCapitalization: numero || teclado == TextInputType.phone ? TextCapitalization.none : TextCapitalization.sentences,
          maxLines: lineas,
          onChanged: (_) => alCambiar?.call(),
          decoration: InputDecoration(labelText: etiqueta, hintText: ayuda, errorText: error, prefixIcon: icono == null ? null : Icon(icono)),
        ),
      ));
}

/// Etiqueta pequeña en negrita sobre un control.
class Etiqueta extends StatelessWidget {
  const Etiqueta(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      );
}

/// Número entero con botones − y + grandes. El valor vive en un TextEditingController para poder escribirlo.
/// Vacío muestra una raya, y − lo pone en cero.
class Contador extends StatelessWidget {
  const Contador(this.etiqueta, this.control, {super.key, this.error, this.alCambiar});
  final String etiqueta;
  final TextEditingController control;
  final String? error;
  final VoidCallback? alCambiar;

  int get _n => int.tryParse(control.text.trim()) ?? 0;
  void _poner(int v) {
    control.text = '${v < 0 ? 0 : v}';
    alCambiar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    Widget boton(IconData icono, String nombre, VoidCallback? accion) => Semantics(
          button: true,
          enabled: accion != null,
          label: '$nombre a $etiqueta',
          child: Material(
            color: esquema.secondaryContainer.withValues(alpha: accion == null ? 0.45 : 1),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: accion, child: SizedBox.square(dimension: 48, child: Icon(icono, color: esquema.primary.withValues(alpha: accion == null ? 0.4 : 1)))),
          ),
        );
    return PuntoError(
      error,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListenableBuilder(
            listenable: control,
            builder: (context, _) => Row(children: [
              Expanded(child: Text(etiqueta, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
              boton(Icons.remove, 'Restar uno', _n > 0 || control.text.trim().isEmpty ? () => _poner(_n - 1) : null),
              Semantics(
                label: etiqueta,
                child: SizedBox(
                width: 72,
                child: TextField(
                  controller: control,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                  onTap: () => control.selection = TextSelection(baseOffset: 0, extentOffset: control.text.length),
                  onChanged: (_) => alCambiar?.call(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    hintText: '—', filled: false, isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, errorBorder: InputBorder.none,
                  ),
                ),
                ),
              ),
              boton(Icons.add, 'Sumar uno', () => _poner(_n + 1)),
            ]),
          ),
          if (error != null) Text(error!, style: TextStyle(color: esquema.error, fontSize: 12.5)),
        ]),
      ),
    );
  }
}

/// Pregunta de sí o no con dos botones grandes.
class SiNo extends StatelessWidget {
  const SiNo(this.pregunta, this.valor, this.alCambiar, {super.key});
  final String pregunta;
  final bool valor;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    Widget opcion(String texto, bool v) {
      final activo = valor == v;
      return Expanded(
        child: Semantics(
          button: true,
          selected: activo,
          label: '$pregunta: $texto',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => alCambiar(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: activo ? color.withValues(alpha: 0.12) : Theme.of(context).colorScheme.surface,
                border: Border.all(color: activo ? color : const Color(0xFFCFD5E3), width: activo ? 2 : 1.5),
              ),
              child: Text(texto, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: activo ? color : Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Etiqueta(pregunta),
        Row(children: [opcion('Sí', true), const SizedBox(width: 10), opcion('No', false)]),
      ]),
    );
  }
}

class Casilla extends StatelessWidget {
  const Casilla(this.texto, this.valor, this.alCambiar, {super.key});
  final String texto;
  final bool valor;
  final ValueChanged<bool> alCambiar;
  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: valor ? color.withValues(alpha: 0.08) : null,
        border: Border.all(color: valor ? color : const Color(0xFFCFD5E3), width: 1.5),
      ),
      // El Material propio deja ver la onda al tocar sobre el fondo de la casilla.
      child: Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          value: valor,
          onChanged: (v) => alCambiar(v ?? false),
          title: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
          controlAffinity: ListTileControlAffinity.leading,
          // Poco margen: con letra grande un texto largo quedaba en una columna angosta.
          contentPadding: const EdgeInsets.only(left: 4, right: 8),
          horizontalTitleGap: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

/// Tarjeta de un bloque del formulario o del detalle.
class Seccion extends StatelessWidget {
  const Seccion(this.titulo, this.hijos, {super.key, this.icono, this.detalle});
  final String titulo;
  final List<Widget> hijos;
  final IconData? icono;
  final String? detalle;
  @override
  Widget build(BuildContext context) {
    final tenue = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      semanticContainer: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: const TextStyle(fontFamily: letraTitulo, fontSize: 18, fontWeight: FontWeight.w600)),
                if (detalle != null) Text(detalle!, style: TextStyle(fontSize: 12.5, color: tenue)),
              ]),
            ),
            if (icono != null) Icon(icono, color: tenue, size: 20),
          ]),
          const SizedBox(height: 14),
          ...hijos,
        ]),
      ),
    );
  }
}

/// Aviso de una línea con ícono, en verde (listo) o naranja (atención).
class Aviso extends StatelessWidget {
  const Aviso(this.texto, {super.key, this.bien = true});
  final String texto;
  final bool bien;
  @override
  Widget build(BuildContext context) {
    // En el tema oscuro, tonos más claros para que se lea.
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final color = bien ? Color(oscuro ? 0xFF34D399 : 0xFF059669) : Color(oscuro ? 0xFFFBBF24 : 0xFFD97706);
    // El texto va más oscuro que el icono en el tema claro, para llegar a 4,5:1 sobre el fondo pálido.
    final colorTexto = oscuro ? color : Color(bien ? 0xFF065F46 : 0xFF92400E);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(bien ? Icons.check_circle : Icons.info, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(texto, style: TextStyle(color: colorTexto, fontWeight: FontWeight.w700, fontSize: 13))),
      ]),
    );
  }
}

/// Selector de zona para quien maneja varias; para los demás muestra su zona fija.
class SelectorZona extends StatelessWidget {
  const SelectorZona({super.key, required this.zonas, required this.valor, required this.puedeElegir, required this.alCambiar, this.error});
  final List<Zona> zonas;
  final String? valor;
  final bool puedeElegir;
  final ValueChanged<String?> alCambiar;
  final String? error;

  @override
  Widget build(BuildContext context) {
    if (!puedeElegir) {
      final nombre = zonas.where((z) => z.id == valor).map((z) => z.nombre).firstOrNull ?? '...';
      return PuntoError(
        error,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: InputDecorator(decoration: InputDecoration(labelText: 'Zona', errorText: error, prefixIcon: const Icon(Icons.layers)), child: Text(nombre, style: const TextStyle(fontWeight: FontWeight.w700))),
        ),
      );
    }
    return PuntoError(
      error,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          initialValue: valor,
          items: [for (final z in zonas) DropdownMenuItem(value: z.id, child: Text(z.nombre))],
          onChanged: alCambiar,
          decoration: InputDecoration(labelText: 'Zona', errorText: error, prefixIcon: const Icon(Icons.layers)),
        ),
      ),
    );
  }
}

/// Lista desplegable de textos fijos (parentesco, seguimiento...).
class Desplegable extends StatelessWidget {
  const Desplegable(this.etiqueta, this.valor, this.opciones, this.alCambiar, {super.key, this.error});
  final String etiqueta;
  final String? valor;
  final Map<String, String> opciones;
  final ValueChanged<String?> alCambiar;
  final String? error;
  @override
  Widget build(BuildContext context) => PuntoError(error, child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          initialValue: valor == null || valor!.isEmpty ? null : valor,
          // Una opción larga con letra grande se recorta en vez de salirse.
          isExpanded: true,
          items: [for (final o in opciones.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
          onChanged: alCambiar,
          decoration: InputDecoration(labelText: etiqueta, errorText: error),
        ),
      ));
}

class SelectorFecha extends StatelessWidget {
  const SelectorFecha({super.key, required this.etiqueta, required this.valor, required this.alCambiar, this.error});
  final String etiqueta;
  final String valor;
  final ValueChanged<String> alCambiar;
  final String? error;
  @override
  Widget build(BuildContext context) => PuntoError(error, child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final elegida = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(valor) ?? DateTime.now(),
              firstDate: DateTime(2024),
              lastDate: DateTime.now(),
            );
            if (elegida != null) alCambiar(elegida.toIso8601String().substring(0, 10));
          },
          child: InputDecorator(
            decoration: InputDecoration(labelText: etiqueta, errorText: error, prefixIcon: const Icon(Icons.calendar_month)),
            child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      ));
}

/// Botón de GPS con el estado de la ubicación debajo.
class BotonUbicacion extends StatelessWidget {
  const BotonUbicacion({super.key, required this.buscando, required this.ubicacion, required this.alTocar, this.precision, this.error, this.opcional = false});
  final bool buscando;
  final LatLng? ubicacion;
  final int? precision;
  final VoidCallback alTocar;
  final String? error;
  final bool opcional;
  @override
  Widget build(BuildContext context) => PuntoError(error, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OutlinedButton.icon(
          // Con letra grande el texto baja de línea: que no toque el borde.
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
          onPressed: buscando ? null : alTocar,
          icon: const Icon(Icons.my_location),
          label: Text(buscando ? 'Buscando ubicación...' : opcional ? 'Usar mi ubicación (opcional)' : 'Usar mi ubicación'),
        ),
        if (ubicacion != null)
          Aviso('Ubicada: ${ubicacion!.latitude.toStringAsFixed(5)}, ${ubicacion!.longitude.toStringAsFixed(5)}${precision == null ? '' : ' · ±$precision m'}')
        else
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Estando en la casa, toque el botón. También puede tocar el mapa para marcar el punto.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 10),
      ]));
}

/// Pide la ubicación una sola vez; no sigue a nadie.
Future<(LatLng?, int?, String?)> ubicacionActual() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return (null, null, 'Active el GPS del celular e intente de nuevo.');
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
      return (null, null, 'Sin permiso de ubicación. Puede marcar la casa tocando el mapa.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    return (LatLng(pos.latitude, pos.longitude), pos.accuracy.round(), null);
  } catch (_) {
    return (null, null, 'No se pudo obtener la ubicación. Marque la casa tocando el mapa.');
  }
}

/// Reemplaza los avisos que esperan turno: lo último que pasó se dice enseguida.
void avisar(BuildContext context, String texto, {bool error = false}) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(texto), backgroundColor: error ? Colors.red.shade700 : null));

/// Busca en el mapa la dirección escrita. Sola, 1,5 s después de dejar de escribir o al salir del campo,
/// si todavía no hay punto marcado. El botón siempre busca y mueve el punto.
class BotonDireccion extends StatefulWidget {
  const BotonDireccion({super.key, required this.direccion, required this.buscar, required this.alUbicar, required this.punto, this.foco, this.vigencia});
  final TextEditingController direccion;
  final Future<({LatLng? punto, String mensaje})> Function(String) buscar;
  final void Function(LatLng) alUbicar;
  /// El punto marcado en el formulario (GPS, mapa o búsqueda anterior): si ya hay uno, la búsqueda sola no lo mueve.
  final LatLng? punto;
  /// Foco del campo de la dirección, para buscar al pasar al campo siguiente.
  final FocusNode? foco;
  /// Cambia cuando la persona hace algo que deja vieja la búsqueda en curso (elegir una casa, tocar el mapa,
  /// cambiar de zona, pedir el GPS): su respuesta se descarta. El botón también la cambia al pedir.
  final ValueNotifier<int>? vigencia;
  @override
  State<BotonDireccion> createState() => _BotonDireccionState();
}

class _BotonDireccionState extends State<BotonDireccion> {
  bool _buscando = false;
  String? _mensaje;
  /// Lo que encontró la última búsqueda: su mensaje vale mientras el formulario siga en ese punto.
  LatLng? _hallado;
  Timer? _espera;
  String? _ultimo;
  /// Número de la búsqueda en curso: al descartarla sube y su respuesta ya no cuenta.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    widget.direccion.addListener(_alEscribir);
    widget.foco?.addListener(_alCambiarFoco);
    widget.vigencia?.addListener(_anular);
  }

  @override
  void dispose() {
    _espera?.cancel();
    widget.direccion.removeListener(_alEscribir);
    widget.foco?.removeListener(_alCambiarFoco);
    widget.vigencia?.removeListener(_anular);
    super.dispose();
  }

  void _anular() {
    if (!mounted || !_buscando) return;
    _pedido++;
    // Lo descartado se puede volver a buscar, aunque el texto sea el mismo.
    _ultimo = null;
    setState(() => _buscando = false);
  }

  void _alEscribir() {
    // El control avisa también al mover el cursor: solo cuenta si cambió el texto.
    if (widget.direccion.text.trim() != _ultimo) {
      _anular();
      // El mensaje era de la dirección anterior.
      if (_mensaje != null) setState(() => _mensaje = null);
    }
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 1500), _sola);
  }

  void _alCambiarFoco() {
    if (widget.foco!.hasFocus) return;
    _espera?.cancel();
    _sola();
  }

  void _sola() {
    final texto = widget.direccion.text.trim();
    if (!mounted || _buscando || !debeUbicarSolo(texto: texto, hayPunto: widget.punto != null, ultimoBuscado: _ultimo)) return;
    _buscar(texto, sola: true);
  }

  Future<void> _ubicar() async {
    final texto = widget.direccion.text.trim();
    if (texto.isEmpty) {
      setState(() { _mensaje = 'Escriba primero la dirección.'; _hallado = null; });
      return;
    }
    FocusScope.of(context).unfocus();
    await _buscar(texto, sola: false);
  }

  Future<void> _buscar(String texto, {required bool sola}) async {
    _espera?.cancel();
    _ultimo = texto;
    // Pedirla con el botón deja viejo lo anterior (un GPS en camino); la búsqueda sola no.
    if (!sola) widget.vigencia?.value++;
    final pedido = ++_pedido;
    bool vieja() => !mounted || pedido != _pedido;
    setState(() { _buscando = true; _mensaje = null; });
    try {
      final r = await widget.buscar(texto);
      if (vieja()) return;
      // Si mientras buscaba se marcó el punto con el GPS o el mapa, la búsqueda sola no lo mueve.
      if (r.punto != null && !(sola && widget.punto != null)) widget.alUbicar(r.punto!);
      setState(() { _mensaje = r.mensaje; _hallado = r.punto; });
    } catch (_) {
      if (vieja()) return;
      setState(() { _mensaje = 'No se pudo buscar la dirección. Revise el internet.'; _hallado = null; });
    }
    if (!vieja()) setState(() => _buscando = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OutlinedButton.icon(
            onPressed: _buscando ? null : _ubicar,
            icon: const Icon(Icons.travel_explore),
            label: Text(_buscando ? 'Buscando...' : 'Ubicar esta dirección'),
          ),
          if (_mensaje != null && (_hallado == null || _hallado == widget.punto)) Aviso(_mensaje!, bien: _hallado != null),
        ]),
      );
}
