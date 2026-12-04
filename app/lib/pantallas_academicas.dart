import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:notas_core/notas_core.dart';

import 'componentes.dart';
import 'controlador.dart';
import 'pantalla_configuracion.dart';
import 'pantalla_notas.dart';
import 'tema.dart';

const _canalPortal = MethodChannel('org.scriptnotas.notas_udec/portal');

enum _Seccion {
  notas('Notas', Icons.fact_check_outlined),
  horario('Horario', Icons.calendar_today_outlined),
  historico('Histórico', Icons.history),
  comprobantes('Recibos', Icons.receipt_long_outlined),
  perfil('Perfil', Icons.person_outline);

  const _Seccion(this.nombre, this.icono);

  final String nombre;
  final IconData icono;
}

class AreaEstudiante extends StatefulWidget {
  const AreaEstudiante({super.key, required this.controlador});

  final Controlador controlador;

  @override
  State<AreaEstudiante> createState() => _AreaEstudianteState();
}

class _AreaEstudianteState extends State<AreaEstudiante> {
  _Seccion _seccion = _Seccion.notas;
  bool _historicoAbierto = false;
  bool _horarioAbierto = false;
  bool _comprobantesAbiertos = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controlador;
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    return Scaffold(
      body: IndexedStack(
        index: _seccion.index,
        children: [
          PantallaNotas(controlador: c),
          if (_horarioAbierto)
            _VisorHorario(controlador: c, periodo: c.resultado?.periodo)
          else
            const SizedBox.shrink(),
          if (_historicoAbierto)
            _Historico(controlador: c)
          else
            const SizedBox.shrink(),
          if (_comprobantesAbiertos)
            _Comprobantes(controlador: c)
          else
            const SizedBox.shrink(),
          _Pagina(
            titulo: 'Perfil',
            controlador: c,
            contenido: [
              if (c.resultado case final resultado?)
                _DatosBasicos(
                  datos: DatosEstudiante(resultado),
                  foto: c.fotoPerfil,
                ),
              Boton(
                texto: 'Ver pénsum',
                alto: 48,
                alPulsar: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => _Pensum(controlador: c)),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          indicatorColor: !modo.esBrutalista ? modo.acentoSuave : paleta.acento,
          iconTheme: WidgetStateProperty.resolveWith(
            (estados) => IconThemeData(
              color: estados.contains(WidgetState.selected)
                  ? (!modo.esBrutalista ? paleta.acento : paleta.sobreAcento)
                  : paleta.texto,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (estados) => TextStyle(
              color: modo.esBrutalista
                  ? paleta.texto
                  : estados.contains(WidgetState.selected)
                  ? paleta.acento
                  : paleta.tenue,
              fontSize: 11,
            ),
          ),
        ),
        child: NavigationBar(
          height: 64,
          backgroundColor: paleta.superficie,
          surfaceTintColor: Colors.transparent,
          selectedIndex: _seccion.index,
          onDestinationSelected: (indice) => setState(() {
            _seccion = _Seccion.values[indice];
            if (_seccion == _Seccion.historico) _historicoAbierto = true;
            if (_seccion == _Seccion.horario) _horarioAbierto = true;
            if (_seccion == _Seccion.comprobantes) _comprobantesAbiertos = true;
          }),
          destinations: [
            for (final seccion in _Seccion.values)
              NavigationDestination(
                icon: Icon(seccion.icono),
                label: seccion.nombre,
                tooltip: seccion == _Seccion.comprobantes
                    ? 'Comprobantes generados'
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

// FutureBuilder muestra el error correspondiente dentro de cada pantalla.
Future<void> _esperarActualizacion<T>(Future<T> consulta) =>
    consulta.then<void>((_) {}, onError: (Object _, StackTrace _) {});

class _Pagina extends StatelessWidget {
  const _Pagina({
    required this.titulo,
    required this.controlador,
    required this.contenido,
    this.alActualizar,
  });

  final String titulo;
  final Controlador controlador;
  final List<Widget> contenido;
  final Future<void> Function()? alActualizar;

  @override
  Widget build(BuildContext context) {
    final lista = ListView.separated(
      physics: alActualizar == null
          ? null
          : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 14, 20, 20),
      itemCount: contenido.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, indice) => contenido[indice],
    );
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 20, 6),
            child: Row(
              children: [
                Expanded(child: Negrita(titulo, tamano: 24)),
                ControlesCabecera(controlador: controlador),
              ],
            ),
          ),
          Expanded(
            child: alActualizar == null
                ? lista
                : RefreshIndicator(onRefresh: alActualizar!, child: lista),
          ),
        ],
      ),
    );
  }
}

class _DatosBasicos extends StatelessWidget {
  const _DatosBasicos({required this.datos, this.foto});

  final DatosEstudiante datos;
  final Uint8List? foto;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    return Caja(
      relleno: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (foto case final bytes?)
            Align(
              alignment: Alignment.centerLeft,
              child: ClipOval(
                child: Image.memory(
                  bytes,
                  width: 88,
                  height: 88,
                  fit: BoxFit.cover,
                  semanticLabel: 'Foto de perfil',
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.person_outline, size: 64),
                ),
              ),
            ),
          Negrita(datos.nombre, tamano: 25),
          for (final (rotulo, valor) in [
            ('Código', datos.codigo),
            ('Documento', datos.documento),
            ('Sexo', datos.sexo),
            ('Programa', datos.programa),
            ('Correo', datos.correo),
            ('Semestre', datos.semestre),
            ('Pensum', datos.pensum),
            ('Periodo', datos.periodo),
          ])
            if (valor.isNotEmpty && valor != '-')
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Negrita(rotulo, color: paleta.tenue),
                  SelectableText(valor, style: TextStyle(color: paleta.texto)),
                ],
              ),
        ],
      ),
    );
  }
}

class _Historico extends StatefulWidget {
  const _Historico({required this.controlador});

  final Controlador controlador;

  @override
  State<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends State<_Historico> {
  late Future<List<String>> _periodos;
  String? _periodo;
  Future<List<NotaHistorica>>? _notas;

  @override
  void initState() {
    super.initState();
    _periodos = widget.controlador.periodosHistoricos();
  }

  Future<void> _actualizar() async {
    final periodos = widget.controlador.periodosHistoricos(actualizar: true);
    final seleccionado = _periodo;
    setState(() {
      _periodos = periodos;
      if (seleccionado != null) {
        _notas = widget.controlador.historico(seleccionado, actualizar: true);
      }
    });
    await _esperarActualizacion(periodos);
    if (seleccionado != null && _notas != null) {
      await _esperarActualizacion(_notas!);
    }
  }

  void _elegir(String? periodo) {
    if (periodo == null) return;
    setState(() {
      _periodo = periodo;
      _notas = widget.controlador.historico(periodo);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: _periodos,
    builder: (context, estado) {
      final periodos = estado.data ?? const [];
      final modo = TemaBrutal.modoDe(context);
      final paleta = modo.paleta;
      return _Pagina(
        titulo: 'Histórico de notas',
        controlador: widget.controlador,
        alActualizar: _actualizar,
        contenido: [
          if (estado.connectionState != ConnectionState.done)
            const Center(child: CircularProgressIndicator())
          else if (estado.hasError) ...[
            const Text('No se pudieron consultar los periodos en el SMA.'),
            Boton(
              texto: 'Reintentar',
              alPulsar: () => setState(
                () => _periodos = widget.controlador.periodosHistoricos(),
              ),
            ),
          ] else if (periodos.isEmpty)
            const Text('El SMA no devolvió periodos para consultar.')
          else
            Caja(
              relleno: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButton<String>(
                value: periodos.contains(_periodo) ? _periodo : null,
                hint: Negrita(
                  'Selecciona un periodo',
                  color: paleta.tenue,
                  tamano: 14,
                ),
                borderRadius: BorderRadius.circular(
                  modo.esAcademico
                      ? 4
                      : modo.esBrutalista
                      ? radioBrutalista
                      : radioMinimalista,
                ),
                dropdownColor: paleta.superficie,
                focusColor: modo.acentoSuave,
                elevation: modo.esBrutalista ? 8 : 3,
                underline: const SizedBox.shrink(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                iconEnabledColor: paleta.texto,
                isExpanded: true,
                onChanged: _elegir,
                items: [
                  for (final periodo in periodos)
                    DropdownMenuItem(
                      value: periodo,
                      child: Negrita(
                        periodo,
                        tamano: 14,
                        color:
                            periodo == _periodo &&
                                !modo.esAcademico &&
                                !modo.esBrutalista
                            ? paleta.acento
                            : paleta.texto,
                      ),
                    ),
                ],
              ),
            ),
          if (_notas case final consulta?)
            FutureBuilder<List<NotaHistorica>>(
              future: consulta,
              builder: (context, estado) {
                if (estado.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (estado.hasError) {
                  return Boton(
                    texto: 'Reintentar consulta de notas',
                    alPulsar: () => _elegir(_periodo),
                  );
                }
                final notas = estado.data ?? const [];
                if (notas.isEmpty) {
                  return const Text(
                    'El SMA no devolvió notas para este periodo.',
                  );
                }
                return Caja(
                  relleno: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      for (final nota in notas)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(nota.materia),
                          subtitle: Text(nota.codigo),
                          trailing: Negrita(nota.nota, tamano: 18),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

class _VisorHorario extends StatefulWidget {
  const _VisorHorario({required this.controlador, required this.periodo});

  final Controlador controlador;
  final Periodo? periodo;

  @override
  State<_VisorHorario> createState() => _VisorHorarioState();
}

class _VisorHorarioState extends State<_VisorHorario> {
  late Future<Uint8List?> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = _cargar();
  }

  @override
  void didUpdateWidget(_VisorHorario anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.periodo?.texto != widget.periodo?.texto) _consulta = _cargar();
  }

  Future<Uint8List?> _cargar({bool actualizar = false}) {
    final periodo = widget.periodo;
    if (periodo?.anio == null || periodo?.numero == null)
      return SynchronousFuture(null);
    return widget.controlador.horario(
      '${periodo!.anio}-${periodo.numero}',
      actualizar: actualizar,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _consulta,
    builder: (context, estado) => _Pagina(
      titulo: 'Horario de clases',
      controlador: widget.controlador,
      alActualizar: () {
        final consulta = _cargar(actualizar: true);
        setState(() => _consulta = consulta);
        return _esperarActualizacion(consulta);
      },
      contenido: [
        if (estado.connectionState != ConnectionState.done)
          const Center(child: CircularProgressIndicator())
        else if (estado.hasError) ...[
          Text(_mensajeDocumento(estado.error!)),
          Boton(
            texto: 'Reintentar',
            alPulsar: () => setState(() => _consulta = _cargar()),
          ),
        ] else if (estado.data == null)
          const Text('No hay un horario disponible para este periodo.')
        else
          _DocumentoPdf(
            bytes: estado.data!,
            nombre:
                'Horario-${widget.periodo!.anio}-${widget.periodo!.numero}.pdf',
            titulo: 'Horario',
          ),
      ],
    ),
  );
}

Future<List<Uint8List>> _renderizarPdf(Uint8List bytes) async =>
    await _canalPortal.invokeListMethod<Uint8List>('renderizarPdf', bytes) ??
    const [];

String _mensajeDocumento(Object error) => switch (error) {
  FormatoDesconocidoError(:final mensaje) => mensaje,
  ErrorRed(:final mensaje) => mensaje,
  PlatformException() => 'Se descargó el PDF, pero Android no pudo mostrarlo.',
  SesionExpiradaError() => 'La sesión del SMA expiró. Intenta actualizar.',
  _ => 'No se pudo completar la consulta al SMA. Intenta de nuevo.',
};

class _DocumentoPdf extends StatefulWidget {
  const _DocumentoPdf({
    required this.bytes,
    required this.nombre,
    required this.titulo,
  });

  final Uint8List bytes;
  final String nombre;
  final String titulo;

  @override
  State<_DocumentoPdf> createState() => _DocumentoPdfState();
}

class _DocumentoPdfState extends State<_DocumentoPdf> {
  late Future<List<Uint8List>> _paginas;

  @override
  void initState() {
    super.initState();
    _paginas = _renderizarPdf(widget.bytes);
  }

  @override
  void didUpdateWidget(_DocumentoPdf anterior) {
    super.didUpdateWidget(anterior);
    if (!identical(anterior.bytes, widget.bytes))
      _paginas = _renderizarPdf(widget.bytes);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      _BotonDescargaPdf(
        texto: 'Descargar PDF',
        nombre: widget.nombre,
        cargar: () async => widget.bytes,
      ),
      FutureBuilder(
        future: _paginas,
        builder: (context, estado) {
          if (estado.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (estado.hasError) return Text(_mensajeDocumento(estado.error!));
          return Column(
            spacing: 12,
            children: [
              const Text(
                'Separa dos dedos en horizontal para acercar el PDF y júntalos para alejarlo.',
              ),
              for (final (indice, pagina)
                  in (estado.data ?? const <Uint8List>[]).indexed)
                _PaginaPdf(
                  bytes: pagina,
                  etiqueta: '${widget.titulo}, página ${indice + 1}',
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _BotonDescargaPdf extends StatefulWidget {
  const _BotonDescargaPdf({
    required this.texto,
    required this.nombre,
    required this.cargar,
  });

  final String texto;
  final String nombre;
  final Future<Uint8List> Function() cargar;

  @override
  State<_BotonDescargaPdf> createState() => _BotonDescargaPdfState();
}

class _BotonDescargaPdfState extends State<_BotonDescargaPdf> {
  bool _guardando = false;
  String? _estado;

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _estado = null;
    });
    String? mensaje;
    try {
      final bytes = await widget.cargar();
      if (!mounted) return;
      final guardado = await _canalPortal.invokeMethod<bool>('guardarPdf', {
        'nombre': widget.nombre,
        'bytes': bytes,
      });
      mensaje = guardado == true ? 'PDF guardado.' : 'Guardado cancelado.';
    } on PlatformException catch (error) {
      mensaje = error.message ?? 'Android no pudo guardar el PDF.';
    } on MissingPluginException {
      mensaje = 'No se pudo guardar el PDF.';
    } catch (error) {
      mensaje = _mensajeDocumento(error);
    } finally {
      if (mounted) {
        setState(() {
          _guardando = false;
          _estado = mensaje;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Boton(
        texto: _guardando ? 'Guardando…' : widget.texto,
        alPulsar: _guardando ? null : _guardar,
      ),
      if (_estado case final mensaje?) Text(mensaje),
    ],
  );
}

Future<void> _abrirPse(BuildContext context, Uri enlace) async {
  try {
    await _canalPortal.invokeMethod<void>('abrirPse', enlace.toString());
  } on PlatformException {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(
          'No se pudo abrir el navegador para pagar por PSE.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}

class _PaginaPdf extends StatefulWidget {
  const _PaginaPdf({required this.bytes, required this.etiqueta});

  final Uint8List bytes;
  final String etiqueta;

  @override
  State<_PaginaPdf> createState() => _PaginaPdfState();
}

class _PaginaPdfState extends State<_PaginaPdf> {
  final _transformacion = TransformationController();
  Offset _puntoDobleToque = Offset.zero;

  @override
  void dispose() {
    _transformacion.dispose();
    super.dispose();
  }

  void _alternarZoom() {
    if (_transformacion.value.getMaxScaleOnAxis() > 1.01) {
      _transformacion.value = Matrix4.identity();
      return;
    }
    const zoom = 2.5;
    _transformacion.value = Matrix4.diagonal3Values(zoom, zoom, 1)
      ..setTranslationRaw(
        _puntoDobleToque.dx * (1 - zoom),
        _puntoDobleToque.dy * (1 - zoom),
        0,
      );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onDoubleTapDown: (detalle) => _puntoDobleToque = detalle.localPosition,
    onDoubleTap: _alternarZoom,
    child: InteractiveViewer(
      transformationController: _transformacion,
      maxScale: 6,
      scaleFactor: 90,
      child: Image.memory(
        widget.bytes,
        width: double.infinity,
        filterQuality: FilterQuality.medium,
        semanticLabel: widget.etiqueta,
      ),
    ),
  );
}

class _Comprobantes extends StatefulWidget {
  const _Comprobantes({required this.controlador});
  final Controlador controlador;

  @override
  State<_Comprobantes> createState() => _ComprobantesState();
}

class _ComprobantesState extends State<_Comprobantes> {
  late Future<List<Comprobante>> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = widget.controlador.comprobantes();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _consulta,
    builder: (context, estado) {
      final registros = estado.data ?? const <Comprobante>[];
      return _Pagina(
        titulo: 'Comprobantes generados',
        controlador: widget.controlador,
        alActualizar: () {
          final consulta = widget.controlador.comprobantes(actualizar: true);
          setState(() => _consulta = consulta);
          return _esperarActualizacion(consulta);
        },
        contenido: [
          if (estado.connectionState != ConnectionState.done)
            const Center(child: CircularProgressIndicator())
          else if (estado.hasError) ...[
            Text(_mensajeDocumento(estado.error!)),
            Boton(
              texto: 'Reintentar',
              alPulsar: () =>
                  setState(() => _consulta = widget.controlador.comprobantes()),
            ),
          ] else if (registros.isEmpty)
            const Text('El SMA no devolvió comprobantes.')
          else ...[
            Text('${registros.length} comprobantes'),
            for (final comprobante in registros)
              Caja(
                relleno: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Negrita(comprobante.tipo, tamano: 17),
                    Text(comprobante.descripcion),
                    Text(
                      'Factura ${comprobante.numero} · ${comprobante.periodo}',
                    ),
                    Text(
                      'Ordinario · ${comprobante.valorOrdinario} · ${comprobante.fechaOrdinaria}',
                    ),
                    Text(
                      'Extraordinario · ${comprobante.valorExtraordinario} · ${comprobante.fechaExtraordinaria}',
                    ),
                    Boton(
                      texto: 'Ver PDF',
                      alPulsar: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => _PdfComprobante(
                            controlador: widget.controlador,
                            comprobante: comprobante,
                          ),
                        ),
                      ),
                    ),
                    _BotonDescargaPdf(
                      texto: 'Descargar comprobante',
                      nombre: 'Comprobante-${comprobante.numero}.pdf',
                      cargar: () =>
                          widget.controlador.comprobante(comprobante.numero),
                    ),
                    if (comprobante.enlacePse case final enlace?)
                      Boton(
                        texto: 'Pagar por PSE (navegador)',
                        resaltado: true,
                        alPulsar: () => _abrirPse(context, enlace),
                      ),
                  ],
                ),
              ),
          ],
        ],
      );
    },
  );
}

class _PdfComprobante extends StatefulWidget {
  const _PdfComprobante({required this.controlador, required this.comprobante});
  final Controlador controlador;
  final Comprobante comprobante;

  @override
  State<_PdfComprobante> createState() => _PdfComprobanteState();
}

class _PdfComprobanteState extends State<_PdfComprobante> {
  late Future<Uint8List> _consulta;

  Future<Uint8List> _cargar() =>
      widget.controlador.comprobante(widget.comprobante.numero);

  @override
  void initState() {
    super.initState();
    _consulta = _cargar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _barraDetalle(context, 'Comprobante ${widget.comprobante.numero}'),
    body: FutureBuilder(
      future: _consulta,
      builder: (context, estado) {
        if (estado.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (estado.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(_mensajeDocumento(estado.error!)),
                Boton(
                  texto: 'Reintentar',
                  alPulsar: () => setState(() => _consulta = _cargar()),
                ),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _DocumentoPdf(
              bytes: estado.data!,
              nombre: 'Comprobante-${widget.comprobante.numero}.pdf',
              titulo: 'Comprobante',
            ),
          ],
        );
      },
    ),
  );
}

PreferredSizeWidget _barraDetalle(BuildContext context, String titulo) {
  final paleta = TemaBrutal.de(context);
  return AppBar(
    backgroundColor: paleta.fondo,
    foregroundColor: paleta.texto,
    elevation: 0,
    title: Negrita(titulo, tamano: 22),
  );
}

class _Pensum extends StatefulWidget {
  const _Pensum({required this.controlador});
  final Controlador controlador;

  @override
  State<_Pensum> createState() => _PensumState();
}

class _PensumState extends State<_Pensum> {
  late Future<List<MateriaPensum>> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = widget.controlador.pensum();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _barraDetalle(context, 'Pénsum'),
    body: FutureBuilder(
      future: _consulta,
      builder: (context, estado) {
        if (estado.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (estado.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(_mensajeDocumento(estado.error!)),
                Boton(
                  texto: 'Reintentar',
                  alPulsar: () =>
                      setState(() => _consulta = widget.controlador.pensum()),
                ),
              ],
            ),
          );
        }
        final modulos = <int, List<MateriaPensum>>{};
        for (final materia in estado.data ?? const <MateriaPensum>[]) {
          modulos.putIfAbsent(materia.modulo, () => []).add(materia);
        }
        return RefreshIndicator(
          onRefresh: () {
            final consulta = widget.controlador.pensum(actualizar: true);
            setState(() => _consulta = consulta);
            return _esperarActualizacion(consulta);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 8, 20, 20),
            children: [
              for (final entrada in modulos.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Caja(
                    child: Material(
                      type: MaterialType.transparency,
                      child: ExpansionTile(
                        title: Negrita('Semestre ${entrada.key}', tamano: 17),
                        subtitle: Text(
                          '${entrada.value.length} materias · ${entrada.value.fold(0, (total, materia) => total + materia.creditos)} créditos',
                        ),
                        children: [
                          for (final materia in entrada.value)
                            ListTile(
                              title: Text(materia.nombre),
                              subtitle: Text(
                                '${materia.codigo} · ${materia.estado}',
                              ),
                              trailing: Text('${materia.creditos} cr.'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
