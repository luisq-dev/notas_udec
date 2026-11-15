/// Consulta las notas del portal Smaix desde la línea de comandos.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:notas_core/notas_core.dart';

const _version = '2.0.0';

const _ejemplos = '''
ejemplos:
  dart run bin/notas.dart                          Consulta con las cookies del .env
  dart run bin/notas.dart --json salida/notas.json Guarda además un JSON limpio
  dart run bin/notas.dart --login --usuario 12345  Pide la contraseña e inicia sesión
  dart run bin/notas.dart --todas                  Muestra también las filas duplicadas
  dart run bin/notas.dart --desde-html debug.html  Analiza un HTML guardado (sin red)''';

ArgParser _construirParser() => ArgParser()
  ..addFlag('help', abbr: 'h', negatable: false, help: 'Mostrar esta ayuda.')
  ..addFlag('version', negatable: false, help: 'Mostrar la versión.')
  ..addOption(
    'timeout',
    valueHelp: 'SEG',
    help: 'Tiempo máximo por petición (30).',
  )
  ..addFlag(
    'insecure',
    negatable: false,
    help: 'No verificar el certificado TLS (último recurso).',
  )
  ..addOption('cookie', help: "Cookies en formato cabecera ('a=1; b=2').")
  ..addOption(
    'cookies-file',
    valueHelp: 'RUTA',
    help: 'JSON o archivo de cookies.',
  )
  ..addFlag('login', negatable: false, help: 'Iniciar sesión por POST.')
  ..addOption('usuario', help: 'Usuario/código para --login.')
  ..addOption(
    'password',
    help: 'Contraseña (mejor usar el prompt o SMAIX_PASSWORD).',
  )
  ..addOption('codcia', help: 'Código de institución para el login (UDC).')
  ..addOption('json', valueHelp: 'RUTA', help: 'Exportar el resultado a JSON.')
  ..addOption(
    'guardar-html',
    valueHelp: 'RUTA',
    help: 'Guardar la respuesta HTML cruda.',
  )
  ..addOption(
    'desde-html',
    valueHelp: 'RUTA',
    help: 'Analizar un HTML local, sin red.',
  )
  ..addFlag('todas', negatable: false, help: 'No deduplicar filas repetidas.')
  ..addOption('env-file', valueHelp: 'RUTA', help: 'Archivo .env alternativo.')
  ..addFlag(
    'verbose',
    abbr: 'v',
    negatable: false,
    help: 'Mostrar detalles y trazas.',
  );

Map<String, String> _resolverCookies(ArgResults args, Config config) => {
  ...config.cookies,
  if (args.option('cookie') case final cookie?) ...parsearCookieHeader(cookie),
  if (args.option('cookies-file') case final ruta?)
    ...cargarCookiesArchivo(ruta),
};

String _leerOculto(String aviso) {
  stdout.write(aviso);
  final ecoAnterior = stdin.hasTerminal && stdin.echoMode;
  if (stdin.hasTerminal) stdin.echoMode = false;
  try {
    return stdin.readLineSync() ?? '';
  } finally {
    if (stdin.hasTerminal) {
      stdin.echoMode = ecoAnterior;
      stdout.writeln();
    }
  }
}

(String, String) _pedirCredenciales(ArgResults args, Config config) {
  var usuario = (args.option('usuario') ?? config.usuario ?? '').trim();
  if (usuario.isEmpty) {
    stdout.write('Usuario (código): ');
    usuario = (stdin.readLineSync() ?? '').trim();
  }

  final argumento = args.option('password');
  var password = argumento ?? config.password ?? '';
  if (argumento != null) {
    stderr.writeln(
      'Aviso: --password queda en el historial del shell. '
      'Prefiere SMAIX_PASSWORD o el prompt.',
    );
  }
  if (password.isEmpty) password = _leerOculto('Contraseña: ');

  if (usuario.isEmpty || password.isEmpty) {
    throw const ErrorConfiguracion(
      'Usuario y contraseña son obligatorios para --login.',
    );
  }
  return (usuario, password);
}

Future<(String, String)> _obtenerHtml(
  ArgResults args,
  Config config,
  Map<String, String> cookies,
) async {
  final desdeHtml = args.option('desde-html');
  if (desdeHtml != null) {
    final archivo = File(desdeHtml);
    if (!archivo.existsSync()) {
      throw ArchivoNoEncontrado('No existe el archivo HTML: $desdeHtml');
    }
    if (args.flag('login')) {
      throw const ErrorConfiguracion('--desde-html no se combina con --login.');
    }
    return (archivo.readAsStringSync(), desdeHtml);
  }

  final cliente = ClienteSmaix(
    baseUrl: config.baseUrl,
    tiempoMaximo: config.tiempoMaximo,
    verificarTls: config.verificarTls,
  )..cargarCookies(cookies);

  try {
    if (args.flag('verbose')) stderr.writeln('Consultando ${cliente.urlNotas}');

    final guardarHtml = args.option('guardar-html');
    final String contenido;
    if (args.flag('login') ||
        (cookies.isEmpty &&
            (args.option('usuario') != null || config.usuario != null))) {
      final (usuario, password) = _pedirCredenciales(args, config);
      contenido = await cliente.login(
        usuario,
        password,
        codcia: config.codcia,
        guardarHtml: guardarHtml,
      );
    } else {
      if (cookies.isEmpty) {
        throw const ErrorConfiguracion(
          'No hay cookies configuradas. Copia .env.example a .env y pega '
          'tu JSESSIONID, usa --cookie, o ejecuta con --login.',
        );
      }
      contenido = await cliente.fetchNotas(guardarHtml: guardarHtml);
    }
    return (contenido, cliente.urlNotas.toString());
  } finally {
    cliente.cerrar();
  }
}

Future<int> _ejecutar(ArgResults args) async {
  final verbose = args.flag('verbose');
  try {
    final config = Config.desdeEntorno(envFile: args.option('env-file'));
    if (args.option('timeout') case final texto?) {
      final segundos = double.tryParse(texto);
      if (segundos == null) {
        throw ErrorConfiguracion('--timeout no es un número: $texto');
      }
      config.tiempoMaximo = Duration(milliseconds: (segundos * 1000).round());
    }
    if (args.flag('insecure')) config.verificarTls = false;
    if (args.option('codcia') case final codcia?) config.codcia = codcia;

    final cookies = _resolverCookies(args, config);
    final (contenido, fuente) = await _obtenerHtml(args, config, cookies);

    final deduplicado = !args.flag('todas');
    final resultado = parsearNotas(contenido, deduplicar: deduplicado)
      ..fuente = fuente;

    stdout.writeln(textoCompleto(resultado, deduplicado: deduplicado));

    if (args.option('json') case final ruta?) {
      final destino = escribirJson(resultado, ruta);
      stdout.writeln('\nJSON guardado en ${destino.path}');
    }
    return 0;
  } on ErrorConfiguracion catch (error) {
    stderr.writeln('Configuración: $error');
    return 2;
  } on LoginError catch (error) {
    _sugerirSesion('$error');
    return 1;
  } on SesionExpiradaError catch (error) {
    _sugerirSesion('$error');
    return 1;
  } on SmaixError catch (error) {
    stderr.writeln('Error: $error');
    return 1;
  } catch (error, traza) {
    stderr.writeln('Error inesperado: $error');
    if (verbose) stderr.writeln(traza);
    return 1;
  }
}

void _sugerirSesion(String mensaje) {
  stderr
    ..writeln('Sesión: $mensaje')
    ..writeln(
      'Sugerencia: vuelve a iniciar sesión en el navegador y copia el '
      'nuevo JSESSIONID, o ejecuta: dart run bin/notas.dart --login',
    );
}

Future<void> main(List<String> argumentos) async {
  final parser = _construirParser();
  final ArgResults args;
  try {
    args = parser.parse(argumentos);
  } on FormatException catch (error) {
    stderr
      ..writeln(error.message)
      ..writeln(parser.usage);
    exitCode = 2;
    return;
  }

  if (args.flag('help')) {
    stdout
      ..writeln(
        'Consulta las notas del portal Smaix de la Universidad de Cartagena.\n',
      )
      ..writeln(parser.usage)
      ..writeln('\n$_ejemplos');
    return;
  }
  if (args.flag('version')) {
    stdout.writeln('notas $_version');
    return;
  }

  exitCode = await _ejecutar(args);
}
