import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cultos = <Fila>[
    {'id': 'a', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Calle 17 # 20-15', 'dueno_casa': 'Doña Inés', 'hermanos': 10, 'amigos': 2,
      'ninos': 3, 'ofrenda': 50000, 'editable': true, 'zonas': {'nombre': 'Zona 1'}, 'culto_asistentes': [{'nombre': 'José Pérez'}]},
    {'id': 'b', 'fecha': '2026-12-16', 'dia_semana': 3, 'direccion': 'Carrera 5', 'dueno_casa': null, 'hermanos': 4, 'amigos': 0,
      'ninos': 1, 'ofrenda': 20000, 'editable': false, 'zonas': {'nombre': 'Zona 2'}, 'culto_asistentes': []},
  ];

  group('cultos', () {
    final c = configDe(SeccionRegistro.cultos);
    test('totales: cultos, asistencia y ofrenda', () {
      expect(c.totales(cultos), [('2', 'cultos'), ('20', 'asistentes'), (formatoPesos(70000), 'ofrenda')]);
    });
    test('con dueño muestra dueño y dirección; sin dueño, dirección y zona', () {
      expect(c.columnas[1].lineas(cultos[0]), ['Doña Inés', 'Calle 17 # 20-15 · Zona 1']);
      expect(c.columnas[1].lineas(cultos[1]), ['Carrera 5', 'Zona 2']);
    });
    test('la fecha lleva el día abreviado', () => expect(c.columnas[0].lineas(cultos[0]), ['Vie', '18/12/26']));
    test('busca en dueño y asistentes sin tildes ni mayúsculas', () {
      expect(buscar(cultos, 'jose perez', c.textoBusqueda).map((f) => f['id']), ['a']);
      expect(buscar(cultos, 'INES', c.textoBusqueda).map((f) => f['id']), ['a']);
      expect(buscar(cultos, '  ', c.textoBusqueda), hasLength(2));
    });
    test('ordena por asistencia y al revés', () {
      expect(ordenar(cultos, c.columnas[2], descendente: false).map((f) => f['id']), ['b', 'a']);
      expect(ordenar(cultos, c.columnas[2], descendente: true).map((f) => f['id']), ['a', 'b']);
    });
  });

  group('BIS, amigos y evangelismo', () {
    test('BIS cuenta hogares, integrantes, niños y oración', () {
      final h = <Fila>[
        {'creado_en': '2026-12-19T03:00:00+00:00', 'familia': 'Pérez', 'direccion': 'Calle 1', 'pide_oracion': true, 'estado_seguimiento': 'nuevo',
          'zonas': {'nombre': 'Zona 1'}, 'personas': [{'edad': 40}, {'edad': 8}, {'edad': null}]},
        {'creado_en': '2026-12-20T15:00:00+00:00', 'familia': 'Gómez', 'direccion': 'Calle 2', 'pide_oracion': false, 'estado_seguimiento': 'congregado',
          'zonas': {'nombre': 'Zona 1'}, 'personas': [{'edad': 3}]},
      ];
      final c = configDe(SeccionRegistro.bis);
      expect(c.totales(h), [('2', 'hogares'), ('4', 'integrantes'), ('2', 'niños'), ('1', 'piden oración')]);
      expect(c.columnas[0].lineas(h[0]), ['18/12/26']);
      // Es la fecha en que se registró; en cultos y jornadas la columna es la fecha del hecho.
      expect([for (final s in SeccionRegistro.values) configDe(s).columnas.first.titulo], ['Fecha', 'Registro', 'Registro', 'Fecha']);
      expect(c.columnas[2].lineas(h[0]), ['3 (1)']);
      expect(c.columnas[3].lineas(h[1]), ['Ya se congrega']);
    });
    test('amigos cuenta entregas, enfermos y oración', () {
      final a = <Fila>[
        {'nombre': 'Ana', 'edad': 30, 'entrego_vida': true, 'pide_oracion': true, 'enfermo': false, 'zonas': {'nombre': 'Zona 1'}},
        {'nombre': 'Luis', 'edad': null, 'entrego_vida': false, 'pide_oracion': false, 'enfermo': true, 'zonas': {'nombre': 'Zona 1'}},
      ];
      final c = configDe(SeccionRegistro.amigos);
      expect(c.totales(a), [('2', 'amigos'), ('1', 'se entregaron'), ('1', 'enfermos'), ('1', 'piden oración')]);
      expect(c.columnas[2].lineas(a[1]), ['-']);
      expect(situacion(a[0]), '✝ 🙏');
    });
    test('evangelismo cuenta las jornadas sin manzanas marcadas', () {
      final r = <Fila>[
        {'fecha_jornada': '2026-12-12', 'responsable_nombre': 'Ana', 'hogares_visitados': 6, 'personas_contactadas': 10, 'zonas': {'nombre': 'Zona 1'}, 'reporte_manzanas': [{'manzana_id': 'm1'}]},
        {'fecha_jornada': '2026-12-05', 'responsable_nombre': 'Luis', 'hogares_visitados': 2, 'personas_contactadas': 3, 'zonas': {'nombre': 'Zona 1'}, 'reporte_manzanas': []},
      ];
      expect(configDe(SeccionRegistro.evangelismo).totales(r), [('2', 'jornadas'), ('8', 'hogares'), ('13', 'personas'), ('1', 'sin manzanas marcadas')]);
    });
  });

  group('fechas de Colombia', () {
    test('rangos del período', () {
      final hoy = DateTime(2026, 12, 22);
      expect(rangoDe(Periodo.mes, hoy), (desde: '2026-12-01', hasta: null));
      expect(rangoDe(Periodo.anio, hoy), (desde: '2026-01-01', hasta: null));
      expect(rangoDe(Periodo.todo, hoy), (desde: null, hasta: null));
      expect(rangoDe(Periodo.rango, hoy, desde: '2026-03-01', hasta: '2026-03-31'), (desde: '2026-03-01', hasta: '2026-03-31'));
    });
    test('límites de creado_en con la hora de Colombia', () {
      expect(inicioColombia('2026-12-31'), '2026-12-31T00:00:00-05:00');
      expect(finColombia('2026-12-31'), '2027-01-01T00:00:00-05:00');
    });
    test('la fecha registrada se lee en hora de Colombia', () {
      expect(fechaColombia('2026-12-19T03:30:00+00:00'), '2026-12-18');
      expect(fechaColombia('2026-12-19T05:00:00.123456+00:00'), '2026-12-19');
    });
    test('hoy es el día de Colombia aunque en UTC ya sea mañana', () {
      final hoy = hoyColombia(DateTime.utc(2027, 1, 1, 3));
      expect((hoy.year, hoy.month, hoy.day), (2026, 12, 31));
      expect(rangoDe(Periodo.anio, hoy), (desde: '2026-01-01', hasta: null));
      final tarde = hoyColombia(DateTime.utc(2026, 12, 22, 5));
      expect((tarde.year, tarde.month, tarde.day), (2026, 12, 22));
    });
  });
}
