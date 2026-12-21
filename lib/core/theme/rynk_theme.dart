import 'package:flutter/material.dart';

import 'rynk_theme_palette.dart';

/// Identidad visual oficial de Rynk (by ShaMynKet).
/// Paleta estricta: morado protagonista + negro profundo + azul oscuro.
/// Sin neones baratos ni otros colores dominantes.
class RynkColors {
  RynkColors._();

  static const Color pitchBlack = Color(0xFF07050C);
  static const Color obsidian = Color(0xFF0D0A16);
  static const Color darkNavy = Color(0xFF0E1428);
  static const Color midnightBlue = Color(0xFF151D3B);
  static const Color surfaceCard = Color(0xFF141126);
  static const Color surfaceElevated = Color(0xFF1C1736);

  // Morado protagonista
  static const Color purpleDeep = Color(0xFF4C1D95);
  static const Color purplePrimary = Color(0xFF7B3FE4);
  static const Color purpleBright = Color(0xFF9B5CFF);
  static const Color lavenderGlow = Color(0xFFC4A1FF);
  static const Color lavenderSoft = Color(0xFFE9DDFF);

  // Textos y bordes sobrios
  static const Color textPrimary = Color(0xFFF5F2FF);
  static const Color textSecondary = Color(0xFFB5A9D6);
  static const Color textMuted = Color(0xFF7C7199);
  static const Color borderSubtle = Color(0xFF2B224B);
  static const Color borderGlow = Color(0xFF8C52FF);

  // Semánticos estrictamente libres de rojo (morado intenso, lavanda brillante, azul eléctrico)
  static const Color electricBlue = Color(0xFF4F8BFF);
  static const Color spaceCyan = Color(0xFF38BDF8);
  static const Color warningMuted = Color(0xFFA78BFA);
  static const Color dangerMuted = electricBlue;
  static const Color successMuted = Color(0xFF8B6BFF);

  static const LinearGradient spaceBackground = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      pitchBlack,
      obsidian,
      darkNavy,
      Color(0xFF180E30),
    ],
  );

  static const LinearGradient purpleCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF231347),
      Color(0xFF131936),
    ],
  );
}

class RynkTheme {
  RynkTheme._();

  static ThemeData build({
    RynkThemePalette? palette,
    Color? specialAccent,
  }) {
    final active = palette ?? RynkThemePalette.moradoRynk;
    final accent = specialAccent ?? active.accent;
    final colorScheme = ColorScheme.dark(
      primary: accent,
      onPrimary: Colors.white,
      secondary: active.glow,
      onSecondary: active.background,
      tertiary: active.surfaceElevated,
      surface: active.background,
      onSurface: RynkColors.textPrimary,
      surfaceContainerHighest: active.surfaceElevated,
      outline: active.borderSubtle,
      error: RynkColors.dangerMuted,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: active.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: RynkColors.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
        iconTheme: IconThemeData(color: RynkColors.lavenderSoft),
      ),
      cardTheme: CardThemeData(
        color: RynkColors.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RynkColors.borderSubtle, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RynkColors.lavenderSoft,
          side: BorderSide(color: accent.withValues(alpha: 0.7)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RynkColors.surfaceCard,
        hintStyle: const TextStyle(color: RynkColors.textMuted),
        labelStyle: const TextStyle(color: RynkColors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: RynkColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: RynkColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: RynkColors.obsidian,
        indicatorColor: accent.withValues(alpha: 0.25),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? RynkColors.lavenderSoft : RynkColors.textMuted,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: RynkColors.obsidian,
        indicatorColor: accent.withValues(alpha: 0.28),
        selectedIconTheme: const IconThemeData(color: RynkColors.lavenderSoft),
        unselectedIconTheme: const IconThemeData(color: RynkColors.textMuted),
        selectedLabelTextStyle: const TextStyle(
          color: RynkColors.lavenderSoft,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: RynkColors.textMuted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RynkColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: RynkColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: accent.withValues(alpha: 0.6)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Breakpoint unificado para adaptar la UI entre celulares y tablets Android.
bool isTabletLayout(BoxConstraints constraints) => constraints.maxWidth >= 720;
