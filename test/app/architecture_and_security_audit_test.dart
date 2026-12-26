import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/config/player_action_config.dart';
import 'package:oh_player/core/security/media_uri_guard.dart';
import 'package:oh_player/core/util/formatters.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/episode_grouper.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/streaming/streaming_ux_math.dart';
import 'package:oh_player/player/tools/ab_repeat_controller.dart';
import 'package:oh_player/player/tools/clip_export_service.dart';
import 'package:oh_player/ui/player/mini_player_controller.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaUriGuard (100% Offline Security)', () {
    test('allows valid local URIs and paths', () {
      expect(MediaUriGuard.isPlayableLocalUri('content://media/external/video/media/42'), isTrue);
      expect(MediaUriGuard.isPlayableLocalUri('file:///storage/emulated/0/Movies/a.mp4'), isTrue);
      expect(MediaUriGuard.isPlayableLocalUri('ph://ABC-123'), isTrue);
      expect(MediaUriGuard.isPlayableLocalUri('qa://movies/demo.mkv'), isTrue);
      expect(MediaUriGuard.isPlayableLocalUri('/storage/emulated/0/Movies/demo.mkv'), isTrue);
    });

    test('blocks network schemes, mpv pseudo-protocols, traversal, and private data dirs', () {
      expect(MediaUriGuard.isPlayableLocalUri('https://example.com/v.mp4'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('http://127.0.0.1/v.mp4'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('rtsp://host/stream'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('edl://%10%file.mp4'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('lavfi://color=c=red'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('fd://3'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('file:///storage/emulated/0/../etc/passwd'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('/data/data/com.ohplayer.app/databases/oh_player.sqlite'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('/data/user/0/com.ohplayer.app/files/secret'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('/storage/Movies/a\u0000.mp4'), isFalse);
    });
  });

  group('Core & Data Fixes', () {
    test('Formatters.cleanDisplayTitle keeps version dots in non-media names', () {
      expect(Formatters.cleanDisplayTitle('App v2.0'), 'App v2.0');
      expect(Formatters.cleanDisplayTitle('Dune.Part_Two.2024.mkv'), 'Dune Part Two 2024');
    });

    test('EpisodeGrouper avoids aspect ratio and WALL-E false positives', () {
      expect(EpisodeGrouper.parse('Demo 16x9.mp4'), isNull);
      expect(EpisodeGrouper.parse('WALL-E 2.mp4'), isNull);
      expect(EpisodeGrouper.parse('Dark 2x07.mp4')?.badge, 'S02E07');
    });

    test('InMemoryOHStore.migrateVideoUri deduplicates playlist items', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final pid = await store.createPlaylist('Favorites');
      await store.addVideosToPlaylist(pid, ['file:///a.mp4', 'file:///b.mp4']);
      await store.migrateVideoUri('file:///a.mp4', 'file:///b.mp4');
      final items = await store.watchAllPlaylistItems().first;
      expect(items.where((i) => i.playlistId == pid).length, 1);
      expect(items.first.contentUri, 'file:///b.mp4');
    });

    test('UserPreferencesNotifier serializes concurrent updates and normalizes action bar', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(userPreferencesProvider.future);
      final notifier = container.read(userPreferencesProvider.notifier);

      await Future.wait([
        notifier.setLanguage(AppLanguage.arabic),
        notifier.setHideShortClips(false),
        notifier.setActionBarButtons([
          PlayerActionButton.lock,
          PlayerActionButton.lock,
          PlayerActionButton.speed,
        ]),
      ]);

      final prefs = container.read(userPreferencesProvider).value!;
      expect(prefs.language, AppLanguage.arabic);
      expect(prefs.hideShortClips, isFalse);
      expect(prefs.actionBarButtons, [
        PlayerActionButton.lock,
        PlayerActionButton.speed,
      ]);
    });
  });

  group('Player Bounds & Vault Isolation Fixes', () {
    test('ClipExportService.computeRange preserves explicit A-B point near EOF', () {
      final range = ClipExportService.computeRange(
        positionMs: 9800,
        durationMs: 10000,
        abPointAMs: 9800,
        abPointBMs: 10000,
        fallbackDurationMs: 5000,
        maxDurationMs: ClipExportService.maxMp4DurationMs,
      );
      expect(range.startMs, 9800);
      expect(range.endMs, 10000);
    });

    test('ABRepeatController.setPointA clamps to durationMs', () {
      final st = ABRepeatController.setPointA(
        const ABRepeatState(),
        99999,
        durationMs: 10000,
      );
      expect(st.pointAMs, 10000);
    });

    test('StreamingUxMath.computeEndsAtEpochMs handles NaN speed safely', () {
      final result = StreamingUxMath.computeEndsAtEpochMs(
        nowEpochMs: 1000,
        positionMs: 0,
        durationMs: 10000,
        playbackSpeed: double.nan,
      );
      expect(result, isNotNull);
    });

    test('MiniPlayerNotifier rejects Private Vault playback controllers', () async {
      SharedPreferences.setMockInitialValues({});
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://secret.mp4',
          title: 'Secret',
          initialDurationMs: 10000,
          isVaultPlayback: true,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );

      container.read(miniPlayerProvider.notifier).attach(ctrl);
      expect(container.read(miniPlayerProvider), isNull);
    });
  });
}
