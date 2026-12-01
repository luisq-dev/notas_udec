/// Extracción de notas desde el HTML del portal Smaix.
///
/// El portal dibuja la tabla `#GridTable` con un `<label>` por celda. Cada
/// etiqueta lleva un atributo `name` estable (por ejemplo `label_codmat`), así
/// que el parser se apoya en esos nombres y no en las posiciones de las columnas.
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'errores.dart';
import 'modelos.dart';

// name/id del portal -> nombre interno
const _campos = {
  '#': 'item',
  'codmat': 'codigo',
  'nommat': 'materia',
  'nrogrp': 'grupo',
  'ntants': 'p1',
  'ntbnts': 'p2',
  'ntcnts': 'p3',
  'ntdnts': 'p4',
  'defnts': 'definitiva',
  'habnts': 'habilitacion',
  'endnts': 'final',
};

const _vacios = {'', '-', '--', 'n/a', 'na', 's/n', 'sin nota'};

// Valor de la variable `pasmsg` del login -> mensaje para el usuario
const _rechazosLogin = {
  'passFail': 'La contraseña es incorrecta.',
  'userNot': 'El código de usuario no es válido.',
};

const _sinTildes = {
  'á': 'a',
  'é': 'e',
  'í': 'i',
  'ó': 'o',
  'ú': 'u',
  'ü': 'u',
  'ñ': 'n',
};

/// Normaliza espacios (incluidos los `&nbsp;`) y recorta.
String limpiarTexto(String? texto) {
  if (texto == null || texto.isEmpty) return '';
  return texto.replaceAll(' ', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Convierte una nota del portal a double (acepta coma decimal).
double? aNumero(String? texto) {
  final limpio = limpiarTexto(texto).replaceAll(',', '.');
  if (_vacios.contains(limpio.toLowerCase())) return null;
  if (!RegExp(r'^[+-]?\d+(?:\.\d+)?$').hasMatch(limpio)) return null;
  return double.tryParse(limpio);
}

int? aEntero(String? texto) {
  final coincidencia = RegExp(r'\d+').firstMatch(limpiarTexto(texto));
  return coincidencia == null ? null : int.parse(coincidencia.group(0)!);
}

/// Minúsculas y sin tildes, para comparar etiquetas del portal.
String _clave(String? texto) => limpiarTexto(
  texto,
).toLowerCase().split('').map((letra) => _sinTildes[letra] ?? letra).join();

/// Heurística: el formulario de ingreso del portal.
bool esPaginaLogin(String html) =>
    RegExp(r'''id\s*=\s*["']formLogin["']''').hasMatch(html) ||
    RegExp(r'''name\s*=\s*["']pswprs["']''').hasMatch(html);

/// Mensaje del portal si rechazó las credenciales; `null` si no lo hizo.
///
/// Los avisos "Su clave es incorrecta!!" y "Usuario no válido!!" vienen siempre
/// en el HTML del login, ocultos. Lo que indica el rechazo es la variable
/// `pasmsg`, que el servidor rellena con el id del aviso que se debe mostrar.
String? motivoRechazoLogin(String html) {
  final coincidencia = RegExp(
    r'''\bpasmsg\s*=\s*["'](\w+)["']''',
  ).firstMatch(html);
  return coincidencia == null ? null : _rechazosLogin[coincidencia.group(1)];
}

String _nombreCampo(Element etiqueta) {
  final name = etiqueta.attributes['name'];
  final bruto = (name == null || name.isEmpty)
      ? (etiqueta.attributes['id'] ?? '')
      : name;
  return bruto
      .trim()
      .replaceFirst(RegExp(r'^label_'), '')
      .replaceFirst(RegExp(r'\d+$'), '');
}

Element? _padreTabla(Element elemento) {
  Element? actual = elemento.parent;
  while (actual != null && actual.localName != 'table') {
    actual = actual.parent;
  }
  return actual;
}

/// Localiza la tabla que contiene las etiquetas de asignaturas.
Element? _buscarGrid(Document documento) {
  for (final etiqueta in documento.querySelectorAll('label')) {
    if (_nombreCampo(etiqueta) == 'codmat') return _padreTabla(etiqueta);
  }
  return null;
}

List<Asignatura> _extraerFilas(Element grid) {
  final asignaturas = <Asignatura>[];

  for (final fila in grid.querySelectorAll('tr')) {
    final datos = <String, String>{};
    Element? etiquetaCodigo;
    for (final etiqueta in fila.querySelectorAll('label')) {
      final campo = _campos[_nombreCampo(etiqueta)];
      if (campo != null) datos[campo] = limpiarTexto(etiqueta.text);
      if (campo == 'codigo') etiquetaCodigo = etiqueta;
    }

    final codigo = datos['codigo'];
    if (codigo == null || codigo.isEmpty) continue;
    final grupo = datos['grupo'];

    asignaturas.add(
      Asignatura(
        item:
            aEntero(datos['item']) ?? _itemDePrimeraCelda(fila, etiquetaCodigo),
        codigo: codigo,
        materia: datos['materia'] ?? '',
        grupo: (grupo == null || grupo.isEmpty) ? null : grupo,
        p1: aNumero(datos['p1']),
        p2: aNumero(datos['p2']),
        p3: aNumero(datos['p3']),
        p4: aNumero(datos['p4']),
        definitiva: aNumero(datos['definitiva']),
        habilitacion: aNumero(datos['habilitacion']),
        notaFinal: aNumero(datos['final']),
      ),
    );
  }

  return asignaturas;
}

int? _itemDePrimeraCelda(Element fila, Element? etiquetaCodigo) {
  final primeraCelda = fila.children.firstOrNull;
  if (primeraCelda?.localName != 'td') return null;

  // En la tabla del portal, el ítem es la primera celda, antes del código.
  final codigoEnOtraCelda = fila.children
      .skip(1)
      .any((celda) => celda.querySelectorAll('label').contains(etiquetaCodigo));
  return codigoEnOtraCelda
      ? int.tryParse(_textoCelda(primeraCelda), radix: 10)
      : null;
}

/// Conserva las filas con cortes distintos y omite copias de la fila exacta.
List<Asignatura> _deduplicar(List<Asignatura> asignaturas) {
  final vistas = <(String, String?), List<Asignatura>>{};
  final resultado = <Asignatura>[];
  for (final asignatura in asignaturas) {
    final filas = vistas.putIfAbsent((
      asignatura.codigo,
      asignatura.grupo,
    ), () => []);
    if (filas.any((exacta) => _esCopia(exacta, asignatura))) continue;
    filas.add(asignatura);
    resultado.add(asignatura);
  }
  return resultado;
}

bool _igualORedondeada(double? exacta, double? candidata) =>
    exacta == candidata ||
    (exacta != null && double.parse(exacta.toStringAsFixed(1)) == candidata);

bool _esCopia(Asignatura exacta, Asignatura candidata) =>
    exacta.p1 == candidata.p1 &&
    exacta.p2 == candidata.p2 &&
    exacta.p3 == candidata.p3 &&
    exacta.p4 == candidata.p4 &&
    _igualORedondeada(exacta.definitiva, candidata.definitiva) &&
    exacta.habilitacion == candidata.habilitacion &&
    _igualORedondeada(exacta.notaFinal, candidata.notaFinal);

Element? _siguienteTd(Element celda) {
  Element? actual = celda.nextElementSibling;
  while (actual != null && actual.localName != 'td') {
    actual = actual.nextElementSibling;
  }
  return actual;
}

/// Mapea cada `td.tableMetal` (etiqueta) a la celda de su valor.
Map<String, Element> _mapaMetadatos(Document documento) {
  final celdas = <String, Element>{};
  for (final celda in documento.querySelectorAll('td.tableMetal')) {
    final clave = _clave(celda.text);
    final valor = _siguienteTd(celda);
    if (clave.isNotEmpty && valor != null) {
      celdas.putIfAbsent(clave, () => valor);
    }
  }
  return celdas;
}

List<String> _etiquetas(Element celda) => [
  for (final etiqueta in celda.querySelectorAll('label'))
    limpiarTexto(etiqueta.text),
];

void _recogerTexto(Node nodo, List<String> partes) {
  for (final hijo in nodo.nodes) {
    if (hijo is Text) {
      partes.add(hijo.data);
    } else if (hijo is Element &&
        !const {'script', 'style', 'template'}.contains(hijo.localName)) {
      _recogerTexto(hijo, partes);
    }
  }
}

String _textoCelda(Element? celda) {
  if (celda == null) return '';
  final partes = <String>[];
  _recogerTexto(celda, partes);
  return limpiarTexto(partes.join(' '));
}

Periodo _parsearPeriodo(Document documento, Map<String, Element> celdas) {
  int? anio;
  int? numero;

  // Inputs de solo lectura "Año" y "Periodo" que acompañan a la tabla.
  final soloLectura = [
    for (final campo in documento.querySelectorAll('input[readonly]'))
      limpiarTexto(campo.attributes['value']),
  ].where((valor) => valor.isNotEmpty).toList();
  if (soloLectura.length >= 2) {
    anio = aEntero(soloLectura[0]);
    numero = aEntero(soloLectura[1]);
  }

  final celda = celdas['periodo actual'];
  var texto = _textoCelda(celda).split('Académico').first.trim();
  if (celda != null) {
    final etiquetas = _etiquetas(celda);
    if (etiquetas.isNotEmpty) texto = etiquetas.first;
  }

  if (anio == null || numero == null) {
    final coincidencia = RegExp(
      r'(\d{4})\s*[-–]\s*(\d{1,2})',
    ).firstMatch(texto);
    if (coincidencia != null) {
      anio ??= int.parse(coincidencia.group(1)!);
      numero ??= int.parse(coincidencia.group(2)!);
    }
  }

  return Periodo(
    anio: anio,
    numero: numero,
    texto: anio != null && numero != null ? '$anio-$numero' : texto,
  );
}

String? _textoOpcional(Element? celda) {
  final texto = _textoCelda(celda);
  return texto.isEmpty ? null : texto;
}

Estudiante _parsearEstudiante(Map<String, Element> celdas) {
  List<String> etiquetasDe(String nombre) {
    final celda = celdas[nombre];
    return celda == null ? const [] : _etiquetas(celda);
  }

  final codigo = etiquetasDe('codigo');
  final programa = etiquetasDe('programa');

  var semestre = programa.length > 1 ? aEntero(programa[1]) : null;
  if (semestre == null) {
    final coincidencia = RegExp(
      r'Sem(?:estre)?\s*:?\s*(\d+)',
    ).firstMatch(_textoCelda(celdas['programa']));
    if (coincidencia != null) semestre = int.parse(coincidencia.group(1)!);
  }

  return Estudiante(
    codigo: codigo.isNotEmpty ? codigo[0] : _textoCelda(celdas['codigo']),
    nombres: _textoCelda(celdas['nombre']),
    apellidos: _textoCelda(celdas['apellidos']),
    documento: codigo.length > 1 ? codigo[1] : null,
    sexo: codigo.length > 2 ? codigo[2] : null,
    correo: _textoOpcional(celdas['correo institucional']),
    programa: programa.isNotEmpty ? programa[0] : null,
    semestre: semestre,
    reformaPensum: _textoOpcional(celdas['reforma pensum']),
  );
}

/// Convierte el HTML del portal en un [ResultadoNotas].
///
/// Con [deduplicar] (por defecto) colapsa las filas repetidas que el portal
/// genera por cada asignatura.
ResultadoNotas parsearNotas(String contenido, {bool deduplicar = true}) {
  if (contenido.trim().isEmpty) {
    throw const FormatoDesconocidoError('La respuesta del portal está vacía.');
  }

  if (esPaginaLogin(contenido)) {
    throw const SesionExpiradaError(
      'El portal devolvió la página de inicio de sesión: las cookies '
      'no son válidas o la sesión expiró.',
    );
  }

  final documento = html.parse(contenido);
  final grid = documento.getElementById('GridTable') ?? _buscarGrid(documento);
  final celdas = _mapaMetadatos(documento);

  final List<Asignatura> filas;
  if (grid == null) {
    if (documento.getElementById('panel') == null) {
      throw const FormatoDesconocidoError(
        'No se reconoce la página de notas. Guarda el HTML con '
        '--guardar-html y revisa si el portal cambió.',
      );
    }
    filas = const [];
  } else {
    filas = _extraerFilas(grid);
  }

  return ResultadoNotas(
    estudiante: _parsearEstudiante(celdas),
    periodo: _parsearPeriodo(documento, celdas),
    asignaturas: deduplicar ? _deduplicar(filas) : filas,
    filasLeidas: filas.length,
  );
}

List<NotaHistorica> parsearHistorico(String contenido) {
  final resultado = <NotaHistorica>[];
  var encabezado = false;
  for (final fila in html.parse(contenido).querySelectorAll('tr')) {
    final celdas = fila.children;
    if (celdas.length != 3) continue;
    final codigo = celdas[0].text.trim();
    final materia = celdas[1].text.trim();
    final nota = celdas[2].text.trim();
    if (RegExp(r'^c[oó]digo$', caseSensitive: false).hasMatch(codigo)) {
      encabezado = true;
      continue;
    }
    if (encabezado &&
        codigo.isNotEmpty &&
        materia.isNotEmpty &&
        RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(nota)) {
      resultado.add(
        NotaHistorica(codigo: codigo, materia: materia, nota: nota),
      );
    }
  }
  if (!encabezado && contenido.trim().isNotEmpty) {
    throw const FormatoDesconocidoError(
      'No se reconoció el histórico del SMA.',
    );
  }
  return resultado;
}

List<MateriaPensum> parsearPensum(String contenido) {
  final materias = <(int, String), MateriaPensum>{};
  final formato = RegExp(
    r'^(.+?),\s*Código:\s*\[([^\]]+)\]\s*-\s*Créditos:\s*\[(\d+)\],'
    r'.*?Módulo:\s*\[(\d+)\].*?Estado:\s*\[([^\]]*)\]',
    caseSensitive: false,
    dotAll: true,
  );
  for (final elemento
      in html.parse(contenido).querySelectorAll('svg [mouseovertext]')) {
    final datos = formato.firstMatch(
      elemento.attributes['mouseovertext']?.trim() ?? '',
    );
    if (datos == null) continue;
    final materia = MateriaPensum(
      codigo: datos[2]!,
      nombre: datos[1]!.trim(),
      modulo: int.parse(datos[4]!),
      creditos: int.parse(datos[3]!),
      estado: datos[5]!,
    );
    materias[(materia.modulo, materia.codigo)] = materia;
  }
  if (materias.isEmpty) {
    throw const FormatoDesconocidoError(
      'El SMA no devolvió las materias del pénsum.',
    );
  }
  return materias.values.toList()..sort((a, b) => a.modulo.compareTo(b.modulo));
}
