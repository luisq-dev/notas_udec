/// Formato de presentación compartido entre la CLI y la app.
library;

import 'dart:convert';

import 'errores.dart';
import 'modelos.dart';

/// Nota mínima para aprobar una asignatura en la Universidad de Cartagena.
const notaMinimaAprobar = 3.0;
const notaMaxima = 5.0;

/// Calcula la definitiva acumulada y la nota requerida a partir de los cortes.
class CalculoCortes {
  CalculoCortes(Asignatura asignatura)
    : completa = asignatura.esIngles
          ? asignatura.notaUnicaIngles != null
          : asignatura.cortes.every(_publicada),
      definitiva = asignatura.esIngles
          ? asignatura.notaUnicaIngles
          : asignatura.cortes.nonNulls.isEmpty
          ? null
          : (_sumaPrimerosCortes(asignatura) * 20 + (asignatura.p4 ?? 0) * 40) /
                100,
      requerida =
          asignatura.esIngles ||
              asignatura.cortes.every(_publicada) ||
              !asignatura.cortes.take(3).every(_publicada)
          ? null
          : (notaMinimaAprobar * 100 - _sumaPrimerosCortes(asignatura) * 20) /
                40;

  final bool completa;
  final double? definitiva;
  final double? requerida;

  // El SMA usa cero para cortes pendientes.
  static bool _publicada(double? nota) => nota != null && nota != 0;

  static double _sumaPrimerosCortes(Asignatura asignatura) =>
      (asignatura.p1 ?? 0) + (asignatura.p2 ?? 0) + (asignatura.p3 ?? 0);

  String get textoDefinitiva => _formato(definitiva);

  String get textoRequerida => switch (requerida) {
    null => completa ? '-' : '—',
    final nota when nota <= 1e-9 => 'Nota mínima alcanzada',
    final nota when nota > notaMaxima + 1e-9 =>
      'No es posible aprobar con el cuarto corte',
    final nota => _formato(((nota * 100 - 1e-9).ceil()) / 100),
  };

  static String _formato(double? nota) =>
      nota?.toStringAsFixed(2).replaceFirst('.', ',') ?? '—';
}

/// Reúne las filas de un mismo grupo para mostrar una tarjeta por materia.
ResultadoNotas consolidarParaApp(ResultadoNotas resultado) {
  final grupos = <(String, String?), List<Asignatura>>{};
  for (final fila in resultado.asignaturas) {
    grupos.putIfAbsent((fila.codigo, fila.grupo), () => []).add(fila);
  }
  return ResultadoNotas(
    estudiante: resultado.estudiante,
    periodo: resultado.periodo,
    asignaturas: grupos.values.map(_consolidarGrupo).toList(),
    filasLeidas: resultado.filasLeidas,
    fuente: resultado.fuente,
  );
}

Asignatura _consolidarGrupo(List<Asignatura> filas) {
  final primera = filas.first;
  if (filas.length == 1) return primera;

  final cortes = List<double?>.filled(4, null);
  double? habilitacion;
  for (final fila in filas) {
    final valores = fila.cortes;
    for (var i = 0; i < cortes.length; i++) {
      cortes[i] = _preferirNota(cortes[i], valores[i]);
    }
    habilitacion = _preferirNota(habilitacion, fila.habilitacion);
  }

  final filasConTotales = filas.reversed.where(
    (fila) => fila.definitiva != null || fila.notaFinal != null,
  );
  final filaCompleta = filasConTotales
      .where(
        (fila) =>
            fila.p1 == cortes[0] &&
            fila.p2 == cortes[1] &&
            fila.p3 == cortes[2] &&
            fila.p4 == cortes[3] &&
            fila.habilitacion == habilitacion,
      )
      .firstOrNull;
  final totales = filaCompleta ?? filasConTotales.firstOrNull;

  return Asignatura(
    item: filas.map((fila) => fila.item).nonNulls.firstOrNull,
    codigo: primera.codigo,
    materia: primera.materia,
    grupo: primera.grupo,
    p1: cortes[0],
    p2: cortes[1],
    p3: cortes[2],
    p4: cortes[3],
    habilitacion: habilitacion,
    definitiva: totales?.definitiva,
    notaFinal: totales?.notaFinal,
    totalesDeFilaParcial: filaCompleta == null && totales != null,
  );
}

double? _preferirNota(double? anterior, double? nueva) =>
    nueva != null && nueva != 0 ? nueva : anterior ?? nueva;

/// Situación de una asignatura según su nota final (o su definitiva).
enum EstadoMateria {
  aprobada('APROBADA'),
  enRiesgo('EN RIESGO'),
  pendiente('SIN DEFINIR');

  const EstadoMateria(this.etiqueta);

  final String etiqueta;
}

/// Usa la nota final si existe; si no, la definitiva del periodo.
EstadoMateria estadoDe(Asignatura asignatura) {
  final nota = asignatura.notaFinal ?? asignatura.definitiva;
  if (nota == null) return EstadoMateria.pendiente;
  return nota < notaMinimaAprobar
      ? EstadoMateria.enRiesgo
      : EstadoMateria.aprobada;
}

/// Cuenta las asignaturas aprobadas, en riesgo y sin nota definitiva.
class ResumenNotas {
  ResumenNotas(Iterable<Asignatura> asignaturas) {
    for (final asignatura in asignaturas) {
      switch (estadoDe(asignatura)) {
        case EstadoMateria.aprobada:
          aprobadas++;
        case EstadoMateria.enRiesgo:
          enRiesgo++;
        case EstadoMateria.pendiente:
          pendientes++;
      }
    }
  }

  int aprobadas = 0;
  int enRiesgo = 0;
  int pendientes = 0;

  int get total => aprobadas + enRiesgo + pendientes;
}

/// Nota legible: `0.66`, `0` o `-` si no hay valor.
String textoNota(double? valor) {
  if (valor == null) return '-';
  final redondeado = double.parse(valor.toStringAsPrecision(6));
  return redondeado == redondeado.truncateToDouble()
      ? redondeado.toInt().toString()
      : redondeado.toString();
}

/// Datos de cabecera listos para pintar en una tarjeta.
class DatosEstudiante {
  DatosEstudiante(ResultadoNotas resultado)
    : periodo = resultado.periodo.texto.isEmpty
          ? 'Periodo desconocido'
          : resultado.periodo.texto,
      nombre = _oGuion(resultado.estudiante.nombreCompleto, 'Estudiante'),
      codigo = _oGuion(resultado.estudiante.codigo),
      documento = _oGuion(resultado.estudiante.documento),
      sexo = _oGuion(resultado.estudiante.sexo),
      semestre = resultado.estudiante.semestre?.toString() ?? '-',
      programa = _oGuion(resultado.estudiante.programa),
      correo = _oGuion(resultado.estudiante.correo),
      pensum = _oGuion(resultado.estudiante.reformaPensum),
      total = resultado.asignaturas.length;

  final String periodo;
  final String nombre;
  final String codigo;
  final String documento;
  final String sexo;
  final String semestre;
  final String programa;
  final String correo;
  final String pensum;
  final int total;
}

String _oGuion(String? valor, [String porDefecto = '-']) =>
    (valor == null || valor.isEmpty) ? porDefecto : valor;

/// Campos de una asignatura preparados para la interfaz.
class DatosMateria {
  DatosMateria(Asignatura asignatura)
    : materia = _oGuion(asignatura.materia, 'Sin nombre'),
      grupo = _oGuion(asignatura.grupo),
      meta = asignatura.item == null
          ? asignatura.codigo
          : 'Item ${asignatura.item} | ${asignatura.codigo}',
      cortes = asignatura.esIngles
          ? [('4P', textoNota(asignatura.notaUnicaIngles))]
          : [
              ('1P', textoNota(asignatura.p1)),
              ('2P', textoNota(asignatura.p2)),
              ('3P', textoNota(asignatura.p3)),
              ('4P', textoNota(asignatura.p4)),
            ],
      definitiva = textoNota(asignatura.definitiva),
      habilitacion = textoNota(asignatura.habilitacion),
      notaFinal = textoNota(asignatura.notaFinal);

  final String materia;
  final String grupo;
  final String meta;
  final List<(String, String)> cortes;
  final String definitiva;
  final String habilitacion;
  final String notaFinal;
}

/// Mensaje para la app: sin detalles técnicos ni opciones de la CLI.
String mensajeError(Object error) {
  if (error is CredencialesError) return error.mensaje;
  if (error is LoginError || error is SesionExpiradaError) {
    return 'El portal no aceptó el inicio de sesión. Revisa tus datos; si el '
        'problema continúa, entra desde el navegador para verificar tu cuenta.';
  }
  if (error is ErrorRed) {
    return 'No se pudo conectar con el portal. Revisa tu conexión a internet o '
        'intenta más tarde.';
  }
  if (error is FormatoDesconocidoError) {
    return 'El portal respondió con una página distinta a la esperada. '
        'Puede haber cambiado su funcionamiento.';
  }
  return 'Error inesperado: $error';
}

/// JSON completo del resultado (para copiar o guardar).
String jsonTexto(ResultadoNotas resultado) =>
    const JsonEncoder.withIndent('  ').convert(resultado.aMapa());
