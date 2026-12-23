import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'datos/repositorio.dart';
import 'ui/tabla.dart';
import 'ui/tema.dart';
import 'pantallas/ingreso.dart';
import 'pantallas/principal.dart';
import 'pantallas/sesion.dart';

// Se pasan al compilar (--dart-define); la clave pública de Supabase no da acceso a nada sin iniciar sesión.
const _url = String.fromEnvironment('SUPABASE_URL');
const _clavePublica = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Acostado y con el teclado abierto no se ve lo que se escribe.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  if (_url.isEmpty || _clavePublica.isEmpty) {
    runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('La app se compiló sin la conexión a Supabase.')))));
    return;
  }
  await Supabase.initialize(url: _url, publishableKey: _clavePublica);
  runApp(AppEvangelismo(repo: Repositorio(Supabase.instance.client)));
}

class AppEvangelismo extends StatelessWidget {
  const AppEvangelismo({super.key, required this.repo});
  final Repositorio repo;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Evangelismo IPUC',
        debugShowCheckedModeBanner: false,
        theme: temaIpuc(),
        darkTheme: temaIpuc(brillo: Brightness.dark),
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: _Puerta(repo: repo),
      );
}

/// Muestra el ingreso o el inicio según haya sesión.
class _Puerta extends StatefulWidget {
  const _Puerta({required this.repo});
  final Repositorio repo;
  @override
  State<_Puerta> createState() => _PuertaState();
}

class _PuertaState extends State<_Puerta> {
  // Cada vez que se pide es otra escucha: se guarda la primera.
  late final _cambios = widget.repo.db.auth.onAuthStateChange;
  /// De quién es [_sesion]. Se carga una vez por persona: al renovarse la sesión, cada hora, todo sigue donde estaba.
  String? _usuario;
  Future<Sesion?>? _sesion;

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
        stream: _cambios,
        builder: (context, _) {
          final repo = widget.repo;
          final usuario = repo.db.auth.currentUser?.id;
          if (usuario != _usuario) {
            _usuario = usuario;
            _sesion = null;
          }
          if (usuario == null) return PantallaIngreso(alIngresar: repo.ingresar);
          return FutureBuilder<Sesion?>(
            key: ValueKey(usuario),
            future: _sesion ??= Sesion.cargar(repo),
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
              if (s.hasError) {
                return Scaffold(
                  body: FalloCarga(
                    alReintentar: () => setState(() => _sesion = null),
                    // Si el servidor contestó, no es la cobertura: entrar otra vez da una sesión que sirve.
                    alVolver: s.error is PostgrestException ? repo.salir : null,
                  ),
                );
              }
              final sesion = s.data;
              if (sesion == null) {
                return Scaffold(
                  body: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Su cuenta no está activa.'),
                      TextButton(onPressed: repo.salir, child: const Text('Volver al ingreso')),
                    ]),
                  ),
                );
              }
              return PantallaPrincipal(sesion: sesion);
            },
          );
        },
      );
}
