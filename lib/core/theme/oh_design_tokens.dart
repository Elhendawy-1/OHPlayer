import 'package:flutter/material.dart';

class OHSpacing {
  const OHSpacing._();

  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 32.0;
  static const double screenHorizontal = 16.0;
  static const double bottomNavClearance = 104.0;
}

class OHRadii {
  const OHRadii._();

  static const double xs = 6.0;
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 18.0;
  static const double xl = 24.0;
  static const double pill = 999.0;
}

class OHMotion {
  const OHMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeInOutCubic;
}

@immutable
class OHThemeColors extends ThemeExtension<OHThemeColors> {
  const OHThemeColors({
    required this.background,
    required this.surfaceLow,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.glassFill,
    required this.glassStroke,
    required this.borderHairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Color background;
  final Color surfaceLow;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color glassFill;
  final Color glassStroke;
  final Color borderHairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color danger;

  static Color _contrastOnColor(Color color) {
    final brightness = ThemeData.estimateBrightnessForColor(color);
    return brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  factory OHThemeColors.amoled({
    Color accent = const Color(0xFF4C9AFF),
    bool highContrast = false,
  }) {
    return OHThemeColors(
      background: const Color(0xFF000000),
      surfaceLow: const Color(0xFF0B0C10),
      surfaceCard: const Color(0xFF12141B),
      surfaceElevated: const Color(0xFF1A1D27),
      glassFill: const Color(0xEB0E1017),
      glassStroke: highContrast
          ? const Color(0x4DFFFFFF)
          : const Color(0x1FFFFFFF),
      borderHairline: highContrast
          ? const Color(0x40FFFFFF)
          : const Color(0x1AFFFFFF),
      textPrimary: const Color(0xFFF8FAFC),
      textSecondary: highContrast
          ? const Color(0xFFD6DEEC)
          : const Color(0xFFA0AAC0),
      textMuted: highContrast
          ? const Color(0xFFA8B3C9)
          : const Color(0xFF6E778C),
      accent: accent,
      onAccent: _contrastOnColor(accent),
      success: const Color(0xFF22C55E),
      warning: const Color(0xFFEAB308),
      danger: const Color(0xFFE5394D),
    );
  }

  factory OHThemeColors.dark({
    Color accent = const Color(0xFF4C9AFF),
    bool highContrast = false,
  }) {
    return OHThemeColors(
      background: const Color(0xFF0E1117),
      surfaceLow: const Color(0xFF141821),
      surfaceCard: const Color(0xFF1A1F2B),
      surfaceElevated: const Color(0xFF232A3A),
      glassFill: const Color(0xEB151A24),
      glassStroke: highContrast
          ? const Color(0x52FFFFFF)
          : const Color(0x24FFFFFF),
      borderHairline: highContrast
          ? const Color(0x42FFFFFF)
          : const Color(0x1FFFFFFF),
      textPrimary: const Color(0xFFF4F7FB),
      textSecondary: highContrast
          ? const Color(0xFFD5DDEA)
          : const Color(0xFFA5B0C6),
      textMuted: highContrast
          ? const Color(0xFFA8B4CA)
          : const Color(0xFF738099),
      accent: accent,
      onAccent: _contrastOnColor(accent),
      success: const Color(0xFF22C55E),
      warning: const Color(0xFFEAB308),
      danger: const Color(0xFFEF4444),
    );
  }

  factory OHThemeColors.light({
    Color accent = const Color(0xFF2563EB),
    bool highContrast = false,
  }) {
    return OHThemeColors(
      background: const Color(0xFFF6F7FA),
      surfaceLow: const Color(0xFFFFFFFF),
      surfaceCard: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFECEFF5),
      glassFill: const Color(0xEBFFFFFF),
      glassStroke: highContrast
          ? const Color(0x3D0F172A)
          : const Color(0x1A0F172A),
      borderHairline: highContrast
          ? const Color(0x380F172A)
          : const Color(0x140F172A),
      textPrimary: const Color(0xFF0F172A),
      textSecondary: highContrast
          ? const Color(0xFF1E293B)
          : const Color(0xFF475569),
      textMuted: highContrast
          ? const Color(0xFF334155)
          : const Color(0xFF64748B),
      accent: accent,
      onAccent: _contrastOnColor(accent),
      success: const Color(0xFF16A34A),
      warning: const Color(0xFFCA8A04),
      danger: const Color(0xFFDC2626),
    );
  }

  @override
  OHThemeColors copyWith({
    Color? background,
    Color? surfaceLow,
    Color? surfaceCard,
    Color? surfaceElevated,
    Color? glassFill,
    Color? glassStroke,
    Color? borderHairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? success,
    Color? warning,
    Color? danger,
  }) {
    return OHThemeColors(
      background: background ?? this.background,
      surfaceLow: surfaceLow ?? this.surfaceLow,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      glassFill: glassFill ?? this.glassFill,
      glassStroke: glassStroke ?? this.glassStroke,
      borderHairline: borderHairline ?? this.borderHairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
    );
  }

  @override
  OHThemeColors lerp(ThemeExtension<OHThemeColors>? other, double t) {
    if (other is! OHThemeColors) return this;
    return OHThemeColors(
      background: Color.lerp(background, other.background, t)!,
      surfaceLow: Color.lerp(surfaceLow, other.surfaceLow, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassStroke: Color.lerp(glassStroke, other.glassStroke, t)!,
      borderHairline: Color.lerp(borderHairline, other.borderHairline, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension OHThemeContextX on BuildContext {
  OHThemeColors get ohColors =>
      Theme.of(this).extension<OHThemeColors>() ?? OHThemeColors.amoled();
}
