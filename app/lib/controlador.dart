import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:notas_core/notas_core.dart';

import 'almacen.dart';
import 'tema.dart';

/// Consulta el portal y devuelve el HTML de notas.
typedef Consultar = Future<String> Function(String usuario, String password);

/// Convierte el HTML en notas.
typedef Analizar = Future<ResultadoNotas> Function(String html);

/// Analiza en otro isolate para no congelar la interfaz con páginas grandes.
Future<ResultadoNotas> analizarEnSegundoPlano(String html) =>
    Isolate.run(() => parsearNotas(html));

const duracionAvisoActualizado = Duration(seconds: 3);

enum Pantalla { login, notas }

enum TipoAviso { tenue, error, acento }

class Aviso {
  const Aviso(this.texto, this.tipo);

  final String texto;
  final TipoAviso tipo;
}

/// Estado de la app, independiente de los widgets.
class Controlador extends ChangeNotifier {
  factory Controlador({
    required Almacen almacen,
    Consultar? consultar,
    Analizar analizar = analizarEnSegundoPlano,
    DateTime Function() ahora = DateTime.now,
    SesionPortal? portal,
  }) {
    final sesion = portal ?? SesionPortal();
    return Controlador._(
      almacen: almacen,
      consultar: consultar ?? sesion.consultar,
      analizar: analizar,
      ahora: ahora,
      portal: sesion,
    );
  }

  Controlador._({
    required this._almacen,
    required this._consultar,
    required this._analizar,
    required this._ahora,
    required this._portal,
  });

  final Almacen _almacen;
  final Consultar _consultar;
  final Analizar _analizar;
  final DateTime Function() _ahora;
  final SesionPortal _portal;

  /// Separado del resto del estado: solo cambiar el tema reconstruye la app.
  final ValueNotifier<ModoTema> modoActual = ValueNotifier(ModoTema.oscuro);

  Pantalla pantalla = Pantalla.login;
  bool cargando = false;
  bool entrandoSolo = false;
  bool recordar = true;
  bool hayPasswordGuardada = false;
  String usuarioInicial = '';
  ResultadoNotas? resultado;
  Aviso? avisoLogin;
  Aviso? avisoNotas;

  String _usuario = '';
  String _password = '';
  String _usuarioGuardado = '';
  String _passwordGuardada = '';
  int _consultaVigente = 0;
  Timer? _temporizadorAviso;

  ModoTema get modo => modoActual.value;

  Future<List<String>> periodosHistoricos() =>
      _portal.periodosHistoricos(_usuario, _password);

  Future<List<NotaHistorica>> historico(String periodo) =>
      _portal.historico(_usuario, _password, periodo);

  Future<Uint8List> horario(String periodo) =>
      _portal.horario(_usuario, _password, periodo);

  Future<List<Comprobante>> comprobantes() =>
      _portal.comprobantes(_usuario, _password);

  Future<Uint8List> comprobante(String numero) =>
      _portal.comprobante(_usuario, _password, numero);

  Future<List<MateriaPensum>> pensum() => _portal.pensum(_usuario, _password);

  /// Lee lo guardado. Se hace antes del primer cuadro para no mostrar un
  /// formulario vacío ni el tema equivocado.
  Future<void> cargar() async {
    final (tema, activo, usuario, password) = await (
      _almacen.leerTema(),
      _almacen.leerRecordar(),
      _almacen.leerUsuario(),
      _almacen.leerPassword(),
    ).wait;
    modoActual.value = ModoTema.desdeNombre(tema);
    recordar = activo;
    _usuarioGuardado = usuario;
    _passwordGuardada = password;
    usuarioInicial = usuario;
    hayPasswordGuardada = password.isNotEmpty;
    entrandoSolo = usuario.isNotEmpty && hayPasswordGuardada;
    notifyListeners();
  }

  /// Entra sin pedir nada si hay credenciales guardadas.
  Future<void> entrarConGuardadas() async {
    if (!entrandoSolo) return;
    await iniciarSesion(_usuarioGuardado, '');
    entrandoSolo = false;
    notifyListeners();
  }

  Future<void> iniciar() async {
    await cargar();
    await entrarConGuardadas();
  }

  Future<void> cambiarTema(Apariencia apariencia) =>
      _guardarTema(modo.conApariencia(apariencia));

  Future<void> cambiarEstilo(bool minimalista) =>
      _guardarTema(modo.conEstilo(minimalista));

  Future<void> _guardarTema(ModoTema nuevo) async {
    if (modo == nuevo) return;
    modoActual.value = nuevo;
    notifyListeners();
    await _almacen.guardarTema(nuevo.name);
  }

  /// Desmarcar la casilla borra de inmediato lo que esté guardado.
  Future<void> cambiarRecordar(bool activo) async {
    recordar = activo;
    if (!activo) {
      _usuarioGuardado = '';
      _passwordGuardada = '';
      hayPasswordGuardada = false;
    }
    notifyListeners();
    await _almacen.guardarRecordar(activo);
    if (!activo) await _almacen.olvidarCredenciales();
  }

  Future<void> iniciarSesion(String usuario, String password) async {
    if (cargando) return;

    final codigo = usuario.trim();
    // La contraseña guardada solo vale para el código con el que se guardó.
    final clave = password.isEmpty && codigo == _usuarioGuardado
        ? _passwordGuardada
        : password;

    if (codigo.isEmpty || clave.isEmpty) {
      avisoLogin = const Aviso(
        'ESCRIBE TU CÓDIGO Y TU CONTRASEÑA.',
        TipoAviso.error,
      );
      notifyListeners();
      return;
    }

    _usuario = codigo;
    _password = clave;
    avisoLogin = const Aviso('CONECTANDO CON EL PORTAL...', TipoAviso.tenue);
    await _lanzarConsulta();
  }

  Future<void> actualizar() async {
    if (cargando) return;
    _temporizadorAviso?.cancel();
    avisoNotas = const Aviso('ACTUALIZANDO NOTAS...', TipoAviso.tenue);
    await _lanzarConsulta();
  }

  void cerrarSesion() {
    // Invalida la consulta en curso: si responde después, se ignora y no vuelve
    // a mostrar las notas tras salir.
    _consultaVigente++;
    _portal.cerrar();
    _temporizadorAviso?.cancel();
    cargando = false;
    _password = '';
    resultado = null;
    avisoLogin = null;
    avisoNotas = null;
    pantalla = Pantalla.login;
    notifyListeners();
  }

  Future<void> _lanzarConsulta() async {
    final consulta = ++_consultaVigente;
    final usuario = _usuario;
    final password = _password;
    cargando = true;
    notifyListeners();

    try {
      final html = await _consultar(usuario, password);
      final notas = await _analizar(html);
      if (consulta == _consultaVigente) {
        await _exito(consulta, consolidarParaApp(notas));
      }
    } on CredencialesError catch (error) {
      if (consulta == _consultaVigente) await _rechazada(error);
    } catch (error) {
      if (consulta == _consultaVigente) _fallo(mensajeError(error));
    }
  }

  Future<void> _exito(int consulta, ResultadoNotas notas) async {
    final eraActualizacion = pantalla == Pantalla.notas;
    final guardada = await _recordarCredenciales();
    if (consulta != _consultaVigente) return;

    resultado = notas;
    cargando = false;
    avisoLogin = null;
    pantalla = Pantalla.notas;
    if (!guardada) {
      avisoNotas = const Aviso(
        'NO SE PUDO GUARDAR LA CONTRASEÑA EN ESTE EQUIPO.',
        TipoAviso.error,
      );
    } else if (eraActualizacion) {
      final hora = _ahora();
      final texto =
          '${hora.hour.toString().padLeft(2, '0')}:'
          '${hora.minute.toString().padLeft(2, '0')}';
      avisoNotas = Aviso('ACTUALIZADO A LAS $texto', TipoAviso.acento);
      _temporizadorAviso = Timer(duracionAvisoActualizado, () {
        avisoNotas = null;
        notifyListeners();
      });
    } else {
      avisoNotas = null;
    }
    notifyListeners();
  }

  /// Se guardan solo tras un acceso correcto. `false` si no se pudo.
  Future<bool> _recordarCredenciales() async {
    if (!recordar) return true;
    if (_usuario == _usuarioGuardado && _password == _passwordGuardada) {
      return true;
    }
    final usuario = _usuario;
    final password = _password;
    final guardada = await _almacen.guardarCredenciales(usuario, password);
    _usuarioGuardado = usuario;
    if (guardada) {
      _passwordGuardada = password;
      hayPasswordGuardada = true;
    }
    return guardada;
  }

  Future<void> _rechazada(CredencialesError error) async {
    // Si la clave cambió, reintentarla sola podría bloquear la cuenta.
    _passwordGuardada = '';
    hayPasswordGuardada = false;
    _fallo(mensajeError(error));
    await _almacen.olvidarPassword();
  }

  void _fallo(String mensaje) {
    cargando = false;
    final aviso = Aviso(mensaje.toUpperCase(), TipoAviso.error);
    avisoLogin = aviso;
    if (pantalla == Pantalla.notas) avisoNotas = aviso;
    notifyListeners();
  }

  @override
  void dispose() {
    _portal.cerrar();
    _temporizadorAviso?.cancel();
    modoActual.dispose();
    super.dispose();
  }
}
