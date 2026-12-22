import 'package:evangelismo_ipuc/datos/modelos.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

List<List<LatLng>> cuadro(double lat, double lon, [double t = 1]) => [
      [LatLng(lat, lon), LatLng(lat, lon + t), LatLng(lat + t, lon + t), LatLng(lat + t, lon), LatLng(lat, lon)],
    ];

Zona zona(String id, String sector, Area area) => Zona(id: id, numero: 1, nombre: id, sectorId: sector, color: '#000000', area: area);

void main() {
  final z1 = zona('z1', 's1', [
    [...cuadro(0, 0, 4), ...cuadro(1, 1, 1)], // con un hueco
  ]);
  final z2 = zona('z2', 's1', [cuadro(10, 10)]);
  final z4 = zona('z4', 's2', [cuadro(20, 0), cuadro(30, 0)]);
  final zonas = [z1, z2, z4];
  Perfil perfil(Rol rol, {String? zona, String? sector}) => Perfil(id: 'yo', nombre: 'X', rol: rol, zonaId: zona, sectorId: sector);

  group('aCorreo', () {
    test('convierte el usuario en correo interno, igual que la web', () {
      expect(aCorreo('  Admin '), 'admin@usuarios-ipuc.example.com');
      expect(aCorreo('Ana@ejemplo.org'), 'ana@ejemplo.org');
    });
  });

  group('zonas y roles', () {
    test('cada rol ve las zonas de su alcance', () {
      expect(zonasPermitidas(perfil(Rol.administrador), zonas).length, 3);
      expect(zonasPermitidas(perfil(Rol.coordinadorSector, sector: 's1'), zonas).map((z) => z.id), ['z1', 'z2']);
      expect(zonasPermitidas(perfil(Rol.liderZona, zona: 'z4'), zonas).map((z) => z.id), ['z4']);
      expect(eligeZona(perfil(Rol.liderZona, zona: 'z4')), isFalse);
      expect(eligeZona(perfil(Rol.coordinadorSector, sector: 's1')), isTrue);
    });
    test('ubica un punto en su zona, respeta huecos y zonas en varias partes', () {
      expect(zonaDePunto(zonas, const LatLng(3, 3))?.id, 'z1');
      expect(zonaDePunto(zonas, const LatLng(1.5, 1.5)), isNull);
      expect(zonaDePunto(zonas, const LatLng(30.5, 0.5))?.id, 'z4');
      expect(zonaDePunto(zonas, const LatLng(50, 50)), isNull);
    });
  });

  group('números y textos', () {
    test('la dirección se ubica sola solo sin punto marcado y si cambió el texto', () {
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15', hayPunto: false, ultimoBuscado: null), isTrue);
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15', hayPunto: true, ultimoBuscado: null), isFalse);
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15 ', hayPunto: false, ultimoBuscado: 'Calle 17 # 20-15'), isFalse);
      expect(debeUbicarSolo(texto: 'Calle', hayPunto: false, ultimoBuscado: null), isFalse);
      expect(debeUbicarSolo(texto: 'Cl 1', hayPunto: false, ultimoBuscado: null), isFalse);
    });

    test('pesos acepta puntos de miles y rechaza decimales', () {
      expect(pesos('50.000'), 50000);
      expect(pesos('\$ 1.250.000'), 1250000);
      expect(pesos(''), 0);
      expect(pesos('50,5'), isNull);
      expect(pesos('5.00'), isNull);
      expect(formatoPesos(1250000), '\$ 1.250.000');
    });
    test('teléfonos colombianos', () {
      for (final t in ['3001234567', '+57 300 123 4567', '605-5712345']) {
        expect(telefonoValido(t), isTrue, reason: t);
      }
      expect(telefonoValido('12'), isFalse);
    });
    test('normalizar quita tildes y mayúsculas', () {
      expect(normalizar('José MUÑOZ Ávila'), 'jose munoz avila');
    });
  });

  group('validarCulto', () {
    Map<String, String> culto({LatLng? u = const LatLng(1, 1), String hermanos = '12', String fecha = '2026-01-10', List<Asistente> asistentes = const []}) =>
        validarCulto(zonaId: 'z1', fecha: fecha, direccion: 'Calle 1', ubicacion: u, hermanosSinNombre: hermanos, amigosSinNombre: '3',
            ninos: '0', ofrenda: '50.000', asistentes: asistentes);
    test('acepta un culto completo', () => expect(culto(), isEmpty));
    test('exige ubicación, enteros y fecha no futura', () {
      expect(culto(u: null).keys, contains('ubicacion'));
      expect(culto(hermanos: '2.5').keys, contains('hermanos'));
      expect(culto(fecha: '2999-01-01').keys, contains('fecha'));
    });
    test('un teléfono mal escrito se marca antes de guardar', () {
      final e = culto(asistentes: [Asistente('amigo', 'Ana', telefono: '12'), Asistente('amigo', 'Luis'), Asistente('hermano', 'Pedro')]);
      expect(e['a0.telefono'], 'Escriba un teléfono de 7 a 10 dígitos');
      expect(e.keys.where(claveAsistente.hasMatch), ['a0.telefono']);
    });
    test('al quitar un asistente se borran sus errores, no el de «amigos»', () {
      final e = validarCulto(zonaId: 'z1', fecha: '2026-01-10', direccion: 'Calle 1', ubicacion: const LatLng(1, 1), hermanosSinNombre: '1',
          amigosSinNombre: 'x', ninos: '0', ofrenda: '0', asistentes: [Asistente('amigo', 'Ana', telefono: '12')]);
      expect(e.keys, containsAll(['amigos', 'a0.telefono']));
      expect(({...e}..removeWhere((k, _) => claveAsistente.hasMatch(k))).keys, ['amigos']);
    });
  });

  group('asistentes del culto', () {
    test('no agrega un nombre repetido del mismo tipo, aunque cambien tildes o mayúsculas', () {
      final l = <Asistente>[];
      expect(agregarAsistente(l, Asistente('hermano', 'José Pérez')), isTrue);
      expect(agregarAsistente(l, Asistente('hermano', '  jose perez ')), isFalse);
      expect(agregarAsistente(l, Asistente('amigo', 'José Pérez')), isTrue);
      expect(agregarAsistente(l, Asistente('amigo', '   ')), isFalse);
      expect(l.map((a) => '${a.tipo}:${a.nombre}'), ['hermano:José Pérez', 'amigo:José Pérez']);
    });
    test('los totales suman la lista y los sin nombre', () {
      final l = [Asistente('hermano', 'A'), Asistente('hermano', 'B'), Asistente('amigo', 'C')];
      expect(totalesCulto(l, '3', '0'), (hermanos: 5, amigos: 1));
      expect(totalesCulto(const [], '', 'x'), (hermanos: 0, amigos: 0));
    });
    test('solo los amigos llevan teléfono', () {
      expect(Asistente('hermano', 'A', telefono: '3001234567').aFila()['telefono'], isNull);
      expect(Asistente('amigo', ' Ana ', telefono: ' 300 123 4567 ').aFila(), {'tipo': 'amigo', 'nombre': 'Ana', 'telefono': '300 123 4567'});
    });
  });

  group('sugerencias de nombres', () {
    final conocidos = [
      const Sugerencia('María Gómez', telefono: '3001112233'), const Sugerencia('maria gomez'), const Sugerencia('Mario Ruiz'),
      for (var n = 0; n < 12; n++) Sugerencia('Marta $n'),
    ];
    test('busca sin tildes, no repite el mismo nombre y no pasa de 8', () {
      final r = sugerir(conocidos, 'MARI');
      expect(r.map((s) => s.nombre), ['María Gómez', 'Mario Ruiz']);
      expect(r.first.telefono, '3001112233');
      expect(sugerir(conocidos, 'mar'), hasLength(8));
    });
    test('no sugiere los que ya están en la lista ni con el campo vacío', () {
      expect(sugerir(conocidos, 'mari', excluir: ['Maria Gomez']).map((s) => s.nombre), ['Mario Ruiz']);
      expect(sugerir(conocidos, '  '), isEmpty);
    });
  });


  group('validarPersona', () {
    test('un amigo solo exige nombre y zona', () {
      expect(validarPersona(zonaId: 'z1', nombre: 'Carlos', edad: '', telefono: '', pideOracion: false, peticion: ''), isEmpty);
      expect(validarPersona(zonaId: null, nombre: ' ', edad: '', telefono: '', pideOracion: false, peticion: '').keys, containsAll(['zona', 'nombre']));
    });
    test('un amigo que pide oración necesita la petición', () {
      final e = validarPersona(zonaId: 'z1', nombre: 'Carlos', edad: '', telefono: '', pideOracion: true, peticion: '');
      expect(e.keys, ['peticion']);
    });
  });

  group('validarHogar', () {
    Map<String, String> hogar(List<Integrante> integrantes, {bool autorizacion = false, String familia = 'Familia Pérez'}) => validarHogar(
        zonaId: 'z1', familia: familia, direccion: 'Calle 1', telefono: '', pideOracion: false, peticion: '',
        autorizacion: autorizacion, integrantes: integrantes);
    Integrante adulto() => Integrante(nombre: 'Ana', edad: '34', parentesco: 'Madre');
    test('acepta un hogar con un adulto', () => expect(hogar([adulto()]), isEmpty));
    test('exige familia y al menos un integrante', () {
      expect(hogar([], familia: ' ').keys, containsAll(['familia', 'integrantes']));
    });
    test('marca el error en el integrante que corresponde', () {
      final e = hogar([adulto(), Integrante(nombre: '', edad: '7.5')]);
      expect(e.keys, containsAll(['i1.nombre', 'i1.edad', 'i1.parentesco']));
      expect(e.keys.where((k) => k.startsWith('i0.')), isEmpty);
    });
    test('con menores exige la autorización del adulto responsable', () {
      final nino = Integrante(nombre: 'Luis', edad: '8', parentesco: 'Hijo');
      expect(nino.esMenor, isTrue);
      expect(hogar([adulto(), nino]).keys, contains('autorizacion'));
      expect(hogar([adulto(), nino], autorizacion: true), isEmpty);
    });
    test('la ficha del niño solo se guarda para menores', () {
      final nino = Integrante(nombre: 'Luis', edad: '8', parentesco: 'Hijo', colegio: ' Loperena ', escuelaDominical: true).aFila();
      expect(nino, containsPair('colegio', 'Loperena'));
      expect(nino, containsPair('escuela_dominical', true));
      final adulto = Integrante(nombre: 'Ana', edad: '34', parentesco: 'Madre', colegio: 'X', escuelaDominical: true).aFila();
      expect(adulto, containsPair('colegio', null));
      expect(adulto, containsPair('escuela_dominical', false));
    });
    test('convierte el integrante en la fila que espera la base de datos', () {
      final fila = Integrante(nombre: ' Ana ', edad: '34', parentesco: 'Madre', peticion: 'x').aFila();
      expect(fila, containsPair('edad', 34));
      expect(fila, containsPair('nombre', 'Ana'));
      expect(fila, containsPair('peticion', null));
      expect(fila, containsPair('telefono', null));
    });
  });

  group('validarReporte', () {
    Map<String, String> reporte({int manzanas = 1, bool hayCaso = false, String? dificultad = 'ninguna'}) => validarReporte(
        zonaId: 'z1', responsable: 'Ana', coordinador: 'Luis', fecha: '2026-01-10', hogares: '12', personas: '20',
        aceptan: '3', resultado: 'Oraron', receptividad: '4', dificultad: dificultad, dificultadOtra: '',
        evangelismoNinos: false, ninos: '', hayCaso: hayCaso, descripcionCaso: '', manzanas: manzanas);
    test('acepta un reporte completo con más de 5 hogares', () => expect(reporte(), isEmpty));
    test('exige manzanas, descripción del caso y detalle de otra dificultad', () {
      expect(reporte(manzanas: 0).keys, contains('manzanas'));
      expect(reporte(hayCaso: true).keys, contains('caso'));
      expect(reporte(dificultad: 'otra').keys, contains('dificultad_otra'));
    });
  });

  test('casas recientes: una por dirección, la más reciente primero y con tope', () {
    Map<String, dynamic> f(String d, [String? dueno]) => {'direccion': d, 'dueno_casa': dueno, 'lat': 10.4, 'lon': -73.2};
    final r = casasRecientes([f('Calle 18B # 19-30', 'Rosa'), f('Carrera 21 # 17-08'), f('calle 18b  # 19-30', 'Otra')]);
    expect(r.map((c) => (c.direccion, c.dueno)), [('Calle 18B # 19-30', 'Rosa'), ('Carrera 21 # 17-08', '')]);
    expect(casasRecientes([for (var n = 0; n < 20; n++) f('Calle $n')]), hasLength(8));
  });

  test('la fecha se escribe en palabras y dice si es hoy', () {
    expect(textoFecha('2026-12-22', hoy: '2026-12-22'), 'Hoy, martes 22 de diciembre');
    expect(textoFecha('2026-12-16', hoy: '2026-12-22'), 'Miércoles 16 de diciembre');
    expect(textoFecha('2025-12-31', hoy: '2026-12-22'), 'Miércoles 31 de diciembre de 2025');
  });
}
