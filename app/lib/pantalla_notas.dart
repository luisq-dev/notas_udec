import 'package:flutter/material.dart';
import 'package:notas_core/notas_core.dart';

import 'componentes.dart';
import 'controlador.dart';
import 'pantalla_login.dart';
import 'tema.dart';

class PantallaNotas extends StatelessWidget {
  const PantallaNotas({super.key, required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    final resultado = controlador.resultado;
    final aviso = controlador.avisoNotas;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Caja(
              sombra: 0,
              relleno: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Expanded(child: Negrita('NOTAS', tamano: 18)),
                  Boton(
                    texto: 'SALIR',
                    tamano: 11,
                    ancho: 60,
                    alto: 42,
                    alPulsar: controlador.cerrarSesion,
                  ),
                  const SizedBox(width: 6),
                  BotonTema(
                    controlador: controlador,
                    ancho: 66,
                    alto: 42,
                    sombra: 0,
                  ),
                  const SizedBox(width: 6),
                  Boton(
                    texto: controlador.cargando ? '...' : 'ACTUALIZAR',
                    tamano: 11,
                    ancho: 92,
                    alto: 42,
                    resaltado: true,
                    alPulsar: controlador.cargando
                        ? null
                        : controlador.actualizar,
                  ),
                ],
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
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 14, 20, 20),
                          children: _tarjetas(resultado),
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

  List<Widget> _tarjetas(ResultadoNotas resultado) => [
    _TarjetaEstudiante(resultado),
    const SizedBox(height: 16),
    if (resultado.asignaturas.isEmpty)
      const _TarjetaAviso(
        'No hay asignaturas en sesión para este periodo. Actualiza más tarde.',
      )
    else ...[
      _TarjetaResumen(resultado.asignaturas),
      const SizedBox(height: 16),
      for (final asignatura in resultado.asignaturas) ...[
        _TarjetaMateria(asignatura),
        const SizedBox(height: 16),
      ],
      const _TarjetaAviso(
        'El portal repite cada materia en dos filas (valor exacto y '
        'redondeado). Aquí se muestra una sola vez, con el valor exacto.',
      ),
    ],
  ];
}

/// Totales del periodo en tres bloques de color.
class _TarjetaResumen extends StatelessWidget {
  const _TarjetaResumen(this.asignaturas);

  final List<Asignatura> asignaturas;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    final resumen = ResumenNotas(asignaturas);
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: _CajaResumen(
            clave: 'aprobadas',
            etiqueta: 'APROBADAS',
            valor: resumen.aprobadas,
            fondo: paleta.acento,
            color: paleta.sobreAcento,
          ),
        ),
        Expanded(
          child: _CajaResumen(
            clave: 'riesgo',
            etiqueta: 'EN RIESGO',
            valor: resumen.enRiesgo,
            fondo: paleta.error,
            color: paleta.sobreError,
          ),
        ),
        Expanded(
          child: _CajaResumen(
            clave: 'pendientes',
            etiqueta: 'SIN DEFINIR',
            valor: resumen.pendientes,
            fondo: paleta.superficie2,
            color: paleta.tenue,
          ),
        ),
      ],
    );
  }
}

class _CajaResumen extends StatelessWidget {
  const _CajaResumen({
    required this.clave,
    required this.etiqueta,
    required this.valor,
    required this.fondo,
    required this.color,
  });

  final String clave;
  final String etiqueta;
  final int valor;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Caja(
    key: ValueKey('resumen-$clave'),
    fondo: fondo,
    grosor: 2,
    sombra: 0,
    relleno: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
    child: Column(
      spacing: 1,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Negrita(etiqueta, tamano: 10, color: color),
        ),
        Negrita('$valor', tamano: 26, color: color),
      ],
    ),
  );
}

class _TarjetaEstudiante extends StatelessWidget {
  const _TarjetaEstudiante(this.resultado);

  final ResultadoNotas resultado;

  @override
  Widget build(BuildContext context) {
    final color = TemaBrutal.de(context).sobreAcento;
    final datos = DatosEstudiante(resultado);
    final fino = TextStyle(fontSize: 11, color: color);
    return Caja(
      fondo: TemaBrutal.de(context).acento,
      relleno: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Negrita('PERIODO ${datos.periodo}', tamano: 11, color: color),
          Negrita(datos.nombre.toUpperCase(), tamano: 22, color: color),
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
  const _TarjetaMateria(this.asignatura);

  final Asignatura asignatura;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    final datos = DatosMateria(asignatura);
    final definitiva = asignatura.definitiva;
    final estado = estadoDe(asignatura);
    final (fondoEstado, textoEstado) = switch (estado) {
      EstadoMateria.aprobada => (paleta.acento, paleta.sobreAcento),
      EstadoMateria.enRiesgo => (paleta.error, paleta.sobreError),
      EstadoMateria.pendiente => (paleta.superficie2, paleta.tenue),
    };
    // Bloque de color lleno: rojo si pierde, amarillo si aprueba.
    final (fondoDef, textoDef) = switch (definitiva) {
      null => (paleta.superficie2, paleta.tenue),
      final nota when nota < notaMinimaAprobar => (
        paleta.error,
        paleta.sobreError,
      ),
      _ => (paleta.acento, paleta.sobreAcento),
    };

    return Caja(
      relleno: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(child: Negrita(datos.materia.toUpperCase(), tamano: 15)),
              ColoredBox(
                color: paleta.texto,
                child: SizedBox(
                  width: 44,
                  height: 28,
                  child: Center(
                    child: Negrita(datos.grupo, color: paleta.fondo),
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  datos.meta.toUpperCase(),
                  style: TextStyle(fontSize: 11, color: paleta.tenue),
                ),
              ),
              Caja(
                fondo: fondoEstado,
                grosor: 0,
                sombra: 0,
                relleno: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Negrita(estado.etiqueta, tamano: 9, color: textoEstado),
              ),
            ],
          ),
          Row(
            spacing: 5,
            children: [
              for (final (etiqueta, valor) in datos.cortes)
                Expanded(child: _CeldaNota(etiqueta, valor)),
            ],
          ),
          Row(
            spacing: 5,
            children: [
              Expanded(
                child: _CeldaNota(
                  'DEF',
                  datos.definitiva,
                  fondo: fondoDef,
                  colorTexto: textoDef,
                  colorEtiqueta: textoDef,
                ),
              ),
              Expanded(child: _CeldaNota('HAB', datos.habilitacion)),
              Expanded(child: _CeldaNota('FINAL', datos.notaFinal)),
            ],
          ),
        ],
      ),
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
  });

  final String etiqueta;
  final String valor;
  final Color? fondo;
  final Color? colorTexto;
  final Color? colorEtiqueta;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    return Caja(
      fondo: fondo ?? paleta.superficie2,
      grosor: 2,
      sombra: 0,
      relleno: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Column(
        spacing: 2,
        children: [
          Negrita(etiqueta, tamano: 11, color: colorEtiqueta ?? paleta.tenue),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Negrita(
              valor,
              tamano: 20,
              color: colorTexto ?? (valor == '-' ? paleta.tenue : paleta.texto),
            ),
          ),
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
