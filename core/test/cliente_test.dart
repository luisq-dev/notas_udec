import 'dart:async';
import 'dart:io';

import 'package:notas_core/notas_core.dart';
import 'package:test/test.dart';

const _base = 'https://portal.test/Smaix12/';

class _Llamada {
  _Llamada(this.metodo, this.url, this.cabeceras, this.cuerpo);

  final String metodo;
  final Uri url;
  final Map<String, String> cabeceras;
  final String? cuerpo;
}

/// Responde según la URL; cada URL admite una secuencia de respuestas.
class _TransporteFalso implements Transporte {
  _TransporteFalso(this.respuestas);

  final Map<String, List<RespuestaHttp Function()>> respuestas;
  final llamadas = <_Llamada>[];

  @override
  Future<RespuestaHttp> enviar(
    String metodo,
    Uri url, {
    required Map<String, String> cabeceras,
    String? cuerpo,
    required Duration tiempoMaximo,
  }) async {
    llamadas.add(_Llamada(metodo, url, cabeceras, cuerpo));
    final cola = respuestas[url.toString()];
    if (cola == null || cola.isEmpty) throw StateError('Sin respuesta: $url');
    final fabrica = cola.length > 1 ? cola.removeAt(0) : cola.first;
    return fabrica();
  }

  @override
  void cerrar() {}
}

RespuestaHttp Function() _ok(
  String cuerpo, {
  int estado = 200,
  String url = _base,
  List<String> cookies = const [],
  String? ubicacion,
}) =>
    () => RespuestaHttp(
      estado: estado,
      url: Uri.parse(url),
      cuerpo: cuerpo,
      setCookies: cookies,
      ubicacion: ubicacion,
    );

/// Estructura del login real: los avisos siempre están, pero ocultos.
String _paginaLogin(String pasmsg) =>
    """<html><script>var pasval = '$pasmsg'; var pasmsg = '$pasmsg';</script>
<form id="formLogin"><input type="password" name="pswprs"></form>
<div id="passFail" style="display: none">Su clave es incorrecta!!</div>
<div id="userNot" style="display: none">Usuario no válido!!</div></html>""";

void main() {
  final notas = File('test/fixtures/notas_ejemplo.html').readAsStringSync();
  final referencia = ClienteSmaix(
    baseUrl: _base,
    transporte: _TransporteFalso({}),
  );
  final urlLogin = referencia.urlLogin.toString();
  final urlNotas = referencia.urlNotas.toString();

  (ClienteSmaix, _TransporteFalso) crear(
    Map<String, List<RespuestaHttp Function()>> respuestas,
  ) {
    final transporte = _TransporteFalso(respuestas);
    return (ClienteSmaix(baseUrl: _base, transporte: transporte), transporte);
  }

  group('login', () {
    test('envía los campos del formulario en orden', () async {
      final (cliente, transporte) = crear({
        _base: [_ok('<html>inicio</html>')],
        urlLogin: [_ok('<html>ok</html>')],
        urlNotas: [_ok(notas, url: urlNotas)],
      });

      expect(await cliente.login('2026001234', 'sé cret&a'), notas);

      expect(transporte.llamadas.map((l) => '${l.metodo} ${l.url}'), [
        'GET $_base',
        'POST $urlLogin',
        'GET $urlNotas',
      ]);
      expect(Uri.splitQueryString(transporte.llamadas[1].cuerpo!), {
        'codcia': 'UDC',
        'codprs': '2026001234',
        'pswprs': 'sé cret&a',
        'logout': 'In',
      });
      expect(
        transporte.llamadas[1].cabeceras['Content-Type'],
        'application/x-www-form-urlencoded',
      );
    });

    test('distingue clave y usuario rechazados', () async {
      const casos = {
        'passFail': 'La contraseña es incorrecta.',
        'userNot': 'El código de usuario no es válido.',
      };
      for (final MapEntry(:key, :value) in casos.entries) {
        final (cliente, _) = crear({
          _base: [_ok('')],
          urlLogin: [_ok(_paginaLogin(key))],
        });
        await expectLater(
          cliente.login('2026001234', 'mala'),
          throwsA(
            isA<CredencialesError>().having((e) => e.mensaje, 'mensaje', value),
          ),
        );
      }
    });

    test('los avisos ocultos del login no son un rechazo', () async {
      final (cliente, _) = crear({
        _base: [_ok('')],
        urlLogin: [_ok(_paginaLogin(''))],
        urlNotas: [_ok(notas, url: urlNotas)],
      });
      expect(await cliente.login('2026001234', 'secreta'), notas);
    });

    test('sin motivo explícito no culpa a las credenciales', () async {
      final (cliente, _) = crear({
        _base: [_ok('')],
        urlLogin: [_ok(_paginaLogin(''))],
        urlNotas: [_ok(_paginaLogin(''), url: urlNotas)],
      });
      await expectLater(
        cliente.login('2026001234', 'secreta'),
        throwsA(allOf(isA<LoginError>(), isNot(isA<CredencialesError>()))),
      );
    });

    test('exige usuario y contraseña', () async {
      final (cliente, transporte) = crear({});
      await expectLater(
        cliente.login('  ', 'x'),
        throwsA(isA<ErrorConfiguracion>()),
      );
      expect(transporte.llamadas, isEmpty);
    });

    test('un HTTP 500 durante el login es un error de red', () async {
      final (cliente, _) = crear({
        _base: [_ok('', estado: 500)],
      });
      await expectLater(
        cliente.login('2026001234', 'x'),
        throwsA(isA<ErrorRed>()),
      );
    });
  });

  group('redirecciones y cookies', () {
    test('el POST redirigido sigue con GET y conserva las cookies', () async {
      final destino = '${_base}inicio';
      final (cliente, transporte) = crear({
        _base: [
          _ok('', cookies: ['cookiesession1=WAF; Path=/; HttpOnly']),
        ],
        urlLogin: [
          _ok(
            '',
            estado: 302,
            ubicacion: '/Smaix12/inicio',
            cookies: ['JSESSIONID=SES; Path=/Smaix12; Secure'],
          ),
        ],
        destino: [_ok('<html>ok</html>', url: destino)],
        urlNotas: [_ok(notas, url: urlNotas)],
      });

      await cliente.login('2026001234', 'secreta');

      final redirigida = transporte.llamadas[2];
      expect(redirigida.metodo, 'GET');
      expect(redirigida.url.toString(), destino);
      expect(redirigida.cuerpo, isNull);
      expect(
        transporte.llamadas[3].cabeceras['Cookie'],
        'cookiesession1=WAF; JSESSIONID=SES',
      );
    });

    test('la rotación de cookies reemplaza el valor anterior', () async {
      final (cliente, transporte) = crear({
        urlNotas: [
          _ok('<div id="panel"></div>', url: urlNotas, cookies: ['a=2']),
        ],
      });
      cliente.cargarCookies({'a': '1'});
      await cliente.fetchNotas();
      expect(transporte.llamadas.single.cabeceras['Cookie'], 'a=1');
      await cliente.fetchNotas();
      expect(transporte.llamadas.last.cabeceras['Cookie'], 'a=2');
    });

    test('bloquea un cambio de origen antes de reenviar el login', () async {
      final (cliente, transporte) = crear({
        _base: [_ok('')],
        urlLogin: [_ok('', estado: 307, ubicacion: 'https://otro.test/x')],
      });
      cliente.cargarCookies({'JSESSIONID': 'SES'});
      await expectLater(
        cliente.login('usuario', 'clave'),
        throwsA(isA<ErrorRed>()),
      );
      expect(transporte.llamadas.map((peticion) => peticion.url.toString()), [
        _base,
        urlLogin,
      ]);
    });

    test('bloquea una redirección al mismo host por HTTP', () async {
      final (cliente, transporte) = crear({
        urlNotas: [_ok('', estado: 302, ubicacion: 'http://portal.test/x')],
      });
      await expectLater(cliente.fetchNotas(), throwsA(isA<ErrorRed>()));
      expect(transporte.llamadas, hasLength(1));
    });

    test('corta los bucles de redirección', () async {
      final (cliente, _) = crear({
        urlNotas: [_ok('', estado: 302, ubicacion: urlNotas)],
      });
      await expectLater(cliente.fetchNotas(), throwsA(isA<ErrorRed>()));
    });
  });

  group('fetchNotas', () {
    test('la página de login es una sesión expirada', () async {
      final (cliente, _) = crear({
        urlNotas: [_ok(_paginaLogin(''), url: urlNotas)],
      });
      await expectLater(
        cliente.fetchNotas(),
        throwsA(isA<SesionExpiradaError>()),
      );
    });

    test('un 404 en login.jsp es una sesión expirada', () async {
      final (cliente, _) = crear({
        urlNotas: [_ok('', estado: 404, url: '${_base}login.jsp')],
      });
      await expectLater(
        cliente.fetchNotas(),
        throwsA(isA<SesionExpiradaError>()),
      );
    });

    test('otra página es un formato desconocido', () async {
      final (cliente, _) = crear({
        urlNotas: [_ok('<html>otra</html>', url: urlNotas)],
      });
      await expectLater(
        cliente.fetchNotas(),
        throwsA(isA<FormatoDesconocidoError>()),
      );
    });

    test('errores de red y de tiempo se convierten en ErrorRed', () async {
      for (final error in <Object>[
        const SocketException('sin red'),
        const HandshakeException('tls'),
        TimeoutException('lento'),
      ]) {
        final (cliente, _) = crear({
          urlNotas: [() => throw error],
        });
        await expectLater(cliente.fetchNotas(), throwsA(isA<ErrorRed>()));
      }
    });
  });

  group('SesionPortal', () {
    (SesionPortal, _TransporteFalso) crearSesion(
      Map<String, List<RespuestaHttp Function()>> respuestas,
    ) {
      final transporte = _TransporteFalso(respuestas);
      return (
        SesionPortal(
          crearCliente: () =>
              ClienteSmaix(baseUrl: _base, transporte: transporte),
        ),
        transporte,
      );
    }

    test('actualizar reutiliza la sesión: pide solo una página', () async {
      final (sesion, transporte) = crearSesion({
        _base: [_ok('')],
        urlLogin: [_ok('')],
        urlNotas: [_ok(notas, url: urlNotas)],
      });
      await sesion.consultar('2026', 'clave');
      expect(transporte.llamadas, hasLength(3));
      await sesion.consultar('2026', 'clave');
      expect(transporte.llamadas, hasLength(4));
      expect(transporte.llamadas.last.url.toString(), urlNotas);
    });

    test('si la sesión venció entra de nuevo', () async {
      final (sesion, transporte) = crearSesion({
        _base: [_ok('')],
        urlLogin: [_ok('')],
        urlNotas: [
          _ok(notas, url: urlNotas),
          _ok(_paginaLogin(''), url: urlNotas),
          _ok(notas, url: urlNotas),
        ],
      });
      await sesion.consultar('2026', 'clave');
      expect(await sesion.consultar('2026', 'clave'), notas);
      expect(
        transporte.llamadas.map((l) => l.metodo).where((m) => m == 'POST'),
        hasLength(2),
      );
    });

    test('otras credenciales no reutilizan la sesión', () async {
      final (sesion, transporte) = crearSesion({
        _base: [_ok('')],
        urlLogin: [_ok('')],
        urlNotas: [_ok(notas, url: urlNotas)],
      });
      await sesion.consultar('2026', 'clave');
      await sesion.consultar('9999', 'otra');
      expect(
        transporte.llamadas.where((l) => l.metodo == 'POST'),
        hasLength(2),
      );
    });

    test('un login rechazado no deja una sesión guardada', () async {
      final (sesion, transporte) = crearSesion({
        _base: [_ok('')],
        urlLogin: [_ok(_paginaLogin('passFail'))],
      });
      await expectLater(
        sesion.consultar('2026', 'mala'),
        throwsA(isA<CredencialesError>()),
      );
      await expectLater(
        sesion.consultar('2026', 'mala'),
        throwsA(isA<CredencialesError>()),
      );
      expect(
        transporte.llamadas.where((l) => l.metodo == 'POST'),
        hasLength(2),
      );
    });
  });
}
