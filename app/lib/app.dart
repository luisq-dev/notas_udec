import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'actualizaciones.dart';
import 'controlador.dart';
import 'pantalla_login.dart';
import 'pantallas_academicas.dart';
import 'tema.dart';

class NotasApp extends StatelessWidget {
  const NotasApp({
    super.key,
    required this.controlador,
    this.buscarActualizaciones = false,
  });

  final Controlador controlador;
  final bool buscarActualizaciones;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controlador.modoActual,
    builder: (context, preferencia, _) {
      final modo = preferencia.resolver(
        MediaQuery.platformBrightnessOf(context),
      );
      final oscuro = modo.brillo == Brightness.dark;
      return MaterialApp(
        title: 'Notas UdeC',
        debugShowCheckedModeBanner: false,
        theme: temaDe(modo),
        themeAnimationDuration: Duration.zero,
        builder: (context, hijo) => AnnotatedRegion<SystemUiOverlayStyle>(
          value:
              (oscuro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                  .copyWith(
                    statusBarColor: modo.paleta.fondo,
                    systemNavigationBarColor: modo.paleta.fondo,
                    systemNavigationBarIconBrightness: oscuro
                        ? Brightness.light
                        : Brightness.dark,
                  ),
          child: TemaBrutal(modo: modo, child: hijo!),
        ),
        home: _Raiz(
          controlador: controlador,
          buscarActualizaciones: buscarActualizaciones,
        ),
      );
    },
  );
}

class _Raiz extends StatefulWidget {
  const _Raiz({required this.controlador, required this.buscarActualizaciones});

  final Controlador controlador;
  final bool buscarActualizaciones;

  @override
  State<_Raiz> createState() => _RaizState();
}

class _RaizState extends State<_Raiz> {
  @override
  void initState() {
    super.initState();
    if (widget.buscarActualizaciones) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(avisarSiHayActualizacion(context));
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controlador,
    builder: (context, _) => IndexedStack(
      index: widget.controlador.pantalla == Pantalla.login ? 0 : 1,
      children: [
        PantallaLogin(controlador: widget.controlador),
        if (widget.controlador.pantalla == Pantalla.notas)
          AreaEstudiante(controlador: widget.controlador)
        else
          const SizedBox.shrink(),
      ],
    ),
  );
}
