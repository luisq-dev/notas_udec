import 'package:notas_core/notas_core.dart';
import 'package:test/test.dart';

Asignatura materia({double? definitiva, double? notaFinal}) => Asignatura(
  codigo: 'AL0001',
  materia: 'PRUEBA',
  definitiva: definitiva,
  notaFinal: notaFinal,
);

void main() {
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
