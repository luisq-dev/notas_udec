import 'dart:async';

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
  runApp(NotasApp(controlador: controlador));
  unawaited(controlador.entrarConGuardadas());
}
