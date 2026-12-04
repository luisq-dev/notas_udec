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
  fondo: Color(0xFF19191C),
  superficie: Color(0xFF242427),
  superficie2: Color(0xFF2E2D32),
  texto: Color(0xFFFAF8F4),
  tenue: Color(0xFFC4C0CC),
  borde: Color(0xFF45434A),
  sombra: Colors.transparent,
  acento: Color(0xFFEDE8F5),
  sobreAcento: Color(0xFF24212A),
  error: Color(0xFFFFA9BD),
  sobreError: Color(0xFF55182E),
);

const _paletaNeoClara = Paleta(
  fondo: Color(0xFFECEAE9),
  superficie: Color(0xFFF0EEED),
  superficie2: Color(0xFFE7E3E2),
  texto: Color(0xFF34262B),
  tenue: Color(0xFF64565B),
  borde: Color(0xFFCFC7C8),
  sombra: Color(0xFFBFB5B7),
  acento: Color(0xFFA93248),
  sobreAcento: Color(0xFFFFFFFF),
  error: Color(0xFF9F2541),
  sobreError: Color(0xFFFFFFFF),
);

const _paletaNeoOscura = Paleta(
  fondo: Color(0xFF26232C),
  superficie: Color(0xFF2C2933),
  superficie2: Color(0xFF24212A),
  texto: Color(0xFFF9EDF3),
  tenue: Color(0xFFCDBCC8),
  borde: Color(0xFF4A4250),
  sombra: Color(0xFF120F17),
  acento: Color(0xFFFF9AA5),
  sobreAcento: Color(0xFF46202B),
  error: Color(0xFFFF9EBA),
  sobreError: Color(0xFF4F1631),
);

// El negro y el verde laurel proceden del escudo; el dorado es el solicitado.
const verdeLaurelAcademico = Color(0xFF29452D);
const marfilAcademico = Color(0xFFFFF9E9);

const _academicaOscura = Paleta(
  fondo: Color(0xFF161914),
  superficie: Color(0xFF23281F),
  superficie2: Color(0xFF30372A),
  texto: Color(0xFFF9F3E5),
  tenue: Color(0xFFCDC6B4),
  borde: Color(0xFF75654A),
  sombra: Color(0xFF000000),
  acento: Color(0xFFDDB44B),
  sobreAcento: Color(0xFF211B11),
  error: Color(0xFFFFB9A9),
  sobreError: Color(0xFF50231A),
);

const _academicaClara = Paleta(
  fondo: Color(0xFFF4EFE3),
  superficie: Color(0xFFFFFDF6),
  superficie2: Color(0xFFECE7D8),
  texto: Color(0xFF222419),
  tenue: Color(0xFF545747),
  borde: Color(0xFF80714C),
  sombra: Color(0xFF40311B),
  acento: Color(0xFFDDB44B),
  sobreAcento: Color(0xFF222419),
  error: Color(0xFF962C23),
  sobreError: Color(0xFFFFFFFF),
);

enum Apariencia { claro, oscuro, adaptativo }

enum EstiloTema {
  academico('Académico'),
  brutalista('Brutalista'),
  minimalista('Minimalista'),
  neomorfismo('Neomorfismo');

  const EstiloTema(this.nombre);

  final String nombre;
}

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
  minimalOscuro(
    _paletaMinimalOscura,
    Brightness.dark,
    estilo: EstiloTema.minimalista,
  ),
  minimalClaro(
    Paleta(
      fondo: Color(0xFFF4F2EF),
      superficie: Colors.white,
      superficie2: Color(0xFFF1EEEA),
      texto: Color(0xFF232126),
      tenue: Color(0xFF59555D),
      borde: Color(0xFFE1DCD7),
      sombra: Colors.transparent,
      acento: Color(0xFF25222B),
      sobreAcento: Colors.white,
      error: Color(0xFFAB2E52),
      sobreError: Colors.white,
    ),
    Brightness.light,
    estilo: EstiloTema.minimalista,
  ),
  adaptativo(_paletaOscura, Brightness.dark, sigueSistema: true),
  minimalAdaptativo(
    _paletaMinimalOscura,
    Brightness.dark,
    estilo: EstiloTema.minimalista,
    sigueSistema: true,
  ),
  neoClaro(_paletaNeoClara, Brightness.light, estilo: EstiloTema.neomorfismo),
  neoOscuro(_paletaNeoOscura, Brightness.dark, estilo: EstiloTema.neomorfismo),
  neoAdaptativo(
    _paletaNeoOscura,
    Brightness.dark,
    estilo: EstiloTema.neomorfismo,
    sigueSistema: true,
  ),
  academicoClaro(
    _academicaClara,
    Brightness.light,
    estilo: EstiloTema.academico,
  ),
  academicoOscuro(
    _academicaOscura,
    Brightness.dark,
    estilo: EstiloTema.academico,
  ),
  academicoAdaptativo(
    _academicaOscura,
    Brightness.dark,
    estilo: EstiloTema.academico,
    sigueSistema: true,
  );

  const ModoTema(
    this.paleta,
    this.brillo, {
    this.estilo = EstiloTema.brutalista,
    this.sigueSistema = false,
  });

  final Paleta paleta;
  final Brightness brillo;
  final EstiloTema estilo;
  final bool sigueSistema;

  (Color, Color) get coloresAprobado {
    if (estilo == EstiloTema.academico) {
      return (verdeLaurelAcademico, marfilAcademico);
    }
    if (esBrutalista) return (Paleta.aprobado, Paleta.sobreAprobado);
    return brillo == Brightness.dark
        ? (const Color(0xFF184842), const Color(0xFFB6F6DC))
        : (const Color(0xFFDCF7EB), const Color(0xFF155A47));
  }

  Color get acentoSuave => esMinimalista
      ? (brillo == Brightness.dark
            ? const Color(0xFF3F3451)
            : const Color(0xFFF0E6FC))
      : Color.alphaBlend(
          paleta.acento.withValues(alpha: 0.12),
          paleta.superficie,
        );

  Color get textoLaurel => brillo == Brightness.dark
      ? const Color(0xFFBFD2AC)
      : verdeLaurelAcademico;

  bool get esAcademico => estilo == EstiloTema.academico;
  bool get esMinimalista => estilo == EstiloTema.minimalista;
  bool get esBrutalista => estilo == EstiloTema.brutalista;

  Apariencia get apariencia => sigueSistema
      ? Apariencia.adaptativo
      : brillo == Brightness.dark
      ? Apariencia.oscuro
      : Apariencia.claro;

  ModoTema conEstilo(EstiloTema nuevo) => _combinar(nuevo, apariencia);

  ModoTema conApariencia(Apariencia apariencia) =>
      _combinar(estilo, apariencia);

  ModoTema resolver(Brightness brilloSistema) => sigueSistema
      ? conApariencia(
          brilloSistema == Brightness.dark
              ? Apariencia.oscuro
              : Apariencia.claro,
        )
      : this;

  static ModoTema _combinar(EstiloTema estilo, Apariencia apariencia) =>
      values.firstWhere(
        (modo) => modo.estilo == estilo && modo.apariencia == apariencia,
      );

  static ModoTema desdeNombre(String? nombre) => switch (nombre) {
    'glassClaro' => minimalClaro,
    'glassOscuro' => minimalOscuro,
    'glassAdaptativo' => minimalAdaptativo,
    _ =>
      values.where((modo) => modo.name == nombre).firstOrNull ?? academicoClaro,
  };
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
    colorScheme: !modo.esBrutalista
        ? ColorScheme.fromSeed(
            seedColor: modo.esMinimalista
                ? const Color(0xFF6550C3)
                : paleta.acento,
            brightness: modo.brillo,
          ).copyWith(
            primary: paleta.acento,
            onPrimary: paleta.sobreAcento,
            surface: paleta.superficie,
            onSurface: paleta.texto,
            error: paleta.error,
            onError: paleta.sobreError,
          )
        : null,
    scaffoldBackgroundColor: paleta.fondo,
    useMaterial3: false,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: paleta.texto,
      selectionColor: paleta.acento.withValues(
        alpha: modo.esBrutalista ? 0.5 : 0.25,
      ),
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
