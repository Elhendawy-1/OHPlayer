import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/data/transcription/transcription_models.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';

void main() {
  group('SilenceSkipController.evaluateAudioAction', () {
    test('triggers instant smart jump on silence >= 1200ms', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [SilenceInterval(startMs: 1000, endMs: 4000)]);
      const cfg = SkipSilenceConfig(
        enabled: true,
        mode: SkipSilenceMode.smartJump,
        retainedPauseMs: 200,
      );

      final action = ctrl.evaluateAudioAction(
        positionMs: 1100,
        baseSpeed: 1.0,
        config: cfg,
        nowMs: 10000,
      );

      expect(action.shouldJump, isTrue);
      expect(action.jumpToMs, 3800);
      expect(action.savedDeltaMs, 2700);
    });

    test('uses smooth speed ramp in smoothRamp mode', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [SilenceInterval(startMs: 1000, endMs: 4000)]);
      const cfg = SkipSilenceConfig(
        enabled: true,
        mode: SkipSilenceMode.smoothRamp,
      );

      final action = ctrl.evaluateAudioAction(
        positionMs: 1100,
        baseSpeed: 1.0,
        config: cfg,
        nowMs: 10000,
      );

      expect(action.shouldJump, isFalse);
      expect(action.targetRate, greaterThan(1.0));
    });

    test('enforces anti-bounce cooldown right after smart jump', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [SilenceInterval(startMs: 1000, endMs: 4000)]);
      const cfg = SkipSilenceConfig(
        enabled: true,
        mode: SkipSilenceMode.smartJump,
      );

      final first = ctrl.evaluateAudioAction(
        positionMs: 1100,
        baseSpeed: 1.0,
        config: cfg,
        nowMs: 10000,
      );
      expect(first.shouldJump, isTrue);

      final second = ctrl.evaluateAudioAction(
        positionMs: 1200,
        baseSpeed: 1.0,
        config: cfg,
        nowMs: 10100,
      );
      expect(second.shouldJump, isFalse);
      expect(second.targetRate, 1.0);
    });
  });

  group('ExtendedMetadataNotifier audio covers & favorites', () {
    test('persists custom cover, gradient, favorite, and categories', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(extendedMetadataProvider.notifier);

      const uri = 'content://media/audio/1';
      notifier.setAudioCustomCover(uri, gradientId: 'midnight_blue');
      expect(
        container.read(extendedMetadataProvider).audioFor(uri).customGradientId,
        'midnight_blue',
      );

      final cat = notifier.createAudioFavoriteCategory(
        'Lectures',
        colorHex: '#10B981',
      );
      expect(cat, isNotNull);

      notifier.setAudioFavoriteCategories(uri, [cat!.id], markFavorite: true);
      final meta = container.read(extendedMetadataProvider).audioFor(uri);
      expect(meta.isFavorite, isTrue);
      expect(meta.favoriteCategoryIds, contains(cat.id));

      final backup = notifier.exportBackupMap();
      final restored = ExtendedMetadataState.fromBackupJson(backup);
      expect(restored.audioFavoriteCategories.length, 1);
      expect(restored.audioFor(uri).customGradientId, 'midnight_blue');
      expect(restored.audioFor(uri).favoriteCategoryIds, contains(cat.id));

      notifier.deleteAudioFavoriteCategory(cat.id);
      expect(
        container.read(extendedMetadataProvider).audioFavoriteCategories,
        isEmpty,
      );
      expect(
        container
            .read(extendedMetadataProvider)
            .audioFor(uri)
            .favoriteCategoryIds,
        isEmpty,
      );
    });
  });

  group('TranscriptionModels lecture optimizations', () {
    test('includes large-v3-turbo-q5_0 model spec', () {
      final spec = WhisperModelSpec.byId('large-v3-turbo-q5_0');
      expect(spec, isNotNull);
      expect(spec!.fileName, 'ggml-large-v3-turbo-q5_0.bin');
    });

    test('preserves Egyptian Arabic colloquial words during post-processing', () {
      const sample = 'إزيك   عامل إيه ؟ ده كلام   بالعامية المصرية';
      final cleaned =
          TranscriptionLanguageMode.egyptianArabic.postProcessText(sample);
      expect(cleaned, 'إزيك عامل إيه؟ ده كلام بالعامية المصرية');
    });
  });
}
