import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';

import 'modelos.dart';
import 'registros.dart';
import 'reglas.dart';

/// La base de datos no dejó guardar: el registro no está a su alcance o no lo puede corregir.
class SinPermiso implements Exception {
  const SinPermiso();
}

/// No llegó la respuesta de un guardado: el registro pudo quedar guardado o no.
class SinRespuesta implements Exception {
  const SinRespuesta();
}

/// Todo el acceso a Supabase. Las reglas de acceso (RLS) las aplica la base de datos:
/// cada consulta solo devuelve lo que el usuario puede ver.
class Repositorio {
  Repositorio(this.db, {this.sitio = const String.fromEnvironment('SITIO_URL', defaultValue: 'https://evangelismo-ipuc.vercel.app')});
  final SupabaseClient db;
  /// Sitio web: ubica direcciones escritas con las vías del mapa (ruta /api/ubicar-direccion).
  final String sitio;

  /// Busca en el mapa una dirección escrita ("Calle 17A # 21-59"). Devuelve el punto frente a la casa
  /// y cómo se leyó la dirección, o el mensaje de error para mostrar.
  Future<({LatLng? punto, String mensaje})> ubicarDireccion(String texto) async {
    final token = db.auth.currentSession?.accessToken;
    final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final pedido = await cliente.getUrl(Uri.parse('$sitio/api/ubicar-direccion').replace(queryParameters: {'texto': texto}));
      if (token != null) pedido.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final respuesta = await pedido.close();
      final datos = jsonDecode(await respuesta.transform(utf8.decoder).join()) as Map<String, dynamic>;
      if (respuesta.statusCode != 200) return (punto: null, mensaje: (datos['error'] as String?) ?? 'No se pudo ubicar la dirección.');
      return (punto: LatLng((datos['lat'] as num).toDouble(), (datos['lon'] as num).toDouble()), mensaje: 'Ubicada como «${datos['leida']}». Revise que la casa marcada sea la correcta.');
    } finally {
      cliente.close();
    }
  }

  Future<void> ingresar(String usuario, String clave) =>
      db.auth.signInWithPassword(email: aCorreo(usuario), password: clave);

  Future<void> salir() => db.auth.signOut();

  Future<Perfil?> perfil() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    final m = await db.from('perfiles').select().eq('id', uid).maybeSingle();
    if (m == null || m['activo'] != true) return null;
    return Perfil.desde(m);
  }

  Future<List<Zona>> zonas() async =>
      (await db.from('zonas').select().order('numero')).map(Zona.desde).toList();

  Future<List<Zona>> sectores() async =>
      (await db.from('sectores').select().order('numero')).map(Zona.desde).toList();

  Future<List<Manzana>> manzanas() async =>
      (await db.from('manzanas').select('id,zona_id,codigo,geometria,activa').order('codigo')).map(Manzana.desde).toList();

  Future<Set<String>> manzanasAlcanzadas(String desde, String hasta) async {
    final filas = await db.rpc('estado_manzanas', params: {'p_desde': desde, 'p_hasta': hasta}) as List;
    return filas.map((f) => f['manzana_id'] as String).toSet();
  }

  Future<List<Map<String, dynamic>>> cultos(String desde, String hasta) => db
      .from('cultos')
      .select('id,zona_id,fecha,dia_semana,direccion,lat,lon,casa,hermanos,amigos,ninos')
      .gte('fecha', desde)
      .lte('fecha', hasta);

  Future<List<Map<String, dynamic>>> personas() =>
      db.from('personas').select('id,tipo,zona_id,nombre,edad,lat,lon,casa,pide_oracion,enfermo').eq('tipo', 'amigo').not('lat', 'is', null);

  /// Hogares de BIS con la edad y la situación de sus integrantes.
  Future<List<Map<String, dynamic>>> hogares({bool soloConUbicacion = true}) {
    final q = db.from('hogares').select('id,zona_id,familia,direccion,lat,lon,casa,pide_oracion,creado_en,personas(edad,enfermo,pide_oracion)');
    return soloConUbicacion ? q.not('lat', 'is', null) : q;
  }

  /// Un registro con todo lo que muestra su detalle y lo que necesita su formulario para corregirlo.
  /// null si no existe o no está al alcance de la persona.
  Future<Fila?> registro(SeccionRegistro s, String id) {
    final c = configDe(s);
    return db.from(c.tabla).select(c.detalle).eq('id', id).maybeSingle();
  }

  /// Filas de una sección con su campo editable. Supabase entrega hasta 1000 por consulta:
  /// se piden por lotes hasta completar el período.
  Future<List<Fila>> registros(ConfigSeccion c, {String? desde, String? hasta, String? zona}) async {
    const lote = 1000;
    final filas = <Fila>[];
    for (var a = 0;; a += lote) {
      var q = db.from(c.tabla).select(c.select);
      if (c.tipo != null) q = q.eq('tipo', c.tipo!);
      if (zona != null) q = q.eq('zona_id', zona);
      if (desde != null) q = q.gte(c.campoFecha, c.porCreado ? inicioColombia(desde) : desde);
      if (hasta != null) q = c.porCreado ? q.lt(c.campoFecha, finColombia(hasta)) : q.lte(c.campoFecha, hasta);
      final parte = await q.order(c.campoFecha, ascending: false).order('id').range(a, a + lote - 1);
      filas.addAll(parte);
      if (parte.length < lote) return filas;
    }
  }

  /// Guarda sin esperar más de 45 segundos. Convierte el rechazo de permisos de la base de datos (código 42501)
  /// en [SinPermiso] y la falta de respuesta en [SinRespuesta]; lo que seguro no se guardó sale con su error.
  /// [guardar] recibe la señal que corta el pedido al dejar de esperar: sin ella, uno demorado podría guardarse
  /// después de que la persona mirara en Registros y lo repitiera.
  Future<T> _conPermiso<T>(Future<T> Function(Future<void> corte) guardar) async {
    final corte = Completer<void>();
    try {
      final pedido = guardar(corte.future);
      // En dos pasos: si el celular detuvo la app mientras guardaba, así se lee antes la respuesta que ya había llegado.
      return await pedido.timeout(const Duration(seconds: 44), onTimeout: () => pedido.timeout(const Duration(seconds: 1)));
    } on SinPermiso {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw const SinPermiso();
      // Un código de tres cifras es de un intermediario (502, 504...), no de la base de datos: el registro pudo llegar.
      if (RegExp(r'^[25]\d\d$').hasMatch(e.code ?? '')) throw const SinRespuesta();
      rethrow;
    } catch (e) {
      // Sin red o sin poder renovar la sesión, el pedido no salió del celular.
      if (e is AuthException || '$e'.contains('Failed host lookup')) rethrow;
      throw const SinRespuesta();
    } finally {
      corte.complete();
    }
  }

  /// Guarda el culto con la lista completa de asistentes en una sola transacción; la base de datos calcula
  /// los totales. Con 'id' en [culto], lo corrige.
  Future<String> guardarCulto(Map<String, dynamic> culto, List<Map<String, dynamic>> asistentes) =>
      _conPermiso((corte) async => await db.rpc('guardar_culto', params: {'p_culto': culto, 'p_asistentes': asistentes}).abortSignal(corte) as String);

  /// Nombres ya usados en la zona, para sugerirlos: fichas de amigos (con su teléfono) y asistentes de cultos anteriores.
  Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> nombresConocidos(String zona) async {
    final r = await Future.wait([
      db.from('personas').select('nombre,telefono').eq('tipo', 'amigo').eq('zona_id', zona).order('creado_en', ascending: false).limit(1000),
      db.from('culto_asistentes').select('tipo,nombre,telefono,cultos!inner(zona_id)').eq('cultos.zona_id', zona)
          .order('creado_en', ascending: false).limit(1000),
    ]);
    Sugerencia s(Map<String, dynamic> f) => Sugerencia(f['nombre'] as String, telefono: f['telefono'] as String?);
    return (
      hermanos: [for (final f in r[1]) if (f['tipo'] == 'hermano') s(f)],
      // Primero las fichas de amigos: suelen tener el teléfono al día.
      amigos: [for (final f in r[0]) s(f), for (final f in r[1]) if (f['tipo'] == 'amigo') s(f)],
    );
  }

  /// Casas donde ya hubo culto en la zona, para no volver a escribir la dirección ni marcar el punto.
  Future<List<CasaReciente>> casasDeCultos(String zona) async => casasRecientes(await db
      .from('cultos').select('direccion,dueno_casa,lat,lon').eq('zona_id', zona).order('fecha', ascending: false).limit(200));

  Future<String> guardarPersona(Map<String, dynamic> fila) =>
      _conPermiso((corte) async => (await db.from('personas').insert(fila).select('id').single().abortSignal(corte))['id'] as String);

  /// BIS niños: los menores de 18 años de los hogares, con su ficha y su hogar.
  Future<List<Map<String, dynamic>>> ninos() => db
      .from('personas')
      .select('id,zona_id,nombre,edad,parentesco,colegio,grado,salud,talla,escuela_dominical,enfermo,pide_oracion,peticion,entrego_vida,estado_seguimiento,hogares(familia,direccion,calamidad)')
      .eq('tipo', 'integrante')
      .lt('edad', 18)
      .order('nombre');

  /// La casa que la base de datos detecta en un punto (la misma que guardará con el registro).
  Future<({List<LatLng>? contorno, String fuente})> casaEn(LatLng p) async {
    final r = await db.rpc('casa_en', params: {'p_lat': p.latitude, 'p_lon': p.longitude}) as Map<String, dynamic>;
    return (contorno: anilloDe(r['geometria']), fuente: r['fuente'] as String);
  }

  /// Guarda el hogar y sus integrantes en una sola transacción; la base de datos exige la autorización si hay menores.
  Future<String> guardarHogar(Map<String, dynamic> hogar, List<Map<String, dynamic>> integrantes) =>
      _conPermiso((corte) async => await db.rpc('guardar_hogar', params: {'p_hogar': hogar, 'p_integrantes': integrantes}).abortSignal(corte) as String);

  /// Guarda el reporte con sus manzanas y casos en una sola transacción (función de la base de datos).
  /// Con [id] corrige la jornada; sin él, la crea.
  Future<String> guardarReporte(Map<String, dynamic> reporte, List<String> manzanas, List<Map<String, String>> casos, {String? id}) =>
      _conPermiso((corte) async =>
          await db.rpc('guardar_reporte', params: {'p_id': id, 'p_reporte': reporte, 'p_manzanas': manzanas, 'p_casos': casos}).abortSignal(corte) as String);

  /// Corrige la ficha de un amigo. RLS no da error si no deja cambiar la fila: devuelve cero filas.
  Future<void> corregirPersona(String id, Map<String, dynamic> fila) => _conPermiso((corte) async {
        final r = await db.from('personas').update(fila).eq('id', id).select('id').abortSignal(corte);
        if (r.isEmpty) throw const SinPermiso();
      });

  /// Avisa cada vez que cambia la tabla; solo llegan los cambios que el usuario puede ver.
  RealtimeChannel escuchar(String tabla, void Function(PostgresChangePayload) alCambiar) => db
      .channel('movil-$tabla-${DateTime.now().microsecondsSinceEpoch}')
      .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: tabla, callback: alCambiar)
      .subscribe();

  Future<void> dejarDeEscuchar(RealtimeChannel canal) => db.removeChannel(canal);
}
