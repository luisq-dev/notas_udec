import 'package:flutter/material.dart';

/// Colores planos y de alto contraste del estilo brutalista.
class Paleta {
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
  );

  const ModoTema(this.paleta, this.brillo);

  final Paleta paleta;
  final Brightness brillo;

  ModoTema get otro => this == oscuro ? claro : oscuro;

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
    fontFamily: fuenteMono,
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
  const TemaBrutal({super.key, required this.paleta, required super.child});

  final Paleta paleta;

  static Paleta de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TemaBrutal>()!.paleta;

  @override
  bool updateShouldNotify(TemaBrutal anterior) => paleta != anterior.paleta;
}
