import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'almacen.dart';
import 'app.dart';
import 'avisos_academicos.dart';
import 'controlador.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controlador = Controlador(
    almacen: AlmacenDispositivo(),
    avisos: AvisosAcademicos(preferencias: SharedPreferencesAsync()),
  );
  await (
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    controlador.cargar(),
  ).wait;
  runApp(
    NotasApp(
      controlador: controlador,
      buscarActualizaciones: kReleaseMode,
      revisarAvisos: true,
    ),
  );
  unawaited(controlador.entrarConGuardadas());
}
