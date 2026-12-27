import 'package:flutter/foundation.dart';

enum AppThemeMode {
  system('system'),
  light('light'),
  dark('dark'),
  amoled('amoled');

  const AppThemeMode(this.key);
  final String key;

  static AppThemeMode fromKey(String? key) {
    return AppThemeMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AppThemeMode.amoled,
    );
  }
}

enum LayoutDensity {
  comfortable('comfortable'),
  compact('compact');

  const LayoutDensity(this.key);
  final String key;

  static LayoutDensity fromKey(String? key) {
    return LayoutDensity.values.firstWhere(
      (e) => e.key == key,
      orElse: () => LayoutDensity.comfortable,
    );
  }
}

enum ThumbnailSize {
  small('small'),
  medium('medium'),
  large('large');

  const ThumbnailSize(this.key);
  final String key;

  static ThumbnailSize fromKey(String? key) {
    return ThumbnailSize.values.firstWhere(
      (e) => e.key == key,
      orElse: () => ThumbnailSize.medium,
    );
  }
}

enum NavBarStyle {
  floatingPill('floating_pill'),
  dockedBar('docked_bar');

  const NavBarStyle(this.key);
  final String key;

  static NavBarStyle fromKey(String? key) {
    return NavBarStyle.values.firstWhere(
      (e) => e.key == key,
      orElse: () => NavBarStyle.floatingPill,
    );
  }
}

enum SkipSilenceMode {
  smartJump('smart_jump'),
  smoothRamp('smooth_ramp');

  const SkipSilenceMode(this.key);
  final String key;

  static SkipSilenceMode fromKey(String? key) {
    return SkipSilenceMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => SkipSilenceMode.smartJump,
    );
  }
}

enum SkipSilenceSensitivity {
  low('low', -42.0),
  balanced('balanced', -34.0),
  high('high', -26.0);

  const SkipSilenceSensitivity(this.key, this.thresholdDb);
  final String key;
  final double thresholdDb;

  static SkipSilenceSensitivity fromKey(String? key) {
    return SkipSilenceSensitivity.values.firstWhere(
      (e) => e.key == key,
      orElse: () => SkipSilenceSensitivity.balanced,
    );
  }
}

@immutable
class SkipSilenceConfig {
  const SkipSilenceConfig({
    this.enabled = false,
    this.mode = SkipSilenceMode.smartJump,
    this.sensitivity = SkipSilenceSensitivity.balanced,
    this.minSilenceMs = 650,
    this.retainedPauseMs = 200,
    this.speechPaddingMs = 150,
    this.musicAware = true,
  });

  final bool enabled;
  final SkipSilenceMode mode;
  final SkipSilenceSensitivity sensitivity;
  final int minSilenceMs;
  final int retainedPauseMs;
  final int speechPaddingMs;
  final bool musicAware;

  SkipSilenceConfig copyWith({
    bool? enabled,
    SkipSilenceMode? mode,
    SkipSilenceSensitivity? sensitivity,
    int? minSilenceMs,
    int? retainedPauseMs,
    int? speechPaddingMs,
    bool? musicAware,
  }) {
    return SkipSilenceConfig(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      sensitivity: sensitivity ?? this.sensitivity,
      minSilenceMs: minSilenceMs ?? this.minSilenceMs,
      retainedPauseMs: retainedPauseMs ?? this.retainedPauseMs,
      speechPaddingMs: speechPaddingMs ?? this.speechPaddingMs,
      musicAware: musicAware ?? this.musicAware,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SkipSilenceConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          mode == other.mode &&
          sensitivity == other.sensitivity &&
          minSilenceMs == other.minSilenceMs &&
          retainedPauseMs == other.retainedPauseMs &&
          speechPaddingMs == other.speechPaddingMs &&
          musicAware == other.musicAware;

  @override
  int get hashCode => Object.hash(
        enabled,
        mode,
        sensitivity,
        minSilenceMs,
        retainedPauseMs,
        speechPaddingMs,
        musicAware,
      );
}

enum AccentPreset {
  galaxyBlue('galaxy_blue'),
  cinemaRed('cinema_red'),
  warmGold('warm_gold'),
  emeraldMint('emerald_mint'),
  electricCyan('electric_cyan'),
  royalViolet('royal_violet'),
  sunsetOrange('sunset_orange'),
  neonRose('neon_rose'),
  iceTitanium('ice_titanium');

  const AccentPreset(this.key);
  final String key;

  static AccentPreset fromKey(String? key) {
    return AccentPreset.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AccentPreset.galaxyBlue,
    );
  }
}

enum AppLanguage {
  english('en'),
  arabic('ar');

  const AppLanguage(this.tag);
  final String tag;

  static AppLanguage fromTag(String? tag) {
    if (tag != null && tag.toLowerCase().startsWith('ar')) {
      return AppLanguage.arabic;
    }
    return AppLanguage.english;
  }
}

enum AudioSoundMode {
  standard('standard'),
  dialogue('dialogue'),
  night('night');

  const AudioSoundMode(this.key);
  final String key;

  static AudioSoundMode fromKey(String? key) {
    return AudioSoundMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AudioSoundMode.standard,
    );
  }
}

enum DecoderMode {
  autoHwPlus('auto_hw_plus'),
  hardware('hw'),
  software('sw');

  const DecoderMode(this.key);
  final String key;

  String get shortLabel => switch (this) {
        DecoderMode.autoHwPlus => 'HW+',
        DecoderMode.hardware => 'HW',
        DecoderMode.software => 'SW',
      };

  DecoderMode next() => switch (this) {
        DecoderMode.autoHwPlus => DecoderMode.software,
        DecoderMode.software => DecoderMode.hardware,
        DecoderMode.hardware => DecoderMode.autoHwPlus,
      };

  String mpvHwdecForPlatform({required bool isIos, required bool isAndroid}) {
    return switch (this) {
      DecoderMode.autoHwPlus => 'auto-safe',
      DecoderMode.hardware =>
        isIos ? 'videotoolbox' : (isAndroid ? 'mediacodec-copy' : 'auto'),
      DecoderMode.software => 'no',
    };
  }

  String? explicitMpvHwdecForPlatform({
    required bool isIos,
    required bool isAndroid,
  }) {
    if (this == DecoderMode.autoHwPlus) return null;
    return mpvHwdecForPlatform(isIos: isIos, isAndroid: isAndroid);
  }

  String? get explicitMpvHwdec {
    if (kIsWeb) return null;
    return explicitMpvHwdecForPlatform(
      isIos: defaultTargetPlatform == TargetPlatform.iOS,
      isAndroid: defaultTargetPlatform == TargetPlatform.android,
    );
  }

  String get mpvHwdec {
    if (kIsWeb) return 'auto-safe';
    return mpvHwdecForPlatform(
      isIos: defaultTargetPlatform == TargetPlatform.iOS,
      isAndroid: defaultTargetPlatform == TargetPlatform.android,
    );
  }

  static DecoderMode fromKey(String? key) {
    return DecoderMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => DecoderMode.autoHwPlus,
    );
  }
}

enum VideoResizeMode {
  fit('fit'),
  crop('crop'),
  stretch('stretch');

  const VideoResizeMode(this.key);
  final String key;

  VideoResizeMode next() => switch (this) {
        VideoResizeMode.fit => VideoResizeMode.crop,
        VideoResizeMode.crop => VideoResizeMode.stretch,
        VideoResizeMode.stretch => VideoResizeMode.fit,
      };

  static VideoResizeMode fromKey(String? key) {
    return VideoResizeMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => VideoResizeMode.fit,
    );
  }
}

enum FlipMode {
  none('none'),
  horizontal('h'),
  vertical('v'),
  both('both');

  const FlipMode(this.key);
  final String key;

  double get scaleXSign =>
      (this == FlipMode.horizontal || this == FlipMode.both) ? -1.0 : 1.0;

  double get scaleYSign =>
      (this == FlipMode.vertical || this == FlipMode.both) ? -1.0 : 1.0;

  FlipMode next() => switch (this) {
        FlipMode.none => FlipMode.horizontal,
        FlipMode.horizontal => FlipMode.vertical,
        FlipMode.vertical => FlipMode.both,
        FlipMode.both => FlipMode.none,
      };

  static FlipMode fromKey(String? key) {
    return FlipMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => FlipMode.none,
    );
  }
}

class AppConstants {
  const AppConstants._();

  static const String currentAppVersion = '4.3.0';
  static const int defaultSkipBackwardSeconds = 10;
  static const int defaultSkipForwardSeconds = 10;
  static const int minSkipSeconds = 1;
  static const int maxSkipSeconds = 300;
  static const List<int> skipPresets = [3, 5, 10, 15, 20, 30, 45, 60];

  static const double defaultHoldSpeed = 2.0;
  static const int smartRewindPauseThresholdMs = 30000;
  static const int smartRewindAmountMs = 2000;
  static const double curvedEdgeSafePadding = 20.0;
}
