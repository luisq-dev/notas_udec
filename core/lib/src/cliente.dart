/// Cliente HTTP para el portal Smaix.
///
/// Conserva las cookies entre peticiones, incluidas las que el portal emite en
/// una redirección y la rotación de `cookiesession1` del WAF.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'config.dart';
import 'errores.dart';
import 'parser.dart';

const _userAgent =
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';

const _maxRedirecciones = 10;

class RespuestaHttp {
  const RespuestaHttp({
    required this.estado,
    required this.url,
    required this.cuerpo,
    this.setCookies = const [],
    this.ubicacion,
  });

  final int estado;
  final Uri url;
  final String cuerpo;
  final List<String> setCookies;
  final String? ubicacion;
}

/// Envía una petición sin seguir redirecciones.
abstract interface class Transporte {
  Future<RespuestaHttp> enviar(
    String metodo,
    Uri url, {
    required Map<String, String> cabeceras,
    String? cuerpo,
    required Duration tiempoMaximo,
  });

  void cerrar();
}

class TransporteIo implements Transporte {
  TransporteIo({bool verificarTls = true}) : _cliente = HttpClient() {
    _cliente.userAgent = null;
    if (!verificarTls) {
      _cliente.badCertificateCallback = (_, _, _) => true;
    }
  }

  final HttpClient _cliente;

  @override
  Future<RespuestaHttp> enviar(
    String metodo,
    Uri url, {
    required Map<String, String> cabeceras,
    String? cuerpo,
    required Duration tiempoMaximo,
  }) async {
    Future<RespuestaHttp> realizar() async {
      final peticion = await _cliente.openUrl(metodo, url);
      peticion.followRedirects = false;
      cabeceras.forEach(peticion.headers.set);
      if (cuerpo != null) peticion.write(cuerpo);
      final respuesta = await peticion.close();
      final acumulado = BytesBuilder(copy: false);
      await respuesta.forEach(acumulado.add);
      final bytes = acumulado.takeBytes();
      final latin = respuesta.headers.contentType?.charset?.toLowerCase();
      return RespuestaHttp(
        estado: respuesta.statusCode,
        url: url,
        cuerpo: const {'iso-8859-1', 'latin1'}.contains(latin)
            ? latin1.decode(bytes)
            : utf8.decode(bytes, allowMalformed: true),
        setCookies: respuesta.headers['set-cookie'] ?? const [],
        ubicacion: respuesta.headers.value('location'),
      );
    }

    return realizar().timeout(tiempoMaximo);
  }

  @override
  void cerrar() => _cliente.close(force: true);
}

/// Sesión autenticada contra `sma.unicartagena.edu.co`.
class ClienteSmaix {
  ClienteSmaix({
    String baseUrl = baseUrlPortal,
    this.tiempoMaximo = const Duration(seconds: 30),
    bool verificarTls = true,
    Transporte? transporte,
  }) : baseUrl = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
       _transporte = transporte ?? TransporteIo(verificarTls: verificarTls);

  final Uri baseUrl;
  final Duration tiempoMaximo;
  final Transporte _transporte;
  final Map<String, String> _cookies = {};

  Uri get urlNotas => baseUrl.resolve(rutaNotas);
  Uri get urlLogin => baseUrl.resolve(rutaLogin);

  void cargarCookies(Map<String, String> cookies) {
    cookies.forEach((nombre, valor) {
      if (nombre.isNotEmpty && valor.isNotEmpty) _cookies[nombre] = valor;
    });
  }

  void cerrar() => _transporte.cerrar();

  void _guardarCookies(List<String> setCookies) {
    for (final cabecera in setCookies) {
      final par = cabecera.split(';').first;
      final separador = par.indexOf('=');
      if (separador <= 0) continue;
      final nombre = par.substring(0, separador).trim();
      final valor = par.substring(separador + 1).trim();
      if (valor.isEmpty) {
        _cookies.remove(nombre);
      } else {
        _cookies[nombre] = valor;
      }
    }
  }

  Map<String, String> _cabeceras(Uri url, Map<String, String> extra) => {
    'User-Agent': _userAgent,
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,'
        'image/avif,image/webp,*/*;q=0.8',
    'Accept-Language': 'es-CO,es;q=0.9,en;q=0.8',
    'Referer': baseUrl.toString(),
    'Upgrade-Insecure-Requests': '1',
    // Las cookies de la sesión nunca viajan a otro servidor.
    if (_cookies.isNotEmpty && url.host == baseUrl.host)
      'Cookie': _cookies.entries.map((c) => '${c.key}=${c.value}').join('; '),
    ...extra,
  };

  /// Envía la petición y sigue las redirecciones como un navegador.
  Future<RespuestaHttp> _peticion(
    String metodo,
    Uri url, {
    Map<String, String> cabeceras = const {},
    String? cuerpo,
  }) async {
    var metodoActual = metodo;
    var urlActual = url;
    var cuerpoActual = cuerpo;
    var cabecerasActuales = cabeceras;

    for (var salto = 0; salto <= _maxRedirecciones; salto++) {
      final respuesta = await _transporte.enviar(
        metodoActual,
        urlActual,
        cabeceras: _cabeceras(urlActual, cabecerasActuales),
        cuerpo: cuerpoActual,
        tiempoMaximo: tiempoMaximo,
      );
      _guardarCookies(respuesta.setCookies);

      final ubicacion = respuesta.ubicacion;
      if (!const {301, 302, 303, 307, 308}.contains(respuesta.estado) ||
          ubicacion == null) {
        return respuesta;
      }
      final destino = urlActual.resolve(ubicacion);
      if (destino.scheme != baseUrl.scheme ||
          destino.origin != baseUrl.origin ||
          destino.userInfo.isNotEmpty) {
        throw const ErrorRed('El portal redirigió fuera de su origen.');
      }
      urlActual = destino;
      if (!const {307, 308}.contains(respuesta.estado)) {
        metodoActual = 'GET';
        cuerpoActual = null;
        cabecerasActuales = const {};
      }
    }
    throw const ErrorRed('El portal redirigió demasiadas veces.');
  }

  /// Descarga el HTML de notas y valida que sea una sesión autenticada.
  Future<String> fetchNotas({String? guardarHtml}) async {
    final RespuestaHttp respuesta;
    try {
      respuesta = await _peticion('GET', urlNotas);
    } on TimeoutException catch (error) {
      throw ErrorRed(
        'El portal no respondió en ${tiempoMaximo.inSeconds} s. '
        'Revisa tu conexión o aumenta --timeout. ($error)',
      );
    } on IOException catch (error) {
      throw ErrorRed('No se pudo conectar con el portal: $error');
    }

    final contenido = respuesta.cuerpo;
    if (guardarHtml != null) {
      final destino = File(guardarHtml);
      destino.parent.createSync(recursive: true);
      destino.writeAsStringSync(contenido);
    }

    // Con una sesión vencida el portal redirige a login.jsp y responde 404.
    final sesionInvalida =
        const {401, 403}.contains(respuesta.estado) ||
        (respuesta.estado == 404 &&
            respuesta.url.toString().toLowerCase().contains('login'));
    if (sesionInvalida) {
      throw SesionExpiradaError(
        'El portal rechazó la sesión (HTTP ${respuesta.estado}). '
        'Renueva tu cookie JSESSIONID o usa --login.',
      );
    }
    if (respuesta.estado >= 400) {
      throw ErrorRed(
        'El portal respondió con HTTP ${respuesta.estado}. '
        'Si el error persiste, revisa la URL o guarda el HTML con '
        '--guardar-html.',
      );
    }

    if (esPaginaLogin(contenido)) {
      throw const SesionExpiradaError(
        'El portal devolvió el formulario de ingreso: la sesión no es '
        'válida o expiró. Renueva JSESSIONID o usa --login.',
      );
    }

    if (!contenido.contains('id="GridTable"') &&
        !contenido.contains('id="panel"')) {
      throw const FormatoDesconocidoError(
        'La respuesta no parece el cuadro de notas. Guarda el HTML con '
        '--guardar-html para inspeccionarlo.',
      );
    }

    return contenido;
  }

  /// Inicia sesión por POST y devuelve el HTML de notas ya validado.
  ///
  /// El portal expone el formulario en la raíz y lo envía a
  /// `servlet/Adm/ValidLogin` con los campos `codcia`, `codprs`, `pswprs` y
  /// `logout=In`. No se observó token CSRF.
  Future<String> login(
    String usuario,
    String password, {
    String codcia = 'UDC',
    String? guardarHtml,
  }) async {
    final usuarioLimpio = usuario.trim();
    if (usuarioLimpio.isEmpty || password.isEmpty) {
      throw const ErrorConfiguracion(
        'Para --login necesitas usuario y contraseña '
        '(SMAIX_USUARIO / SMAIX_PASSWORD o el prompt interactivo).',
      );
    }

    final RespuestaHttp respuesta;
    try {
      // 1) GET inicial: el servidor entrega las cookies del WAF.
      final inicial = await _peticion('GET', baseUrl);
      _exigirExito(inicial);

      // 2) POST del formulario de ingreso.
      final formulario = {
        'codcia': codcia,
        'codprs': usuarioLimpio,
        'pswprs': password,
        'logout': 'In',
      };
      respuesta = await _peticion(
        'POST',
        urlLogin,
        cabeceras: {
          'Referer': baseUrl.toString(),
          'Origin': baseUrl.origin,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        cuerpo: Uri(queryParameters: formulario).query,
      );
      _exigirExito(respuesta);
    } on TimeoutException {
      throw const ErrorRed(
        'El portal no respondió durante el inicio de sesión.',
      );
    } on IOException catch (error) {
      throw ErrorRed('Falló la petición de inicio de sesión: $error');
    }

    final rechazo = motivoRechazoLogin(respuesta.cuerpo);
    if (rechazo != null) throw CredencialesError(rechazo);

    try {
      return await fetchNotas(guardarHtml: guardarHtml);
    } on SesionExpiradaError {
      throw const LoginError(
        'No se pudo iniciar sesión. Verifica usuario, contraseña y el '
        'valor de --codcia (por defecto UDC).',
      );
    }
  }

  void _exigirExito(RespuestaHttp respuesta) {
    if (respuesta.estado >= 400) {
      throw ErrorRed(
        'Falló la petición de inicio de sesión: HTTP ${respuesta.estado}.',
      );
    }
  }
}

/// Conserva la sesión del portal: actualizar pide una sola página en lugar de
/// repetir el inicio de sesión completo. Si la sesión venció, entra de nuevo.
class SesionPortal {
  SesionPortal({ClienteSmaix Function()? crearCliente})
    : _crearCliente =
          crearCliente ??
          (() => ClienteSmaix(tiempoMaximo: const Duration(seconds: 45)));

  final ClienteSmaix Function() _crearCliente;
  ClienteSmaix? _cliente;
  String _usuario = '';
  String _password = '';

  Future<String> consultar(String usuario, String password) async {
    final actual = _cliente;
    if (actual != null && usuario == _usuario && password == _password) {
      try {
        return await actual.fetchNotas();
      } on SesionExpiradaError {
        // La sesión venció: se inicia una nueva abajo.
      }
    }

    actual?.cerrar();
    _cliente = null;
    final nuevo = _crearCliente();
    try {
      final html = await nuevo.login(usuario, password);
      _cliente = nuevo;
      _usuario = usuario;
      _password = password;
      return html;
    } catch (_) {
      nuevo.cerrar();
      rethrow;
    }
  }
}
