import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'componentes.dart';
import 'controlador.dart';
import 'pantalla_configuracion.dart';
import 'tema.dart';

Color colorAviso(Paleta paleta, TipoAviso tipo) => switch (tipo) {
  TipoAviso.tenue => paleta.tenue,
  TipoAviso.error => paleta.error,
  TipoAviso.acento => paleta.acento,
};

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key, required this.controlador});

  final Controlador controlador;

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  Pantalla _pantallaAnterior = Pantalla.login;
  String _usuarioInicialAplicado = '';
  bool _mostrar = false;

  Controlador get _c => widget.controlador;

  @override
  void initState() {
    super.initState();
    _c.addListener(_sincronizar);
    _sincronizar();
  }

  @override
  void dispose() {
    _c.removeListener(_sincronizar);
    _usuario.dispose();
    _password.dispose();
    super.dispose();
  }

  void _sincronizar() {
    if (_c.usuarioInicial != _usuarioInicialAplicado) {
      _usuarioInicialAplicado = _c.usuarioInicial;
      if (_usuario.text.isEmpty) _usuario.text = _c.usuarioInicial;
    }
    // La contraseña escrita no se conserva al entrar ni al salir.
    if (_c.pantalla != _pantallaAnterior) {
      _pantallaAnterior = _c.pantalla;
      // Tras un acceso correcto, el gestor de contraseñas ofrece guardarlas.
      // Debe ir antes de limpiar el campo. Si no se escribió nada, no aplica.
      if (_c.pantalla == Pantalla.notas && _password.text.isNotEmpty) {
        TextInput.finishAutofillContext();
      }
      _password.clear();
    }
  }

  void _enviar() => _c.iniciarSesion(_usuario.text, _password.text);

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final aviso = _c.avisoLogin;
    final subtitulo = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Negrita(
        'CALIFICACIONES DEL PORTAL SMAIX',
        color: paleta.sobreAcento,
        alineacion: TextAlign.center,
      ),
    );
    // Mientras entra con lo guardado no se muestra un formulario vacío.
    if (_c.entrandoSolo) {
      return Scaffold(
        body: Center(
          child: Negrita('CARGANDO...', tamano: 40, color: paleta.texto),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: AutofillGroup(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: ControlesCabecera(controlador: _c),
                ),
                const SizedBox(height: 12),
                if (modo.esAcademico) ...[
                  const MarcaAcademica(alto: 115),
                  const SizedBox(height: 12),
                  Caja(fondo: paleta.acento, grosor: 0, child: subtitulo),
                ] else if (!modo.esBrutalista) ...[
                  Center(
                    child: Caja(
                      fondo: paleta.acento,
                      radio: radioCapsula,
                      grosor: 0,
                      relleno: const EdgeInsets.symmetric(horizontal: 16),
                      child: subtitulo,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Negrita(
                    'Notas UDEC',
                    tamano: 36,
                    alineacion: TextAlign.center,
                  ),
                ] else ...[
                  const Negrita('NOTAS\nUDEC', tamano: 62, alturaLinea: 1),
                  const SizedBox(height: 10),
                  Caja(fondo: paleta.acento, sombra: 4, child: subtitulo),
                ],
                const SizedBox(height: 26),
                const Negrita('CÓDIGO DE ESTUDIANTE'),
                const SizedBox(height: 8),
                Campo(
                  controlador: _usuario,
                  pista: 'EJ. 2026001234',
                  habilitado: !_c.cargando,
                  autorrelleno: const [AutofillHints.username],
                ),
                const SizedBox(height: 14),
                const Negrita('CONTRASEÑA'),
                const SizedBox(height: 8),
                // La contraseña guardada nunca se pone en el campo: así
                // "Mostrar lo que escribo" no permite leerla.
                Campo(
                  controlador: _password,
                  pista: _c.hayPasswordGuardada
                      ? 'GUARDADA EN ESTE TELÉFONO'
                      : 'TU CONTRASEÑA',
                  oculto: !_mostrar,
                  habilitado: !_c.cargando,
                  accion: TextInputAction.done,
                  teclado: TextInputType.visiblePassword,
                  autorrelleno: const [AutofillHints.password],
                  alEnviar: _enviar,
                ),
                const SizedBox(height: 10),
                Casilla(
                  valor: _mostrar,
                  rotulo: 'MOSTRAR LO QUE ESCRIBO',
                  alCambiar: (valor) => setState(() => _mostrar = valor),
                ),
                Casilla(
                  valor: _c.recordar,
                  rotulo: 'RECORDAR CÓDIGO Y CONTRASEÑA',
                  alCambiar: _c.cambiarRecordar,
                ),
                const SizedBox(height: 14),
                Boton(
                  texto: _c.cargando ? 'CONSULTANDO...' : 'CONSULTAR NOTAS',
                  alPulsar: _c.cargando ? null : _enviar,
                  tamano: 17,
                  alto: 58,
                  grosor: 3,
                  sombra: 5,
                  resaltado: true,
                ),
                const SizedBox(height: 18),
                if (aviso != null) ...[
                  Negrita(aviso.texto, color: colorAviso(paleta, aviso.tipo)),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
