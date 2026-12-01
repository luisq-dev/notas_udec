import 'package:flutter/material.dart';

import 'tema.dart';

const radioBrutalista = 10.0;
const radioMinimalista = 16.0;
const radioCapsula = BorderRadius.all(Radius.circular(999));

/// Bloque con borde grueso y sombra dura.
class Caja extends StatelessWidget {
  const Caja({
    super.key,
    required this.child,
    this.fondo,
    this.grosor = 3,
    this.sombra = 6,
    this.relleno = EdgeInsets.zero,
    this.radio,
  });

  final Widget child;
  final Color? fondo;
  final double grosor;
  final double sombra;
  final EdgeInsets relleno;
  final BorderRadius? radio;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final minimalista = modo.esMinimalista;
    return Container(
      padding: relleno,
      decoration: BoxDecoration(
        color: fondo ?? paleta.superficie,
        borderRadius:
            radio ??
            BorderRadius.circular(
              minimalista ? radioMinimalista : radioBrutalista,
            ),
        border: grosor > 0
            ? Border.all(color: paleta.borde, width: minimalista ? 1 : grosor)
            : null,
        boxShadow: sombra > 0 && !minimalista
            ? [BoxShadow(color: paleta.sombra, offset: Offset(sombra, sombra))]
            : null,
      ),
      child: child,
    );
  }
}

/// Texto en negrita para títulos, botones y rótulos.
class Negrita extends StatelessWidget {
  const Negrita(
    this.texto, {
    super.key,
    this.tamano = 12,
    this.color,
    this.alineacion,
    this.alturaLinea,
  });

  final String texto;
  final double tamano;
  final Color? color;
  final TextAlign? alineacion;
  final double? alturaLinea;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    textAlign: alineacion,
    style: TextStyle(
      fontFamily: TemaBrutal.modoDe(context).esMinimalista
          ? null
          : fuenteNegrita,
      fontWeight: FontWeight.w700,
      fontSize: tamano,
      height: alturaLinea,
      color: color ?? TemaBrutal.de(context).texto,
    ),
  );
}

/// Botón plano que invierte sus colores al pulsarlo.
class Boton extends StatefulWidget {
  const Boton({
    super.key,
    required this.texto,
    required this.alPulsar,
    this.tamano = 12,
    this.alto = 44,
    this.ancho,
    this.grosor = 2,
    this.sombra = 0,
    this.resaltado = false,
  });

  final String texto;
  final VoidCallback? alPulsar;
  final double tamano;
  final double alto;
  final double? ancho;
  final double grosor;
  final double sombra;
  final bool resaltado;

  @override
  State<Boton> createState() => _BotonState();
}

class _BotonState extends State<Boton> {
  bool _pulsado = false;

  void _marcar(bool valor) {
    if (widget.alPulsar != null) setState(() => _pulsado = valor);
  }

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final fondoBase = widget.resaltado ? paleta.acento : paleta.superficie;
    final textoBase = widget.resaltado ? paleta.sobreAcento : paleta.texto;
    return Semantics(
      button: true,
      enabled: widget.alPulsar != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _marcar(true),
        onTapUp: (_) => _marcar(false),
        onTapCancel: () => _marcar(false),
        onTap: widget.alPulsar,
        child: Opacity(
          opacity: widget.alPulsar == null ? 0.5 : 1,
          child: SizedBox(
            height: widget.alto,
            width: widget.ancho,
            child: Caja(
              fondo: _pulsado ? textoBase : fondoBase,
              radio: modo.esMinimalista ? radioCapsula : null,
              grosor: widget.grosor,
              sombra: _pulsado ? 0 : widget.sombra,
              child: Center(
                child: Negrita(
                  widget.texto,
                  tamano: widget.tamano,
                  color: _pulsado ? fondoBase : textoBase,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Casilla cuadrada marcada con una X, con todo su rótulo como área táctil.
class Casilla extends StatelessWidget {
  const Casilla({
    super.key,
    required this.valor,
    required this.alCambiar,
    required this.rotulo,
  });

  final bool valor;
  final ValueChanged<bool> alCambiar;
  final String rotulo;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    return Semantics(
      checked: valor,
      label: rotulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => alCambiar(!valor),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 30,
                child: Caja(
                  sombra: 0,
                  child: valor
                      ? Center(
                          child: Negrita(
                            'X',
                            tamano: 18,
                            color: paleta.texto,
                            alturaLinea: 1,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  rotulo,
                  style: TextStyle(fontSize: 12, color: paleta.texto),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de texto con borde grueso; se engrosa al recibir el foco.
class Campo extends StatelessWidget {
  const Campo({
    super.key,
    required this.controlador,
    required this.pista,
    this.oculto = false,
    this.habilitado = true,
    this.alEnviar,
    this.accion = TextInputAction.next,
    this.teclado = TextInputType.text,
    this.autorrelleno = const [],
  });

  final TextEditingController controlador;
  final String pista;
  final bool oculto;
  final bool habilitado;
  final VoidCallback? alEnviar;
  final TextInputAction accion;
  final TextInputType teclado;
  final List<String> autorrelleno;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final radio = BorderRadius.circular(
      modo.esMinimalista ? radioMinimalista : radioBrutalista,
    );
    OutlineInputBorder borde(double ancho) => OutlineInputBorder(
      borderRadius: radio,
      borderSide: modo.esMinimalista
          ? BorderSide(
              color: ancho == 5 ? paleta.acento : paleta.borde,
              width: ancho == 5 ? 2 : 1,
            )
          : BorderSide(color: paleta.borde, width: ancho),
    );
    final campo = TextField(
      controller: controlador,
      obscureText: oculto,
      // Solo lectura y no desactivado: si el campo perdiera el foco al enviar,
      // Android descartaría el guardado en el gestor de contraseñas.
      readOnly: !habilitado,
      textInputAction: accion,
      keyboardType: teclado,
      // Evita que el teclado aprenda el código o la contraseña.
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: autorrelleno,
      // Conserva el foco al pulsar "listo" en el teclado, por el mismo motivo.
      onEditingComplete: () {},
      onSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
      style: TextStyle(fontSize: 16, color: paleta.texto),
      cursorColor: paleta.texto,
      decoration: InputDecoration(
        hintText: pista,
        hintStyle: TextStyle(fontSize: 16, color: paleta.tenue),
        filled: true,
        fillColor: paleta.superficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        enabledBorder: borde(3),
        disabledBorder: borde(3),
        focusedBorder: borde(5),
      ),
    );
    if (modo.esMinimalista) return campo;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: paleta.superficie,
        borderRadius: radio,
        boxShadow: [
          BoxShadow(color: paleta.sombra, offset: const Offset(4, 4)),
        ],
      ),
      child: campo,
    );
  }
}
