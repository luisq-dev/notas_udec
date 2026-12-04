import 'package:flutter/material.dart';

import 'componentes.dart';
import 'avisos_academicos.dart';
import 'controlador.dart';
import 'tema.dart';

class ControlesCabecera extends StatelessWidget {
  const ControlesCabecera({
    super.key,
    required this.controlador,
    this.enCabeceraAcademica = false,
  });

  final Controlador controlador;
  final bool enCabeceraAcademica;

  @override
  Widget build(BuildContext context) {
    final actual = controlador.modo.apariencia;
    final siguiente =
        Apariencia.values[(actual.index + 1) % Apariencia.values.length];
    final (nombre, icono) = switch (actual) {
      Apariencia.claro => ('Claro', Icons.light_mode_outlined),
      Apariencia.oscuro => ('Oscuro', Icons.dark_mode_outlined),
      Apariencia.adaptativo => ('Adaptativo', Icons.brightness_auto_outlined),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: enCabeceraAcademica ? 0 : 8,
      children: [
        _BotonCabecera(
          etiqueta: 'Cambiar apariencia (actual: $nombre)',
          icono: icono,
          enCabeceraAcademica: enCabeceraAcademica,
          alPulsar: () => controlador.cambiarTema(siguiente),
        ),
        if (controlador.pantalla == Pantalla.notas)
          _BotonCabecera(
            etiqueta: 'Notificaciones',
            cantidad: controlador.avisosAcademicos.noLeidos,
            enCabeceraAcademica: enCabeceraAcademica,
            icono: controlador.avisosAcademicos.noLeidos > 0
                ? Icons.notifications_active_outlined
                : Icons.notifications_none,
            alPulsar: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => _CentroAvisos(controlador: controlador),
              ),
            ),
          ),
        _BotonCabecera(
          etiqueta: 'Configuración',
          enCabeceraAcademica: enCabeceraAcademica,
          icono: Icons.settings_outlined,
          alPulsar: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => _PantallaConfiguracion(controlador: controlador),
            ),
          ),
        ),
      ],
    );
  }
}

class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    required this.etiqueta,
    required this.icono,
    required this.alPulsar,
    required this.enCabeceraAcademica,
    this.cantidad = 0,
  });

  final String etiqueta;
  final IconData icono;
  final VoidCallback alPulsar;
  final int cantidad;
  final bool enCabeceraAcademica;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final simbolo = cantidad == 0
        ? Icon(icono)
        : Badge.count(
            count: cantidad,
            backgroundColor: modo.paleta.error,
            textColor: modo.paleta.sobreError,
            child: Icon(icono, semanticLabel: '$cantidad sin leer'),
          );
    if (enCabeceraAcademica) {
      return SizedBox.square(
        dimension: 48,
        child: IconButton(
          tooltip: etiqueta,
          icon: simbolo,
          style: IconButton.styleFrom(foregroundColor: verdeLaurelAcademico),
          onPressed: alPulsar,
        ),
      );
    }
    return SizedBox.square(
      dimension: 48,
      child: Caja(
        grosor: 2,
        radio: !modo.esBrutalista ? radioCapsula : null,
        sombra: !modo.esBrutalista ? 0 : 4,
        child: IconButton(
          tooltip: etiqueta,
          icon: simbolo,
          color: modo.paleta.texto,
          onPressed: alPulsar,
        ),
      ),
    );
  }
}

class _PantallaConfiguracion extends StatelessWidget {
  const _PantallaConfiguracion({required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: paleta.fondo,
        foregroundColor: paleta.texto,
        elevation: 0,
        title: const Negrita('Configuración', tamano: 22),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: controlador,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 22, 24),
            children: [
              _SelectorConfiguracion<Apariencia>(
                titulo: 'Apariencia',
                valor: controlador.modo.apariencia,
                opciones: const [
                  (Apariencia.claro, 'Claro'),
                  (Apariencia.oscuro, 'Oscuro'),
                  (Apariencia.adaptativo, 'Adaptativo'),
                ],
                alCambiar: controlador.cambiarTema,
              ),
              if (controlador.modo.apariencia == Apariencia.adaptativo)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sigue la apariencia del sistema',
                    style: TextStyle(color: paleta.tenue),
                  ),
                ),
              const SizedBox(height: 22),
              _SelectorConfiguracion<EstiloTema>(
                titulo: 'Estilo',
                valor: controlador.modo.estilo,
                opciones: [
                  for (final estilo in EstiloTema.values)
                    (estilo, estilo.nombre),
                ],
                alCambiar: controlador.cambiarEstilo,
              ),
              const SizedBox(height: 14),
              Caja(
                child: Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    dense: true,
                    title: const Text('Barras de progreso'),
                    value: controlador.mostrarProgreso,
                    onChanged: controlador.cambiarProgreso,
                  ),
                ),
              ),
              if (controlador.pantalla == Pantalla.notas) ...[
                const SizedBox(height: 26),
                Boton(
                  texto: 'Cerrar sesión',
                  alto: 48,
                  tamano: 15,
                  sombra: 4,
                  alPulsar: () {
                    Navigator.of(context).pop();
                    controlador.cerrarSesion();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectorConfiguracion<T> extends StatelessWidget {
  const _SelectorConfiguracion({
    required this.titulo,
    required this.valor,
    required this.opciones,
    required this.alCambiar,
  });

  final String titulo;
  final T valor;
  final List<(T, String)> opciones;
  final ValueChanged<T> alCambiar;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Negrita(titulo, tamano: 17),
        Caja(
          relleno: const EdgeInsets.symmetric(horizontal: 12),
          child: Semantics(
            label: titulo,
            child: DropdownButton<T>(
              value: valor,
              isExpanded: true,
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
              items: [
                for (final (opcion, nombre) in opciones)
                  DropdownMenuItem(
                    value: opcion,
                    child: Negrita(nombre, tamano: 14),
                  ),
              ],
              onChanged: (opcion) {
                if (opcion != null) alCambiar(opcion);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CentroAvisos extends StatefulWidget {
  const _CentroAvisos({required this.controlador});
  final Controlador controlador;

  @override
  State<_CentroAvisos> createState() => _CentroAvisosState();
}

class _CentroAvisosState extends State<_CentroAvisos>
    with WidgetsBindingObserver {
  bool? _habilitados;
  bool _solicitando = false;
  bool _mostrarAyuda = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _consultarPermiso();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controlador.leerAvisos();
    });
  }

  Future<void> _consultarPermiso() async {
    final habilitados = await avisosTelefonoHabilitados();
    if (!mounted || _solicitando) return;
    setState(() => _habilitados = habilitados);
  }

  Future<void> _activarAvisos() async {
    setState(() => _solicitando = true);
    final permitido = await habilitarAvisosTelefono();
    if (!mounted) return;
    setState(() {
      _solicitando = false;
      _habilitados = permitido;
      _mostrarAyuda = !permitido;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _consultarPermiso();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _confirmarVaciado() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Vaciar notificaciones?'),
        content: const Text('Se eliminarán todos los avisos de esta lista.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
    if (mounted && confirmar == true) await widget.controlador.vaciarAvisos();
  }

  String _fechaHora(DateTime fecha) {
    final local = fecha.toLocal();
    String dos(int parte) => parte.toString().padLeft(2, '0');
    return '${dos(local.day)}/${dos(local.month)}/${local.year}'
        ' · ${dos(local.hour)}:${dos(local.minute)}:${dos(local.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaBrutal.de(context);
    return Scaffold(
      appBar: AppBar(
        title: const Negrita('Notificaciones', tamano: 22),
        backgroundColor: paleta.fondo,
        foregroundColor: paleta.texto,
        elevation: 0,
        actions: [
          ListenableBuilder(
            listenable: widget.controlador,
            builder: (context, _) =>
                widget.controlador.avisosAcademicos.lista.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Vaciar notificaciones',
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: _confirmarVaciado,
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.controlador,
          builder: (context, _) {
            final avisos = widget.controlador.avisosAcademicos.lista;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 22, 22),
              children: [
                if (_habilitados == false) ...[
                  Boton(
                    texto: 'Activar avisos en el teléfono',
                    resaltado: true,
                    alPulsar: _solicitando ? null : _activarAvisos,
                  ),
                  if (_mostrarAyuda)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Comprueba el permiso de notificaciones en Ajustes.',
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
                if (avisos.isEmpty) const Text('Todavía no hay novedades.'),
                for (final aviso in avisos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Dismissible(
                      key: ObjectKey(aviso),
                      onDismissed: (_) =>
                          widget.controlador.eliminarAviso(aviso),
                      background: ColoredBox(
                        color: paleta.error,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                Icons.delete_outline,
                                color: paleta.sobreError,
                              ),
                              Icon(
                                Icons.delete_outline,
                                color: paleta.sobreError,
                              ),
                            ],
                          ),
                        ),
                      ),
                      child: Caja(
                        relleno: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 5,
                                children: [
                                  Negrita(aviso.texto, tamano: 15),
                                  Text(
                                    _fechaHora(aviso.fecha),
                                    style: TextStyle(color: paleta.tenue),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Eliminar notificación',
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  widget.controlador.eliminarAviso(aviso),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
