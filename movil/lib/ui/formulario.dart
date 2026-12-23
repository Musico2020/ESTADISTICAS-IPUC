import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../datos/reglas.dart';
import '../datos/repositorio.dart';
import 'campos.dart';
import 'tema.dart';

/// Formulario en una sola pantalla con los botones de guardar siempre a la vista, también con el teclado abierto.
/// Pregunta antes de salir si [foto] cambió. El formulario guarda y sale con Navigator.pop, que no pregunta.
class FormularioUnico extends StatefulWidget {
  const FormularioUnico({
    super.key,
    required this.titulo,
    required this.hijos,
    required this.resumen,
    required this.textoGuardar,
    required this.enviando,
    required this.guardar,
    required this.foto,
    this.guardarOtro,
    this.vuelta = 0,
  });
  final String titulo;
  final List<Widget> hijos;
  final String resumen;
  final String textoGuardar;
  final bool enviando;
  final VoidCallback guardar;
  /// Todo lo que la persona puede cambiar, en un texto comparable. Se toma al abrir y cada vez que cambia [vuelta];
  /// si al salir es distinto, hay algo sin guardar.
  final String Function() foto;
  /// Guarda y deja el formulario listo para otro. null al corregir.
  final VoidCallback? guardarOtro;
  /// Cambia al registrar otro: el contenido se crea de nuevo, arriba y con lo opcional cerrado.
  final int vuelta;

  @override
  State<FormularioUnico> createState() => _FormularioUnicoState();
}

class _FormularioUnicoState extends State<FormularioUnico> {
  late String _alAbrir;
  bool _preguntando = false;

  @override
  void initState() {
    super.initState();
    _alAbrir = widget.foto();
  }

  @override
  void didUpdateWidget(FormularioUnico anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.vuelta != widget.vuelta) _alAbrir = widget.foto();
    // Al empezar a guardar se cierra el teclado: el contenido queda bloqueado.
    if (widget.enviando && !anterior.enviando) FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Atrás del sistema o «Cerrar».
  Future<void> _salir() async {
    if (_preguntando) return;
    // Salir a medio guardar dejaría sin saber si quedó guardado: se espera la respuesta.
    if (widget.enviando) return avisar(context, 'Se está guardando. Espere un momento.');
    if (widget.foto() == _alAbrir) return Navigator.of(context).pop();
    _preguntando = true;
    final salir = await showDialog<bool>(
      context: context,
      builder: (c) {
        TextButton boton(String texto, bool valor, [Color? color]) => TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(64, 48), foregroundColor: color),
              onPressed: () => Navigator.of(c).pop(valor),
              child: Text(texto),
            );
        return AlertDialog(
          title: const Text('¿Salir sin guardar?', style: TextStyle(fontFamily: letraTitulo, fontSize: 20, fontWeight: FontWeight.w600)),
          content: const Text('Se perderá lo que escribió.'),
          actions: [boton('Seguir aquí', false), boton('Salir', true, Theme.of(c).colorScheme.error)],
        );
      },
    );
    _preguntando = false;
    if (salir == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) _salir();
        },
        child: _pantalla(context),
      );

  Widget _pantalla(BuildContext context) {
    final FormularioUnico(:titulo, :hijos, :resumen, :textoGuardar, :enviando, :guardar, :guardarOtro, :vuelta) = widget;
    final esquema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(titulo),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(72, 48)),
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Cerrar'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      // Mientras guarda, lo que se escribiera se perdería: el contenido no responde.
      body: AbsorbPointer(
        absorbing: enviando,
        child: SafeArea(
          top: false,
          bottom: false,
          child: SingleChildScrollView(
            key: ValueKey(vuelta),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
          ),
        ),
      ),
      // En bottomNavigationBar y subida lo que mida el teclado: los botones siguen a la vista, lo que se
      // desplaza termina donde empieza la barra y los avisos flotan encima sin taparlos.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Container(
          decoration: BoxDecoration(color: esquema.surface, border: Border(top: BorderSide(color: esquema.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(resumen, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: letraTitulo, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(children: [
                  if (guardarOtro != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                        onPressed: enviando ? null : guardarOtro,
                        child: const Text('Guardar y registrar otro', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.1)),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                      onPressed: enviando ? null : guardar,
                      child: Text(enviando ? 'Guardando...' : textoGuardar, textAlign: TextAlign.center),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dice que no se pudo guardar. Un registro nuevo sin respuesta pudo quedar guardado: va en un cuadro que hay que
/// cerrar, y no en un aviso que pasa, para que se lea antes de repetirlo. [registros] se abre encima del formulario,
/// para mirar sin perder lo escrito. Repetir una corrección no duplica nada.
void avisarFalla(BuildContext context, Object falla, {required bool nuevo, required Widget registros}) {
  if (!nuevo || falla is! SinRespuesta) {
    return avisar(context, 'No se pudo guardar. Revise el internet; lo escrito no se ha perdido.', error: true);
  }
  ScaffoldMessenger.of(context).clearSnackBars();
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) {
      TextButton boton(String texto, VoidCallback alTocar) =>
          TextButton(style: TextButton.styleFrom(minimumSize: const Size(64, 48)), onPressed: alTocar, child: Text(texto));
      return AlertDialog(
        content: const Text('No llegó respuesta y puede que sí se haya guardado. Mire en Registros antes de guardarlo otra vez.'),
        actions: [
          boton('Entendido', () => Navigator.of(c).pop()),
          boton('Ver Registros', () => Navigator.of(c)..pop()..push(MaterialPageRoute<void>(builder: (_) => registros))),
        ],
      );
    },
  );
}

/// Parte opcional del formulario. [abierto] cuenta solo al aparecer; con [conError] se abre sola y queda abierta.
class Plegable extends StatefulWidget {
  const Plegable({super.key, required this.titulo, required this.hijos, this.resumen = 'Opcional', this.abierto = false, this.conError = false});
  final String titulo;
  final String resumen;
  final bool abierto;
  final bool conError;
  final List<Widget> hijos;
  @override
  State<Plegable> createState() => _PlegableState();
}

class _PlegableState extends State<Plegable> {
  late bool _abierto = widget.abierto || widget.conError;

  @override
  void didUpdateWidget(Plegable anterior) {
    super.didUpdateWidget(anterior);
    if (widget.conError) _abierto = true;
  }

  @override
  Widget build(BuildContext context) {
    final tenue = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
        margin: const EdgeInsets.only(bottom: 10),
        semanticContainer: false,
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MergeSemantics(child: Semantics(
            button: true,
            expanded: _abierto,
            child: InkWell(
              onTap: () => setState(() => _abierto = !_abierto),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: LayoutBuilder(builder: (context, medidas) {
                    final estiloResumen = DefaultTextStyle.of(context).style.merge(TextStyle(color: tenue));
                    // El título toma lo que necesita y deja al resumen al menos lo suyo, hasta 96; si no cabe, baja de línea.
                    final medida = TextPainter(
                      text: TextSpan(text: widget.resumen, style: estiloResumen),
                      textScaler: MediaQuery.textScalerOf(context),
                      textDirection: Directionality.of(context),
                      maxLines: 1,
                    )..layout();
                    final reserva = math.min(medida.width.ceilToDouble(), 96.0);
                    medida.dispose();
                    return Row(children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: math.max(0, medidas.maxWidth - 34 - reserva)),
                        child: Text(widget.titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(widget.resumen, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: estiloResumen)),
                      Icon(_abierto ? Icons.expand_less : Icons.expand_more, color: tenue),
                    ]);
                  }),
                ),
              ),
            ),
          )),
          if (_abierto)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.hijos),
            ),
        ]),
      );
  }
}

/// «Hoy, martes 22 de diciembre, Zona 3» con Cambiar, que muestra los campos de fecha y zona.
class LineaContexto extends StatelessWidget {
  const LineaContexto({super.key, required this.texto, required this.hijos, this.abierta = false, this.conError = false});
  final String texto;
  final bool abierta;
  final bool conError;
  final List<Widget> hijos;
  @override
  Widget build(BuildContext context) => Plegable(titulo: texto, resumen: 'Cambiar', abierto: abierta, conError: conError, hijos: hijos);
}

/// La zona de una cuenta que no la elige: en el sitio de [LineaContexto] y con su aspecto, sin nada que abrir.
class ZonaFija extends StatelessWidget {
  const ZonaFija(this.zona, {super.key, this.error});
  final String zona;
  final String? error;
  @override
  Widget build(BuildContext context) => PuntoError(
        error,
        child: Card(
          margin: const EdgeInsets.only(bottom: 10),
          semanticContainer: false,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            alignment: Alignment.centerLeft,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(zona.isEmpty ? 'Sin zona' : zona, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
        ),
      );
}

/// Casas donde ya hubo culto: tocar una llena dirección, dueño y punto del mapa.
class CasasRecientes extends StatelessWidget {
  const CasasRecientes({super.key, required this.casas, required this.elegida, required this.alElegir});
  final List<CasaReciente> casas;
  final String elegida;
  final ValueChanged<CasaReciente> alElegir;

  @override
  Widget build(BuildContext context) {
    if (casas.isEmpty) return const SizedBox();
    final esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Casas recientes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final c in casas)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: MergeSemantics(child: Semantics(selected: c.direccion == elegida, child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    foregroundColor: esquema.onSurface,
                    backgroundColor: c.direccion == elegida ? esquema.secondaryContainer : null,
                    side: BorderSide(color: c.direccion == elegida ? esquema.primary : esquema.outlineVariant, width: 1.5),
                  ),
                  onPressed: () => alElegir(c),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.direccion),
                    if (c.dueno.isNotEmpty) Text(c.dueno, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: esquema.onSurfaceVariant)),
                  ]),
                ))),
              ),
          ]),
        ),
      ]),
    );
  }
}
