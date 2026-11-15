import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controlador.dart';
import 'pantalla_login.dart';
import 'pantalla_notas.dart';
import 'tema.dart';

class NotasApp extends StatelessWidget {
  const NotasApp({super.key, required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controlador.modoActual,
    builder: (context, modo, _) {
      final oscuro = modo == ModoTema.oscuro;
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
          child: TemaBrutal(paleta: modo.paleta, child: hijo!),
        ),
        home: _Raiz(controlador: controlador),
      );
    },
  );
}

class _Raiz extends StatelessWidget {
  const _Raiz({required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controlador,
    builder: (context, _) => IndexedStack(
      index: controlador.pantalla == Pantalla.login ? 0 : 1,
      children: [
        PantallaLogin(controlador: controlador),
        if (controlador.pantalla == Pantalla.notas)
          PantallaNotas(controlador: controlador)
        else
          const SizedBox.shrink(),
      ],
    ),
  );
}
