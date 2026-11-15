import 'dart:convert';
import 'dart:io';

import 'package:notas_core/notas_core.dart';
import 'package:test/test.dart';

void main() {
  late Directory carpeta;

  setUp(() => carpeta = Directory.systemTemp.createTempSync('notas_'));
  tearDown(() => carpeta.deleteSync(recursive: true));

  String archivo(String nombre, String contenido) {
    final ruta = '${carpeta.path}/$nombre';
    File(ruta).writeAsStringSync(contenido);
    return ruta;
  }

  group('cookies', () {
    test('cabecera', () {
      expect(
        parsearCookieHeader('JSESSIONID=ABC123; cookiesession1=XYZ; vacia='),
        {'JSESSIONID': 'ABC123', 'cookiesession1': 'XYZ'},
      );
    });

    test('JSON como diccionario', () {
      final ruta = archivo(
        'c.json',
        jsonEncode({'JSESSIONID': 'ABC', 'cookiesession1': 'XYZ'}),
      );
      expect(cargarCookiesArchivo(ruta), {
        'JSESSIONID': 'ABC',
        'cookiesession1': 'XYZ',
      });
    });

    test('JSON como lista exportada por extensiones', () {
      final ruta = archivo(
        'c.json',
        jsonEncode([
          {'name': 'JSESSIONID', 'value': 'ABC'},
          {'name': 'otra', 'value': '1'},
        ]),
      );
      expect(cargarCookiesArchivo(ruta), {'JSESSIONID': 'ABC', 'otra': '1'});
    });

    test('JSON con clave cookies y texto plano', () {
      expect(
        cargarCookiesArchivo(
          archivo(
            'a.json',
            jsonEncode({
              'cookies': {'a': '1'},
            }),
          ),
        ),
        {'a': '1'},
      );
      expect(cargarCookiesArchivo(archivo('b.txt', 'a=1; b=2')), {
        'a': '1',
        'b': '2',
      });
    });

    test('archivo inexistente', () {
      expect(
        () => cargarCookiesArchivo('/ruta/que/no/existe.json'),
        throwsA(isA<ArchivoNoEncontrado>()),
      );
    });
  });

  group('entorno', () {
    test('las variables tienen prioridad sobre el .env', () {
      final env = archivo(
        '.env',
        '# comentario\n'
            'export SMAIX_USUARIO="desde-archivo"\n'
            "SMAIX_CODCIA='OTRA'\n"
            'SMAIX_JSESSIONID=ARCHIVO\n',
      );
      final config = Config.desdeEntorno(
        envFile: env,
        entorno: {
          'SMAIX_JSESSIONID': 'ABC',
          'SMAIX_COOKIESESSION1': 'XYZ',
          'SMAIX_TIMEOUT': '12',
          'SMAIX_VERIFY_TLS': 'no',
        },
      );
      expect(config.cookies['JSESSIONID'], 'ABC');
      expect(config.cookies['cookiesession1'], 'XYZ');
      expect(config.tiempoMaximo, const Duration(seconds: 12));
      expect(config.verificarTls, isFalse);
      expect(config.usuario, 'desde-archivo');
      expect(config.codcia, 'OTRA');
    });

    test('valores por defecto', () {
      final config = Config.desdeEntorno(
        envFile: archivo('.env', ''),
        entorno: const {},
      );
      expect(config.baseUrl, baseUrlPortal);
      expect(config.tiempoMaximo, const Duration(seconds: 30));
      expect(config.verificarTls, isTrue);
      expect(config.cookies, isEmpty);
      expect(config.codcia, 'UDC');
    });

    test('un .env indicado que no existe es un error', () {
      expect(
        () => Config.desdeEntorno(envFile: '/no/existe', entorno: const {}),
        throwsA(isA<ArchivoNoEncontrado>()),
      );
    });
  });
}
