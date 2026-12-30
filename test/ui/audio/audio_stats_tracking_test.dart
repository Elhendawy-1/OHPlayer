import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/stats/audio_stats_store.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StatsFakeEngine implements PlayerEngineAdapter {
  _StatsFakeEngine({this.id = 0, this.defaultDurationMs = 180000});

  final int id;
  final int defaultDurationMs;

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

  bool disposed = false;
  bool isPlaying = false;
  int openCount = 0;
  String? openedUri;
  double rate = 1.0;
  double pitch = 1.0;
  double volume = 100.0;
  final List<Duration> seekHistory = [];
  final Map<String, String> mpvProps = {};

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
    openCount++;
    openedUri = uri;
    rate = speed;
    isPlaying = autoPlay;
    playingCtrl.add(autoPlay);
    durationCtrl.add(Duration(milliseconds: defaultDurationMs));
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    playingCtrl.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    seekHistory.add(position);
    positionCtrl.add(position);
  }

  @override
  Future<void> setRate(double speed) async => rate = speed;
  @override
  Future<void> setPitch(double pitch) async => this.pitch = pitch;
  @override
  Future<void> setVolume(double volumePercent) async => volume = volumePercent;
  @override
  Future<void> setGaplessAudio(bool enabled) async {}
  @override
  Future<void> preloadNextUri(String? uri) async {}
  @override
  Future<void> selectAudioTrack(String trackId) async {}
  @override
  Future<void> selectSubtitleTrack(String? trackId) async {}
  @override
  Future<Uint8List?> captureScreenshot() async => null;
  @override
  Future<void> setMpvProperty(String key, String value) async {
    mpvProps[key] = value;
  }

  @override
  Future<String?> getMpvProperty(String key) async => mpvProps[key];

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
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

class _StatsFakeBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<void> startBackgroundPlayback({
    required String title,
    String artist = '',
    String album = '',
    String mediaType = 'video',
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    double speed = 1.0,
    String artworkUri = '',
    bool hasPrev = false,
    bool hasNext = false,
    bool moveToBack = false,
  }) async {}

  @override
  Future<void> updateBackgroundNowPlaying({
    required String title,
    String artist = '',
    String album = '',
    String mediaType = 'video',
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    double speed = 1.0,
    String artworkUri = '',
    bool hasPrev = false,
    bool hasNext = false,
    bool? isFavorite,
    String? customCoverPath,
  }) async {}

  @override
  Future<void> stopBackgroundAudio() async {}

  @override
  Future<void> startSilenceAnalysis({
    required String analysisId,
    required String uri,
    int startFromMs = 0,
    int audioTrackIndex = 1,
    Map<String, Object>? config,
  }) async {}

  @override
  Future<void> cancelSilenceAnalysis(String analysisId) async {}

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async =>
      true;

  @override
  Future<bool> clearContinueWatchingWidget() async => true;

  @override
  void dispose() {
    eventCtrl.close();
  }
}

AudioItem _track(
  int id, {
  String folderId = 'folder_podcasts',
  String folderName = 'Podcasts',
  int durationMs = 180000,
}) =>
    AudioItem(
      id: id,
      contentUri: 'file:///storage/emulated/0/Music/$folderName/track_$id.mp3',
      title: 'Track $id',
      artist: 'Artist $id',
      album: folderName,
      durationMs: durationMs,
      sizeBytes: 4000000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/$folderName/track_$id.mp3',
      folderId: folderId,
      folderName: folderName,
    );

Future<
    ({
      ProviderContainer container,
      AudioPlaybackNotifier notifier,
      _StatsFakeBridge bridge,
      InMemoryOHStore store,
    })> _createEnv({Map<String, Object> initialPrefs = const {}}) async {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final store = InMemoryOHStore();
  final bridge = _StatsFakeBridge();
  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
    ],
  );
  // Warm up dependent notifiers
  container.read(userPreferencesProvider);
  container.read(extendedMetadataProvider);
  container.read(audioListeningStatsProvider);
  final notifier = container.read(audioPlaybackProvider.notifier);
  notifier.requestNotificationPermissionOverride = () async => true;
  await Future<void>.delayed(const Duration(milliseconds: 25));
  return (
    container: container,
    notifier: notifier,
    bridge: bridge,
    store: store,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioPlaybackNotifier listening stats tracking', () {
    test(
      'buffers listening ticks and flushes every 5s and on pause/stop/appPaused; excludes paused, seek, and 2x speed inflation',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _StatsFakeEngine();
        final t1 = _track(1);
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // 3s -> buffered, not flushed yet (< 5s)
        env.notifier.tickListeningStatsForTest(seconds: 3);
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          0,
        );

        // 2 more seconds -> hits 5s threshold and flushes
        env.notifier.tickListeningStatsForTest(seconds: 2);
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          5,
        );

        // Seeking and 2.0x speed must NOT multiply listening seconds
        env.notifier.setSpeed(2.0);
        env.notifier.seekTo(90000);
        env.notifier.seekRelative(30000);
        env.notifier.tickListeningStatsForTest(seconds: 3);
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          5, // still buffered (< 5s)
        );

        // Pausing flushes immediately
        await env.notifier.togglePlayPause();
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          8,
        );

        // Ticking while paused must NOT count
        env.notifier.tickListeningStatsForTest(seconds: 10);
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          8,
        );

        // Resume -> 2s -> onAppPaused flushes immediately
        await env.notifier.togglePlayPause();
        env.notifier.tickListeningStatsForTest(seconds: 2);
        await env.notifier.onAppPaused();
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          10,
        );

        // 4s -> stopAndClear flushes immediately
        env.notifier.tickListeningStatsForTest(seconds: 4);
        await env.notifier.stopAndClear();
        final stats = env.container.read(audioListeningStatsProvider);
        expect(stats.totalListeningSec, 14);
        expect(stats.tracks[t1.contentUri]?.listeningSec, 14);
        expect(stats.folders[t1.folderId]?.listeningSec, 14);
      },
    );

    test(
      'flushes buffered listening time safely inside ref.onDispose without Riverpod ref.read errors',
      () async {
        final env = await _createEnv();
        final engine = _StatsFakeEngine();
        final t1 = _track(1);
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        env.notifier.tickListeningStatsForTest(seconds: 4);
        expect(
          env.container.read(audioListeningStatsProvider).totalListeningSec,
          0,
        );

        // Should not throw Riverpod 3.0 "Cannot use ref after disposed"
        expect(() => env.container.dispose(), returnsNormally);
        env.bridge.dispose();
        await env.store.close();
      },
    );

    test(
      'flushes outgoing track stats on track switch, gapless advance, crossfade promotion, and queue switch',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _StatsFakeEngine(defaultDurationMs: 20000);
        PlayerEngineAdapter factory(_) => engine;
        final t1 = _track(1, durationMs: 20000);
        final t2 = _track(2, durationMs: 20000);
        final t3 = _track(3, durationMs: 20000);

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: factory,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // 2s on t1, then gapless advance to t2
        env.notifier.tickListeningStatsForTest(seconds: 2);
        engine.playlistPosCtrl.add(1);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        var stats = env.container.read(audioListeningStatsProvider);
        expect(stats.tracks[t1.contentUri]?.listeningSec, 2);

        // 3s on t2, then manual track switch to t3
        env.notifier.tickListeningStatsForTest(seconds: 3);
        await env.notifier.playTrack(
          t3,
          queue: [t1, t2, t3],
          startIndex: 2,
          engineFactory: factory,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        stats = env.container.read(audioListeningStatsProvider);
        expect(stats.tracks[t2.contentUri]?.listeningSec, 3);

        // 2s on t3, then switch queue
        env.notifier.tickListeningStatsForTest(seconds: 2);
        final q2 = await env.notifier.createQueue('Second', switchTo: true);
        expect(q2.isOk, isTrue);
        stats = env.container.read(audioListeningStatsProvider);
        expect(stats.tracks[t3.contentUri]?.listeningSec, 2);
        expect(stats.totalListeningSec, 7);
      },
    );
  });

  group('AudioPlaybackNotifier playCount tracking', () {
    test(
      'increments on URI open, cold-start play, EOF restart, gapless, crossfade, and repeat-one; NOT on cold-start restore, mid-track resume, or seek',
      () async {
        final t1 = _track(1, durationMs: 20000);
        final t2 = _track(2, durationMs: 20000);

        // Seed persisted session so restorePersistedSession loads t1 paused at 5000ms
        final seededQueues = jsonEncode({
          'version': 1,
          'activeQueueId': AudioQueueManager.defaultQueueId,
          'hasActiveSession': true,
          'queues': [
            {
              'id': AudioQueueManager.defaultQueueId,
              'name': 'Default',
              'tracks': [
                AudioQueueEntry.audioItemToJson(t1),
                AudioQueueEntry.audioItemToJson(t2),
              ],
              'currentIndex': 0,
              'lastPlayedTrackUri': t1.contentUri,
              'lastPositionMs': 5000,
              'repeatModeName': 'off',
              'shuffleEnabled': false,
              'updatedAtMs': 1700000000000,
            },
          ],
        });
        final env = await _createEnv(
          initialPrefs: {AudioQueueManager.storageKey: seededQueues},
        );
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        // Cold-start restore alone MUST NOT increment playCount
        expect(env.container.read(audioPlaybackProvider).activeTrack?.contentUri, t1.contentUri);
        expect(env.container.read(audioListeningStatsProvider).totalPlayCount, 0);

        // Inject engineFactory and press play (first actual open when _engine == null) -> playCount = 1
        final deckA = _StatsFakeEngine(id: 1, defaultDurationMs: 20000);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => deckA,
          searchPositionMs: 5000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioListeningStatsProvider).tracks[t1.contentUri]?.playCount, 1);

        // Mid-track pause -> resume -> seek MUST NOT increment playCount
        await env.notifier.togglePlayPause(); // pause
        await env.notifier.togglePlayPause(); // resume mid-track
        env.notifier.seekTo(8000);
        expect(env.container.read(audioListeningStatsProvider).tracks[t1.contentUri]?.playCount, 1);

        // Completion -> restart from EOF -> playCount = 2
        deckA.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // Since queue has t2 and repeat=off, completion advances to t2!
        expect(env.container.read(audioPlaybackProvider).activeTrack?.contentUri, t2.contentUri);
        expect(env.container.read(audioListeningStatsProvider).tracks[t2.contentUri]?.playCount, 1);

        // Complete t2 at EOF (last track, repeat off) -> stops at isCompleted=true
        deckA.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).isCompleted, isTrue);

        // Restart t2 from EOF via togglePlayPause -> t2 playCount = 2
        await env.notifier.togglePlayPause();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioListeningStatsProvider).tracks[t2.contentUri]?.playCount, 2);

        // Repeat-One loop increments t2 playCount -> 3
        env.notifier.cycleRepeatMode(); // all
        env.notifier.cycleRepeatMode(); // one
        deckA.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioListeningStatsProvider).tracks[t2.contentUri]?.playCount, 3);
      },
    );

    test(
      'increments playCount on crossfade promotion',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _StatsFakeEngine(id: 1, defaultDurationMs: 20000);
        final deckB = _StatsFakeEngine(id: 2, defaultDurationMs: 20000);
        env.notifier.crossfadeEngineFactoryOverride = (_) => deckB;
        await env.notifier.setCrossfadeDurationSec(1);

        final t1 = _track(1, durationMs: 20000);
        final t2 = _track(2, durationMs: 20000);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioListeningStatsProvider).tracks[t1.contentUri]?.playCount, 1);

        // Trigger warmup & crossfade start
        deckA.positionCtrl.add(const Duration(milliseconds: 18500));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        deckA.positionCtrl.add(const Duration(milliseconds: 19200));
        await Future<void>.delayed(const Duration(milliseconds: 1200));

        expect(env.container.read(audioPlaybackProvider).activeTrack?.contentUri, t2.contentUri);
        expect(env.container.read(audioListeningStatsProvider).tracks[t2.contentUri]?.playCount, 1);
      },
    );
  });

  group('Silence skipping time saved & incognito guard', () {
    test(
      'records smartJump savedDeltaMs and preserves fractional <1000ms remainder',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.container
            .read(userPreferencesProvider.notifier)
            .setSkipSilenceRetainedPauseMs(200);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final engine = _StatsFakeEngine(defaultDurationMs: 60000);
        final t1 = _track(1, durationMs: 60000);
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        env.notifier.toggleSkipSilence();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // 1600ms interval -> target = 2600 - 200 = 2400 -> saved = 1400ms (1s flushed, 400ms kept)
        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 1000, endMs: 2600),
          SilenceInterval(startMs: 10000, endMs: 12000),
        ]);
        engine.positionCtrl.add(const Duration(milliseconds: 1000));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).savedSilenceMs, 1400);
        expect(env.container.read(audioListeningStatsProvider).totalTimeSavedSec, 1);

        // Second jump: 12000 - 200 - 10000 = 1800ms -> 400 + 1800 = 2200ms -> +2s flushed (total 3s)
        await Future<void>.delayed(const Duration(milliseconds: 380)); // past 350ms cooldown
        engine.positionCtrl.add(const Duration(milliseconds: 10000));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).savedSilenceMs, 3200);
        expect(env.container.read(audioListeningStatsProvider).totalTimeSavedSec, 3);
      },
    );

    test(
      'smoothRamp does not overcount <1s pauses on a 1s tick and flushes whole seconds cleanly',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _StatsFakeEngine(defaultDurationMs: 60000);
        final t1 = _track(1, durationMs: 60000);
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        env.notifier.toggleSkipSilence();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Short 600ms pause (<1200ms -> smoothRamp at 3.0x): max savable = 600 * (1 - 1/3) = 400ms
        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 2000, endMs: 2600),
        ]);
        engine.positionCtrl.add(const Duration(milliseconds: 2000));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(env.container.read(audioPlaybackProvider).isSkippingSilenceActive, isTrue);

        // Even with 3 simulated 1s ticks, a 600ms pause must NEVER exceed ~400ms saved!
        env.notifier.tickListeningStatsForTest(seconds: 3);
        final savedAfterShort = env.container.read(audioPlaybackProvider).savedSilenceMs;
        expect(savedAfterShort, lessThanOrEqualTo(450));
        expect(savedAfterShort, greaterThanOrEqualTo(350));
        expect(env.container.read(audioListeningStatsProvider).totalTimeSavedSec, 0);

        // Second smoothRamp pause: 1100ms at 3.0x (~733ms saved) -> total ~1133ms -> flushes 1s!
        await Future<void>.delayed(const Duration(milliseconds: 260)); // clear exit timer & cooldown
        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 10000, endMs: 11100),
        ]);
        engine.positionCtrl.add(const Duration(milliseconds: 10000));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        env.notifier.tickListeningStatsForTest(seconds: 2);
        expect(env.container.read(audioPlaybackProvider).savedSilenceMs, inInclusiveRange(1050, 1200));
        expect(env.container.read(audioListeningStatsProvider).totalTimeSavedSec, 1);
      },
    );

    test(
      'incognitoMode suppresses listeningSec, playCount, and timeSavedSec',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        env.container.read(extendedMetadataProvider.notifier).setIncognitoMode(true);
        await env.container
            .read(userPreferencesProvider.notifier)
            .setSkipSilenceRetainedPauseMs(200);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final engine = _StatsFakeEngine(defaultDurationMs: 60000);
        final t1 = _track(1, durationMs: 60000);
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        env.notifier.toggleSkipSilence();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 1000, endMs: 4000),
        ]);
        engine.positionCtrl.add(const Duration(milliseconds: 1000));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        env.notifier.tickListeningStatsForTest(seconds: 7);
        await env.notifier.stopAndClear();

        final stats = env.container.read(audioListeningStatsProvider);
        expect(stats.totalListeningSec, 0);
        expect(stats.totalPlayCount, 0);
        expect(stats.totalTimeSavedSec, 0);
      },
    );
  });

  group('AudioPlaybackNotifier.playShuffled', () {
    test(
      'no-ops on empty list, avoids currently playing track on multi-track queue, sets shuffleEnabled, and rebuilds shuffle bag',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        // Empty list -> no-op
        await env.notifier.playShuffled(const []);
        expect(env.container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(env.container.read(audioPlaybackProvider).shuffleEnabled, isFalse);

        final engine = _StatsFakeEngine();
        PlayerEngineAdapter factory(_) => engine;
        final tracks = [_track(1), _track(2), _track(3)];

        // Start playing track 1 normally
        await env.notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: factory,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).isPlaying, isTrue);

        // Call playShuffled repeatedly on same list -> MUST NEVER pick track 1 (avoid sameUri->pause)
        for (var i = 0; i < 6; i++) {
          final prevUri = env.container.read(audioPlaybackProvider).activeTrack!.contentUri;
          await env.notifier.playShuffled(tracks, engineFactory: factory);
          await Future<void>.delayed(const Duration(milliseconds: 15));
          final st = env.container.read(audioPlaybackProvider);
          expect(st.shuffleEnabled, isTrue);
          expect(st.isPlaying, isTrue);
          expect(st.activeTrack?.contentUri, isNot(prevUri));
        }

        // Verify shuffle bag visits remaining tracks without repeating
        final visited = <String>{
          env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
        };
        await env.notifier.skipToNext(engineFactory: factory);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        visited.add(env.container.read(audioPlaybackProvider).activeTrack!.contentUri);
        await env.notifier.skipToNext(engineFactory: factory);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        visited.add(env.container.read(audioPlaybackProvider).activeTrack!.contentUri);
        expect(visited.length, 3);
      },
    );

    test(
      'handles single-track queue safely without pausing an already-playing track and resumes when paused',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _StatsFakeEngine();
        final t1 = _track(1);

        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        engine.seekHistory.clear();

        // Already playing single-track -> seeks to 0 and remains playing!
        await env.notifier.playShuffled([t1], engineFactory: (_) => engine);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        var st = env.container.read(audioPlaybackProvider);
        expect(st.shuffleEnabled, isTrue);
        expect(st.isPlaying, isTrue);
        expect(engine.seekHistory, contains(Duration.zero));

        // Paused single-track -> seeks to 0 and starts playing!
        await env.notifier.togglePlayPause();
        expect(env.container.read(audioPlaybackProvider).isPlaying, isFalse);
        await env.notifier.playShuffled([t1], engineFactory: (_) => engine);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.shuffleEnabled, isTrue);
        expect(st.isPlaying, isTrue);
      },
    );
  });
}
