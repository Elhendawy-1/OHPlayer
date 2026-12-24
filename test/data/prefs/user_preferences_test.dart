import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/config/player_action_config.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('UserPreferencesNotifier persists and updates preferences', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = await container.read(userPreferencesProvider.future);
    expect(initial.skipBackwardSeconds, 10);
    expect(initial.skipForwardSeconds, 10);
    expect(initial.accentPreset, AccentPreset.galaxyBlue);

    final notifier = container.read(userPreferencesProvider.notifier);
    await notifier.setSkipBackwardSeconds(15);
    await notifier.setSkipForwardSeconds(30);
    await notifier.setHoldSpeed(2.5);
    await notifier.setForceSdr(true);
    await notifier.setHideShortClips(false);
    await notifier.setVolumeBoostEnabled(false);
    await notifier.setActionBarButtons([
      PlayerActionButton.speed,
      PlayerActionButton.subtitles,
    ]);
    await notifier.setSubtitleStyle(
      fontSizeSp: 26.0,
      colorHex: 0xFFFFE066,
      bgOpacity: 0.7,
    );
    await notifier.setAudioSoundMode(AudioSoundMode.dialogue);
    await notifier.setSkipSilenceEnabled(true);
    await notifier.setNightVisualFilter(true);
    await notifier.setAutoPlayNext(false);
    await notifier.setSmartRewindOnResume(false);
    await notifier.setAudioSectionEnabled(true);
    await notifier.setHasSeenOnboardingTips(true);

    final updated = container.read(userPreferencesProvider).value!;
    expect(updated.skipBackwardSeconds, 15);
    expect(updated.skipForwardSeconds, 30);
    expect(updated.holdSpeed, 2.5);
    expect(updated.forceSdr, isTrue);
    expect(updated.hideShortClips, isFalse);
    expect(updated.volumeBoostEnabled, isFalse);
    expect(updated.actionBarButtons, [
      PlayerActionButton.speed,
      PlayerActionButton.subtitles,
    ]);
    expect(updated.subtitleFontSizeSp, 26.0);
    expect(updated.subtitleColorHex, 0xFFFFE066);
    expect(updated.subtitleBgOpacity, 0.7);
    expect(updated.audioSoundMode, AudioSoundMode.dialogue);
    expect(updated.skipSilenceEnabled, isTrue);
    expect(updated.nightVisualFilter, isTrue);
    expect(updated.autoPlayNext, isFalse);
    expect(updated.smartRewindOnResume, isFalse);
    expect(updated.audioSectionEnabled, isTrue);
    expect(updated.hasSeenOnboardingTips, isTrue);
  });
}
