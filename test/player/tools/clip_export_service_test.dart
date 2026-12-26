import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tools/clip_export_service.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ClipExportService', () {
    test('computes safe ranges using A-B points or fallback duration capped cleanly', () {
      final ab = ClipExportService.computeRange(
        positionMs: 1000,
        durationMs: 60000,
        abPointAMs: 5000,
        abPointBMs: 20000,
        fallbackDurationMs: 5000,
        maxDurationMs: ClipExportService.maxGifDurationMs,
      );
      expect(ab.startMs, 5000);
      expect(ab.endMs, 20000); // GIF now supports up to 60s

      final fallback = ClipExportService.computeRange(
        positionMs: 58000,
        durationMs: 60000,
        fallbackDurationMs: 5000,
        maxDurationMs: ClipExportService.maxMp4DurationMs,
      );
      expect(fallback.startMs, 58000);
      expect(fallback.endMs, 60000);
    });

    test('encodes valid animated GIF89a bytes in a background isolate', () async {
      final red = img.Image(width: 8, height: 8);
      img.fill(red, color: img.ColorRgb8(255, 0, 0));
      final blue = img.Image(width: 8, height: 8);
      img.fill(blue, color: img.ColorRgb8(0, 0, 255));

      final gif = await ClipExportService.encodeGifInIsolate([
        Uint8List.fromList(img.encodeJpg(red)),
        Uint8List.fromList(img.encodeJpg(blue)),
      ], fps: 8);

      expect(gif, isNotNull);
      expect(gif!.length, greaterThan(20));
      expect(String.fromCharCodes(gif.take(3)), 'GIF');
    });

    test('PlayerController blocks clip export during Private Vault playback', () async {
      SharedPreferences.setMockInitialValues({});
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(
            UserPreferencesRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);
      final initialPrefs = await container.read(userPreferencesProvider.future);

      final controller = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://secret.mp4',
          title: 'Secret',
          initialDurationMs: 15000,
          isVaultPlayback: true,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: initialPrefs,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );
      addTearDown(controller.dispose);

      await controller.init();
      await controller.exportClip(format: ClipExportFormat.mp4);
      expect(controller.state.isExportingClip, isFalse);
      expect(controller.state.lastClipExportStatus, isNull);
    });
  });
}
