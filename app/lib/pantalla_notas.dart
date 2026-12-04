import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:notas_core/notas_core.dart';

import 'componentes.dart';
import 'controlador.dart';
import 'pantalla_configuracion.dart';
import 'pantalla_login.dart';
import 'tema.dart';

class PantallaNotas extends StatelessWidget {
  const PantallaNotas({super.key, required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final resultado = controlador.resultado;
    final aviso = controlador.avisoNotas;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (modo.esAcademico)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: marfilAcademico,
                  border: Border(
                    bottom: BorderSide(color: paleta.acento, width: 2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 10, 8),
                  child: Row(
                    spacing: 8,
                    children: [
                      const Expanded(
                        child: MarcaAcademica(alto: 66, enCabecera: true),
                      ),
                      ControlesCabecera(
                        controlador: controlador,
                        enCabeceraAcademica: true,
                      ),
                    ],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 20, 6),
                child: Caja(
                  fondo: paleta.fondo,
                  grosor: 0,
                  sombra: 0,
                  child: Row(
                    spacing: !modo.esBrutalista ? 6 : 9,
                    children: [
                      Expanded(
                        child: Negrita(
                          'NOTAS',
                          tamano: modo.esBrutalista ? 30 : 20,
                        ),
                      ),
                      ControlesCabecera(controlador: controlador),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: resultado == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      color: paleta.texto,
                      backgroundColor: paleta.superficie,
                      onRefresh: () => controlador.cargando
                          ? Future<void>.value()
                          : controlador.actualizar(),
                      child: Scrollbar(
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 14, 20, 20),
                          itemCount: resultado.asignaturas.isEmpty
                              ? 2
                              : resultado.asignaturas.length + 1,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 16),
                          itemBuilder: (_, indice) =>
                              _tarjeta(resultado, indice),
                        ),
                      ),
                    ),
            ),
            if (aviso != null)
              Caja(
                sombra: 0,
                relleno: const EdgeInsets.all(10),
                child: Negrita(
                  aviso.texto,
                  tamano: 11,
                  color: colorAviso(paleta, aviso.tipo),
                  alineacion: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(ResultadoNotas resultado, int indice) {
    if (indice == 0) return _TarjetaEstudiante(resultado);
    if (resultado.asignaturas.isEmpty) {
      return const _TarjetaAviso(
        'No hay asignaturas en sesión para este periodo. Actualiza más tarde.',
      );
    }
    final asignatura = resultado.asignaturas[indice - 1];
    return _TarjetaMateria(
      asignatura,
      indice - 1,
      mostrarProgreso: controlador.mostrarProgreso,
      key: ValueKey((asignatura.codigo, asignatura.grupo, indice)),
    );
  }
}

class _TarjetaEstudiante extends StatelessWidget {
  const _TarjetaEstudiante(this.resultado);

  final ResultadoNotas resultado;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final color = modo.esAcademico
        ? marfilAcademico
        : modo.esBrutalista || modo.esMinimalista
        ? paleta.sobreAcento
        : paleta.texto;
    final datos = DatosEstudiante(resultado);
    return Caja(
      fondo: modo.esAcademico
          ? verdeLaurelAcademico
          : modo.esBrutalista || modo.esMinimalista
          ? paleta.acento
          : modo.acentoSuave,
      relleno: EdgeInsets.all(modo.esMinimalista ? 19 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: modo.esMinimalista ? 8 : 4,
        children: [
          if (!modo.esBrutalista)
            Align(
              alignment: Alignment.centerLeft,
              child: Caja(
                fondo: modo.esMinimalista ? modo.acentoSuave : paleta.acento,
                radio: modo.esAcademico ? null : radioCapsula,
                grosor: 0,
                relleno: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Negrita(
                  'PERIODO ${datos.periodo}',
                  tamano: 11,
                  color: modo.esMinimalista ? paleta.texto : paleta.sobreAcento,
                ),
              ),
            )
          else
            Negrita('PERIODO ${datos.periodo}', tamano: 11, color: color),
          Negrita(
            datos.nombre.toUpperCase(),
            tamano: modo.esMinimalista
                ? 26
                : modo.esBrutalista
                ? 28
                : 22,
            alturaLinea: !modo.esBrutalista ? null : 1.05,
            color: color,
          ),
          Text(datos.programa, style: TextStyle(fontSize: 13, color: color)),
        ],
      ),
    );
  }
}

class _TarjetaMateria extends StatefulWidget {
  const _TarjetaMateria(
    this.asignatura,
    this.indice, {
    required this.mostrarProgreso,
    super.key,
  });

  final Asignatura asignatura;
  final int indice;
  final bool mostrarProgreso;

  @override
  State<_TarjetaMateria> createState() => _TarjetaMateriaState();
}

class _TarjetaMateriaState extends State<_TarjetaMateria> {
  static const _canal = MethodChannel('org.scriptnotas.notas_udec/portal');
  static const _anchoCompartir = 42.0;
  static const _anchoGrupo = 44.0;
  final _captura = GlobalKey();
  final _anclaCompartir = LayerLink();
  bool _compartiendo = false;

  Future<void> _compartir() async {
    setState(() => _compartiendo = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final tarjeta =
          _captura.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagen = await tarjeta.toImage(pixelRatio: 2);
      try {
        final datos = await imagen.toByteData(format: ImageByteFormat.png);
        if (datos == null) throw StateError('No se pudo generar el PNG.');
        if (!mounted) return;
        await _canal.invokeMethod<void>(
          'compartirTarjeta',
          datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
        );
      } finally {
        imagen.dispose();
      }
    } catch (_) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: Caja(
              relleno: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  const Negrita('No se pudo compartir la tarjeta', tamano: 19),
                  Boton(
                    texto: 'Cerrar',
                    resaltado: true,
                    alPulsar: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final datos = DatosMateria(widget.asignatura);
    final calculo = CalculoCortes(widget.asignatura);
    final (fondoDef, textoDef) = switch (calculo.definitiva) {
      null => (paleta.superficie2, paleta.tenue),
      final nota when nota < notaMinimaAprobar => (
        paleta.error,
        paleta.sobreError,
      ),
      _ => modo.coloresAprobado,
    };

    final tarjeta = Caja(
      relleno: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Negrita(
                  datos.materia.toUpperCase(),
                  color: modo.esAcademico ? modo.textoLaurel : null,
                  tamano: !modo.esBrutalista ? 15 : 18,
                ),
              ),
              CompositedTransformTarget(
                link: _anclaCompartir,
                child: SizedBox(
                  width: _anchoCompartir,
                  height: modo.esBrutalista ? _anchoCompartir : 28,
                ),
              ),
              if (!modo.esBrutalista)
                Caja(
                  fondo: modo.acentoSuave,
                  radio: radioCapsula,
                  grosor: 0,
                  child: SizedBox(
                    width: _anchoGrupo,
                    height: 28,
                    child: Center(
                      child: Negrita(datos.grupo, color: paleta.acento),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            datos.meta.toUpperCase(),
            style: TextStyle(fontSize: 11, color: paleta.tenue),
          ),
          Row(
            spacing: 5,
            children: [
              for (final (etiqueta, valor) in datos.cortes)
                Expanded(child: _CeldaNota(etiqueta, valor)),
            ],
          ),
          if (widget.mostrarProgreso)
            ClipRRect(
              borderRadius: radioCapsula,
              child: LinearProgressIndicator(
                minHeight: 7,
                value: ((calculo.definitiva ?? 0) / notaMaxima).clamp(0.0, 1.0),
                semanticsLabel:
                    '${datos.materia}: ${textoNota(calculo.definitiva ?? 0)} de 5',
                color: modo.esAcademico ? modo.textoLaurel : paleta.acento,
                backgroundColor: paleta.superficie2,
              ),
            ),
          IntrinsicHeight(
            child: Row(
              spacing: 5,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _CeldaNota(
                    'Nota para aprobar',
                    calculo.textoRequerida,
                    permitirVariasLineas: true,
                  ),
                ),
                Expanded(
                  child: _CeldaNota(
                    'DEF',
                    calculo.textoDefinitiva,
                    fondo: fondoDef,
                    colorTexto: textoDef,
                    colorEtiqueta: textoDef,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final contenido = !modo.esBrutalista
        ? tarjeta
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Caja(
                    fondo:
                        coloresMateria[widget.indice % coloresMateria.length],
                    grosor: 2,
                    sombra: 4,
                    radio: const BorderRadius.vertical(top: Radius.circular(8)),
                    relleno: const EdgeInsets.fromLTRB(10, 4, 10, 3),
                    child: Negrita('GRUPO ${datos.grupo}', color: Colors.black),
                  ),
                ),
              ),
              tarjeta,
            ],
          );
    return Stack(
      children: [
        RepaintBoundary(
          key: _captura,
          child: ColoredBox(
            color: paleta.fondo,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
              child: contenido,
            ),
          ),
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.topLeft,
            child: CompositedTransformFollower(
              link: _anclaCompartir,
              showWhenUnlinked: false,
              offset: modo.esBrutalista ? Offset.zero : const Offset(0, -7),
              child: IconButton(
                tooltip: 'Compartir tarjeta de ${datos.materia}',
                color: modo.esBrutalista ? paleta.texto : paleta.acento,
                iconSize: 18,
                constraints: const BoxConstraints.tightFor(
                  width: _anchoCompartir,
                  height: _anchoCompartir,
                ),
                icon: const Icon(Icons.ios_share_outlined),
                onPressed: _compartiendo ? null : _compartir,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CeldaNota extends StatelessWidget {
  const _CeldaNota(
    this.etiqueta,
    this.valor, {
    this.fondo,
    this.colorTexto,
    this.colorEtiqueta,
    this.permitirVariasLineas = false,
  });

  final String etiqueta;
  final String valor;
  final Color? fondo;
  final Color? colorTexto;
  final Color? colorEtiqueta;
  final bool permitirVariasLineas;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final texto = Negrita(
      valor,
      tamano: permitirVariasLineas ? 14 : 20,
      color:
          colorTexto ??
          (valor == '-' || valor == '—' ? paleta.tenue : paleta.texto),
      alineacion: TextAlign.center,
    );
    return Caja(
      fondo: fondo ?? paleta.superficie2,
      grosor: modo.esMinimalista ? 0 : 2,
      sombra: 0,
      relleno: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Negrita(
              etiqueta,
              tamano: 11,
              color: colorEtiqueta ?? paleta.tenue,
            ),
          ),
          if (permitirVariasLineas)
            texto
          else
            FittedBox(fit: BoxFit.scaleDown, child: texto),
        ],
      ),
    );
  }
}

class _TarjetaAviso extends StatelessWidget {
  const _TarjetaAviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Caja(
    grosor: 2,
    sombra: 0,
    relleno: const EdgeInsets.all(14),
    child: Text(
      texto,
      style: TextStyle(fontSize: 12, color: TemaBrutal.de(context).tenue),
    ),
  );
}
