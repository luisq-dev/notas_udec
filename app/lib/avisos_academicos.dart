import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:notas_core/notas_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AvisoAcademico {
  const AvisoAcademico(this.texto, this.fecha);
  final String texto;
  final DateTime fecha;
}

class AvisosAcademicos {
  AvisosAcademicos({SharedPreferencesAsync? preferencias})
    : _preferencias = preferencias;

  final SharedPreferencesAsync? _preferencias;
  final _avisos = <AvisoAcademico>[];
  final _cortes = <String, double>{};
  final _recibos = <String>{};
  String? _cuenta;
  int _generacion = 0;
  bool _baseNotas = false;
  int noLeidos = 0;
  Future<void> _escritura = Future<void>.value();

  List<AvisoAcademico> get lista => List.unmodifiable(_avisos);

  Future<void> abrir(String cuenta) async {
    cerrar();
    _cuenta = cuenta;
    final generacion = _generacion;
    try {
      await _escritura;
      final texto = await _preferencias?.getString('avisos_academicos_$cuenta');
      if (_generacion != generacion || texto == null) return;
      final datos = jsonDecode(texto) as Map<String, dynamic>;
      _baseNotas = datos['baseNotas'] == true;
      _cortes.addAll(
        Map<String, num>.from(datos['cortes'] as Map)
            .map((k, v) => MapEntry(k, v.toDouble())),
      );
      _recibos.addAll(List<String>.from(datos['recibos'] as List));
      _avisos.addAll(
        (datos['avisos'] as List).map(
          (a) => AvisoAcademico(a[0] as String, DateTime.parse(a[1] as String)),
        ),
      );
      noLeidos = datos['noLeidos'] as int;
    } on Exception {
      // Los avisos siguen disponibles aunque el almacenamiento no responda.
    }
  }

  Future<int> notas(ResultadoNotas resultado) async {
    final nuevos = <String>[];
    final periodo = resultado.periodo.texto;
    for (final materia in resultado.asignaturas) {
      final cortes = materia.esIngles
          ? [null, null, null, materia.notaUnicaIngles]
          : materia.cortes;
      for (final (indice, nota) in cortes.indexed) {
        // El SMA representa los cortes pendientes con cero.
        if (nota == null || nota == 0) continue;
        final clave = jsonEncode([
          periodo,
          materia.codigo,
          materia.grupo,
          indice,
        ]);
        if (_baseNotas && _cortes[clave] != nota) {
          nuevos.add(
            '${materia.materia} · Corte ${indice + 1} · ${textoNota(nota)}',
          );
        }
        _cortes[clave] = nota;
      }
    }
    _baseNotas = true;
    return _guardarNuevos(nuevos);
  }

  Future<int> recibos(List<Comprobante> comprobantes, Periodo periodo) async {
    final nuevos = <String>[];
    final anio = periodo.anio;
    final numero = periodo.numero;
    if (anio == null || numero == null) return 0;

    for (final recibo in comprobantes) {
      final fecha = RegExp(r'(\d{4})\D+(\d+)').firstMatch(recibo.periodo);
      final anioRecibo = int.tryParse(fecha?[1] ?? '');
      final periodoRecibo = int.tryParse(fecha?[2] ?? '');
      if (recibo.enlacePse == null ||
          anioRecibo == null ||
          periodoRecibo == null ||
          anioRecibo < anio ||
          (anioRecibo == anio && periodoRecibo < numero) ||
          !RegExp(
            r'matr[ií]cula',
            caseSensitive: false,
          ).hasMatch('${recibo.tipo} ${recibo.descripcion}')) {
        continue;
      }
      if (_recibos.add(recibo.numero)) {
        nuevos.add('Recibo de matrícula disponible · ${recibo.periodo}');
      }
    }
    return _guardarNuevos(nuevos);
  }

  Future<int> _guardarNuevos(List<String> mensajes) async {
    _avisos.insertAll(
      0,
      mensajes.map((m) => AvisoAcademico(m, DateTime.now().toUtc())),
    );
    if (_avisos.length > 60) _avisos.removeRange(60, _avisos.length);
    noLeidos = (noLeidos + mensajes.length).clamp(0, _avisos.length);
    await _guardar();
    return mensajes.length;
  }

  Future<void> marcarLeidos() async {
    noLeidos = 0;
    await _guardar();
  }

  Future<void> eliminar(AvisoAcademico aviso) async {
    final indice = _avisos.indexOf(aviso);
    if (indice < 0) return;
    _avisos.removeAt(indice);
    if (indice < noLeidos) noLeidos--;
    await _guardar();
  }

  Future<void> vaciar() async {
    _avisos.clear();
    noLeidos = 0;
    await _guardar();
  }

  Future<void> _guardar() async {
    final cuenta = _cuenta;
    if (cuenta == null) return;
    final datos = jsonEncode({
      'baseNotas': _baseNotas,
      'cortes': _cortes,
      'recibos': _recibos.toList(),
      'avisos': [
        for (final a in _avisos) [a.texto, a.fecha.toIso8601String()],
      ],
      'noLeidos': noLeidos,
    });
    _escritura = _escritura.then((_) async {
      try {
        await _preferencias?.setString('avisos_academicos_$cuenta', datos);
      } on Exception {
        // El historial de la sesión permanece disponible.
      }
    });
    await _escritura;
  }

  void cerrar() {
    _generacion++;
    _cuenta = null;
    _baseNotas = false;
    _cortes.clear();
    _recibos.clear();
    _avisos.clear();
    noLeidos = 0;
  }
}

const _canalAvisos = MethodChannel('org.scriptnotas.notas_udec/portal');

Future<bool> avisosTelefonoHabilitados() async {
  try {
    return await _canalAvisos.invokeMethod<bool>('avisosHabilitados') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

Future<bool> habilitarAvisosTelefono() async {
  try {
    return await _canalAvisos.invokeMethod<bool>('habilitarAvisos') ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> enviarAvisoTelefono(int cantidad) async {
  try {
    await _canalAvisos.invokeMethod<void>('avisarCambios', cantidad);
  } catch (_) {
    // Los avisos ya quedaron en el centro de notificaciones de la app.
  }
}
