/// Presentación de resultados en consola y exportación a JSON.
library;

import 'dart:io';
import 'dart:math';

import 'modelos.dart';
import 'presentacion.dart';

const _encabezados = [
  '#',
  'Código',
  'Materia',
  'Grp',
  '1P',
  '2P',
  '3P',
  '4P',
  'Def',
  'Hab',
  'Final',
];
const _alineacion = [
  'der',
  'izq',
  'izq',
  'cen',
  'der',
  'der',
  'der',
  'der',
  'der',
  'der',
  'der',
];
const _anchoMateria = 42;
const _anchoLinea = 78;

String _recortar(String texto, int ancho) =>
    texto.length <= ancho ? texto : '${texto.substring(0, max(0, ancho - 1))}…';

String _centrar(String texto, int ancho) {
  final relleno = ancho - texto.length;
  if (relleno <= 0) return texto;
  final izquierda = relleno ~/ 2 + (relleno & ancho & 1);
  return texto.padLeft(texto.length + izquierda).padRight(ancho);
}

String _celda(String texto, int ancho, String alineacion) {
  final recortado = _recortar(texto, ancho);
  return switch (alineacion) {
    'der' => recortado.padLeft(ancho),
    'cen' => _centrar(recortado, ancho),
    _ => recortado.padRight(ancho),
  };
}

String _linea(List<String> valores, List<int> anchos) => [
  for (var i = 0; i < valores.length; i++)
    _celda(valores[i], anchos[i], _alineacion[i]),
].join('  ').trimRight();

List<String> _filaAsignatura(Asignatura asignatura) => [
  asignatura.item?.toString() ?? '',
  asignatura.codigo,
  asignatura.materia,
  asignatura.grupo ?? '-',
  ...asignatura.cortes.map(textoNota),
  textoNota(asignatura.definitiva),
  textoNota(asignatura.habilitacion),
  textoNota(asignatura.notaFinal),
];

/// Devuelve la tabla de notas lista para imprimir.
String tabla(ResultadoNotas resultado) {
  final filas = resultado.asignaturas.map(_filaAsignatura).toList();

  final anchos = [for (final encabezado in _encabezados) encabezado.length];
  for (final fila in filas) {
    for (var i = 0; i < fila.length; i++) {
      anchos[i] = max(anchos[i], fila[i].length);
    }
  }
  anchos[2] = min(anchos[2], _anchoMateria);

  return [
    _linea(_encabezados, anchos),
    anchos.map((ancho) => '-' * ancho).join('  '),
    if (filas.isEmpty)
      '(Sin asignaturas para mostrar en este periodo)'
    else
      ...filas.map((fila) => _linea(fila, anchos)),
  ].join('\n');
}

/// Cabecera con los datos del estudiante y del periodo.
String resumen(ResultadoNotas resultado) {
  final estudiante = resultado.estudiante;
  final periodo = resultado.periodo.texto;
  final programa = estudiante.programa;
  return [
    'NOTAS EN SESIÓN · Periodo ${periodo.isEmpty ? '(desconocido)' : periodo}',
    if (estudiante.nombreCompleto.isNotEmpty)
      'Estudiante: ${estudiante.nombreCompleto}'
          '${estudiante.codigo.isEmpty ? '' : ' (${estudiante.codigo})'}',
    if (programa != null && programa.isNotEmpty)
      'Programa:   $programa'
          '${estudiante.semestre == null ? '' : ' · Semestre ${estudiante.semestre}'}',
    if (resultado.fuente != null && resultado.fuente!.isNotEmpty)
      'Fuente:     ${resultado.fuente}',
  ].join('\n');
}

String pie(ResultadoNotas resultado, {required bool deduplicado}) {
  final total = resultado.asignaturas.length;
  return [
    'Total: $total asignatura${total == 1 ? '' : 's'}.',
    if (deduplicado && resultado.filasOmitidas > 0)
      'Nota: el portal repite cada materia en dos filas (valor exacto y '
          'redondeado); se omitieron ${resultado.filasOmitidas}. '
          'Usa --todas para verlas.',
  ].join('\n');
}

String textoCompleto(ResultadoNotas resultado, {required bool deduplicado}) => [
  '=' * _anchoLinea,
  resumen(resultado),
  '=' * _anchoLinea,
  tabla(resultado),
  '-' * _anchoLinea,
  pie(resultado, deduplicado: deduplicado),
].join('\n');

/// Escribe el resultado como JSON UTF-8 y restringe los permisos a 0600.
File escribirJson(ResultadoNotas resultado, String ruta) {
  final destino = File(ruta);
  destino.parent.createSync(recursive: true);
  destino.writeAsStringSync('${jsonTexto(resultado)}\n');
  if (!Platform.isWindows) {
    try {
      Process.runSync('chmod', ['600', destino.path]);
    } on ProcessException {
      // Sin chmod disponible, el archivo conserva los permisos por defecto.
    }
  }
  return destino;
}
