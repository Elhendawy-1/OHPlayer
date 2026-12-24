import 'package:flutter/foundation.dart';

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

  static const String currentAppVersion = '2.5.2';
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
