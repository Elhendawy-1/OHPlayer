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

  static List<String> _equalizerFiltersForMode(AudioSoundMode mode) {
    switch (mode) {
      case AudioSoundMode.standard:
        return const [];
      case AudioSoundMode.dialogue:
        return const [
          'equalizer=f=90:t=q:w=0.8:g=-7',
          'equalizer=f=200:t=q:w=1.0:g=-3.5',
          'equalizer=f=1800:t=q:w=1.1:g=6',
          'equalizer=f=3400:t=q:w=1.2:g=4.5',
        ];
      case AudioSoundMode.night:
        return const [
          'equalizer=f=65:t=q:w=0.8:g=-11',
          'equalizer=f=160:t=q:w=1.0:g=-5.5',
          'equalizer=f=1500:t=q:w=1.2:g=4.5',
          'equalizer=f=3200:t=q:w=1.2:g=3',
          'equalizer=f=8500:t=q:w=0.9:g=-4.5',
        ];
    }
  }

  static String buildAudioFilterChain({
    required AudioSoundMode mode,
    bool skipSilence = false,
    double speed = 1.0,
    double pitch = 1.0,
    double runtimeVolumeDb = 0.0,
  }) {
    final safeSpeed = speed.clamp(0.25, 4.0);
    final safePitch = pitch.clamp(0.50, 2.0);
    final safeVolumeDb = runtimeVolumeDb.clamp(-24.0, 24.0);

    final entries = <String>[];
    if ((safePitch - 1.0).abs() >= 0.005) {
      final ratio = (safeSpeed / safePitch).clamp(0.125, 8.0);
      entries.add('scaletempo:scale=${ratio.toStringAsFixed(6)}');
    }

    final lavfiParts = <String>[
      ..._equalizerFiltersForMode(mode),
      if (safeVolumeDb.abs() >= 0.05)
        'volume=${safeVolumeDb.toStringAsFixed(2)}dB',
    ];
    if (lavfiParts.isNotEmpty) {
      entries.add('lavfi=[${lavfiParts.join(',')}]');
    }

    return entries.join(',');
  }

  static String buildDecoderOptions(AudioSoundMode mode) {
    return mode == AudioSoundMode.night ? 'drc_scale=1.0' : '';
  }

  static String formatAudioDelaySeconds(int delayMs) =>
      (delayMs / 1000.0).toStringAsFixed(3);

  static Future<void> applyPlaybackChain(
    PlayerEngineAdapter engine, {
    required double speed,
    required double pitch,
    required AudioSoundMode mode,
    double runtimeVolumeDb = 0.0,
  }) async {
    if (engine is MpvPlayerEngineAdapter) {
      await engine.applyAudioPipelineState(
        speed: speed,
        pitch: pitch,
        soundMode: mode,
        runtimeVolumeDb: runtimeVolumeDb,
      );
      return;
    }
    if (engine is QaPreviewPlayerEngineAdapter) {
      await engine.applyAudioPipelineState(
        speed: speed,
        pitch: pitch,
        soundMode: mode,
        runtimeVolumeDb: runtimeVolumeDb,
      );
      return;
    }
    await applyPlaybackChainProperties(
      engine,
      speed: speed,
      pitch: pitch,
      mode: mode,
      runtimeVolumeDb: runtimeVolumeDb,
    );
  }

  /// Writes the atomic playback chain properties directly to [engine] without
  /// delegating back into adapter state wrappers.
  static Future<void> applyPlaybackChainProperties(
    PlayerEngineAdapter engine, {
    required double speed,
    required double pitch,
    required AudioSoundMode mode,
    double runtimeVolumeDb = 0.0,
  }) async {
    final safeSpeed = speed.clamp(0.25, 4.0);
    final safePitch = pitch.clamp(0.50, 2.0);
    final safeVolumeDb = runtimeVolumeDb.clamp(-24.0, 24.0);
    final pitchActive = (safePitch - 1.0).abs() >= 0.005;
    final mpvSpeed = pitchActive ? safePitch : safeSpeed;
    final af = buildAudioFilterChain(
      mode: mode,
      speed: safeSpeed,
      pitch: safePitch,
      runtimeVolumeDb: safeVolumeDb,
    );
    final drc = buildDecoderOptions(mode);
    await engine.setMpvProperty(
      'audio-pitch-correction',
      pitchActive ? 'no' : 'yes',
    );
    await engine.setMpvProperty('speed', mpvSpeed.toStringAsFixed(6));
    await engine.setMpvProperty('af', af);
    await engine.setMpvProperty('ad-lavc-o', drc);
  }

  static Future<void> applyReplayGain(
    PlayerEngineAdapter engine, {
    required AudioNormalizationMode mode,
    required double preampDb,
    required double fallbackGainDb,
    required bool preventClipping,
  }) async {
    final mpvReplayGain = switch (mode) {
      AudioNormalizationMode.off => 'no',
      AudioNormalizationMode.track => 'track',
      AudioNormalizationMode.album => 'album',
    };
    final effectivePreamp =
        mode == AudioNormalizationMode.off ? 0.0 : preampDb.clamp(-15.0, 15.0);
    final effectiveFallback = mode == AudioNormalizationMode.off
        ? 0.0
        : fallbackGainDb.clamp(-15.0, 12.0);
    await engine.setMpvProperty('replaygain', mpvReplayGain);
    await engine.setMpvProperty(
      'replaygain-preamp',
      effectivePreamp.toStringAsFixed(2),
    );
    await engine.setMpvProperty(
      'replaygain-fallback',
      effectiveFallback.toStringAsFixed(2),
    );
    await engine.setMpvProperty(
      'replaygain-clip',
      preventClipping ? 'no' : 'yes',
    );
  }

  static Future<void> applySoundMode(
    PlayerEngineAdapter engine,
    AudioSoundMode mode,
  ) async {
    if (engine is MpvPlayerEngineAdapter) {
      await engine.applyAudioPipelineState(soundMode: mode);
      return;
    }
    if (engine is QaPreviewPlayerEngineAdapter) {
      await engine.applyAudioPipelineState(soundMode: mode);
      return;
    }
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
