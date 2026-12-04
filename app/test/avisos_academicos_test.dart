import 'package:flutter_test/flutter_test.dart';
import 'package:notas_core/notas_core.dart';
import 'package:notas_udec/avisos_academicos.dart';

void main() {
  const periodo = Periodo(anio: 2026, numero: 2, texto: '2026-2');
  ResultadoNotas notas(double? segundo) => ResultadoNotas(
    estudiante: const Estudiante(),
    periodo: periodo,
    asignaturas: [
      Asignatura(codigo: 'A1', materia: 'Álgebra', p1: 4, p2: segundo),
    ],
  );

  test('eliminar y vaciar conservan el registro de cortes avisados', () async {
    final avisos = AvisosAcademicos();
    await avisos.abrir('prueba');
    await avisos.notas(notas(0));
    await avisos.notas(notas(4));
    await avisos.notas(notas(4.5));
    await avisos.eliminar(avisos.lista.last);
    expect(avisos.lista, hasLength(1));
    expect(avisos.noLeidos, 1);
    await avisos.vaciar();
    expect(avisos.lista, isEmpty);
    expect(avisos.noLeidos, 0);
    expect(await avisos.notas(notas(4.5)), 0);
  });

  test(
    'detecta el corte nuevo una sola vez y omite ceros pendientes',
    () async {
      final avisos = AvisosAcademicos();
      await avisos.abrir('prueba');
      expect(await avisos.notas(notas(0)), 0);
      expect(await avisos.notas(notas(4.5)), 1);
      expect(await avisos.notas(notas(4.5)), 0);
      expect(avisos.lista.single.texto, contains('Corte 2'));
      expect(avisos.noLeidos, 1);
      await avisos.marcarLeidos();
      expect(avisos.noLeidos, 0);
    },
  );

  test(
    'avisa por matrícula del próximo semestre si el SMA habilita PSE',
    () async {
      final avisos = AvisosAcademicos();
      await avisos.abrir('prueba');
      Comprobante recibo(
        String numero,
        String periodo, {
        bool habilitado = true,
      }) => Comprobante(
        numero: numero,
        tipo: 'Matrícula',
        periodo: periodo,
        descripcion: '',
        valorOrdinario: '',
        fechaOrdinaria: '',
        valorExtraordinario: '',
        fechaExtraordinaria: '',
        enlacePse: habilitado ? Uri.https('example.test') : null,
      );
      final recibos = [
        recibo('1', '2026-1'),
        recibo('2', '2027-1', habilitado: false),
        recibo('3', '2027-1'),
      ];
      expect(await avisos.recibos(recibos, periodo), 1);
      expect(await avisos.recibos(recibos, periodo), 0);
      expect(avisos.lista.single.texto, contains('2027-1'));
    },
  );
}
