import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens iz HTML prototipa (Beogradski Maraton — RunTrack UI).
abstract class AppColors {
  // --- Dark theme ---
  static const Color darkBgApp = Color(0xFF0B0E0A);
  static const Color darkBgCard = Color(0xFF151914);
  static const Color darkBgCardHover = Color(0xFF1B2019);
  static const Color darkBgPill = Color(0xFF1D221B);
  static const Color darkMapBg = Color(0xFF121611);

  // --- Light theme --- improved with warmer, more distinct colors
  static const Color lightBgApp = Color(0xFFF5F7F9);
  static const Color lightBgCard = Color(0xFFFFFFFF);
  static const Color lightBgCardHover = Color(0xFFF9FBFC);
  static const Color lightBgPill = Color(0xFFF0F4F8);
  static const Color lightMapBg = Color(0xFFFAFBFC);

  // --- Brand ---
  static const Color limeDark = Color(0xFF101605);
  static const Color lime = Color(0xFFC6F142);
  static const Color danger = Color(0xFFFF6B57);
  static const Color dangerSoft = Color(0x24FF6B57);

  // --- Text ---
  static const Color darkTextMain = Color(0xFFF4F7EE);
  static const Color darkTextMuted = Color(0xFF8E9689);
  static const Color lightTextMain = Color(0xFF111707);
  static const Color lightTextMuted = Color(0xFF4A4A4A); // improved from 5C6556

  // --- Border ---
  static const Color darkBorder = Color(0x14F4F7EE);
  static const Color lightBorder = Color(0x212121); // improved from 1A111707
  static const Color borderStrong = Color(0x59C6F142);
}

/// Theme-aware pristup tokenima, npr. `context.bgCard`, `context.textMuted`.
///
/// Vraća vrednost za aktivni [Brightness] pa isti widget radi u dark i light
/// temi bez grananja po komponentama.
extension AppThemeTokens on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get bgApp => isDarkMode ? AppColors.darkBgApp : AppColors.lightBgApp;
  Color get bgCard => isDarkMode ? AppColors.darkBgCard : AppColors.lightBgCard;
  Color get bgCardHover =>
      isDarkMode ? AppColors.darkBgCardHover : AppColors.lightBgCardHover;
  Color get bgPill => isDarkMode ? AppColors.darkBgPill : AppColors.lightBgPill;
  Color get mapBg => isDarkMode ? AppColors.darkMapBg : AppColors.lightMapBg;

  Color get textMain =>
      isDarkMode ? AppColors.darkTextMain : AppColors.lightTextMain;
  Color get textMuted =>
      isDarkMode ? AppColors.darkTextMuted : AppColors.lightTextMuted;

  Color get border => isDarkMode ? AppColors.darkBorder : AppColors.lightBorder;

  Color get mapGrid =>
      isDarkMode ? const Color(0x0AFFFFFF) : const Color(0x0F111707);
  Color get mapRiver =>
      isDarkMode ? const Color(0x12C6F142) : const Color(0x297AB300);
  Color get mapRouteMuted =>
      isDarkMode ? const Color(0x47F4F7EE) : const Color(0x47111707);
  Color get shadowColor =>
      isDarkMode ? const Color(0x65000000) : const Color(0x29111707);
}

class AppTheme {
  static ThemeData darkTheme() {
    return _buildTheme(
      brightness: Brightness.dark,
      bgApp: AppColors.darkBgApp,
      bgCard: AppColors.darkBgCard,
      bgCardHover: AppColors.darkBgCardHover,
      bgPill: AppColors.darkBgPill,
      bgBottom: AppColors.darkBgApp,
      mapBg: AppColors.darkMapBg,
      textMain: AppColors.darkTextMain,
      textMuted: AppColors.darkTextMuted,
      border: AppColors.darkBorder,
      mapGrid: const Color(0x0AFFFFFF),
      mapRiver: const Color(0x12C6F142),
      mapRouteMuted: const Color(0x47F4F7EE),
      shadowColor: const Color(0x65000000),
    );
  }

  static ThemeData lightTheme() {
    return _buildTheme(
      brightness: Brightness.light,
      bgApp: AppColors.lightBgApp,
      bgCard: AppColors.lightBgCard,
      bgCardHover: AppColors.lightBgCardHover,
      bgPill: AppColors.lightBgPill,
      bgBottom: AppColors.lightBgApp,
      mapBg: AppColors.lightMapBg,
      textMain: AppColors.lightTextMain,
      textMuted: AppColors.lightTextMuted,
      border: AppColors.lightBorder,
      mapGrid: const Color(0x0F111707),
      mapRiver: const Color(0x297AB300),
      mapRouteMuted: const Color(0x47111707),
      shadowColor: const Color(0x29111707),
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color bgApp,
    required Color bgCard,
    required Color bgCardHover,
    required Color bgPill,
    required Color bgBottom,
    required Color mapBg,
    required Color textMain,
    required Color textMuted,
    required Color border,
    required Color mapGrid,
    required Color mapRiver,
    required Color mapRouteMuted,
    required Color shadowColor,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.lime,
      brightness: brightness,
      primary: AppColors.lime,
      surface: bgCard,
      error: AppColors.danger,
    );

    final radius = BorderRadius.circular(12);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgApp,
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
          bodyColor: textMain,
          displayColor: textMain,
        ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.limeDark,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.lime,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgCard,
        hintStyle: TextStyle(color: textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.lime, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.danger),
        ),
      ),
    );
  }
}
