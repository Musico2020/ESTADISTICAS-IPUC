import 'package:flutter/material.dart';

import '../datos/modelos.dart';
import '../datos/reglas.dart';
import '../ui/plano.dart';
import '../ui/tema.dart';
import 'mapa_zona.dart';
import 'registrar.dart';
import 'sesion.dart';

/// Números del año en el alcance del usuario (la base de datos solo entrega lo que puede ver).
class _Resumen {
  const _Resumen(this.avance, this.cultos, this.hogares);
  final int avance;
  final int cultos;
  final int hogares;

  static Future<_Resumen> cargar(Sesion s) async {
    final anio = DateTime.now().year;
    final r = await Future.wait([s.repo.manzanasAlcanzadas('$anio-01-01', '$anio-12-31'), s.repo.cultos('$anio-01-01', '$anio-12-31'), s.repo.hogares(soloConUbicacion: false)]);
    final ids = s.misZonas.map((z) => z.id).toSet();
    final activas = s.manzanas.where((m) => m.activa && ids.contains(m.zonaId)).toList();
    final alcanzadas = activas.where((m) => (r[0] as Set<String>).contains(m.id)).length;
    final hogares = (r[2] as List<Map<String, dynamic>>).where((h) => (h['creado_en'] as String).startsWith('$anio')).length;
    return _Resumen(activas.isEmpty ? 0 : (alcanzadas * 100 / activas.length).round(), (r[1] as List).length, hogares);
  }
}

class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key, required this.sesion, this.alRegistrar});
  final Sesion sesion;
  /// Al volver de un formulario abierto desde las tarjetas.
  final VoidCallback? alRegistrar;
  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  late Future<_Resumen> _resumen = _Resumen.cargar(widget.sesion);

  Future<void> _ir(Widget pantalla) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => pantalla));
    // Al volver de registrar algo, el resumen se actualiza.
    if (mounted) _recargar();
  }

  void _recargar() => setState(() {
        _resumen = _Resumen.cargar(widget.sesion);
      });

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final p = s.perfil;
    final alcance = switch (p.rol) {
      Rol.coordinadorSector => 'Sector ${s.sectores.where((x) => x.id == p.sectorId).map((x) => x.numero).firstOrNull ?? ''}',
      Rol.coordinadorZona || Rol.liderZona => s.nombreZona(p.zonaId),
      _ => 'Todas las zonas',
    };
    final fecha = textoFecha(hoyIso()).replaceFirst('Hoy, ', '');
    final nombre = p.nombre.split(' ').first;
    return Scaffold(
      body: Stack(children: [
        RefreshIndicator(
          // La rueda sale debajo de la barra de estado y no detrás.
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: () async => _recargar(),
          child: ListView(padding: EdgeInsets.zero, children: [
            Stack(clipBehavior: Clip.none, children: [
              // Con esta opacidad el texto blanco se lee (4.5:1) aun sobre una casa encendida.
              const Positioned.fill(
                child: ColoredBox(color: Colores.navy, child: Opacity(opacity: 0.55, child: CustomPaint(painter: Plano()))),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 12, 70),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
                      child: ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/logo-ipuc.png', width: 34, height: 34, fit: BoxFit.cover)),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('IPUC Dangond', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
                    IconButton(
                      tooltip: 'Cerrar sesión',
                      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.14)),
                      icon: const Icon(Icons.logout, color: Colors.white),
                      onPressed: s.repo.salir,
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Text('¡Hola, $nombre!', style: const TextStyle(color: Colors.white, fontFamily: letraTitulo, fontSize: 25, fontWeight: FontWeight.w600)),
                  Text(fecha[0].toUpperCase() + fecha.substring(1), style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(color: Colores.navy2, borderRadius: BorderRadius.circular(99)),
                    child: Text('${etiquetaRol[p.rol]}${alcance.isEmpty ? '' : ', $alcance'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ),
                ]),
              ),
              Positioned(
                left: 16, right: 16, bottom: -44,
                child: FutureBuilder<_Resumen>(
                  future: _resumen,
                  builder: (context, r) {
                    String v(int Function(_Resumen) f, [String sufijo = '']) => r.hasData ? '${f(r.data!)}$sufijo' : (r.hasError ? '-' : '…');
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Color(0x330B1B3F), blurRadius: 24, offset: Offset(0, 10))],
                      ),
                      child: Row(children: [
                        _Dato(v((x) => x.avance, '%'), 'Manzanas', Colores.evangelismo),
                        _Dato(v((x) => x.cultos), 'Cultos', Colores.cultos),
                        _Dato(v((x) => x.hogares), 'Hogares BIS', Colores.vis),
                      ]),
                    );
                  },
                ),
              ),
            ]),
            const SizedBox(height: 60),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                for (var i = 0; i < opcionesRegistro.length; i += 2) ...[
                  // Las dos tarjetas de una fila quedan de la misma altura, también con letra grande.
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final (n, o) in opcionesRegistro.sublist(i, i + 2).indexed) ...[
                        if (n > 0) const SizedBox(width: 12),
                        _Mosaico(o.icono, o.titulo, o.detalle, () async {
                          await _ir(o.pantalla(s));
                          if (mounted) widget.alRegistrar?.call();
                        }),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
                _Ancho(onTap: () => _ir(PantallaMapa(sesion: s))),
                const SizedBox(height: 24),
              ]),
            ),
          ]),
        ),
        // La hora y la batería quedan sobre azul, sin que el texto les pase por debajo al desplazar.
        Positioned(left: 0, right: 0, top: 0, height: MediaQuery.paddingOf(context).top, child: const ColoredBox(color: Colores.navy)),
      ]),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.valor, this.texto, this.color);
  final String valor;
  final String texto;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colorCifra(color, Theme.of(context).brightness))),
          Text(texto, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _Mosaico extends StatelessWidget {
  const _Mosaico(this.icono, this.titulo, this.detalle, this.alTocar);
  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback alTocar;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: alTocar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icono, color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(height: 14),
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(detalle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Ancho extends StatelessWidget {
  const _Ancho({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Mapa de mi zona',
        child: Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              height: 86,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(color: Colores.navy),
              child: Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(color: Colores.navy2, borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.map, color: Colors.white),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Mapa de mi zona', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('Casas, hogares y manzanas en tiempo real', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ]),
            ),
          ),
        ),
      );
}
