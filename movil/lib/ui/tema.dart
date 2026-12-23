import 'package:flutter/material.dart';

import '../datos/registros.dart';

/// Paleta del sistema, la misma de la web: azul marino con el dorado del logo y un color por sección.
abstract final class Colores {
  static const navy = Color(0xFF0F1F4D);
  static const navy2 = Color(0xFF162961);
  static const nocheTexto = Color(0xFFB9C5E8);
  static const oro = Color(0xFFF5B700);
  static const oroTexto = Color(0xFF231A00);
  static const azul = Color(0xFF1D3A86);
  static const suave = Color(0xFFE6EBF8);
  static const fondo = Color(0xFFEEF1F7);
  static const linea = Color(0xFFE0E5F0);
  static const lineaFuerte = Color(0xFFBCC5DA);
  static const tenue = Color(0xFF5B6685);
  static const texto = Color(0xFF121C3D);
  static const evangelismo = Color(0xFF2563EB);
  static const cultos = Color(0xFF059669);
  static const vis = Color(0xFFEA580C);
  static const amigos = Color(0xFFDB2777);
  static const casos = Color(0xFF0891B2);
  static const informes = Color(0xFF7C3AED);
  static const peligro = Color(0xFFDC2626);
}

Color colorSeccion(SeccionRegistro s) => switch (s) {
      SeccionRegistro.cultos => Colores.cultos,
      SeccionRegistro.bis => Colores.vis,
      SeccionRegistro.amigos => Colores.amigos,
      SeccionRegistro.evangelismo => Colores.evangelismo,
    };

/// Color de una cifra grande de sección, en un tono que se lee (4.5:1) sobre su tarjeta clara u oscura.
Color colorCifra(Color seccion, Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  return switch (seccion) {
    Colores.evangelismo => Color(oscuro ? 0xFF93C5FD : 0xFF1D4ED8),
    Colores.cultos => Color(oscuro ? 0xFF34D399 : 0xFF065F46),
    Colores.vis => Color(oscuro ? 0xFFFB923C : 0xFF9A3412),
    _ => seccion,
  };
}

const letraTitulo = 'BricolageGrotesque';

/// Tema de la app: azul noche en las barras, dorado en la acción principal (FilledButton) y azul en lo demás.
ThemeData temaIpuc({Brightness brillo = Brightness.light}) {
  final oscuro = brillo == Brightness.dark;
  final azul = oscuro ? const Color(0xFFA9C1FF) : Colores.azul;
  final superficie = oscuro ? const Color(0xFF121D42) : Colors.white;
  final texto = oscuro ? const Color(0xFFEEF2FB) : Colores.texto;
  final esquema = ColorScheme.fromSeed(
    seedColor: Colores.azul,
    brightness: brillo,
    primary: azul,
    onPrimary: oscuro ? const Color(0xFF0A1433) : Colors.white,
    secondaryContainer: oscuro ? const Color(0xFF1C2A5A) : Colores.suave,
    onSecondaryContainer: oscuro ? const Color(0xFFEEF2FB) : Colores.azul,
    surface: superficie,
    onSurface: texto,
    onSurfaceVariant: oscuro ? Colores.nocheTexto : Colores.tenue,
    // Hojas, diálogos, menús y calendarios del color de las tarjetas, sin el tinte lila de Material.
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: superficie,
    surfaceContainerLow: superficie,
    surfaceContainer: superficie,
    surfaceContainerHigh: superficie,
    surfaceContainerHighest: oscuro ? const Color(0xFF1C2A5A) : Colores.suave,
    error: oscuro ? const Color(0xFFF87171) : Colores.peligro,
  );
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final borde = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: oscuro ? Colors.white24 : Colores.lineaFuerte, width: 1.5));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'HankenGrotesk',
    colorScheme: esquema,
    scaffoldBackgroundColor: oscuro ? const Color(0xFF0A1433) : Colores.fondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colores.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: letraTitulo, fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colores.navy,
      indicatorColor: Colores.oro,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith((e) => IconThemeData(color: e.contains(WidgetState.selected) ? Colores.oroTexto : Colores.nocheTexto)),
      labelTextStyle: WidgetStateProperty.resolveWith((e) => TextStyle(
          fontFamily: 'HankenGrotesk', fontSize: 12, fontWeight: FontWeight.w600, color: e.contains(WidgetState.selected) ? Colors.white : Colores.nocheTexto)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: superficie,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: oscuro ? Colors.white12 : Colores.linea)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: borde,
      enabledBorder: borde,
      focusedBorder: borde.copyWith(borderSide: BorderSide(color: azul, width: 2)),
      errorBorder: borde.copyWith(borderSide: BorderSide(color: esquema.error, width: 1.5)),
      focusedErrorBorder: borde.copyWith(borderSide: BorderSide(color: esquema.error, width: 2)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colores.oro,
        foregroundColor: Colores.oroTexto,
        minimumSize: const Size.fromHeight(50),
        shape: forma,
        textStyle: const TextStyle(fontFamily: 'HankenGrotesk', fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: azul,
        minimumSize: const Size.fromHeight(50),
        shape: forma,
        side: BorderSide(color: azul, width: 1.5),
        textStyle: const TextStyle(fontFamily: 'HankenGrotesk', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colores.navy,
      contentTextStyle: const TextStyle(fontFamily: 'HankenGrotesk', fontSize: 14, color: Colors.white),
      shape: forma,
    ),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99))),
  );
}
