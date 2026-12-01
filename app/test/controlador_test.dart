import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_core/notas_core.dart';
import 'package:notas_udec/almacen.dart';
import 'package:notas_udec/app.dart';
import 'package:notas_udec/controlador.dart';
import 'package:notas_udec/tema.dart';

class PortalFalso extends SesionPortal {
  @override
  Future<List<Comprobante>> comprobantes(
    String usuario,
    String password,
  ) async => [
    Comprobante(
      enlacePse: Uri.parse(
        'https://sma.unicartagena.edu.co:8443/Smaix20/vista/formPayZonaPagoPSE.jsp?uuid=prueba',
      ),
      numero: '9001',
      tipo: 'Matrícula',
      periodo: '2026-2',
      descripcion: 'Matrícula académica',
      valorOrdinario: '100000',
      fechaOrdinaria: '2026-08-01',
      valorExtraordinario: '110000',
      fechaExtraordinaria: '2026-08-08',
    ),
  ];

  @override
  Future<Uint8List> comprobante(
    String usuario,
    String password,
    String numero,
  ) async => Uint8List.fromList([37, 80, 68, 70, 45]);

  @override
  Future<List<MateriaPensum>> pensum(String usuario, String password) async => [
    const MateriaPensum(
      codigo: 'MAT202',
      nombre: 'Cálculo',
      modulo: 2,
      creditos: 3,
      estado: 'Cursada',
    ),
  ];

  @override
  Future<Uint8List> horario(
    String usuario,
    String password,
    String periodo,
  ) async => Uint8List.fromList([37, 80, 68, 70, 45]);

  @override
  Future<List<String>> periodosHistoricos(
    String usuario,
    String password,
  ) async => ['2025-2'];

  @override
  Future<List<NotaHistorica>> historico(
    String usuario,
    String password,
    String periodo,
  ) async => [
    const NotaHistorica(codigo: 'MAT101', materia: 'Álgebra', nota: '4.2'),
  ];
}

class AlmacenFalso implements Almacen {
  String? tema;
  bool recordar = true;
  String usuario = '';
  String password = '';
  bool fallaGuardar = false;

  @override
  Future<String?> leerTema() async => tema;
  @override
  Future<void> guardarTema(String valor) async => tema = valor;
  @override
  Future<bool> leerRecordar() async => recordar;
  @override
  Future<void> guardarRecordar(bool activo) async => recordar = activo;
  @override
  Future<String> leerUsuario() async => usuario;
  @override
  Future<String> leerPassword() async => password;
  @override
  Future<bool> guardarCredenciales(String u, String p) async {
    usuario = u;
    if (fallaGuardar) return false;
    password = p;
    return true;
  }

  @override
  Future<void> olvidarPassword() async => password = '';
  @override
  Future<void> olvidarCredenciales() async {
    usuario = '';
    password = '';
  }
}

final _html = File('../core/test/fixtures/notas_ejemplo.html')
    .readAsStringSync();

void main() {
  late AlmacenFalso almacen;

  setUp(() => almacen = AlmacenFalso());

  Controlador crear(Consultar consultar) => Controlador(
    almacen: almacen,
    consultar: consultar,
    portal: PortalFalso(),
    analizar: (html) async => parsearNotas(html),
    ahora: () => DateTime(2026, 11, 4, 9, 5),
  );

  Future<String> correcta(String _, String _) async => _html;

  group('sesión', () {
    test(
      'un acceso correcto abre las notas y guarda las credenciales',
      () async {
        final c = crear(correcta);
        await c.iniciarSesion(' 2026 ', 'secreta');
        expect(c.pantalla, Pantalla.notas);
        expect(c.resultado!.asignaturas, hasLength(3));
        expect(almacen.usuario, '2026');
        expect(almacen.password, 'secreta');
        expect(c.hayPasswordGuardada, isTrue);
      },
    );

    test('con recordar desmarcado no guarda nada', () async {
      final c = crear(correcta);
      await c.cambiarRecordar(false);
      await c.iniciarSesion('2026', 'secreta');
      expect(c.pantalla, Pantalla.notas);
      expect(almacen.usuario, '');
      expect(almacen.password, '');
    });

    test('avisa si no pudo guardar la contraseña', () async {
      almacen.fallaGuardar = true;
      final c = crear(correcta);
      await c.iniciarSesion('2026', 'secreta');
      expect(c.pantalla, Pantalla.notas);
      expect(c.avisoNotas!.texto, contains('NO SE PUDO GUARDAR'));
      expect(c.hayPasswordGuardada, isFalse);
    });

    test('exige código y contraseña', () async {
      var llamadas = 0;
      final c = crear((_, _) async {
        llamadas++;
        return _html;
      });
      await c.iniciarSesion('', 'x');
      await c.iniciarSesion('2026', '');
      expect(llamadas, 0);
      expect(c.avisoLogin!.tipo, TipoAviso.error);
    });

    test('al abrir entra solo con lo guardado', () async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final recibidas = <String>[];
      final c = crear((u, p) async {
        recibidas.add('$u:$p');
        return _html;
      });
      await c.iniciar();
      expect(recibidas, ['2026:guardada']);
      expect(c.pantalla, Pantalla.notas);
    });

    test('al abrir sin contraseña guardada no consulta', () async {
      almacen.usuario = '2026';
      var llamadas = 0;
      final c = crear((_, _) async {
        llamadas++;
        return _html;
      });
      await c.iniciar();
      expect(llamadas, 0);
      expect(c.usuarioInicial, '2026');
      expect(c.pantalla, Pantalla.login);
    });

    test('campo vacío usa la contraseña guardada', () async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada'
        ..recordar = true;
      final recibidas = <String>[];
      final c = crear((_, p) async {
        recibidas.add(p);
        throw const ErrorRed('sin red');
      });
      await c.iniciar();
      await c.iniciarSesion('2026', '');
      expect(recibidas, ['guardada', 'guardada']);
    });

    test('la contraseña guardada no se usa con otro código', () async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final recibidas = <String>[];
      final c = crear((_, p) async {
        recibidas.add(p);
        throw const ErrorRed('sin red');
      });
      await c.iniciar();
      recibidas.clear();
      await c.iniciarSesion('9999', '');
      expect(recibidas, isEmpty);
      expect(c.avisoLogin!.tipo, TipoAviso.error);
    });

    test('salir limpia la memoria pero conserva lo guardado', () async {
      final c = crear(correcta);
      await c.iniciarSesion('2026', 'secreta');
      c.cerrarSesion();
      expect(c.pantalla, Pantalla.login);
      expect(c.resultado, isNull);
      expect(almacen.password, 'secreta');
    });

    test('desmarcar recordar borra lo guardado', () async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final c = crear((_, _) async => throw const ErrorRed('sin red'));
      await c.iniciar();
      await c.cambiarRecordar(false);
      expect(almacen.usuario, '');
      expect(almacen.password, '');
      expect(almacen.recordar, isFalse);
      expect(c.hayPasswordGuardada, isFalse);
    });
  });

  group('errores', () {
    test('clave rechazada: muestra el motivo y borra la guardada', () async {
      almacen
        ..usuario = '2026'
        ..password = 'vieja';
      final c = crear(
        (_, _) async =>
            throw const CredencialesError('La contraseña es incorrecta.'),
      );
      await c.iniciar();
      expect(c.avisoLogin!.texto, 'LA CONTRASEÑA ES INCORRECTA.');
      expect(almacen.password, '');
      expect(c.hayPasswordGuardada, isFalse);
      expect(c.pantalla, Pantalla.login);
      expect(c.cargando, isFalse);
    });

    test(
      'error de red: conserva la guardada y sin detalles técnicos',
      () async {
        almacen
          ..usuario = '2026'
          ..password = 'buena';
        final c = crear(
          (_, _) async => throw const ErrorRed('HandshakeException --timeout'),
        );
        await c.iniciar();
        expect(almacen.password, 'buena');
        expect(c.avisoLogin!.texto, contains('CONEXIÓN'));
        expect(c.avisoLogin!.texto, isNot(contains('HANDSHAKE')));
        expect(c.avisoLogin!.texto, isNot(contains('--')));
      },
    );

    test('un HTML inesperado no deja la app cargando', () async {
      final c = crear((_, _) async => '<html>otra</html>');
      await c.iniciarSesion('2026', 'x');
      expect(c.cargando, isFalse);
      expect(c.avisoLogin!.texto, contains('PÁGINA DISTINTA'));
    });
  });

  group('actualizar y salir', () {
    test('actualizar confirma la hora y bloquea mientras consulta', () async {
      final c = crear(correcta);
      await c.iniciarSesion('2026', 'secreta');
      final futura = c.actualizar();
      expect(c.cargando, isTrue);
      await futura;
      expect(c.cargando, isFalse);
      expect(c.avisoNotas!.texto, 'ACTUALIZADO A LAS 09:05');
    });

    test('una respuesta tardía tras salir se ignora', () async {
      final puerta = Completer<String>();
      final respuestas = [Future.value(_html), puerta.future];
      final c = crear((_, _) => respuestas.removeAt(0));
      await c.iniciarSesion('2026', 'secreta');

      final enVuelo = c.actualizar();
      c.cerrarSesion();
      expect(c.cargando, isFalse);
      puerta.complete(_html);
      await enVuelo;

      expect(c.pantalla, Pantalla.login);
      expect(c.resultado, isNull);
    });

    test('un fallo tardío tras salir no ensucia el login', () async {
      final puerta = Completer<String>();
      final respuestas = [Future.value(_html), puerta.future];
      final c = crear((_, _) => respuestas.removeAt(0));
      await c.iniciarSesion('2026', 'secreta');

      final enVuelo = c.actualizar();
      c.cerrarSesion();
      puerta.completeError(const CredencialesError('vieja'));
      await enVuelo;

      expect(c.avisoLogin, isNull);
      expect(almacen.password, 'secreta');
    });
  });

  group('tema', () {
    test('cambia y se guarda', () async {
      final c = crear(correcta);
      expect(c.modo, ModoTema.oscuro);
      await c.cambiarTema(Apariencia.claro);
      expect(c.modo, ModoTema.claro);
      expect(almacen.tema, 'claro');
    });

    test('se restaura; un valor inválido usa el inicial', () async {
      almacen.tema = 'claro';
      final c = crear(correcta);
      await c.iniciar();
      expect(c.modo, ModoTema.claro);
      expect(ModoTema.desdeNombre('rosa'), ModoTema.oscuro);
    });

    test('el texto cumple el contraste WCAG AA', () {
      for (final modo in ModoTema.values) {
        final p = modo.paleta;
        final pares = [
          (p.texto, p.fondo),
          (p.texto, p.superficie),
          (p.texto, p.superficie2),
          (p.tenue, p.fondo),
          (p.tenue, p.superficie),
          (p.tenue, p.superficie2),
          (p.fondo, p.texto),
          (p.sobreAcento, p.acento),
          (p.sobreError, p.error),
          (p.error, p.fondo),
          (p.error, p.superficie),
        ];
        for (final (a, b) in pares) {
          final (claro, oscuro) = a.computeLuminance() > b.computeLuminance()
              ? (a, b)
              : (b, a);
          final contraste =
              (claro.computeLuminance() + 0.05) /
              (oscuro.computeLuminance() + 0.05);
          expect(contraste, greaterThanOrEqualTo(4.5), reason: '$modo $a $b');
        }
      }
    });
  });

  group('interfaz', () {
    Future<Controlador> montar(WidgetTester tester, Consultar consultar) async {
      final c = crear(consultar);
      await tester.pumpWidget(NotasApp(controlador: c));
      await tester.pump();
      return c;
    }

    testWidgets('flujo completo: entra, ve las notas, cambia tema y sale', (
      tester,
    ) async {
      await montar(tester, correcta);
      expect(find.text('NOTAS\nUDEC'), findsOneWidget);

      await tester.enterText(find.byType(EditableText).at(0), '2026');
      await tester.enterText(find.byType(EditableText).at(1), 'secreta');
      await tester.tap(find.text('CONSULTAR NOTAS'));
      await tester.pumpAndSettle();

      expect(find.text('ANA MARÍA PÉREZ GÓMEZ'), findsOneWidget);
      expect(find.text('SEGURIDAD DE SOFTWARE'), findsOneWidget);
      expect(find.text('0,66'), findsWidgets);

      expect(find.text('Claro'), findsNothing);
      expect(find.text('Cerrar sesión'), findsNothing);
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claro'));
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('NOTAS\nUDEC'), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .controller
            .text,
        '',
      );
      expect(find.text('GUARDADA EN ESTE TELÉFONO'), findsOneWidget);
    });

    testWidgets('la contraseña guardada nunca aparece en el campo', (
      tester,
    ) async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final c = crear((_, _) async => throw const ErrorRed('sin red'));
      await tester.pumpWidget(NotasApp(controlador: c));
      await c.iniciar();
      await tester.pumpAndSettle();

      await tester.tap(find.text('MOSTRAR LO QUE ESCRIBO'));
      await tester.pump();
      final campo = tester.widget<EditableText>(
        find.byType(EditableText).at(1),
      );
      expect(campo.controller.text, '');
      expect(campo.obscureText, isFalse);
      expect(find.text('guardada'), findsNothing);
    });

    testWidgets('los campos no alimentan las sugerencias del teclado', (
      tester,
    ) async {
      await montar(tester, correcta);
      for (final indice in [0, 1]) {
        final campo = tester.widget<EditableText>(
          find.byType(EditableText).at(indice),
        );
        expect(campo.autocorrect, isFalse);
        expect(campo.enableSuggestions, isFalse);
      }
    });

    testWidgets('el aviso de actualizado desaparece a los 3 segundos', (
      tester,
    ) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      await c.actualizar();
      await tester.pump();
      expect(find.text('ACTUALIZADO A LAS 09:05'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2900));
      expect(find.text('ACTUALIZADO A LAS 09:05'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('ACTUALIZADO A LAS 09:05'), findsNothing);
      expect(c.avisoNotas, isNull);
    });

    testWidgets('actualizar de nuevo no borra antes de tiempo el aviso nuevo', (
      tester,
    ) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      await c.actualizar();
      await tester.pump(const Duration(seconds: 2));
      await c.actualizar();
      await tester.pump(const Duration(seconds: 2));
      expect(c.avisoNotas, isNotNull);
      await tester.pump(const Duration(seconds: 2));
      expect(c.avisoNotas, isNull);
    });

    testWidgets('un error no desaparece solo', (tester) async {
      var fallar = false;
      final c = await montar(tester, (_, _) async {
        if (fallar) throw const ErrorRed('sin red');
        return _html;
      });
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      fallar = true;
      await c.actualizar();
      await tester.pump(const Duration(seconds: 10));
      expect(c.avisoNotas?.tipo, TipoAviso.error);
    });

    testWidgets('el mensaje informativo ya no está en el login', (
      tester,
    ) async {
      await montar(tester, correcta);
      expect(find.textContaining('queda cifrada'), findsNothing);
      expect(find.textContaining('desbloquear'), findsNothing);
    });

    testWidgets('los campos declaran el autorrelleno', (tester) async {
      await montar(tester, correcta);
      EditableText campo(int i) =>
          tester.widget<EditableText>(find.byType(EditableText).at(i));
      expect(campo(0).autofillHints, [AutofillHints.username]);
      expect(campo(1).autofillHints, [AutofillHints.password]);
    });

    bool pidioGuardar(WidgetTester tester) => tester.testTextInput.log.any(
      (llamada) =>
          llamada.method == 'TextInput.finishAutofillContext' &&
          llamada.arguments == true,
    );

    testWidgets('un acceso correcto ofrece guardar en el gestor', (
      tester,
    ) async {
      await montar(tester, correcta);
      await tester.enterText(find.byType(EditableText).at(0), '2026');
      await tester.enterText(find.byType(EditableText).at(1), 'secreta');
      await tester.tap(find.text('CONSULTAR NOTAS'));
      await tester.pumpAndSettle();
      expect(pidioGuardar(tester), isTrue);
    });

    testWidgets('una clave rechazada no ofrece guardar', (tester) async {
      await montar(
        tester,
        (_, _) async => throw const CredencialesError('Incorrecta.'),
      );
      await tester.enterText(find.byType(EditableText).at(0), '2026');
      await tester.enterText(find.byType(EditableText).at(1), 'mala');
      await tester.tap(find.text('CONSULTAR NOTAS'));
      await tester.pumpAndSettle();
      expect(pidioGuardar(tester), isFalse);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .controller
            .text,
        'mala',
      );
    });

    testWidgets('entrar con lo guardado no ofrece guardar', (tester) async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final c = crear(correcta);
      await c.cargar();
      await tester.pumpWidget(NotasApp(controlador: c));
      await c.entrarConGuardadas();
      await tester.pumpAndSettle();
      expect(c.pantalla, Pantalla.notas);
      expect(pidioGuardar(tester), isFalse);
    });

    testWidgets('al enviar, la contraseña conserva el foco', (tester) async {
      final puerta = Completer<String>();
      await montar(tester, (_, _) => puerta.future);
      await tester.enterText(find.byType(EditableText).at(0), '2026');
      await tester.enterText(find.byType(EditableText).at(1), 'secreta');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      final campo = tester.widget<EditableText>(
        find.byType(EditableText).at(1),
      );
      expect(campo.focusNode.hasFocus, isTrue);
      expect(find.text('CONSULTANDO...'), findsOneWidget);
      puerta.complete(_html);
      await tester.pumpAndSettle();
    });

    testWidgets('al entrar solo no muestra el formulario', (tester) async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final puerta = Completer<String>();
      final c = crear((_, _) => puerta.future);
      await c.cargar();
      await tester.pumpWidget(NotasApp(controlador: c));
      expect(find.text('ENTRANDO...'), findsOneWidget);
      expect(find.text('NOTAS\nUDEC'), findsNothing);

      unawaited(c.entrarConGuardadas());
      await tester.pump();
      expect(find.text('ENTRANDO...'), findsOneWidget);

      puerta.complete(_html);
      await tester.pumpAndSettle();
      expect(c.pantalla, Pantalla.notas);
      expect(find.text('SEGURIDAD DE SOFTWARE'), findsOneWidget);
    });

    testWidgets('si entrar solo falla, aparece el formulario con el error', (
      tester,
    ) async {
      almacen
        ..usuario = '2026'
        ..password = 'guardada';
      final c = crear((_, _) async => throw const ErrorRed('sin red'));
      await c.cargar();
      await tester.pumpWidget(NotasApp(controlador: c));
      await c.entrarConGuardadas();
      await tester.pumpAndSettle();
      expect(find.text('ENTRANDO...'), findsNothing);
      expect(find.text('NOTAS\nUDEC'), findsOneWidget);
      expect(find.textContaining('CONEXIÓN'), findsOneWidget);
      expect(find.text('GUARDADA EN ESTE TELÉFONO'), findsOneWidget);
    });

    testWidgets('el botón atrás en las notas no vuelve al login', (
      tester,
    ) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(c.pantalla, Pantalla.notas);
      expect(c.resultado, isNotNull);
    });

    testWidgets('las tarjetas muestran notas sin etiquetas de estado', (
      tester,
    ) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();

      expect(find.text('DEF'), findsWidgets);
      expect(find.text('APROBADA'), findsNothing);
      expect(find.text('APROBADAS'), findsNothing);
      expect(find.text('EN RIESGO'), findsNothing);
      expect(find.text('SIN DEFINIR'), findsNothing);
    });

    testWidgets('actualizar reemplaza las materias al cambiar de periodo', (
      tester,
    ) async {
      final nuevoPeriodo = _html
          .replaceAll('2026 - 2', '2027 - 1')
          .replaceAll('value="2026"', 'value="2027"')
          .replaceAll('value="2"', 'value="1"')
          .replaceAll('AL17703', 'PR301')
          .replaceAll('AL17704', 'PR302')
          .replaceAll('FC17701', 'PR303')
          .replaceAll('SEGURIDAD DE SOFTWARE', 'PROYECTO INTEGRADOR');
      var respuesta = _html;
      Future<String> consultar(String _, String _) async => respuesta;
      final c = await montar(tester, consultar);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      expect(find.text('PERIODO 2026-2'), findsOneWidget);
      expect(find.text('SEGURIDAD DE SOFTWARE'), findsOneWidget);

      respuesta = nuevoPeriodo;
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(find.text('PERIODO 2027-1'), findsOneWidget);
      expect(find.text('PROYECTO INTEGRADOR'), findsOneWidget);
      expect(find.text('SEGURIDAD DE SOFTWARE'), findsNothing);
      expect(c.resultado!.asignaturas.map((materia) => materia.codigo), [
        'PR301',
        'PR302',
        'PR303',
      ]);
      expect(c.resultado!.asignaturas.last.p2, isNull);

      c.cerrarSesion();
      final nuevaSesion = crear(consultar);
      addTearDown(nuevaSesion.dispose);
      await nuevaSesion.iniciar();
      expect(nuevaSesion.resultado!.periodo.texto, '2027-1');
      expect(nuevaSesion.resultado!.asignaturas, hasLength(3));
    });

    testWidgets('el engranaje aplica y guarda el estilo de la app', (
      tester,
    ) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();

      expect(find.text('ACTUALIZAR'), findsNothing);
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minimalista'));
      await tester.pumpAndSettle();

      expect(c.modo, ModoTema.minimalOscuro);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme,
        temaDe(ModoTema.minimalOscuro),
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Nota para aprobar'), findsWidgets);
      expect(find.text('DEF'), findsWidgets);
      expect(find.text('HAB'), findsNothing);
      expect(find.text('FINAL'), findsNothing);

      final nuevaSesion = crear(correcta);
      addTearDown(nuevaSesion.dispose);
      await nuevaSesion.cargar();
      expect(nuevaSesion.modo, ModoTema.minimalOscuro);

      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Brutalista'));
      await tester.pumpAndSettle();
      expect(c.modo, ModoTema.oscuro);
      expect(almacen.tema, 'oscuro');
    });

    testWidgets('adaptativo sigue el sistema y conserva el estilo', (
      tester,
    ) async {
      final plataforma = tester.binding.platformDispatcher;
      plataforma.platformBrightnessTestValue = Brightness.light;
      addTearDown(plataforma.clearPlatformBrightnessTestValue);
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adaptativo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minimalista'));
      await tester.pumpAndSettle();

      ThemeData? temaVisible() =>
          tester.widget<MaterialApp>(find.byType(MaterialApp)).theme;
      expect(temaVisible(), temaDe(ModoTema.minimalClaro));
      plataforma.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(temaVisible(), temaDe(ModoTema.minimalOscuro));
      expect(almacen.tema, 'minimalAdaptativo');

      final nuevaSesion = crear(correcta);
      addTearDown(nuevaSesion.dispose);
      await nuevaSesion.cargar();
      expect(nuevaSesion.modo, ModoTema.minimalAdaptativo);
    });

    testWidgets('consulta horario, histórico, pénsum y comprobantes', (
      tester,
    ) async {
      const canal = MethodChannel('org.scriptnotas.notas_udec/portal');
      final mensajero = tester.binding.defaultBinaryMessenger;
      final llamadas = <MethodCall>[];
      final pagina = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAABQAAAAeCAIAAACjcKk8AAAAIklEQVR4nGP8//cDA7mAiWydo5pHNY9qHtU8qnlU8xDQDAC8FAMolxSkVAAAAABJRU5ErkJggg==',
      );
      mensajero.setMockMethodCallHandler(canal, (llamada) async {
        llamadas.add(llamada);
        return switch (llamada.method) {
          'renderizarPdf' => [pagina],
          'guardarPdf' => true,
          _ => null,
        };
      });
      addTearDown(() => mensajero.setMockMethodCallHandler(canal, null));
      final c = await montar(tester, correcta);
      expect(find.byType(NavigationBar), findsNothing);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Horario'));
      await tester.pumpAndSettle();
      expect(find.text('Horario de clases'), findsWidgets);
      expect(llamadas.single.method, 'renderizarPdf');
      expect(find.textContaining('dos dedos en horizontal'), findsOneWidget);
      final visor = find.byType(InteractiveViewer);
      final imagen = tester.widget<Image>(find.byType(Image).last);
      await tester.runAsync(
        () => precacheImage(imagen.image, tester.element(visor)),
      );
      await tester.pumpAndSettle();
      final punto = tester.getTopLeft(visor) + const Offset(75, 75);
      final transformacion = tester
          .widget<InteractiveViewer>(visor)
          .transformationController!;
      for (final escala in [2.5, 1.0]) {
        await tester.tapAt(punto);
        await tester.pump(const Duration(milliseconds: 70));
        await tester.tapAt(punto);
        await tester.pumpAndSettle();
        expect(transformacion.value.getMaxScaleOnAxis(), escala);
      }
      await tester.tap(find.text('Descargar PDF original'));
      await tester.pumpAndSettle();
      expect(llamadas.last.method, 'guardarPdf');
      expect((llamadas.last.arguments as Map)['bytes'], [37, 80, 68, 70, 45]);

      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      expect(find.text('Histórico de notas'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2025-2').last);
      await tester.pumpAndSettle();
      expect(find.text('Álgebra'), findsOneWidget);

      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsWidgets);

      await tester.ensureVisible(find.text('Ver pénsum'));
      await tester.tap(find.text('Ver pénsum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semestre 2'));
      await tester.pumpAndSettle();
      expect(find.text('Cálculo'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Trámites'), findsNothing);
      await tester.tap(find.text('Recibos'));
      await tester.pumpAndSettle();
      expect(find.text('Comprobantes generados'), findsOneWidget);
      expect(find.text('Matrícula académica'), findsOneWidget);
      await tester.ensureVisible(find.text('Descargar comprobante'));
      await tester.tap(find.text('Descargar comprobante'));
      await tester.pumpAndSettle();
      expect(llamadas.last.method, 'guardarPdf');
      expect(
        (llamadas.last.arguments as Map)['nombre'],
        'Comprobante-9001.pdf',
      );
      expect((llamadas.last.arguments as Map)['bytes'], [37, 80, 68, 70, 45]);
      await tester.ensureVisible(find.text('Pagar por PSE (navegador)'));
      final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(
        (barra.destinations.last as NavigationDestination).label,
        'Perfil',
      );
      await tester.tap(find.text('Pagar por PSE (navegador)'));
      await tester.pumpAndSettle();
      expect(llamadas.last.method, 'abrirPse');
      await tester.tap(find.text('Ver PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Comprobante 9001'), findsOneWidget);
      expect(llamadas.last.method, 'renderizarPdf');
      await tester.tap(find.text('Descargar PDF original'));
      await tester.pumpAndSettle();
      expect(llamadas.last.method, 'guardarPdf');
      expect(
        (llamadas.last.arguments as Map)['nombre'],
        'Comprobante-9001.pdf',
      );
      expect((llamadas.last.arguments as Map)['bytes'], [37, 80, 68, 70, 45]);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Notas'));
      await tester.pumpAndSettle();
      expect(find.text('SEGURIDAD DE SOFTWARE'), findsOneWidget);
    });

    testWidgets('deslizar hacia abajo actualiza las notas', (tester) async {
      var llamadas = 0;
      final c = await montar(tester, (_, _) async {
        llamadas++;
        return _html;
      });
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      expect(llamadas, 1);

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(llamadas, 2);

      // Deja vencer el aviso "actualizado a las..." para no dejar temporizadores.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
    });

    testWidgets('en una pantalla pequeña no hay desbordes', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('ya no existe el botón de copiar', (tester) async {
      final c = await montar(tester, correcta);
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      expect(find.text('COPIAR JSON'), findsNothing);
    });

    testWidgets('sin asignaturas muestra el aviso', (tester) async {
      final c = await montar(tester, (_, _) async => '<div id="panel"></div>');
      await c.iniciarSesion('2026', 'secreta');
      await tester.pumpAndSettle();
      expect(find.textContaining('No hay asignaturas'), findsOneWidget);
    });
  });
}
