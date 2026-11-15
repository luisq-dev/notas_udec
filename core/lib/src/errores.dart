/// Errores tipados: permiten dar mensajes útiles según lo que falló.
library;

class SmaixError implements Exception {
  const SmaixError(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Faltan datos de configuración (cookies, credenciales, rutas...).
class ErrorConfiguracion extends SmaixError {
  const ErrorConfiguracion(super.mensaje);
}

/// Un archivo indicado por el usuario no existe.
class ArchivoNoEncontrado extends SmaixError {
  const ArchivoNoEncontrado(super.mensaje);
}

/// No fue posible comunicarse con el portal.
class ErrorRed extends SmaixError {
  const ErrorRed(super.mensaje);
}

/// El portal respondió con la página de login: la sesión no es válida.
class SesionExpiradaError extends SmaixError {
  const SesionExpiradaError(super.mensaje);
}

/// El inicio de sesión automático no prosperó.
class LoginError extends SmaixError {
  const LoginError(super.mensaje);
}

/// El portal indicó expresamente que el usuario o la clave no son válidos.
class CredencialesError extends LoginError {
  const CredencialesError(super.mensaje);
}

/// La respuesta no tiene la estructura esperada (¿cambió el portal?).
class FormatoDesconocidoError extends SmaixError {
  const FormatoDesconocidoError(super.mensaje);
}
