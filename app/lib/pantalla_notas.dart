import 'package:flutter/material.dart';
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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 20, 6),
              child: Caja(
                fondo: paleta.fondo,
                grosor: 0,
                sombra: 0,
                child: Row(
                  spacing: modo.esMinimalista ? 6 : 9,
                  children: [
                    Expanded(
                      child: Negrita(
                        'NOTAS',
                        tamano: modo.esMinimalista ? 20 : 30,
                      ),
                    ),
                    BotonConfiguracion(controlador: controlador),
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
    return _TarjetaMateria(resultado.asignaturas[indice - 1], indice - 1);
  }
}

class _TarjetaEstudiante extends StatelessWidget {
  const _TarjetaEstudiante(this.resultado);

  final ResultadoNotas resultado;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final color = modo.esMinimalista ? paleta.texto : paleta.sobreAcento;
    final datos = DatosEstudiante(resultado);
    final fino = TextStyle(fontSize: 11, color: color);
    return Caja(
      fondo: modo.esMinimalista ? paleta.superficie : paleta.acento,
      relleno: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          if (modo.esMinimalista)
            Align(
              alignment: Alignment.centerLeft,
              child: Caja(
                fondo: paleta.acento,
                radio: radioCapsula,
                grosor: 0,
                relleno: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Negrita(
                  'PERIODO ${datos.periodo}',
                  tamano: 11,
                  color: paleta.sobreAcento,
                ),
              ),
            )
          else
            Negrita('PERIODO ${datos.periodo}', tamano: 11, color: color),
          Negrita(
            datos.nombre.toUpperCase(),
            tamano: modo.esMinimalista ? 22 : 28,
            alturaLinea: modo.esMinimalista ? null : 1.05,
            color: color,
          ),
          Text(
            [
              'CÓDIGO ${datos.codigo}',
              'DOC. ${datos.documento}',
              'SEMESTRE ${datos.semestre}',
              if (datos.sexo != '-') 'SEXO ${datos.sexo.toUpperCase()}',
            ].join(' / '),
            style: fino,
          ),
          Negrita(datos.programa.toUpperCase(), color: color),
          Text(datos.correo, style: fino),
          Text(
            'PENSUM ${datos.pensum} / ${datos.total} ASIGNATURAS',
            style: fino,
          ),
        ],
      ),
    );
  }
}

class _TarjetaMateria extends StatelessWidget {
  const _TarjetaMateria(this.asignatura, this.indice);

  final Asignatura asignatura;
  final int indice;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    final datos = DatosMateria(asignatura);
    final calculo = CalculoCortes(asignatura);
    final (fondoDef, textoDef) = switch (calculo.definitiva) {
      null => (paleta.superficie2, paleta.tenue),
      final nota when nota < notaMinimaAprobar => (
        paleta.error,
        paleta.sobreError,
      ),
      _ =>
        modo.esMinimalista
            ? (paleta.acento, paleta.sobreAcento)
            : (Paleta.aprobado, Paleta.sobreAprobado),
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
                  tamano: modo.esMinimalista ? 15 : 18,
                ),
              ),
              if (modo.esMinimalista)
                Caja(
                  fondo: paleta.superficie2,
                  radio: radioCapsula,
                  grosor: 0,
                  child: SizedBox(
                    width: 44,
                    height: 28,
                    child: Center(
                      child: Negrita(datos.grupo, color: paleta.texto),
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
    if (modo.esMinimalista) return tarjeta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Caja(
              fondo: coloresMateria[indice % coloresMateria.length],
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
    final paleta = TemaBrutal.de(context);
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
      grosor: 2,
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
