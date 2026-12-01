import 'package:flutter/material.dart';

/// Colores de interfaz para cada modo.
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

const _paletaOscura = Paleta(
  fondo: Color(0xFF202026),
  superficie: Color(0xFF38383F),
  superficie2: Color(0xFF292930),
  texto: Color(0xFFFFFFFF),
  tenue: Color(0xFFC4C4C4),
  borde: Color(0xFF080808),
  sombra: Color(0xFF080808),
  acento: Color(0xFFFFD329),
  sobreAcento: Color(0xFF000000),
  error: Color(0xFFFF8585),
  sobreError: Color(0xFF000000),
);

const _paletaMinimalOscura = Paleta(
  fondo: Color(0xFF161616),
  superficie: Color(0xFF202020),
  superficie2: Color(0xFF2C2C2C),
  texto: Color(0xFFF9F9F9),
  tenue: Color(0xFFC0C0C0),
  borde: Color(0xFF777777),
  sombra: Colors.transparent,
  acento: Color(0xFFF5F5F5),
  sobreAcento: Color(0xFF191919),
  error: Color(0xFFD5D5D5),
  sobreError: Color(0xFF191919),
);

enum Apariencia { claro, oscuro, adaptativo }

enum ModoTema {
  oscuro(_paletaOscura, Brightness.dark),
  claro(
    Paleta(
      fondo: Color(0xFFFAF7F1),
      superficie: Color(0xFFFFFFFF),
      superficie2: Color(0xFFF2EEE8),
      texto: Color(0xFF000000),
      tenue: Color(0xFF454545),
      borde: Color(0xFF000000),
      sombra: Color(0xFF000000),
      acento: Color(0xFFFFD329),
      sobreAcento: Color(0xFF000000),
      error: Color(0xFFC40018),
      sobreError: Color(0xFFFFFFFF),
    ),
    Brightness.light,
  ),
  minimalOscuro(_paletaMinimalOscura, Brightness.dark),
  minimalClaro(
    Paleta(
      fondo: Color(0xFFFAFAFA),
      superficie: Colors.white,
      superficie2: Color(0xFFF1F1F1),
      texto: Color(0xFF191919),
      tenue: Color(0xFF595959),
      borde: Color(0xFF888888),
      sombra: Colors.transparent,
      acento: Color(0xFF202020),
      sobreAcento: Colors.white,
      error: Color(0xFF3D3D3D),
      sobreError: Colors.white,
    ),
    Brightness.light,
  ),
  adaptativo(_paletaOscura, Brightness.dark, sigueSistema: true),
  minimalAdaptativo(_paletaMinimalOscura, Brightness.dark, sigueSistema: true);

  const ModoTema(this.paleta, this.brillo, {this.sigueSistema = false});

  final Paleta paleta;
  final Brightness brillo;
  final bool sigueSistema;

  bool get esMinimalista =>
      this == minimalClaro ||
      this == minimalOscuro ||
      this == minimalAdaptativo;

  Apariencia get apariencia => sigueSistema
      ? Apariencia.adaptativo
      : brillo == Brightness.dark
      ? Apariencia.oscuro
      : Apariencia.claro;

  ModoTema conEstilo(bool minimalista) => _combinar(minimalista, apariencia);

  ModoTema conApariencia(Apariencia apariencia) =>
      _combinar(esMinimalista, apariencia);

  ModoTema resolver(Brightness brilloSistema) => sigueSistema
      ? conApariencia(
          brilloSistema == Brightness.dark
              ? Apariencia.oscuro
              : Apariencia.claro,
        )
      : this;

  static ModoTema _combinar(bool minimalista, Apariencia apariencia) =>
      switch ((minimalista, apariencia)) {
        (false, Apariencia.claro) => claro,
        (false, Apariencia.oscuro) => oscuro,
        (false, Apariencia.adaptativo) => adaptativo,
        (true, Apariencia.claro) => minimalClaro,
        (true, Apariencia.oscuro) => minimalOscuro,
        (true, Apariencia.adaptativo) => minimalAdaptativo,
      };

  static ModoTema desdeNombre(String? nombre) =>
      values.where((modo) => modo.name == nombre).firstOrNull ?? oscuro;
}

const fuenteNegrita = 'RobotoBold';
const coloresMateria = [
  Color(0xFFB9E63D),
  Color(0xFFC7B5FF),
  Color(0xFFFF87AB),
  Color(0xFFFFDE78),
];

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
