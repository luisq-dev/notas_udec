/// Cliente HTTP para el portal Smaix.
///
/// Conserva las cookies entre peticiones, incluidas las que el portal emite en
/// una redirección y la rotación de `cookiesession1` del WAF.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;

import 'config.dart';
import 'errores.dart';
import 'modelos.dart';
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
    this.bytes,
    this.setCookies = const [],
    this.ubicacion,
  });

  final int estado;
  final Uri url;
  final String cuerpo;
  final Uint8List? bytes;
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
      await for (final bloque in respuesta) {
        if (acumulado.length + bloque.length > 15 * 1024 * 1024) {
          throw const ErrorRed(
            'La respuesta del SMA supera el tamaño permitido.',
          );
        }
        acumulado.add(bloque);
      }
      final bytes = acumulado.takeBytes();
      final latin = respuesta.headers.contentType?.charset?.toLowerCase();
      return RespuestaHttp(
        estado: respuesta.statusCode,
        url: url,
        cuerpo: const {'iso-8859-1', 'latin1'}.contains(latin)
            ? latin1.decode(bytes)
            : utf8.decode(bytes, allowMalformed: true),
        bytes: bytes,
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
  final Map<String, Map<String, String>> _cookiesPorRuta = {};

  Uri get urlNotas => baseUrl.resolve(rutaNotas);
  Uri get urlLogin => baseUrl.resolve(rutaLogin);

  Uri get _urlHojaDeVida => baseUrl.resolve('servlet/Adm/CurriculumVitae');
  Uri get _urlComprobantes => baseUrl.resolve('servlet/Adm/BillPrint');
  Uri get _paginaComprobantes => baseUrl.resolve(
    'vista/Financiera/Cartera/formListBills.jsp?stdkmp=Generado..&&title_=Datos%20Personales',
  );
  Uri get _menu => baseUrl.resolve('vista/mainMenu.jsp');

  Future<Uint8List?> fetchFotoPerfil(String notasHtml) async {
    final cabecera = html.parse(notasHtml).querySelector('#tableHprs');
    if (cabecera == null) return null;
    for (final imagen in cabecera.querySelectorAll('img[src]')) {
      final fuente = imagen.attributes['src']!;
      final ancho = double.tryParse(imagen.attributes['width'] ?? '') ?? 0;
      final alto = double.tryParse(imagen.attributes['height'] ?? '') ?? 0;
      final marca = '${imagen.id} ${imagen.attributes['alt'] ?? ''} $fuente';
      if (ancho < 65 &&
          alto < 65 &&
          !RegExp(
            r'foto|photo|retrato|portrait',
            caseSensitive: false,
          ).hasMatch(marca)) {
        continue;
      }
      final ruta = urlNotas.resolve(fuente);
      if (ruta.scheme != baseUrl.scheme ||
          ruta.origin != baseUrl.origin ||
          ruta.userInfo.isNotEmpty) {
        continue;
      }
      final respuesta = await _peticion(
        'GET',
        ruta,
        cabeceras: {'Referer': urlNotas.toString()},
      );
      final bytes = respuesta.bytes;
      if (respuesta.estado == 200 &&
          bytes != null &&
          bytes.length >= 8 &&
          ((bytes[0] == 255 && bytes[1] == 216) ||
              (bytes[0] == 137 &&
                  bytes[1] == 80 &&
                  bytes[2] == 78 &&
                  bytes[3] == 71))) {
        return bytes;
      }
    }
    return null;
  }

  Future<List<MateriaPensum>> fetchPensum(String usuario) async {
    final respuesta = await _peticion(
      'GET',
      baseUrl
          .resolve('servlet/Adm/SyllabusStudentView')
          .replace(queryParameters: {'codbas': usuario, 'accion': 'VIEW'}),
      cabeceras: {'Referer': _urlHojaDeVida.toString()},
    );
    _validarConsultaAcademica(respuesta);
    return parsearPensum(respuesta.cuerpo);
  }

  Future<Map<String, dynamic>> _consultaComprobantes(
    Map<String, String> parametros,
  ) async {
    final respuesta = await _peticion(
      'POST',
      _urlComprobantes,
      cabeceras: {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'X-Requested-With': 'XMLHttpRequest',
        'Origin': baseUrl.origin,
        'Referer': _paginaComprobantes.toString(),
      },
      cuerpo: Uri(queryParameters: parametros).query,
    );
    _validarConsultaAcademica(respuesta);
    return _leerJsonAcademico(respuesta.cuerpo);
  }

  Future<List<Comprobante>> fetchComprobantes(String usuario) async {
    final datos = await _consultaComprobantes({
      'events': 'LSTKMP',
      'codtrc': usuario,
    });
    if (datos case {'exito': 'OK', 'html': final String fragmento}) {
      final tabla = RegExp(
        r"var\s+datasZXCjqKmp\s*=\s*'([\s\S]*?)';",
      ).firstMatch(fragmento)?.group(1);
      if (tabla != null) {
        try {
          final estructura = jsonDecode(tabla.replaceAll(r"\'", "'"));
          if (estructura case {'tableChasis': {'listData': final List filas}}) {
            return [
              for (final fila in filas)
                if (fila case {'nrokmp': final Object numero})
                  Comprobante(
                    numero: numero.toString(),
                    tipo: fila['nomkmp']?.toString() ?? '',
                    periodo: fila['nroprd']?.toString() ?? '',
                    descripcion: fila['nomevn']?.toString() ?? '',
                    valorOrdinario: fila['vlrkmp']?.toString() ?? '',
                    fechaOrdinaria: fila['dtbkmp']?.toString() ?? '',
                    valorExtraordinario: fila['vlckmp']?.toString() ?? '',
                    fechaExtraordinaria: fila['dtckmp']?.toString() ?? '',
                    enlacePse: _enlacePse(fila, numero.toString()),
                  ),
            ];
          }
        } on FormatException {
          // El portal cambió el formato de la tabla.
        }
      }
    }
    throw const FormatoDesconocidoError(
      'El SMA no devolvió el listado de comprobantes.',
    );
  }

  Future<Uint8List> fetchComprobante(String numero) async {
    final pagina = await _peticion(
      'GET',
      _paginaComprobantes,
      cabeceras: {'Referer': _menu.toString()},
    );
    _validarConsultaAcademica(pagina);
    final datos = await _consultaComprobantes({
      'events': 'PRNTJR',
      'nrokmp': numero,
    });
    if (datos case {'exito': 'EXITO', 'pdf': final String ruta}) {
      return _descargarPdf(_urlComprobantes.resolve(ruta), referer: pagina.url);
    }
    throw const ErrorRed('El SMA no generó el PDF de este comprobante.');
  }

  Uri? _enlacePse(Map<dynamic, dynamic> fila, String numero) {
    final persona = fila['nroprs']?.toString() ?? '';
    final codigo = fila['codtrc']?.toString() ?? '';
    final identificador = RegExp(r'^\d+$');
    if (fila['flag_pse'].toString() != '1' ||
        ![numero, persona, codigo].every(identificador.hasMatch)) {
      return null;
    }
    // El portal usa los mismos campos y el mismo formato en bntPSE.
    final identificadores = jsonEncode({
      'nrokmp': numero,
      'nroprs': persona,
      'codbas': codigo,
    });
    final uuid = base64Encode(
      identificadores.codeUnits.map((unidad) => unidad + 32).toList(),
    );
    return baseUrl
        .resolve('/Smaix20/vista/formPayZonaPagoPSE.jsp')
        .replace(queryParameters: {'uuid': uuid});
  }

  Future<Uint8List> fetchHorario(String periodo) async {
    if (!RegExp(r'^\d{4}-\d+$').hasMatch(periodo)) {
      throw const ErrorConfiguracion('El periodo del horario no es válido.');
    }
    var entrada = await _peticion(
      'GET',
      baseUrl.resolve(
        'servlet/Adm/SystemManagerRedirect?event=REDIR&sma=X20&mnu=0000000848',
      ),
      cabeceras: {'Referer': _menu.toString()},
    );
    _validarConsultaAcademica(entrada);
    if (entrada.url.path ==
        '/Smaix23/vista/sistemas/login/formLoginRedirect.jsp') {
      entrada = await _continuarSesionHorario(entrada);
    }
    final reporte = entrada.url
        .resolve('/Smaix23/servlet/Adm/SystemConditionBuilder')
        .replace(
          queryParameters: {
            'state': 'VEWRPT',
            'idesvk': 'SCH011',
            'titrps': '',
            'txtxml': '<strprd>!$periodo!</strprd>',
          },
        );
    final visor = await _peticion(
      'GET',
      reporte,
      cabeceras: {'Referer': entrada.url.toString()},
    );
    _validarConsultaAcademica(visor);
    if (_esPdf(visor.bytes)) return visor.bytes!;
    for (final marco
        in html
            .parse(visor.cuerpo)
            .querySelectorAll(
              'a[href], iframe[src], embed[src], object[data]',
            )) {
      final ruta =
          marco.attributes['href'] ??
          marco.attributes['src'] ??
          marco.attributes['data'];
      final documento = ruta == null ? null : visor.url.resolve(ruta.trim());
      if (documento != null && _rutaPdf(documento)) {
        return _descargarPdf(documento, referer: visor.url);
      }
    }
    throw const FormatoDesconocidoError(
      'El SMA no generó el PDF del horario para ese periodo.',
    );
  }

  Future<RespuestaHttp> _continuarSesionHorario(RespuestaHttp puente) async {
    final pagina = html.parse(puente.cuerpo);
    final identificador = pagina.querySelector('#ide')?.attributes['value'];
    final credencial = pagina.querySelector('#psw')?.attributes['value'];
    if (identificador == null || credencial == null) {
      throw const SesionExpiradaError(
        'El SMA no transfirió la sesión al módulo de horarios.',
      );
    }
    final respuesta = await _peticion(
      'GET',
      puente.url
          .resolve('/Smaix23/servlet/Adm/LoginRedirect')
          .replace(
            queryParameters: {
              'event': 'REDIR',
              'ide': identificador,
              'psw': credencial,
            },
          ),
      cabeceras: {
        'Referer': puente.url.toString(),
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    _validarConsultaAcademica(respuesta);
    final datos = _leerJsonAcademico(respuesta.cuerpo);
    final ruta = datos['url'];
    final destino = ruta is String ? respuesta.url.resolve(ruta) : null;
    if (destino == null ||
        destino.scheme != baseUrl.scheme ||
        destino.origin != baseUrl.origin ||
        destino.userInfo.isNotEmpty ||
        !destino.path.startsWith('/Smaix23/')) {
      throw const SesionExpiradaError(
        'El SMA no habilitó la sesión de horarios.',
      );
    }
    final modulo = await _peticion(
      'GET',
      destino,
      cabeceras: {'Referer': puente.url.toString()},
    );
    _validarConsultaAcademica(modulo);
    return modulo;
  }

  Map<String, dynamic> _leerJsonAcademico(String contenido) {
    try {
      final datos = jsonDecode(contenido);
      if (datos is Map<String, dynamic>) return datos;
    } on FormatException {
      // La respuesta no corresponde a un objeto JSON.
    }
    throw const FormatoDesconocidoError(
      'El SMA devolvió una respuesta inesperada.',
    );
  }

  bool _esPdf(Uint8List? bytes) =>
      bytes != null &&
      bytes.length >= 5 &&
      ascii.decode(bytes.take(5).toList(), allowInvalid: true) == '%PDF-';

  bool _rutaPdf(Uri documento) =>
      documento.scheme == baseUrl.scheme &&
      documento.origin == baseUrl.origin &&
      documento.userInfo.isEmpty &&
      RegExp(r'^/Smaix(?:12|23)/utility/reports/').hasMatch(documento.path) &&
      documento.path.toLowerCase().endsWith('.pdf');

  Future<Uint8List> _descargarPdf(Uri documento, {required Uri referer}) async {
    if (!_rutaPdf(documento)) {
      throw const FormatoDesconocidoError(
        'El SMA devolvió una ruta de documento no válida.',
      );
    }
    final respuesta = await _peticion(
      'GET',
      documento,
      cabeceras: {
        'Referer': referer.toString(),
        'Accept': 'application/pdf,*/*;q=0.8',
      },
    );
    _validarConsultaAcademica(respuesta);
    if (!_esPdf(respuesta.bytes)) {
      throw const FormatoDesconocidoError('El SMA no entregó un PDF válido.');
    }
    return respuesta.bytes!;
  }

  Future<List<String>> fetchPeriodosHistoricos(String usuario) async {
    final hoja = await _peticion('GET', _urlHojaDeVida);
    _validarConsultaAcademica(hoja);
    final programa = RegExp(
      r'accion=schAgnPrdGral[^"\s]*?&nropgm=(\d+)',
    ).firstMatch(hoja.cuerpo)?.group(1);
    if (programa == null) {
      throw const FormatoDesconocidoError('El SMA no identificó el programa.');
    }
    final respuesta = await _peticion(
      'GET',
      _urlHojaDeVida.replace(
        queryParameters: {
          'accion': 'schAgnPrdGral',
          'codprs': usuario,
          'nropgm': programa,
        },
      ),
    );
    _validarConsultaAcademica(respuesta);
    return html
        .parse(respuesta.cuerpo)
        .querySelectorAll('input[type=checkbox][value]')
        .map((elemento) => elemento.attributes['value']!)
        .where(RegExp(r'^\d{4}-\d+$').hasMatch)
        .toSet()
        .toList();
  }

  Future<List<NotaHistorica>> fetchHistorico(
    String usuario,
    String periodo,
  ) async {
    final respuesta = await _peticion(
      'POST',
      _urlHojaDeVida,
      cabeceras: {'Content-Type': 'application/x-www-form-urlencoded'},
      cuerpo: Uri(
        queryParameters: {
          'accion': 'schHistGral',
          'agnPrd': periodo,
          'codprs': usuario,
        },
      ).query,
    );
    _validarConsultaAcademica(respuesta);
    return parsearHistorico(respuesta.cuerpo);
  }

  void _validarConsultaAcademica(RespuestaHttp respuesta) {
    if (esPaginaLogin(respuesta.cuerpo) ||
        const {401, 403}.contains(respuesta.estado)) {
      throw const SesionExpiradaError('La sesión del SMA expiró.');
    }
    if (respuesta.estado >= 400 ||
        respuesta.cuerpo.trimLeft().startsWith('Error:')) {
      throw const ErrorRed('El SMA no pudo completar la consulta académica.');
    }
  }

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
      final ruta = RegExp(
        r';\s*path=([^;]+)',
        caseSensitive: false,
      ).firstMatch(cabecera)?.group(1)?.trim();
      final cookies = ruta == null || ruta == '/'
          ? _cookies
          : _cookiesPorRuta.putIfAbsent(ruta, () => {});
      if (valor.isEmpty) {
        cookies.remove(nombre);
      } else {
        cookies[nombre] = valor;
      }
    }
  }

  Map<String, String> _cabeceras(Uri url, Map<String, String> extra) {
    final cookies = <String, String>{..._cookies};
    final rutas = _cookiesPorRuta.keys.toList()
      ..sort((a, b) => a.length.compareTo(b.length));
    for (final ruta in rutas) {
      if (url.path == ruta ||
          url.path.startsWith(ruta.endsWith('/') ? ruta : '$ruta/')) {
        cookies.addAll(_cookiesPorRuta[ruta]!);
      }
    }
    return {
      'User-Agent': _userAgent,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,'
          'image/avif,image/webp,*/*;q=0.8',
      'Accept-Language': 'es-CO,es;q=0.9,en;q=0.8',
      'Referer': baseUrl.toString(),
      'Upgrade-Insecure-Requests': '1',
      // Las cookies de la sesión nunca viajan a otro servidor.
      if (cookies.isNotEmpty && url.origin == baseUrl.origin)
        'Cookie': cookies.entries.map((c) => '${c.key}=${c.value}').join('; '),
      ...extra,
    };
  }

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
  Future<void> _pendiente = Future<void>.value();

  Future<T> _enCola<T>(Future<T> Function() accion) {
    final solicitud = _pendiente.then((_) => accion());
    _pendiente = solicitud.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return solicitud;
  }

  void _limpiar() {
    _cliente?.cerrar();
    _cliente = null;
    _usuario = '';
    _password = '';
  }

  int _generacion = 0;

  void cerrar() {
    _generacion++;
    unawaited(_enCola(() async => _limpiar()));
  }

  Future<T> _consultaAcademica<T>(
    String usuario,
    String password,
    Future<T> Function(ClienteSmaix cliente) operacion,
  ) async {
    final generacion = _generacion;
    Future<ClienteSmaix> autenticar({ClienteSmaix? vencido}) => _enCola(
      () async {
        if (generacion != _generacion) {
          throw const SesionExpiradaError('La sesión se cerró.');
        }
        if (vencido != null && identical(vencido, _cliente)) _limpiar();
        if (_cliente == null || usuario != _usuario || password != _password) {
          await _consultarNotas(usuario, password);
        }
        if (generacion != _generacion) {
          throw const SesionExpiradaError('La sesión se cerró.');
        }
        return _cliente!;
      },
    );

    // Solo la autenticación se serializa. El reporte del horario puede
    // tardar varios segundos y no debe detener las otras lecturas.
    final actual = await autenticar();
    try {
      return await operacion(actual);
    } on SesionExpiradaError {
      final renovado = await autenticar(vencido: actual);
      return operacion(renovado);
    }
  }

  Future<List<String>> periodosHistoricos(String usuario, String password) =>
      _consultaAcademica(
        usuario,
        password,
        (c) => c.fetchPeriodosHistoricos(usuario),
      );

  Future<Uint8List> horario(String usuario, String password, String periodo) =>
      _consultaAcademica(usuario, password, (c) => c.fetchHorario(periodo));

  Future<List<Comprobante>> comprobantes(String usuario, String password) =>
      _consultaAcademica(
        usuario,
        password,
        (c) => c.fetchComprobantes(usuario),
      );

  Future<Uint8List> comprobante(
    String usuario,
    String password,
    String numero,
  ) => _consultaAcademica(usuario, password, (c) => c.fetchComprobante(numero));

  Future<Uint8List?> fotoPerfil(
    String usuario,
    String password,
    String notasHtml,
  ) => _consultaAcademica(
    usuario,
    password,
    (c) => c.fetchFotoPerfil(notasHtml),
  );

  Future<List<MateriaPensum>> pensum(String usuario, String password) =>
      _consultaAcademica(usuario, password, (c) => c.fetchPensum(usuario));

  Future<List<NotaHistorica>> historico(
    String usuario,
    String password,
    String periodo,
  ) => _consultaAcademica(
    usuario,
    password,
    (c) => c.fetchHistorico(usuario, periodo),
  );

  Future<String> consultar(String usuario, String password) =>
      _enCola(() => _consultarNotas(usuario, password));

  Future<String> _consultarNotas(String usuario, String password) async {
    final actual = _cliente;
    if (actual != null && usuario == _usuario && password == _password) {
      try {
        return await actual.fetchNotas();
      } on SesionExpiradaError {
        // La sesión venció: se inicia una nueva abajo.
      }
    }

    _limpiar();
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
