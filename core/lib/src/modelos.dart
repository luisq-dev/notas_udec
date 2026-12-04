/// Modelos de datos del resultado de notas.
library;

Map<String, Object?> _sinVacios(Map<String, Object?> datos) => {
  for (final MapEntry(:key, :value) in datos.entries)
    if (value != null && value != '') key: value,
};

String _dosDigitos(int valor) => valor.abs().toString().padLeft(2, '0');

/// Fecha ISO 8601 con desplazamiento, sin fracciones de segundo.
String fechaIso(DateTime fecha) {
  final local = fecha.toLocal();
  final desplazamiento = local.timeZoneOffset;
  final signo = desplazamiento.isNegative ? '-' : '+';
  final horas = _dosDigitos(desplazamiento.inHours);
  final minutos = _dosDigitos(desplazamiento.inMinutes.remainder(60));
  final base = local.toIso8601String().split('.').first;
  return '$base$signo$horas:$minutos';
}

class Estudiante {
  const Estudiante({
    this.codigo = '',
    this.nombres = '',
    this.apellidos = '',
    this.documento,
    this.sexo,
    this.correo,
    this.programa,
    this.semestre,
    this.reformaPensum,
  });

  final String codigo;
  final String nombres;
  final String apellidos;
  final String? documento;
  final String? sexo;
  final String? correo;
  final String? programa;
  final int? semestre;
  final String? reformaPensum;

  String get nombreCompleto =>
      [nombres, apellidos].where((parte) => parte.isNotEmpty).join(' ').trim();

  Map<String, Object?> aMapa() => _sinVacios({
    'codigo': codigo,
    'nombres': nombres,
    'apellidos': apellidos,
    'nombre_completo': nombreCompleto,
    'documento': documento,
    'sexo': sexo,
    'correo': correo,
    'programa': programa,
    'semestre': semestre,
    'reforma_pensum': reformaPensum,
  });
}

class Periodo {
  const Periodo({this.anio, this.numero, this.texto = ''});

  final int? anio;
  final int? numero;
  final String texto;

  Map<String, Object?> aMapa() =>
      _sinVacios({'anio': anio, 'numero': numero, 'texto': texto});
}

class Asignatura {
  const Asignatura({
    required this.codigo,
    required this.materia,
    this.item,
    this.grupo,
    this.p1,
    this.p2,
    this.p3,
    this.p4,
    this.definitiva,
    this.habilitacion,
    this.notaFinal,
    this.totalesDeFilaParcial = false,
  });

  final String codigo;
  final String materia;
  final int? item;
  final String? grupo;
  final double? p1;
  final double? p2;
  final double? p3;
  final double? p4;
  final double? definitiva;
  final double? habilitacion;
  final double? notaFinal;
  final bool totalesDeFilaParcial;

  List<double?> get cortes => [p1, p2, p3, p4];

  static final _nombreIngles = RegExp(r'^ingl[eé]s\b', caseSensitive: false);

  bool get esIngles => _nombreIngles.hasMatch(materia.trimLeft());

  double? get notaUnicaIngles {
    final nota = definitiva ?? p4;
    return nota == 0 ? null : nota;
  }

  Map<String, Object?> aMapa() => {
    'item': item,
    'codigo': codigo,
    'materia': materia,
    'grupo': grupo,
    'cortes': {'1p': p1, '2p': p2, '3p': p3, '4p': p4},
    'definitiva': definitiva,
    'habilitacion': habilitacion,
    'final': notaFinal,
  };
}

class ResultadoNotas {
  ResultadoNotas({
    required this.estudiante,
    required this.periodo,
    required this.asignaturas,
    this.filasLeidas = 0,
    this.fuente,
  });

  final Estudiante estudiante;
  final Periodo periodo;
  final List<Asignatura> asignaturas;
  final int filasLeidas;
  String? fuente;

  int get filasOmitidas =>
      filasLeidas > asignaturas.length ? filasLeidas - asignaturas.length : 0;

  Map<String, Object?> aMapa() => {
    'consultado_en': fechaIso(DateTime.now()),
    'fuente': fuente,
    'periodo': periodo.aMapa(),
    'estudiante': estudiante.aMapa(),
    'asignaturas': [for (final asignatura in asignaturas) asignatura.aMapa()],
    'total_asignaturas': asignaturas.length,
  };
}

class NotaHistorica {
  const NotaHistorica({
    required this.codigo,
    required this.materia,
    required this.nota,
  });

  final String codigo;
  final String materia;
  final String nota;
}

class Comprobante {
  const Comprobante({
    required this.numero,
    required this.tipo,
    required this.periodo,
    required this.descripcion,
    required this.valorOrdinario,
    required this.fechaOrdinaria,
    required this.valorExtraordinario,
    required this.fechaExtraordinaria,
    this.enlacePse,
  });

  final String numero;
  final String tipo;
  final String periodo;
  final String descripcion;
  final String valorOrdinario;
  final String fechaOrdinaria;
  final String valorExtraordinario;
  final String fechaExtraordinaria;
  final Uri? enlacePse;
}

class MateriaPensum {
  const MateriaPensum({
    required this.codigo,
    required this.nombre,
    required this.modulo,
    required this.creditos,
    required this.estado,
  });

  final String codigo;
  final String nombre;
  final int modulo;
  final int creditos;
  final String estado;
}
