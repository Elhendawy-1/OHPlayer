import '../../core/config/app_config.dart';
import '../engine/player_engine_adapter.dart';

class AudioProfileMath {
  const AudioProfileMath._();

  static const int minBtDelayMs = -2000;
  static const int maxBtDelayMs = 2000;
  static const int minSubDelayMs = -10000;
  static const int maxSubDelayMs = 10000;

  static int clampBluetoothDelayMs(int delayMs) =>
      delayMs.clamp(minBtDelayMs, maxBtDelayMs);

  static int clampSubtitleDelayMs(int delayMs) =>
      delayMs.clamp(minSubDelayMs, maxSubDelayMs);
}

/// Cross-platform audio pipeline using only filters verified to be compiled
/// into `media_kit`'s bundled `libmpv` (`equalizer` via `lavfi`), plus Dolby
/// AC3/EAC3 decoder DRC (`ad-lavc-o=drc_scale=1.0`).
///
/// True A/V-synced Skip Silence is handled separately by
/// [SilenceSkipController] (native offline RMS analysis + synchronized speed
/// ramp), avoiding `silenceremove` which is not compiled in `libmpv` and breaks
/// lip sync on video files.
class MpvAudioPipeline {
  const MpvAudioPipeline._();

  static String buildAudioFilterChain({
    required AudioSoundMode mode,
    bool skipSilence = false,
  }) {
    switch (mode) {
      case AudioSoundMode.standard:
        return '';
      case AudioSoundMode.dialogue:
        return 'lavfi=[equalizer=f=90:t=q:w=0.8:g=-7,equalizer=f=200:t=q:w=1.0:g=-3.5,equalizer=f=1800:t=q:w=1.1:g=6,equalizer=f=3400:t=q:w=1.2:g=4.5]';
      case AudioSoundMode.night:
        return 'lavfi=[equalizer=f=65:t=q:w=0.8:g=-11,equalizer=f=160:t=q:w=1.0:g=-5.5,equalizer=f=1500:t=q:w=1.2:g=4.5,equalizer=f=3200:t=q:w=1.2:g=3,equalizer=f=8500:t=q:w=0.9:g=-4.5]';
    }
  }

  static String buildDecoderOptions(AudioSoundMode mode) {
    return mode == AudioSoundMode.night ? 'drc_scale=1.0' : '';
  }

  static String formatAudioDelaySeconds(int delayMs) =>
      (delayMs / 1000.0).toStringAsFixed(3);

  static Future<void> applySoundMode(
    PlayerEngineAdapter engine,
    AudioSoundMode mode,
  ) async {
    await engine.setMpvProperty(
      'af',
      buildAudioFilterChain(mode: mode),
    );
    await engine.setMpvProperty(
      'ad-lavc-o',
      buildDecoderOptions(mode),
    );
  }

  static Future<void> applyAudioDelay(
    PlayerEngineAdapter engine,
    int bluetoothDelayMs,
  ) async {
    final safeDelay = AudioProfileMath.clampBluetoothDelayMs(bluetoothDelayMs);
    await engine.setMpvProperty(
      'audio-delay',
      formatAudioDelaySeconds(safeDelay),
    );
  }

  static Future<void> apply(
    PlayerEngineAdapter engine, {
    required AudioSoundMode mode,
    required bool skipSilence,
    required int bluetoothDelayMs,
  }) async {
    await applySoundMode(engine, mode);
    await applyAudioDelay(engine, bluetoothDelayMs);
  }
}
