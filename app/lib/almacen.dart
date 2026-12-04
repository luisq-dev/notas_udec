import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lo que la app recuerda entre sesiones.
abstract interface class Almacen {
  Future<String?> leerTema();
  Future<void> guardarTema(String tema);
  Future<bool> leerProgreso();
  Future<void> guardarProgreso(bool activo);

  Future<bool> leerRecordar();
  Future<void> guardarRecordar(bool activo);

  Future<String> leerUsuario();

  /// Contraseña guardada, o `''` si no hay o ya no se puede leer.
  Future<String> leerPassword();

  /// Guarda las credenciales. `false` si no se pudo cifrar la contraseña.
  Future<bool> guardarCredenciales(String usuario, String password);

  Future<void> olvidarPassword();
  Future<void> olvidarCredenciales();
}

/// El tema y el código van en preferencias; la contraseña, cifrada con una
/// clave del almacén de claves de Android (nunca hay respaldo en texto plano).
class AlmacenDispositivo implements Almacen {
  AlmacenDispositivo({
    this._seguro = const FlutterSecureStorage(),
    SharedPreferencesAsync? preferencias,
  }) : _preferencias = preferencias ?? SharedPreferencesAsync();

  static const _tema = 'tema';
  static const _recordar = 'recordar';
  static const _usuario = 'usuario';
  static const _password = 'password';

  final FlutterSecureStorage _seguro;
  final SharedPreferencesAsync _preferencias;

  @override
  Future<String?> leerTema() => _preferencias.getString(_tema);

  @override
  Future<void> guardarTema(String tema) => _preferencias.setString(_tema, tema);

  @override
  Future<bool> leerProgreso() async =>
      await _preferencias.getBool('mostrar_progreso') ?? false;

  @override
  Future<void> guardarProgreso(bool activo) =>
      _preferencias.setBool('mostrar_progreso', activo);

  @override
  Future<bool> leerRecordar() async =>
      await _preferencias.getBool(_recordar) ?? true;

  @override
  Future<void> guardarRecordar(bool activo) =>
      _preferencias.setBool(_recordar, activo);

  @override
  Future<String> leerUsuario() async =>
      await _preferencias.getString(_usuario) ?? '';

  @override
  Future<String> leerPassword() async {
    try {
      return await _seguro.read(key: _password) ?? '';
    } on Exception {
      // La clave cambió o los datos están dañados: no se pueden recuperar.
      await olvidarPassword();
      return '';
    }
  }

  @override
  Future<bool> guardarCredenciales(String usuario, String password) async {
    await _preferencias.setString(_usuario, usuario);
    try {
      await _seguro.write(key: _password, value: password);
      return true;
    } on Exception {
      await olvidarPassword();
      return false;
    }
  }

  @override
  Future<void> olvidarPassword() async {
    try {
      await _seguro.delete(key: _password);
    } on Exception {
      // Si el almacén no responde, la contraseña ya era ilegible.
    }
  }

  @override
  Future<void> olvidarCredenciales() async {
    await _preferencias.remove(_usuario);
    await olvidarPassword();
  }
}
