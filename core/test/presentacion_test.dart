import 'package:notas_core/notas_core.dart';
import 'package:test/test.dart';

Asignatura materia({double? definitiva, double? notaFinal}) => Asignatura(
  codigo: 'AL0001',
  materia: 'PRUEBA',
  definitiva: definitiva,
  notaFinal: notaFinal,
);

void main() {
  group('cálculo ponderado de los cortes', () {
    CalculoCortes calcular(double? p1, double? p2, double? p3, double? p4) =>
        CalculoCortes(
          Asignatura(codigo: 'A', materia: 'A', p1: p1, p2: p2, p3: p3, p4: p4),
        );

    test('acumula únicamente los cortes registrados', () {
      final parcial = calcular(4, null, null, null);
      expect(parcial.textoDefinitiva, '0,80');
      expect(parcial.textoRequerida, '—');
      expect(calcular(4, 0, 0, 0).textoRequerida, '—');
      expect(calcular(4, 3, 5, 2).textoDefinitiva, '3,20');
    });

    test('muestra un guion cuando ya se publicaron los cuatro cortes', () {
      expect(calcular(4, 3, 5, 2).textoRequerida, '-');
    });

    test('Inglés muestra la definitiva como único corte sin ponderarla', () {
      const ingles = Asignatura(
        codigo: '4704716',
        materia: 'INGLÉS II',
        p4: 0,
        definitiva: 4.5,
      );
      expect(DatosMateria(ingles).cortes, [('4P', '4.5')]);
      expect(CalculoCortes(ingles).definitiva, 4.5);
      expect(CalculoCortes(ingles).textoRequerida, '-');
    });

    test('calcula la nota necesaria y sus límites', () {
      expect(calcular(4, 3, 5, null).textoRequerida, '1,50');
      expect(calcular(2, 2, 1, null).textoRequerida, '5,00');
      expect(
        calcular(2, 2, 0.99, null).textoRequerida,
        'No es posible aprobar con el cuarto corte',
      );
      expect(calcular(5, 5, 5, null).textoRequerida, 'Nota mínima alcanzada');
      expect(calcular(4.99, 3, 4, null).textoRequerida, '1,51');
    });
  });

  test('reúne los cortes de una materia y conserva los grupos distintos', () {
    Asignatura fila(
      int? item,
      String grupo,
      double p2,
      double p3,
      double total,
    ) => Asignatura(
      item: item,
      codigo: 'AL24103',
      materia: 'Fundamentos de Computación en la Nube',
      grupo: grupo,
      p1: 4.3,
      p2: p2,
      p3: p3,
      p4: 0,
      definitiva: total,
      notaFinal: total,
    );

    final otroGrupo = fila(10, 'A6', 0, 0, 0.86);
    final resultado = consolidarParaApp(
      ResultadoNotas(
        estudiante: const Estudiante(),
        periodo: const Periodo(),
        asignaturas: [
          fila(7, 'A5', 0, 0, 0.86),
          fila(8, 'A5', 5, 0, 1.86),
          otroGrupo,
          fila(9, 'A5', 0, 4.5, 1.76),
        ],
      ),
    );

    expect(resultado.asignaturas, hasLength(2));
    final consolidada = resultado.asignaturas.first;
    expect(DatosMateria(consolidada).meta, 'Item 7 | AL24103');
    expect(consolidada.cortes, [4.3, 5, 4.5, 0]);
    expect(consolidada.definitiva, 1.76);
    expect(consolidada.notaFinal, 1.76);
    expect(consolidada.totalesDeFilaParcial, isTrue);
    expect(estadoDe(consolidada), EstadoMateria.enRiesgo);
    expect(resultado.asignaturas.last, same(otroGrupo));
    expect(DatosMateria(otroGrupo).meta, 'Item 10 | AL24103');
    expect(ResumenNotas(resultado.asignaturas).total, 2);
  });

  test('prefiere los totales de la fila que contiene todos los cortes', () {
    final notas = consolidarParaApp(
      ResultadoNotas(
        estudiante: const Estudiante(),
        periodo: const Periodo(),
        asignaturas: const [
          Asignatura(codigo: 'A', materia: 'A', p1: 4, p2: 5, notaFinal: 4),
          Asignatura(
            item: 2,
            codigo: 'A',
            materia: 'A',
            p1: 4,
            p2: 0,
            notaFinal: 2,
          ),
          Asignatura(codigo: 'B', materia: 'B', p1: 4),
          Asignatura(codigo: 'B', materia: 'B', p2: 5),
        ],
      ),
    ).asignaturas;

    expect(notas.first.notaFinal, 4);
    expect(DatosMateria(notas.first).meta, 'Item 2 | A');
    expect(notas.first.totalesDeFilaParcial, isFalse);
    expect(estadoDe(notas.first), EstadoMateria.aprobada);
    expect(estadoDe(notas.last), EstadoMateria.pendiente);
    expect(DatosMateria(notas.last).meta, 'B');
  });

  group('estado de una materia', () {
    test('sin nota definitiva queda pendiente', () {
      expect(estadoDe(materia()), EstadoMateria.pendiente);
    });

    test('por debajo de 3 está en riesgo', () {
      expect(estadoDe(materia(definitiva: 2.99)), EstadoMateria.enRiesgo);
    });

    test('exactamente 3 aprueba', () {
      expect(estadoDe(materia(definitiva: 3)), EstadoMateria.aprobada);
    });

    test('la nota final tiene prioridad sobre la definitiva', () {
      final asignatura = materia(definitiva: 2.5, notaFinal: 3.4);
      expect(estadoDe(asignatura), EstadoMateria.aprobada);
    });

    test(
      'una final por debajo de 3 queda en riesgo aunque la definitiva pase',
      () {
        final asignatura = materia(definitiva: 3.5, notaFinal: 2.8);
        expect(estadoDe(asignatura), EstadoMateria.enRiesgo);
      },
    );
  });

  group('resumen del periodo', () {
    test('cuenta cada situación', () {
      final resumen = ResumenNotas([
        materia(definitiva: 4.2),
        materia(definitiva: 2.1),
        materia(),
        materia(definitiva: 1.0, notaFinal: 3.0),
      ]);
      expect(resumen.aprobadas, 2);
      expect(resumen.enRiesgo, 1);
      expect(resumen.pendientes, 1);
      expect(resumen.total, 4);
    });

    test('un periodo vacío no cuenta nada', () {
      final resumen = ResumenNotas(const []);
      expect(resumen.total, 0);
    });
  });
}
