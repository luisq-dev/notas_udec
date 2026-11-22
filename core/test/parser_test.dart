import 'dart:convert';
import 'dart:io';

import 'package:notas_core/notas_core.dart';
import 'package:test/test.dart';

const _paginaLogin = '''
<html><body>
<form method="post" name="formLogin" id="formLogin" action="/Smaix12/servlet/Adm/ValidLogin">
  <input type="text" name="codprs" id="codprs"/>
  <input type="password" name="pswprs" id="pswprs"/>
</form>
</body></html>
''';

String _fixture(String nombre) =>
    File('test/fixtures/$nombre').readAsStringSync();

void main() {
  final html = _fixture('notas_ejemplo.html');
  final resultado = parsearNotas(html);

  group('equivalencia con la versión Python', () {
    Map<String, Object?> sinFecha(Map<String, Object?> datos) =>
        Map.of(datos)..remove('consultado_en');

    test('el JSON coincide con el resultado de referencia', () {
      final esperado = jsonDecode(_fixture('notas_esperadas.json'));
      expect(
        sinFecha(jsonDecode(jsonTexto(resultado)) as Map<String, Object?>),
        esperado,
      );
    });

    test('sin deduplicar también coincide', () {
      final esperado = jsonDecode(_fixture('notas_esperadas_todas.json'));
      final todas = parsearNotas(html, deduplicar: false);
      expect(
        sinFecha(jsonDecode(jsonTexto(todas)) as Map<String, Object?>),
        esperado,
      );
    });

    test('la salida de consola coincide', () {
      expect(
        textoCompleto(resultado, deduplicado: true),
        _fixture('salida_esperada.txt').replaceAll('\r\n', '\n').trimRight(),
      );
    });
  });

  group('parser', () {
    test('metadatos del estudiante', () {
      final estudiante = resultado.estudiante;
      expect(estudiante.codigo, '2026001234');
      expect(estudiante.nombreCompleto, 'ANA MARÍA PÉREZ GÓMEZ');
      expect(estudiante.documento, '1234567890');
      expect(estudiante.correo, 'aperez@unicartagena.edu.co');
      expect(estudiante.programa, 'INGENIERÍA DE SOFTWARE - MOMPÓS');
      expect(estudiante.semestre, 10);
      expect(estudiante.reformaPensum, '2019');
    });

    test('periodo', () {
      expect(resultado.periodo.anio, 2026);
      expect(resultado.periodo.numero, 2);
      expect(resultado.periodo.texto, '2026-2');
    });

    test('deduplica conservando la fila exacta', () {
      expect(resultado.filasLeidas, 6);
      expect(resultado.asignaturas, hasLength(3));
      expect(resultado.filasOmitidas, 3);
      expect(resultado.asignaturas.first.definitiva, closeTo(0.66, 1e-9));
    });

    test('permite desactivar la deduplicación', () {
      final todas = parsearNotas(html, deduplicar: false);
      expect(todas.asignaturas, hasLength(6));
      expect(todas.filasOmitidas, 0);
    });

    test('conserva filas de la misma materia con cortes distintos', () {
      String fila(int item, double p2, double p3, double definitiva) =>
          '''
        <tr>
          <td>${item == 7 ? '<span>$item</span>' : '<label name="label_#">$item</label>'}</td>
          <td><label name="label_codmat">AL24103</label></td>
          <td><label name="label_nrogrp">A5</label></td>
          <td><label name="label_ntants">4.3</label></td>
          <td><label name="label_ntbnts">$p2</label></td>
          <td><label name="label_ntcnts">$p3</label></td>
          <td><label name="label_defnts">$definitiva</label></td>
        </tr>
      ''';

      final notas = parsearNotas('''
        <table id="GridTable">
          ${fila(7, 0, 0, 0.86)}
          ${fila(8, 5, 0, 1.86)}
          ${fila(9, 0, 4.5, 1.76)}
          ${fila(10, 0, 4.5, 1.8)}
        </table>
      ''');

      expect(notas.asignaturas.map((fila) => fila.item), [7, 8, 9]);
      expect(notas.asignaturas[1].p2, 5);
      expect(notas.asignaturas[2].p3, 4.5);
      expect(notas.asignaturas[2].definitiva, 1.76);
      expect(notas.filasOmitidas, 1);
      final consolidada = consolidarParaApp(notas).asignaturas.single;
      expect(DatosMateria(consolidada).meta, 'Item 7 | AL24103');
    });

    test('un código numérico en la primera celda no es un ítem', () {
      final notas = parsearNotas('''
        <table id="GridTable"><tr>
          <td><label name="label_codmat">12345</label></td>
          <td><label name="label_nommat">MATERIA DE PRUEBA</label></td>
        </tr></table>
      ''');

      expect(notas.asignaturas.single.item, isNull);
    });

    test('valores vacíos y coma decimal', () {
      final economica = resultado.asignaturas[2];
      expect(economica.p1, closeTo(3.5, 1e-9));
      expect(economica.p2, isNull);
      expect(economica.p3, isNull);
      expect(economica.p4, closeTo(4.0, 1e-9));
      expect(economica.habilitacion, isNull);
    });

    test('página de login', () {
      expect(esPaginaLogin(_paginaLogin), isTrue);
      expect(
        () => parsearNotas(_paginaLogin),
        throwsA(isA<SesionExpiradaError>()),
      );
    });

    test('respuesta vacía y página desconocida', () {
      expect(
        () => parsearNotas('   '),
        throwsA(isA<FormatoDesconocidoError>()),
      );
      expect(
        () => parsearNotas('<html><body>otra</body></html>'),
        throwsA(isA<FormatoDesconocidoError>()),
      );
    });

    test('panel sin tabla: sin asignaturas, sin error', () {
      final vacio = parsearNotas('<div id="panel">sin materias</div>');
      expect(vacio.asignaturas, isEmpty);
    });
  });

  group('conversiones', () {
    test('números', () {
      expect(aNumero('3,5'), 3.5);
      expect(aNumero(' 4.0 '), 4.0);
      expect(aNumero('0'), 0.0);
      for (final vacio in ['', '-', 'N/A', 'texto', null]) {
        expect(aNumero(vacio), isNull);
      }
    });

    test('enteros', () {
      expect(aEntero('12'), 12);
      expect(aEntero(' Sem: 10'), 10);
      expect(aEntero(''), isNull);
    });

    test('textoNota imita el formato %g', () {
      expect(textoNota(0.66), '0.66');
      expect(textoNota(4.0), '4');
      expect(textoNota(0), '0');
      expect(textoNota(3.3), '3.3');
      expect(textoNota(1.23456789), '1.23457');
      expect(textoNota(null), '-');
    });
  });

  group('mensajes de error de la app', () {
    test('ocultan detalles técnicos y opciones de la CLI', () {
      final red = mensajeError(
        const ErrorRed('HandshakeException, aumenta --timeout'),
      );
      expect(red, contains('conexión'));
      expect(red, isNot(contains('--')));
      expect(red, isNot(contains('Handshake')));
      expect(
        mensajeError(const LoginError('el valor de --codcia')),
        isNot(contains('--')),
      );
    });

    test('conservan el motivo de credenciales', () {
      expect(
        mensajeError(const CredencialesError('La contraseña es incorrecta.')),
        'La contraseña es incorrecta.',
      );
    });
  });
}
