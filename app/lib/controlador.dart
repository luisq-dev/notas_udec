import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:notas_core/notas_core.dart';

import 'almacen.dart';
import 'avisos_academicos.dart';
import 'tema.dart';

/// Consulta el portal y devuelve el HTML de notas.
typedef Consultar = Future<String> Function(String usuario, String password);

/// Convierte el HTML en notas.
typedef Analizar = Future<ResultadoNotas> Function(String html);

/// Analiza en otro isolate para no congelar la interfaz con páginas grandes.
Future<ResultadoNotas> analizarEnSegundoPlano(String html) =>
    Isolate.run(() => parsearNotas(html));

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
    SesionPortal? portal,
    AvisosAcademicos? avisos,
  }) {
    final sesion = portal ?? SesionPortal();
    return Controlador._(
      almacen: almacen,
      consultar: consultar ?? sesion.consultar,
      analizar: analizar,
      portal: sesion,
      avisosAcademicos: avisos ?? AvisosAcademicos(),
      notificarTelefono: avisos != null,
    );
  }

  Controlador._({
    required this._almacen,
    required this._consultar,
    required this._analizar,
    required this._portal,
    required this.avisosAcademicos,
    required this._notificarTelefono,
  });

  final Almacen _almacen;
  final Consultar _consultar;
  final Analizar _analizar;
  final SesionPortal _portal;
  final AvisosAcademicos avisosAcademicos;
  final bool _notificarTelefono;

  /// Separado del resto del estado: solo cambiar el tema reconstruye la app.
  final ValueNotifier<ModoTema> modoActual = ValueNotifier(
    ModoTema.academicoClaro,
  );

  Pantalla pantalla = Pantalla.login;
  bool cargando = false;
  bool entrandoSolo = false;
  bool recordar = true;
  bool mostrarProgreso = false;
  bool hayPasswordGuardada = false;
  String usuarioInicial = '';
  ResultadoNotas? resultado;
  Uint8List? fotoPerfil;
  Aviso? avisoLogin;
  Aviso? avisoNotas;

  String _usuario = '';
  String _password = '';
  String _usuarioGuardado = '';
  String _passwordGuardada = '';
  int _consultaVigente = 0;

  ModoTema get modo => modoActual.value;

  final _periodos = _CacheConsulta<int, List<String>>();
  final _historico = _CacheConsulta<String, List<NotaHistorica>>(limite: 8);
  final _horario = _CacheConsulta<String, Uint8List>(limite: 2);
  final _comprobantes = _CacheConsulta<int, List<Comprobante>>();
  final _pdfComprobante = _CacheConsulta<String, Uint8List>(limite: 3);
  final _pensum = _CacheConsulta<int, List<MateriaPensum>>();

  Future<List<String>> periodosHistoricos({bool actualizar = false}) =>
      _periodos.obtener(
        0,
        () => _portal.periodosHistoricos(_usuario, _password),
        actualizar: actualizar,
      );

  Future<List<NotaHistorica>> historico(
    String periodo, {
    bool actualizar = false,
  }) => _historico.obtener(
    periodo,
    () => _portal.historico(_usuario, _password, periodo),
    actualizar: actualizar,
  );

  Future<Uint8List> horario(String periodo, {bool actualizar = false}) =>
      _horario.obtener(
        periodo,
        () => _portal.horario(_usuario, _password, periodo),
        actualizar: actualizar,
      );

  Future<List<Comprobante>> comprobantes({bool actualizar = false}) {
    if (actualizar) _pdfComprobante.limpiar();
    return _comprobantes.obtener(0, () async {
      final sesion = _sesionAcademica;
      final datos = await _portal.comprobantes(_usuario, _password);
      final periodo = resultado?.periodo;
      if (sesion == _sesionAcademica && periodo != null) {
        await _publicarAvisos(avisosAcademicos.recibos(datos, periodo), sesion);
      }
      return datos;
    }, actualizar: actualizar);
  }

  Future<Uint8List> comprobante(String numero) => _pdfComprobante.obtener(
    numero,
    () => _portal.comprobante(_usuario, _password, numero),
    actualizar: false,
  );

  Future<List<MateriaPensum>> pensum({bool actualizar = false}) =>
      _pensum.obtener(
        0,
        () => _portal.pensum(_usuario, _password),
        actualizar: actualizar,
      );

  void _prepararConsultas(Periodo periodo, int consultaSesion) {
    void iniciar<T>(Future<T> datos) {
      unawaited(datos.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    }

    final anio = periodo.anio;
    final numero = periodo.numero;
    final actual = anio == null || numero == null ? null : '$anio-$numero';
    iniciar(comprobantes());
    iniciar(pensum());
    iniciar(
      periodosHistoricos().then<void>((periodos) {
        if (consultaSesion != _sesionAcademica) return;
        final anterior = periodos.where((p) => p != actual).firstOrNull;
        if (anterior != null) iniciar(historico(anterior));
      }),
    );
    if (actual != null) iniciar(horario(actual));
  }

  int _sesionAcademica = 0;

  void _limpiarConsultas() {
    _sesionAcademica++;
    _periodos.limpiar();
    _historico.limpiar();
    _horario.limpiar();
    _comprobantes.limpiar();
    _pdfComprobante.limpiar();
    _pensum.limpiar();
  }

  /// Lee lo guardado. Se hace antes del primer cuadro para no mostrar un
  /// formulario vacío ni el tema equivocado.
  Future<void> cargar() async {
    final (tema, activo, usuario, password, progreso) = await (
      _almacen.leerTema(),
      _almacen.leerRecordar(),
      _almacen.leerUsuario(),
      _almacen.leerPassword(),
      _almacen.leerProgreso(),
    ).wait;
    modoActual.value = ModoTema.desdeNombre(tema);
    recordar = activo;
    mostrarProgreso = progreso;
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

  Future<void> cambiarProgreso(bool activo) async {
    if (mostrarProgreso == activo) return;
    mostrarProgreso = activo;
    notifyListeners();
    await _almacen.guardarProgreso(activo);
  }

  Future<void> cambiarTema(Apariencia apariencia) =>
      _guardarTema(modo.conApariencia(apariencia));

  Future<void> cambiarEstilo(EstiloTema estilo) =>
      _guardarTema(modo.conEstilo(estilo));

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
    avisoNotas = const Aviso('ACTUALIZANDO NOTAS...', TipoAviso.tenue);
    await _lanzarConsulta();
  }

  void cerrarSesion() {
    fotoPerfil = null;
    avisosAcademicos.cerrar();
    // Invalida la consulta en curso: si responde después, se ignora y no vuelve
    // a mostrar las notas tras salir.
    _consultaVigente++;
    _limpiarConsultas();
    _portal.cerrar();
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
        final primera = pantalla != Pantalla.notas;
        await _exito(consulta, consolidarParaApp(notas));
        if (primera &&
            consulta == _consultaVigente &&
            pantalla == Pantalla.notas) {
          unawaited(_cargarFoto(html, _sesionAcademica));
        }
      }
    } on CredencialesError catch (error) {
      if (consulta == _consultaVigente) await _rechazada(error);
    } catch (error) {
      if (consulta == _consultaVigente) _fallo(mensajeError(error));
    }
  }

  Future<void> _publicarAvisos(Future<int> consulta, int sesion) async {
    final nuevos = await consulta;
    if (sesion != _sesionAcademica || nuevos == 0) return;
    notifyListeners();
    if (_notificarTelefono) unawaited(enviarAvisoTelefono(nuevos));
  }

  Future<void> leerAvisos() async {
    final sesion = _sesionAcademica;
    await avisosAcademicos.marcarLeidos();
    if (sesion == _sesionAcademica) notifyListeners();
  }

  Future<void> eliminarAviso(AvisoAcademico aviso) async {
    final guardado = avisosAcademicos.eliminar(aviso);
    notifyListeners();
    await guardado;
  }

  Future<void> vaciarAvisos() async {
    final guardado = avisosAcademicos.vaciar();
    notifyListeners();
    await guardado;
  }

  Future<void> revisarNovedades() async {
    if (pantalla != Pantalla.notas || cargando) return;
    final sesion = _sesionAcademica;
    await _lanzarConsulta();
    if (sesion == _sesionAcademica && pantalla == Pantalla.notas) {
      try {
        await comprobantes(actualizar: true);
      } catch (_) {
        // Una consulta de recibos fallida se podrá reintentar.
      }
    }
  }

  Future<void> _cargarFoto(String html, int sesion) async {
    try {
      final foto = await _portal.fotoPerfil(_usuario, _password, html);
      if (sesion != _sesionAcademica || foto == null) return;
      fotoPerfil = foto;
      notifyListeners();
    } catch (_) {
      // El perfil sigue disponible si la foto no se puede consultar.
    }
  }

  Future<void> _exito(int consulta, ResultadoNotas notas) async {
    final eraActualizacion = pantalla == Pantalla.notas;
    final cambioPeriodo = resultado?.periodo.texto != notas.periodo.texto;
    final guardada = await _recordarCredenciales();
    if (consulta != _consultaVigente) return;

    if (!eraActualizacion) {
      await avisosAcademicos.abrir(_usuario);
      if (consulta != _consultaVigente) return;
    }
    unawaited(_publicarAvisos(avisosAcademicos.notas(notas), _sesionAcademica));

    resultado = notas;
    cargando = false;
    avisoLogin = null;
    pantalla = Pantalla.notas;
    if (!guardada) {
      avisoNotas = const Aviso(
        'NO SE PUDO GUARDAR LA CONTRASEÑA EN ESTE EQUIPO.',
        TipoAviso.error,
      );
    } else {
      avisoNotas = null;
    }
    if (!eraActualizacion || cambioPeriodo) {
      if (eraActualizacion) _limpiarConsultas();
      _prepararConsultas(notas.periodo, _sesionAcademica);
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
    _consultaVigente++;
    avisosAcademicos.cerrar();
    _limpiarConsultas();
    _portal.cerrar();
    modoActual.dispose();
    super.dispose();
  }
}

/// Comparte las consultas en curso y conserva solo respuestas de esta sesión.
class _CacheConsulta<K, T extends Object> {
  _CacheConsulta({this.limite = 1});

  final int limite;
  final _consultas = <K, T>{};
  final _pendientes = <K, Future<T>>{};

  Future<T> obtener(
    K clave,
    Future<T> Function() cargar, {
    required bool actualizar,
  }) {
    final pendiente = _pendientes[clave];
    if (pendiente != null) return pendiente;
    final anterior = _consultas.remove(clave);
    if (!actualizar && anterior != null) {
      _consultas[clave] = anterior;
      return SynchronousFuture<T>(anterior);
    }
    final consulta = Future<T>.sync(cargar);
    _pendientes[clave] = consulta;
    unawaited(
      consulta.then<void>(
        (datos) {
          if (!identical(_pendientes[clave], consulta)) return;
          _pendientes.remove(clave);
          _consultas[clave] = datos;
          if (_consultas.length > limite)
            _consultas.remove(_consultas.keys.first);
        },
        onError: (Object _, StackTrace _) {
          if (identical(_pendientes[clave], consulta)) {
            _pendientes.remove(clave);
            if (anterior != null) _consultas[clave] = anterior;
          }
        },
      ),
    );
    return consulta;
  }

  void limpiar() {
    _consultas.clear();
    _pendientes.clear();
  }
}
