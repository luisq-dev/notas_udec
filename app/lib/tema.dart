import 'package:flutter/material.dart';

/// Colores planos y de alto contraste del estilo brutalista.
class Paleta {
  static const aprobado = Color(0xFF166534);
  static const sobreAprobado = Colors.white;

  const Paleta({
    required this.fondo,
    required this.superficie,
    required this.superficie2,
    required this.texto,
    required this.tenue,
    required this.borde,
    required this.sombra,
    required this.acento,
    required this.sobreAcento,
    required this.error,
    required this.sobreError,
  });

  final Color fondo;
  final Color superficie;
  final Color superficie2;
  final Color texto;
  final Color tenue;
  final Color borde;
  final Color sombra;
  final Color acento;
  final Color sobreAcento;
  final Color error;
  final Color sobreError;
}

enum ModoTema {
  oscuro(
    Paleta(
      fondo: Color(0xFF000000),
      superficie: Color(0xFF141414),
      superficie2: Color(0xFF2A2A2A),
      texto: Color(0xFFFFFFFF),
      tenue: Color(0xFFC4C4C4),
      borde: Color(0xFFFFFFFF),
      sombra: Color(0xFFFFE600),
      acento: Color(0xFFFFE600),
      sobreAcento: Color(0xFF000000),
      error: Color(0xFFFF5A5A),
      sobreError: Color(0xFF000000),
    ),
    Brightness.dark,
  ),
  claro(
    Paleta(
      fondo: Color(0xFFF2EFE6),
      superficie: Color(0xFFFFFFFF),
      superficie2: Color(0xFFE6E2D6),
      texto: Color(0xFF000000),
      tenue: Color(0xFF454545),
      borde: Color(0xFF000000),
      sombra: Color(0xFF000000),
      acento: Color(0xFFFFE600),
      sobreAcento: Color(0xFF000000),
      error: Color(0xFFC40018),
      sobreError: Color(0xFFFFFFFF),
    ),
    Brightness.light,
  ),
  minimalOscuro(
    Paleta(
      fondo: Color(0xFF111827),
      superficie: Color(0xFF1F2937),
      superficie2: Color(0xFF283548),
      texto: Color(0xFFF9FAFB),
      tenue: Color(0xFFCBD5E1),
      borde: Color(0xFF475569),
      sombra: Colors.transparent,
      acento: Color(0xFFBFDBFE),
      sobreAcento: Color(0xFF172554),
      error: Color(0xFFFFB4AB),
      sobreError: Color(0xFF5F1414),
    ),
    Brightness.dark,
  ),
  minimalClaro(
    Paleta(
      fondo: Color(0xFFF6F8FC),
      superficie: Colors.white,
      superficie2: Color(0xFFEDF2F9),
      texto: Color(0xFF172033),
      tenue: Color(0xFF475569),
      borde: Color(0xFFD7E0ED),
      sombra: Colors.transparent,
      acento: Color(0xFF1E40AF),
      sobreAcento: Colors.white,
      error: Color(0xFFB42318),
      sobreError: Colors.white,
    ),
    Brightness.light,
  );

  const ModoTema(this.paleta, this.brillo);

  final Paleta paleta;
  final Brightness brillo;

  bool get esMinimalista => this == minimalClaro || this == minimalOscuro;
  bool get esOscuro => brillo == Brightness.dark;

  ModoTema get otro => switch (this) {
    oscuro => claro,
    claro => oscuro,
    minimalOscuro => minimalClaro,
    minimalClaro => minimalOscuro,
  };

  ModoTema conEstilo(bool minimalista) => switch ((minimalista, esOscuro)) {
    (true, true) => minimalOscuro,
    (true, false) => minimalClaro,
    (false, true) => oscuro,
    (false, false) => claro,
  };

  static ModoTema desdeNombre(String? nombre) =>
      values.where((modo) => modo.name == nombre).firstOrNull ?? oscuro;
}

const fuenteMono = 'RobotoMono';
const fuenteNegrita = 'RobotoBold';

/// Los temas se crean una sola vez: `ThemeData` es costoso de construir.
final Map<ModoTema, ThemeData> _temas = {
  for (final modo in ModoTema.values) modo: _crearTema(modo),
};

ThemeData temaDe(ModoTema modo) => _temas[modo]!;

ThemeData _crearTema(ModoTema modo) {
  final paleta = modo.paleta;
  return ThemeData(
    brightness: modo.brillo,
    scaffoldBackgroundColor: paleta.fondo,
    fontFamily: modo.esMinimalista ? null : fuenteMono,
    useMaterial3: false,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: paleta.texto,
      selectionColor: paleta.acento.withValues(alpha: 0.5),
      selectionHandleColor: paleta.texto,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: _SinTransicion()},
    ),
  );
}

class _SinTransicion extends PageTransitionsBuilder {
  const _SinTransicion();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

/// Acceso a la paleta desde cualquier widget.
class TemaBrutal extends InheritedWidget {
  const TemaBrutal({super.key, required this.modo, required super.child});

  final ModoTema modo;

  static ModoTema modoDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TemaBrutal>()!.modo;

  static Paleta de(BuildContext context) => modoDe(context).paleta;

  @override
  bool updateShouldNotify(TemaBrutal anterior) => modo != anterior.modo;
}
