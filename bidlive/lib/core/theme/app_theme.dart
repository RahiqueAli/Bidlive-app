// lib/core/theme/app_theme.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color brand = Color(0xff7c32d5);
  static const Color primaryDark = Color(0xff491487);
  static const Color success = Color(0xFF4CAF50);
  static const Color error = Color(0xFFE53935);
  static const Color warning = Color(0xFFFF9800);

  static final lightTheme = _build(Brightness.light);
  static final darkTheme = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(seedColor: brand, brightness: brightness).copyWith(
      primary: dark ? const Color(0xffd8b4fe) : const Color(0xff6b21b6),
      onPrimary: dark ? const Color(0xff390065) : Colors.white,
      primaryContainer:
          dark ? const Color(0xff49236b) : const Color(0xffecddff),
      onPrimaryContainer:
          dark ? const Color(0xfff3e8ff) : const Color(0xff461476),
      secondary: dark ? const Color(0xff52e4b8) : const Color(0xff047857),
      onSecondary: dark ? const Color(0xff003829) : Colors.white,
      surface: dark ? const Color(0xff0d0b12) : const Color(0xfff8f7fc),
      surfaceContainerLow: dark ? const Color(0xff15121d) : Colors.white,
      surfaceContainer:
          dark ? const Color(0xff1e192a) : const Color(0xfff2eff8),
      surfaceContainerHigh:
          dark ? const Color(0xff29223a) : const Color(0xffeae5f4),
      onSurface: dark ? const Color(0xfff8fafc) : const Color(0xff211a30),
      onSurfaceVariant:
          dark ? const Color(0xffbeb7cf) : const Color(0xff5c536d),
      outlineVariant: dark ? const Color(0xff423951) : const Color(0xffd7cfe5),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    return base.copyWith(
      dividerColor: colors.outlineVariant,
      cardColor: colors.surfaceContainerLow,
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      )),
      textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.barlow(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: colors.onSurface,
        ),
        displayMedium: GoogleFonts.barlow(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
        headlineLarge: GoogleFonts.barlow(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
        headlineMedium: GoogleFonts.barlow(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        titleLarge: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        bodyLarge: GoogleFonts.poppins(fontSize: 15, color: colors.onSurface),
        bodyMedium:
            GoogleFonts.poppins(fontSize: 13, color: colors.onSurfaceVariant),
        bodySmall:
            GoogleFonts.poppins(fontSize: 11, color: colors.onSurfaceVariant),
      ),
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surfaceContainerLow,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.barlow(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
        foregroundColor: colors.onSurface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(0),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle:
              GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          side: BorderSide(color: colors.primary, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle:
              GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: error, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle:
            GoogleFonts.poppins(fontSize: 14, color: colors.onSurfaceVariant),
        hintStyle:
            GoogleFonts.poppins(fontSize: 14, color: colors.onSurfaceVariant),
      ),
    );
  }
}

extension BidLiveTheme on BuildContext {
  ColorScheme get palette => Theme.of(this).colorScheme;
}
