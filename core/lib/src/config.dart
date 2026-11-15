/// Configuración de la herramienta de línea de comandos.
///
/// Las credenciales de sesión nunca se escriben en el código: se leen de
/// variables de entorno, de un archivo .env o de un archivo de cookies JSON.
library;

import 'dart:convert';
import 'dart:io';

import 'errores.dart';

const baseUrlPortal = 'https://sma.unicartagena.edu.co:8443/Smaix12/';
const rutaNotas =
    'servlet/Adm/DataStudent?events=NTSSN&title_=Notas%20En%20Sesion';
const rutaLogin = 'servlet/Adm/ValidLogin';

/// Lee un .env sencillo. Las variables de [entorno] tienen prioridad.
Map<String, String> cargarDotenv(File archivo, Map<String, String> entorno) {
  final resultado = Map<String, String>.of(entorno);
  if (!archivo.existsSync()) return resultado;

  for (var linea in archivo.readAsLinesSync()) {
    linea = linea.trim();
    if (linea.isEmpty || linea.startsWith('#')) continue;
    if (linea.startsWith('export ')) {
      linea = linea.substring('export '.length).trimLeft();
    }
    final separador = linea.indexOf('=');
    if (separador < 0) continue;

    final clave = linea.substring(0, separador).trim();
    var valor = linea.substring(separador + 1).trim();
    if (valor.length >= 2 &&
        valor[0] == valor[valor.length - 1] &&
        (valor[0] == '"' || valor[0] == "'")) {
      valor = valor.substring(1, valor.length - 1);
    }
    if (clave.isNotEmpty) resultado.putIfAbsent(clave, () => valor);
  }
  return resultado;
}

String _decodificar(String texto) {
  try {
    return Uri.decodeComponent(texto);
  } on ArgumentError {
    return texto;
  }
}

/// Convierte 'a=1; b=2' en {'a': '1', 'b': '2'}.
Map<String, String> parsearCookieHeader(String crudo) {
  final cookies = <String, String>{};
  for (final parte in crudo.split(';')) {
    final separador = parte.indexOf('=');
    if (separador < 0) continue;
    final nombre = _decodificar(parte.substring(0, separador).trim());
    final valor = _decodificar(
      parte
          .substring(separador + 1)
          .trim()
          .replaceAll(RegExp(r'''^["']+|["']+$'''), ''),
    );
    if (nombre.isNotEmpty && valor.isNotEmpty) cookies[nombre] = valor;
  }
  return cookies;
}

/// Lee cookies desde JSON o desde una cadena estilo cabecera Cookie.
///
/// Formatos aceptados:
///   * {"JSESSIONID": "...", "cookiesession1": "..."}
///   * [{"name": "JSESSIONID", "value": "..."}, ...]  (export de extensiones)
///   * "JSESSIONID=...; cookiesession1=..."
Map<String, String> cargarCookiesArchivo(String ruta) {
  final archivo = File(ruta);
  if (!archivo.existsSync()) {
    throw ArchivoNoEncontrado('No existe el archivo de cookies: $ruta');
  }

  final texto = archivo.readAsStringSync().trim();
  if (texto.isEmpty) return {};

  Object? datos;
  try {
    datos = jsonDecode(texto);
  } on FormatException {
    return parsearCookieHeader(texto);
  }

  if (datos is Map) {
    final anidadas = datos['cookies'];
    if (anidadas is Map || anidadas is List) {
      datos = anidadas;
    } else {
      return {
        for (final MapEntry(:key, :value) in datos.entries)
          if (value != null && value != '') '$key': '$value',
      };
    }
  }

  if (datos is Map) {
    return {
      for (final MapEntry(:key, :value) in datos.entries)
        if (value != null && value != '') '$key': '$value',
    };
  }

  final cookies = <String, String>{};
  if (datos is List) {
    for (final item in datos) {
      if (item is! Map) continue;
      final nombre = item['name'];
      final valor = item['value'];
      if (nombre != null && nombre != '' && valor != null && valor != '') {
        cookies['$nombre'] = '$valor';
      }
    }
  }
  return cookies;
}

class Config {
  Config({
    this.baseUrl = baseUrlPortal,
    this.tiempoMaximo = const Duration(seconds: 30),
    this.verificarTls = true,
    this.cookies = const {},
    this.usuario,
    this.password,
    this.codcia = 'UDC',
  });

  String baseUrl;
  Duration tiempoMaximo;
  bool verificarTls;
  Map<String, String> cookies;
  String? usuario;
  String? password;
  String codcia;

  factory Config.desdeEntorno({String? envFile, Map<String, String>? entorno}) {
    final archivo = File(envFile ?? '.env');
    if (envFile != null && !archivo.existsSync()) {
      throw ArchivoNoEncontrado('No existe el archivo de entorno: $envFile');
    }
    final env = cargarDotenv(archivo, entorno ?? Platform.environment);

    String? variable(String nombre) {
      final valor = env[nombre]?.trim();
      return (valor == null || valor.isEmpty) ? null : valor;
    }

    final cookies = <String, String>{};
    final archivoCookies = variable('SMAIX_COOKIES_FILE');
    if (archivoCookies != null) {
      cookies.addAll(cargarCookiesArchivo(archivoCookies));
    }
    final crudo = variable('SMAIX_COOKIE');
    if (crudo != null) cookies.addAll(parsearCookieHeader(crudo));
    const directas = {
      'JSESSIONID': 'SMAIX_JSESSIONID',
      'cookiesession1': 'SMAIX_COOKIESESSION1',
    };
    directas.forEach((nombre, clave) {
      final valor = variable(clave);
      if (valor != null) cookies[nombre] = valor;
    });

    var baseUrl = variable('SMAIX_BASE_URL') ?? baseUrlPortal;
    if (!baseUrl.endsWith('/')) baseUrl = '$baseUrl/';

    final segundos = double.tryParse(variable('SMAIX_TIMEOUT') ?? '') ?? 30.0;
    final tls = env['SMAIX_VERIFY_TLS'];

    return Config(
      baseUrl: baseUrl,
      tiempoMaximo: Duration(milliseconds: (segundos * 1000).round()),
      verificarTls:
          tls == null ||
          !const {
            '0',
            'false',
            'no',
            'off',
            '',
          }.contains(tls.trim().toLowerCase()),
      cookies: cookies,
      usuario: variable('SMAIX_USUARIO'),
      password: env['SMAIX_PASSWORD']?.isEmpty ?? true
          ? null
          : env['SMAIX_PASSWORD'],
      codcia: variable('SMAIX_CODCIA') ?? 'UDC',
    );
  }
}
