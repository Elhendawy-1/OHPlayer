import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Obsidian & Ice Titanium — Pure #000000 OLED Cinema Palette
/// matching OH Player Android v1.0.0.
class OHPalette {
  const OHPalette._();

  static const Color trueBlack = Color(0xFF000000);
  static const Color surfaceLow = Color(0xFF0B0C10);
  static const Color surfaceCard = Color(0xFF12141B);
  static const Color surfaceElevated = Color(0xFF1A1D27);
  static const Color glassFill = Color(0xEB0E1017);
  static const Color glassStroke = Color(0x1FFFFFFF);
  static const Color borderHairline = Color(0x1AFFFFFF);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFA0AAC0);
  static const Color textMuted = Color(0xFF6E778C);

  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color galaxyBlue = Color(0xFF4C9AFF);
  static const Color cinemaRed = Color(0xFFE5394D);
  static const Color warmGold = Color(0xFFEAB308);
  static const Color emeraldMint = Color(0xFF10B981);
  static const Color electricCyan = Color(0xFF22D3EE);
  static const Color royalViolet = Color(0xFFC084FC);
  static const Color sunsetOrange = Color(0xFFFB923C);
  static const Color neonRose = Color(0xFFF472B6);
  static const Color iceTitanium = Color(0xFFE2E8F0);
  static const Color successGreen = Color(0xFF22C55E);
}

extension AccentPresetColor on AccentPreset {
  Color get color => switch (this) {
        AccentPreset.galaxyBlue => OHPalette.galaxyBlue,
        AccentPreset.cinemaRed => OHPalette.cinemaRed,
        AccentPreset.warmGold => OHPalette.warmGold,
        AccentPreset.emeraldMint => OHPalette.emeraldMint,
        AccentPreset.electricCyan => OHPalette.electricCyan,
        AccentPreset.royalViolet => OHPalette.royalViolet,
        AccentPreset.sunsetOrange => OHPalette.sunsetOrange,
        AccentPreset.neonRose => OHPalette.neonRose,
        AccentPreset.iceTitanium => OHPalette.iceTitanium,
      };
}

class OHTheme {
  const OHTheme._();

  static ThemeData dark(AccentPreset accentPreset) {
    final accent = accentPreset.color;
    final colorScheme = ColorScheme.dark(
      primary: accent,
      onPrimary: Colors.black,
      primaryContainer: accent.withValues(alpha: 0.16),
      onPrimaryContainer: accent,
      secondary: OHPalette.textSecondary,
      onSecondary: OHPalette.textPrimary,
      surface: OHPalette.trueBlack,
      onSurface: OHPalette.textPrimary,
      surfaceContainerLowest: OHPalette.trueBlack,
      surfaceContainerLow: OHPalette.surfaceLow,
      surfaceContainer: OHPalette.surfaceCard,
      surfaceContainerHigh: OHPalette.surfaceElevated,
      outline: OHPalette.borderHairline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: OHPalette.trueBlack,
      canvasColor: OHPalette.trueBlack,
      cardColor: OHPalette.surfaceCard,
      dividerColor: OHPalette.borderHairline,
      appBarTheme: const AppBarTheme(
        backgroundColor: OHPalette.trueBlack,
        foregroundColor: OHPalette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: accent,
        scaffoldBackgroundColor: OHPalette.trueBlack,
        barBackgroundColor: OHPalette.glassFill,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 28,
          height: 1.2,
          letterSpacing: -0.5,
          color: OHPalette.textPrimary,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 18,
          height: 1.33,
          color: OHPalette.textPrimary,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          height: 1.33,
          color: OHPalette.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontWeight: FontWeight.w400,
          fontSize: 14,
          height: 1.42,
          color: OHPalette.textSecondary,
        ),
        labelMedium: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
          height: 1.33,
          letterSpacing: 0.3,
          color: OHPalette.textSecondary,
        ),
      ),
    );
  }
}
