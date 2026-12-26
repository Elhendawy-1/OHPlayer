import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import 'oh_design_tokens.dart';

export 'oh_design_tokens.dart';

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

  static Color resolveAccent(
    AccentPreset accentPreset, {
    int? customAccentHex,
  }) {
    if (customAccentHex != null) {
      return Color(customAccentHex | 0xFF000000);
    }
    return accentPreset.color;
  }

  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  static Color contrastSafeOnColor(Color color) {
    final blackRatio = contrastRatio(color, Colors.black);
    final whiteRatio = contrastRatio(color, Colors.white);
    return blackRatio >= whiteRatio ? Colors.black : Colors.white;
  }

  static ThemeData amoled(
    AccentPreset accentPreset, {
    int? customAccentHex,
    bool highContrastMode = false,
  }) {
    final accent =
        resolveAccent(accentPreset, customAccentHex: customAccentHex);
    final tokens = OHThemeColors.amoled(
      accent: accent,
      highContrast: highContrastMode,
    );
    return _buildTheme(
      brightness: Brightness.dark,
      tokens: tokens,
    );
  }

  static ThemeData dark(
    AccentPreset accentPreset, {
    int? customAccentHex,
    bool highContrastMode = false,
  }) {
    final accent =
        resolveAccent(accentPreset, customAccentHex: customAccentHex);
    final tokens = OHThemeColors.dark(
      accent: accent,
      highContrast: highContrastMode,
    );
    return _buildTheme(
      brightness: Brightness.dark,
      tokens: tokens,
    );
  }

  static ThemeData light(
    AccentPreset accentPreset, {
    int? customAccentHex,
    bool highContrastMode = false,
  }) {
    final accent =
        resolveAccent(accentPreset, customAccentHex: customAccentHex);
    final tokens = OHThemeColors.light(
      accent: accent,
      highContrast: highContrastMode,
    );
    return _buildTheme(
      brightness: Brightness.light,
      tokens: tokens,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required OHThemeColors tokens,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: contrastSafeOnColor(tokens.accent),
      primaryContainer: tokens.accent.withValues(alpha: isDark ? 0.16 : 0.12),
      onPrimaryContainer: tokens.accent,
      secondary: tokens.textSecondary,
      onSecondary: tokens.textPrimary,
      error: tokens.danger,
      onError: contrastSafeOnColor(tokens.danger),
      surface: tokens.background,
      onSurface: tokens.textPrimary,
      surfaceContainerLowest: tokens.background,
      surfaceContainerLow: tokens.surfaceLow,
      surfaceContainer: tokens.surfaceCard,
      surfaceContainerHigh: tokens.surfaceElevated,
      outline: tokens.borderHairline,
    );

    final onAccent = contrastSafeOnColor(tokens.accent);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.background,
      canvasColor: tokens.background,
      cardColor: tokens.surfaceCard,
      dividerColor: tokens.borderHairline,
      extensions: [tokens],
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.accent;
          return isDark
              ? const Color(0xFF2A2F3D)
              : const Color(0xFFCBD5E1);
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onAccent;
          return isDark
              ? const Color(0xFFB4BED2)
              : const Color(0xFFFFFFFF);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return isDark
              ? const Color(0x3DFFFFFF)
              : const Color(0x330F172A);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceCard,
        selectedColor: tokens.accent.withValues(alpha: isDark ? 0.20 : 0.14),
        side: BorderSide(color: tokens.borderHairline),
        labelStyle: TextStyle(color: tokens.textPrimary, fontSize: 13),
        secondaryLabelStyle: TextStyle(color: tokens.accent, fontSize: 13),
        checkmarkColor: tokens.accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OHRadii.pill),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return tokens.accent.withValues(alpha: isDark ? 0.22 : 0.14);
            }
            return tokens.surfaceCard;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return tokens.accent;
            return tokens.textSecondary;
          }),
          side: WidgetStatePropertyAll(
            BorderSide(color: tokens.borderHairline),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 18,
          color: tokens.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontSize: 14,
          color: tokens.textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OHRadii.lg),
          side: BorderSide(color: tokens.borderHairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surfaceLow,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: tokens.surfaceLow,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(OHRadii.xl),
          ),
          side: BorderSide(color: tokens.borderHairline),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.borderHairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.background,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: tokens.accent,
        scaffoldBackgroundColor: tokens.background,
        barBackgroundColor: tokens.glassFill,
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 28,
          height: 1.2,
          letterSpacing: -0.5,
          color: tokens.textPrimary,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 18,
          height: 1.33,
          color: tokens.textPrimary,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          height: 1.33,
          color: tokens.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontWeight: FontWeight.w400,
          fontSize: 14,
          height: 1.42,
          color: tokens.textSecondary,
        ),
        labelMedium: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
          height: 1.33,
          letterSpacing: 0.3,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}
