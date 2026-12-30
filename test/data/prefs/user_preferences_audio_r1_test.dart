import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Audio R1 preferences have expected defaults, persistence, and clamps',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = await container.read(userPreferencesProvider.future);
    expect(initial.gaplessPlaybackEnabled, isTrue);
    expect(initial.crossfadeDurationSec, 0);
    expect(initial.defaultAudioSpeed, 1.0);
    expect(initial.audioPitch, 1.0);
    expect(initial.audioNormalizationMode, AudioNormalizationMode.off);
    expect(initial.replayGainPreampDb, 0.0);
    expect(initial.replayGainFallbackDb, -4.0);
    expect(initial.autoAnalyzeTrackLoudness, isTrue);
    expect(initial.replayGainPreventClipping, isTrue);

    final notifier = container.read(userPreferencesProvider.notifier);
    await notifier.setGaplessPlaybackEnabled(false);
    await notifier.setCrossfadeDurationSec(6);
    await notifier.setDefaultAudioSpeed(0.35);
    await notifier.setAudioPitch(1.25);
    await notifier.setAudioNormalizationMode(AudioNormalizationMode.track);
    await notifier.setReplayGainPreampDb(4.5);
    await notifier.setReplayGainFallbackDb(-6.0);
    await notifier.setAutoAnalyzeTrackLoudness(false);
    await notifier.setReplayGainPreventClipping(false);

    var updated = container.read(userPreferencesProvider).value!;
    expect(updated.gaplessPlaybackEnabled, isFalse);
    expect(updated.crossfadeDurationSec, 6);
    expect(updated.defaultAudioSpeed, 0.35);
    expect(updated.audioPitch, 1.25);
    expect(updated.audioNormalizationMode, AudioNormalizationMode.track);
    expect(updated.replayGainPreampDb, 4.5);
    expect(updated.replayGainFallbackDb, -6.0);
    expect(updated.autoAnalyzeTrackLoudness, isFalse);
    expect(updated.replayGainPreventClipping, isFalse);

    // Reload from SharedPreferences via fresh ProviderContainer
    final container2 = ProviderContainer();
    addTearDown(container2.dispose);
    final reloaded = await container2.read(userPreferencesProvider.future);
    expect(reloaded.gaplessPlaybackEnabled, isFalse);
    expect(reloaded.crossfadeDurationSec, 6);
    expect(reloaded.defaultAudioSpeed, 0.35);
    expect(reloaded.audioPitch, 1.25);
    expect(reloaded.audioNormalizationMode, AudioNormalizationMode.track);
    expect(reloaded.replayGainPreampDb, 4.5);
    expect(reloaded.replayGainFallbackDb, -6.0);
    expect(reloaded.autoAnalyzeTrackLoudness, isFalse);
    expect(reloaded.replayGainPreventClipping, isFalse);

    // Verify bounds clamping
    await notifier.setCrossfadeDurationSec(99);
    await notifier.setDefaultAudioSpeed(0.1);
    await notifier.setAudioPitch(5.0);
    await notifier.setReplayGainPreampDb(-30.0);
    await notifier.setReplayGainFallbackDb(20.0);
    await notifier.setAudioNormalizationMode(AudioNormalizationMode.album);

    updated = container.read(userPreferencesProvider).value!;
    expect(updated.crossfadeDurationSec, 12);
    expect(updated.defaultAudioSpeed, 0.25);
    expect(updated.audioPitch, 2.0);
    expect(updated.replayGainPreampDb, -15.0);
    expect(updated.replayGainFallbackDb, 6.0);
    expect(updated.audioNormalizationMode, AudioNormalizationMode.album);
  });
}
