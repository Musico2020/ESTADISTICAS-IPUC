import 'package:flutter/material.dart';

import '../datos/reglas.dart';
import '../ui/tema.dart';
import 'registros.dart' show sinCoincidencias;
import 'sesion.dart';

/// BIS niños: los menores de 18 años de los hogares visitados, con su ficha.
class PantallaNinos extends StatefulWidget {
  const PantallaNinos({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaNinos> createState() => _PantallaNinosState();
}

class _PantallaNinosState extends State<PantallaNinos> {
  late Future<List<Map<String, dynamic>>> _ninos = widget.sesion.repo.ninos();
  String _busqueda = '';

  Future<void> _recargar() async {
    setState(() {
      _ninos = widget.sesion.repo.ninos();
    });
  }

  void _verFicha(Map<String, dynamic> n) {
    final hogar = n['hogares'] as Map<String, dynamic>?;
    String t(String k) => (n[k] as String?)?.trim().isNotEmpty == true ? n[k] as String : '-';
    final filas = [
      ('Edad', '${n['edad']} años'), ('Parentesco', t('parentesco')), ('Zona', widget.sesion.nombreZona(n['zona_id'] as String)),
      ('Hogar', hogar == null ? '-' : '${hogar['familia']} · ${hogar['direccion']}'), ('Necesidad del hogar', (hogar?['calamidad'] as String?) ?? '-'),
      ('Colegio', t('colegio')), ('Grado', t('grado')), ('Talla', t('talla')), ('Salud o necesidades', t('salud')),
      ('Escuela dominical', n['escuela_dominical'] == true ? 'Sí' : 'No'),
      ('Petición', n['pide_oracion'] == true ? ((n['peticion'] as String?) ?? 'Sí') : 'No'),
      ('Seguimiento', estadosSeguimiento[n['estado_seguimiento']] ?? '-'),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // Al estirar la ficha no queda debajo de la hora ni de los botones del celular.
      useSafeArea: true,
      builder: (hoja) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, desplazar) => ListView(controller: desplazar, padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.paddingOf(hoja).bottom), children: [
          Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Text(_iniciales(n['nombre'] as String), style: TextStyle(color: Theme.of(context).colorScheme.onSecondaryContainer, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(n['nombre'] as String, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 14),
          for (final (k, v) in filas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 140, child: Text(k, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600))),
                Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          const SizedBox(height: 8),
          Text('La ficha se corrige en el sitio web, en BIS niños.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('BIS niños')),
      body: RefreshIndicator(
        onRefresh: _recargar,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _ninos,
          builder: (context, r) {
            if (r.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (r.hasError) {
              return ListView(padding: const EdgeInsets.all(24), children: [
                const Text('No se pudieron cargar los niños. Revise el internet.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: _recargar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
              ]);
            }
            final todos = r.data!;
            final lista = todos.where((n) => normalizar(n['nombre'] as String).contains(normalizar(_busqueda.trim()))).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Buscar por nombre', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _busqueda = v),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _Cifra('${todos.length}', 'Niños', Colores.vis),
                const SizedBox(width: 10),
                _Cifra('${todos.where((n) => n['colegio'] != null).length}', 'Estudian', Colores.evangelismo),
                const SizedBox(width: 10),
                _Cifra('${todos.where((n) => n['escuela_dominical'] == true).length}', 'Esc. dominical', Colores.cultos),
              ]),
              const SizedBox(height: 12),
              if (lista.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(todos.isEmpty ? 'Todavía no hay niños. Aparecen al registrarlos como integrantes de un hogar BIS.' : sinCoincidencias, textAlign: TextAlign.center),
                ),
              for (final n in lista)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => _verFicha(n),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: CircleAvatar(backgroundColor: Theme.of(context).colorScheme.secondaryContainer, child: Text(_iniciales(n['nombre'] as String), style: TextStyle(color: Theme.of(context).colorScheme.onSecondaryContainer, fontWeight: FontWeight.w800))),
                    title: Text(n['nombre'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text([
                      '${n['edad']} años',
                      if (n['hogares'] != null) (n['hogares'] as Map)['familia'] as String,
                      if (n['colegio'] != null) '${n['colegio']}${n['grado'] != null ? ' · ${n['grado']}' : ''}',
                    ].join(' · ')),
                    trailing: Wrap(spacing: 4, children: [
                      if (n['enfermo'] == true || n['salud'] != null)
                        Icon(Icons.healing, color: Colores.casos, size: 20, semanticLabel: n['enfermo'] == true ? 'Enfermo' : 'Salud o cuidados'),
                      if (n['escuela_dominical'] == true) const Icon(Icons.church, color: Colores.cultos, size: 20, semanticLabel: 'Escuela dominical'),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ),
      );
}

String _iniciales(String nombre) => nombre.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

class _Cifra extends StatelessWidget {
  const _Cifra(this.valor, this.texto, this.color);
  final String valor;
  final String texto;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colorCifra(color, Theme.of(context).brightness))),
            Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      );
}
