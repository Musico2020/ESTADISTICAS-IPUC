import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/plano.dart';
import '../ui/tema.dart';

class PantallaIngreso extends StatefulWidget {
  const PantallaIngreso({super.key, required this.alIngresar});
  final Future<void> Function(String usuario, String clave) alIngresar;

  @override
  State<PantallaIngreso> createState() => _PantallaIngresoState();
}

class _PantallaIngresoState extends State<PantallaIngreso> {
  final _usuario = TextEditingController();
  final _clave = TextEditingController();
  String? _error;
  bool _enviando = false;
  bool _ver = false;
  final _boton = GlobalKey();

  /// Un error nuevo empuja el botón hacia abajo: lo vuelve a dejar a la vista.
  void _verBoton() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _boton.currentContext;
        if (c != null) Scrollable.ensureVisible(c, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });

  Future<void> _entrar() async {
    if (_usuario.text.trim().isEmpty || _clave.text.isEmpty) {
      setState(() => _error = 'Escriba su usuario y su contraseña');
      _verBoton();
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await widget.alIngresar(_usuario.text, _clave.text);
    } catch (e) {
      // Sin red la librería también lanza una AuthException: la AuthRetryableFetchException.
      final rechazo = e is AuthException && e is! AuthRetryableFetchException;
      if (mounted) setState(() => _error = rechazo ? 'Usuario o contraseña incorrectos' : 'Sin conexión. Revise el internet e intente de nuevo.');
    }
    if (mounted) {
      setState(() => _enviando = false);
      if (_error != null) _verBoton();
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final alto = math.min(215.0, MediaQuery.sizeOf(context).height * 0.28);
    final barraEstado = MediaQuery.paddingOf(context).top;
    // Margen bajo cada campo para que, con el teclado, el botón quede a la vista; nunca más de lo que cabe.
    final libre = math.max(20.0, MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom - barraEstado - 90);
    EdgeInsets margen(double abajo) => EdgeInsets.fromLTRB(20, 20, 20, math.min(abajo, libre));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Iconos claros arriba, sobre el plano; la barra de navegación, del color de la hoja.
      value: SystemUiOverlayStyle.light.copyWith(
        systemNavigationBarColor: esquema.surface,
        systemNavigationBarIconBrightness: esquema.brightness == Brightness.light ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: esquema.surface,
        body: Stack(children: [
          // El desplazamiento termina encima de la barra de botones: así nunca tapa el botón.
          SafeArea(
            top: false,
            left: false,
            right: false,
            child: SingleChildScrollView(
              child: Column(children: [
                SizedBox(height: alto, width: double.infinity, child: const CustomPaint(painter: Plano())),
                Transform.translate(
                  offset: const Offset(0, -22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    decoration: BoxDecoration(color: esquema.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset('assets/logo-ipuc.png', height: 70, semanticLabel: 'Logo de la Iglesia Pentecostal Unida de Colombia'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text('Evangelismo IPUC Barrio Dangond', style: TextStyle(fontFamily: letraTitulo, fontSize: 23, height: 1.15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 18),
                          TextField(
                            key: const Key('usuario'),
                            controller: _usuario,
                            autocorrect: false,
                            scrollPadding: margen(220),
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: 'Usuario'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('clave'),
                            controller: _clave,
                            obscureText: !_ver,
                            scrollPadding: margen(150),
                            onSubmitted: (_) => _entrar(),
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              suffixIcon: TextButton(onPressed: () => setState(() => _ver = !_ver), child: Text(_ver ? 'Ocultar' : 'Mostrar')),
                            ),
                          ),
                          if (_error != null)
                            Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: esquema.error, fontWeight: FontWeight.w600))),
                          const SizedBox(height: 16),
                          FilledButton(key: _boton, onPressed: _enviando ? null : _entrar, child: Text(_enviando ? 'Entrando...' : 'Iniciar sesión')),
                        ]),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          // Franja fija bajo la barra de estado: sus iconos claros se leen aunque la hoja suba hasta arriba.
          Positioned(top: 0, left: 0, right: 0, height: barraEstado, child: ColoredBox(color: Colores.navy.withValues(alpha: 0.65))),
        ]),
      ),
    );
  }
}
