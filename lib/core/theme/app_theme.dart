import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'palettes.dart';

/// Pixel font for little labels and headers (the "Daily Quest" feel);
/// Nunito everywhere else, because long reading needs a soft, round font.
TextStyle pixel(double size, {Color? color, FontWeight weight = FontWeight.w600}) =>
    GoogleFonts.pixelifySans(fontSize: size, color: color, fontWeight: weight, letterSpacing: 0.6);

ThemeData buildTheme(AppPalette p) {
  final scheme = ColorScheme.fromSeed(seedColor: p.primary, brightness: p.brightness).copyWith(
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.secondary,
    surface: p.paper,
    onSurface: p.ink,
    onSurfaceVariant: p.inkSoft,
    outline: p.border,
    outlineVariant: p.border,
    error: p.danger,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: p.brightness);
  final text = GoogleFonts.nunitoTextTheme(base.textTheme).apply(bodyColor: p.ink, displayColor: p.ink);
  final radius = BorderRadius.circular(16);

  return base.copyWith(
    scaffoldBackgroundColor: p.background,
    textTheme: text,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: pixel(20, color: p.ink),
    ),
    cardTheme: CardThemeData(
      color: p.paper,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: p.border, width: 1.5),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.border, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.primary, width: 2),
      ),
      hintStyle: TextStyle(color: p.inkSoft),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.nunito(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(48, 50),
        side: BorderSide(color: p.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.nunito(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: p.paper,
      selectedColor: p.tint(0),
      side: BorderSide(color: p.border),
      labelStyle: GoogleFonts.nunito(color: p.ink, fontWeight: FontWeight.w600),
      shape: const StadiumBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.paper,
      indicatorColor: p.tint(0),
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(
        GoogleFonts.nunito(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.ink : p.inkSoft),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: GoogleFonts.nunito(color: p.background, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: p.background),
  );
}
