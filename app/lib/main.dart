import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'almacen.dart';
import 'app.dart';
import 'controlador.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controlador = Controlador(almacen: AlmacenDispositivo());
  await (
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    controlador.cargar(),
  ).wait;
  runApp(
    NotasApp(controlador: controlador, buscarActualizaciones: kReleaseMode),
  );
  unawaited(controlador.entrarConGuardadas());
}
