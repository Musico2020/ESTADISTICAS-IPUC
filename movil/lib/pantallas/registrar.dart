import 'package:flutter/material.dart';

import '../ui/tema.dart';
import 'formulario_culto.dart';
import 'formulario_hogar.dart';
import 'formulario_persona.dart';
import 'formulario_reporte.dart';
import 'sesion.dart';

typedef OpcionRegistro = ({IconData icono, String titulo, String detalle, Widget Function(Sesion) pantalla});

/// Lo que se puede registrar, para el inicio y para el botón Registrar.
final opcionesRegistro = <OpcionRegistro>[
  (icono: Icons.home_outlined, titulo: 'Culto en casa', detalle: 'Asistencia y ofrenda', pantalla: (s) => FormularioCulto(sesion: s)),
  (icono: Icons.family_restroom, titulo: 'Hogar BIS', detalle: 'La familia completa', pantalla: (s) => FormularioHogar(sesion: s)),
  (icono: Icons.volunteer_activism_outlined, titulo: 'Amigo', detalle: 'Oración y seguimiento', pantalla: (s) => FormularioPersona(sesion: s)),
  (icono: Icons.campaign_outlined, titulo: 'Jornada', detalle: 'Evangelismo por manzanas', pantalla: (s) => FormularioReporte(sesion: s)),
];

/// Pregunta qué se va a registrar y abre su formulario. Termina cuando se cierra el formulario.
/// Devuelve false si se cerró la pregunta sin elegir nada.
Future<bool> abrirRegistrar(BuildContext context, Sesion sesion) async {
  final elegida = await showModalBottomSheet<OpcionRegistro>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Text('¿Qué va a registrar?', style: TextStyle(fontFamily: letraTitulo, fontSize: 20, fontWeight: FontWeight.w600)),
        ),
        for (final o in opcionesRegistro)
          ListTile(
            minTileHeight: 64,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(o.icono, color: Theme.of(c).colorScheme.primary),
            title: Text(o.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(o.detalle),
            onTap: () => Navigator.of(c).pop(o),
          ),
      ]),
    ),
  );
  if (elegida == null || !context.mounted) return false;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => elegida.pantalla(sesion)));
  return true;
}
