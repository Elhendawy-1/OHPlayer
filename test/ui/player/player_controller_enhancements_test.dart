import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_models.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/gesture_math.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ManualPlayerEngine implements PlayerEngineAdapter {
  final playingCtrl = StreamController<bool>.broadcast();
  final bufferingCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final sizeCtrl = StreamController<({int width, int height})>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final errorCtrl = StreamController<String>.broadcast();
  final audioTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast();
  final subTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast();
  final embeddedSubCtrl = StreamController<String?>.broadcast();
  final playlistPosCtrl = StreamController<int>.broadcast();

  double openedSpeed = 1.0;
  String? selectedAudioTrackId;
  String? selectedSubTrackId;
  bool paused = false;

  @override
  Stream<bool> get playingStream => playingCtrl.stream;
  @override
  Stream<bool> get bufferingStream => bufferingCtrl.stream;
  @override
  Stream<Duration> get positionStream => positionCtrl.stream;
  @override
  Stream<Duration> get durationStream => durationCtrl.stream;
  @override
  Stream<({int width, int height})> get videoSizeStream => sizeCtrl.stream;
  @override
  Stream<bool> get completedStream => completedCtrl.stream;
  @override
  Stream<String> get errorStream => errorCtrl.stream;
  @override
  Stream<List<MediaTrackOption>> get audioTracksStream =>
      audioTracksCtrl.stream;
  @override
  Stream<List<MediaTrackOption>> get subtitleTracksStream =>
      subTracksCtrl.stream;
  @override
  Stream<String?> get embeddedSubtitleStream => embeddedSubCtrl.stream;
  @override
  Stream<int> get playlistPositionStream => playlistPosCtrl.stream;
  @override
  VideoController? get videoController => null;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
    bool autoPlay = true,
  }) async {
    openedSpeed = speed;
    playingCtrl.add(autoPlay);
    durationCtrl.add(const Duration(seconds: 120));
  }

  @override
  Future<void> play() async {
    paused = false;
    playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    paused = true;
    playingCtrl.add(false);
  }

  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setRate(double speed) async {}
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  Future<void> setVolume(double volumePercent) async {}
  @override
  Future<void> setGaplessAudio(bool enabled) async {}
  @override
  Future<void> preloadNextUri(String? uri) async {}

  @override
  Future<void> selectAudioTrack(String trackId) async {
    selectedAudioTrackId = trackId;
  }

  @override
  Future<void> selectSubtitleTrack(String? trackId) async {
    selectedSubTrackId = trackId;
  }

  @override
  Future<Uint8List?> captureScreenshot() async => null;
  @override
  Future<void> setMpvProperty(String key, String value) async {}
  @override
  Future<String?> getMpvProperty(String key) async => null;

  @override
  Future<void> dispose() async {
    // Deliberately keep controllers open briefly in tests to simulate stale
    // engine callbacks racing with engine replacement.
  }

  Future<void> hardClose() async {
    await playingCtrl.close();
    await bufferingCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await sizeCtrl.close();
    await completedCtrl.close();
    await errorCtrl.close();
    await audioTracksCtrl.close();
    await subTracksCtrl.close();
    await embeddedSubCtrl.close();
    await playlistPosCtrl.close();
  }
}

class _EventBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int silenceStartCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;
  @override
  Future<bool> isAndroidEmulator() async => false;
  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();
  @override
  Future<String> getAudioOutputName() async => 'Speaker';
  @override
  Future<void> setHdrMode({required bool forceSdr}) async {}
  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}
  @override
  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {}
  @override
  Future<void> startSilenceAnalysis({
    required String analysisId,
    required String uri,
    int startFromMs = 0,
    int audioTrackIndex = 1,
    Map<String, Object>? config,
  }) async {
    silenceStartCalls++;
  }
  @override
  Future<void> cancelSilenceAnalysis(String analysisId) async {}
  List<Map<String, dynamic>> lastSharedItems = const [];

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, dynamic>> items,
    String? chooserTitle,
  }) async {
    lastSharedItems = items;
    return NativeShareResult(success: true, sharedCount: items.length);
  }

  @override
  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async => null;
}

class _CountingStore extends InMemoryOHStore {
  int upsertHistoryCalls = 0;

  @override
  Future<void> upsertHistory(VideoHistoriesCompanion entry) async {
    upsertHistoryCalls++;
    await super.upsertHistory(entry);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlayerController Wave 2B Reliability & Streaming Enhancements', () {
    test('Audio packet errors only stop covering the video after progress', () async {
      final store = _CountingStore();
      final bridge = _EventBridge();
      final engines = <_ManualPlayerEngine>[];

      final container = ProviderContainer();
      addTearDown(container.dispose);
      addTearDown(bridge.eventCtrl.close);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/gen_test.mp4',
          title: 'Gen Test',
          folderId: '-1739773001',
          folderName: 'Action Movies',
          initialDurationMs: 120000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) {
          final e = _ManualPlayerEngine();
          engines.add(e);
          return e;
        },
      );
      addTearDown(() async {
        ctrl.dispose();
        for (final e in engines) {
          await e.hardClose();
        }
      });

      await ctrl.init();
      expect(engines.length, 1);
      final engine = engines.single;
      engine.playingCtrl.add(true);
      engine.errorCtrl.add('Error decoding audio.');
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.errorMessage, 'Error decoding audio.');
      engine.positionCtrl.add(const Duration(milliseconds: 100));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.errorMessage, isNotNull);
      engine.positionCtrl.add(const Duration(milliseconds: 750));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.errorMessage, isNull);
      expect(ctrl.state.transientNotice, 'Error decoding audio.');
      engine.errorCtrl.add('Failed to open video');
      await Future<void>.delayed(Duration.zero);
      engine.positionCtrl.add(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.errorMessage, 'Failed to open video');
    });

    test('Stale engine stream events (gen != _engineGen) are strictly ignored',
        () async {
      final store = _CountingStore();
      final bridge = _EventBridge();
      final engines = <_ManualPlayerEngine>[];

      final container = ProviderContainer();
      addTearDown(container.dispose);
      addTearDown(bridge.eventCtrl.close);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/gen_test.mp4',
          title: 'Gen Test',
          folderId: '-1739773001',
          folderName: 'Action Movies',
          initialDurationMs: 120000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) {
          final e = _ManualPlayerEngine();
          engines.add(e);
          return e;
        },
      );
      addTearDown(() async {
        ctrl.dispose();
        for (final e in engines) {
          await e.hardClose();
        }
      });

      await ctrl.init();
      expect(engines.length, 1);
      final staleEngine = engines.first;

      // Switch decoder -> replaces engine and increments _engineGen
      await ctrl.cycleDecoderMode();
      expect(engines.length, 2);

      // Fire events on the STALE engine — none should mutate state!
      staleEngine.positionCtrl.add(const Duration(seconds: 77));
      staleEngine.errorCtrl.add('Stale decoder crash');
      staleEngine.completedCtrl.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(ctrl.state.positionMs, isNot(77000));
      expect(ctrl.state.errorMessage, isNull);
      expect(ctrl.state.isEnded, isFalse);
    });

    test(
      'PlayerLaunchArgs.folderPresets applies defaultSpeed, autoSkipSilence, preferredAudioLang & preferredSubLang',
      () async {
        final store = _CountingStore();
        final bridge = _EventBridge();
        late _ManualPlayerEngine engine;

        final container = ProviderContainer();
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);
        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://courses/lesson1.mp4',
            title: 'Lesson 1',
            folderId: 'courses_1',
            folderName: 'Courses',
            initialDurationMs: 120000,
            folderPresets: FolderExtraConfig(
              folderId: 'courses_1',
              defaultSpeed: 1.5,
              autoSkipSilence: true,
              preferredAudioLang: 'ar',
              preferredSubLang: 'en',
            ),
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => engine = _ManualPlayerEngine(),
        );
        addTearDown(() async {
          ctrl.dispose();
          await engine.hardClose();
        });

        await ctrl.init();
        expect(ctrl.state.playbackSpeed, 1.5);
        expect(engine.openedSpeed, 1.5);
        expect(ctrl.state.skipSilenceEnabled, isTrue);
        expect(bridge.silenceStartCalls, greaterThanOrEqualTo(1));

        // Emit embedded tracks and verify preferred languages auto-select
        engine.audioTracksCtrl.add(const [
          MediaTrackOption(id: '1', label: 'English', language: 'en', isSelected: true),
          MediaTrackOption(id: '2', label: 'Arabic', language: 'ar', isSelected: false),
        ]);
        engine.subTracksCtrl.add(const [
          MediaTrackOption(id: '1', label: 'French', language: 'fr', isSelected: false),
          MediaTrackOption(id: '2', label: 'English', language: 'en', isSelected: false),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(engine.selectedAudioTrackId, '2');
        expect(engine.selectedSubTrackId, '2');
      },
    );

    test(
      'History writes are throttled when unchanged, write real folderName, and trigger widget sync hook',
      () async {
        final store = _CountingStore();
        final bridge = _EventBridge();
        late _ManualPlayerEngine engine;
        var widgetSyncCount = 0;

        final container = ProviderContainer();
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);
        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://movies/throttle.mp4',
            title: 'Throttle Test',
            folderId: '-99123456',
            folderName: 'Sci-Fi',
            initialDurationMs: 120000,
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          onRequestWidgetSync: ({required bool force}) async {
            widgetSyncCount++;
          },
          engineFactory: (_) => engine = _ManualPlayerEngine(),
        );
        addTearDown(() async {
          ctrl.dispose();
          await engine.hardClose();
        });

        await ctrl.init();
        await ctrl.persistHistory();
        await ctrl.persistHistory();
        await ctrl.persistHistory();

        // Identical rapid history writes are throttled to 1 DB write!
        expect(store.upsertHistoryCalls, 1);
        expect(widgetSyncCount, 1);

        final saved = await store.getHistory('qa://movies/throttle.mp4');
        expect(saved, isNotNull);
        expect(saved!.folderName, 'Sci-Fi');
        expect(saved.mediaType, 'video');
      },
    );

    test(
      'External storage disconnect saves resume position, pauses engine, and exposes recoverable error state',
      () async {
        final store = _CountingStore();
        final bridge = _EventBridge();
        late _ManualPlayerEngine engine;

        final container = ProviderContainer();
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);
        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri:
                'content://com.android.externalstorage.documents/document/1A2B-3C4D%3AMovies%2Ffilm.mkv',
            title: 'USB Film',
            folderName: 'Movies',
            initialDurationMs: 120000,
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => engine = _ManualPlayerEngine(),
        );
        addTearDown(() async {
          ctrl.dispose();
          await engine.hardClose();
        });

        await ctrl.init();
        engine.positionCtrl.add(const Duration(seconds: 42));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Simulate USB drive unmount event
        bridge.eventCtrl.add({
          'type': 'storageVolumeChanged',
          'event': 'storageDisconnected',
          'uuid': '1A2B-3C4D',
          'path': '/storage/1A2B-3C4D',
          'name': 'USB Drive',
        });
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(ctrl.state.isStorageDisconnected, isTrue);
        expect(ctrl.state.isPlaying, isFalse);
        expect(engine.paused, isTrue);
        expect(ctrl.state.errorMessage, 'storage_disconnected');

        final saved = await store.getHistory(
          'content://com.android.externalstorage.documents/document/1A2B-3C4D%3AMovies%2Ffilm.mkv',
        );
        expect(saved, isNotNull);
        expect(saved!.lastPositionMs, 42000);
      },
    );

    test(
      'Hardware volume key sync, external subtitle indexing & unified minZoom == 1.0',
      () async {
        expect(GestureMath.minZoom, 1.0);
        expect(GestureMath.clampZoomScale(0.3), 1.0);

        final store = _CountingStore();
        final bridge = _EventBridge();
        final hw = NoopSystemHardwareController(volumePercent: 50);
        late _ManualPlayerEngine engine;
        SubtitleSearchDoc? indexedDoc;

        final container = ProviderContainer();
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);
        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://movies/sub_index.mp4',
            title: 'Indexed Film',
            initialDurationMs: 120000,
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: hw,
          onIndexSubtitleDoc: (doc) => indexedDoc = doc,
          engineFactory: (_) => engine = _ManualPlayerEngine(),
        );
        addTearDown(() async {
          ctrl.dispose();
          await engine.hardClose();
        });

        await ctrl.init();

        // Physical volume key sync updates controller state + HUD
        hw.emitHardwareVolume(85);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(ctrl.state.volumePercent, 85);
        expect(ctrl.state.activeGestureHud, isA<VolumeHud>());

        // shareLastClipExport sends contentUri + filePath + displayName cleanly
        ctrl.setLastClipExportForTest(
          '/data/user/0/com.ohplayer.app/cache/clip_export/OHPlayer_clip_123.mp4',
        );
        final shared = await ctrl.shareLastClipExport();
        expect(shared, isTrue);
        expect(bridge.lastSharedItems, hasLength(1));
        expect(
          bridge.lastSharedItems.first['contentUri'],
          contains('clip_export/OHPlayer_clip_123.mp4'),
        );
        expect(bridge.lastSharedItems.first.containsKey('uri'), isFalse);
        expect(
          bridge.lastSharedItems.first['filePath'],
          '/data/user/0/com.ohplayer.app/cache/clip_export/OHPlayer_clip_123.mp4',
        );
        expect(
          bridge.lastSharedItems.first['displayName'],
          'OHPlayer_clip_123.mp4',
        );

        // Loading external SRT automatically indexes subtitle doc for Universal Search
        const srt =
            '1\n00:00:01,000 --> 00:00:04,000\nHello quantum physics\n\n';
        await ctrl.applyExternalSubtitleBytes(
          Uint8List.fromList(srt.codeUnits),
          'lecture.srt',
        );
        expect(indexedDoc, isNotNull);
        expect(indexedDoc!.cues.length, 1);
        expect(indexedDoc!.cues.first.text, contains('quantum'));
      },
    );

    test('Adaptive libmpv streaming cache properties tuned for SAF/USB & low-RAM',
        () {
      final safProps = MpvPlayerEngineAdapter.computeStreamingCacheProperties(
        uri: 'content://com.android.externalstorage.documents/document/USB%3Afilm.mkv',
        audioOnly: false,
        lowRamDevice: false,
      );
      expect(safProps['cache'], 'yes');
      expect(safProps['cache-secs'], '20');
      expect(safProps['demuxer-readahead-secs'], '16');
      expect(safProps['demuxer-max-bytes'], '64MiB');

      final lowRamProps = MpvPlayerEngineAdapter.computeStreamingCacheProperties(
        uri: 'file:///storage/emulated/0/Movies/local.mp4',
        audioOnly: false,
        lowRamDevice: true,
      );
      expect(lowRamProps['cache'], 'yes');
      expect(lowRamProps['demuxer-max-bytes'], '24MiB');
    });
  });
}
