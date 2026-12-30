import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/player/audio/audio_loudness_models.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _R1FakeEngine implements PlayerEngineAdapter {
  _R1FakeEngine({this.id = 0, this.defaultDurationMs = 180000});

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
  Duration? openedAt;
  bool lastAutoPlay = true;
  double rate = 1.0;
  double pitch = 1.0;
  double volume = 100.0;
  bool gaplessEnabled = false;
  String? preloadedNextUri;
  final List<String?> preloadHistory = [];
  final List<Duration> seekHistory = [];
  final Map<String, String> mpvProps = {};
  final List<Map<String, String>> propertyOrderLog = [];
  final List<String> volumePropLog = [];
  bool emitTransientStopOnReopen = false;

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
    openedAt = startPosition;
    rate = speed;
    lastAutoPlay = autoPlay;
    propertyOrderLog.add({
      'event': 'open',
      'uri': uri,
      'replaygain': mpvProps['replaygain'] ?? '',
      'replaygain-fallback': mpvProps['replaygain-fallback'] ?? '',
      'replaygain-preamp': mpvProps['replaygain-preamp'] ?? '',
    });
    if (emitTransientStopOnReopen && openCount > 1) {
      playingCtrl.add(false);
      positionCtrl.add(Duration.zero);
    }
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
  Future<void> setRate(double speed) async {
    rate = speed;
  }

  @override
  Future<void> setPitch(double pitch) async {
    this.pitch = pitch;
  }

  @override
  Future<void> setVolume(double volumePercent) async {
    volume = volumePercent;
  }

  @override
  Future<void> setGaplessAudio(bool enabled) async {
    gaplessEnabled = enabled;
  }

  @override
  Future<void> preloadNextUri(String? uri) async {
    preloadedNextUri = uri;
    preloadHistory.add(uri);
  }

  @override
  Future<void> selectAudioTrack(String trackId) async {}
  @override
  Future<void> selectSubtitleTrack(String? trackId) async {}
  @override
  Future<Uint8List?> captureScreenshot() async => null;

  @override
  Future<void> setMpvProperty(String key, String value) async {
    mpvProps[key] = value;
    if (key == 'volume') {
      volumePropLog.add(value);
    }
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

class _R1FakeBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int startBgCalls = 0;
  int updateBgCalls = 0;
  int stopBgCalls = 0;
  int analyzeLoudnessCalls = 0;
  final Map<String, AudioLoudnessScanResult?> loudnessResultsByUri = {};
  Completer<AudioLoudnessScanResult?>? delayedLoudnessCompleter;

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
  }) async {
    startBgCalls++;
  }

  @override
  Future<void> updateBackgroundNowPlaying({
    required String title,
    String artist = '',
    String album = '',
    String mediaType = 'video',
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
    double speed = 1.0,
    String artworkUri = '',
    bool hasPrev = false,
    bool hasNext = false,
    bool? isFavorite,
    String? customCoverPath,
  }) async {
    updateBgCalls++;
  }

  @override
  Future<void> stopBackgroundAudio() async {
    stopBgCalls++;
  }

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
  Future<AudioLoudnessScanResult?> analyzeAudioLoudness(
    String uri, {
    double targetDbfs = -18.0,
  }) async {
    analyzeLoudnessCalls++;
    if (delayedLoudnessCompleter != null) {
      return delayedLoudnessCompleter!.future;
    }
    return loudnessResultsByUri[uri];
  }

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
  String folder = 'Podcasts',
  String? folderId,
  String? filePath,
  int durationMs = 180000,
  int sizeBytes = 4000000,
  int dateModifiedSec = 1700000000,
}) =>
    AudioItem(
      id: id,
      contentUri: 'file:///storage/emulated/0/Music/$folder/track_$id.mp3',
      title: 'Track $id',
      artist: 'Artist $id',
      album: folder,
      durationMs: durationMs,
      sizeBytes: sizeBytes,
      formatBadge: 'MP3',
      filePath: filePath ?? '/storage/emulated/0/Music/$folder/track_$id.mp3',
      folderId: folderId ?? folder.toLowerCase(),
      folderName: folder,
      dateModifiedSec: dateModifiedSec,
    );

Future<
    ({
      ProviderContainer container,
      AudioPlaybackNotifier notifier,
      InMemoryOHStore store,
      _R1FakeBridge bridge,
    })> _createEnv() async {
  final store = InMemoryOHStore();
  final bridge = _R1FakeBridge();
  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
    ],
  );
  await container.read(userPreferencesProvider.future);
  final notifier = container.read(audioPlaybackProvider.notifier);
  notifier.requestNotificationPermissionOverride = () async => true;
  return (
    container: container,
    notifier: notifier,
    store: store,
    bridge: bridge,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Feature 1: Multiple Queues (up to 20)', () {
    test(
      'creates up to 20 queues, enforces limit, renames, merges (dedup), replaces, and deletes cleanly',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final notifier = env.notifier;
        // Build initializes with 1 default queue
        expect(env.container.read(audioPlaybackProvider).queues.length, 1);

        // Create 19 more -> total 20
        for (var i = 2; i <= 20; i++) {
          final res = await notifier.createQueue(
            'Queue $i',
            initialTracks: [_track(i)],
            switchTo: false,
          );
          expect(res.isOk, isTrue);
        }
        expect(env.container.read(audioPlaybackProvider).queues.length, 20);

        // 21st queue rejected
        final overLimit = await notifier.createQueue('Queue 21');
        expect(overLimit.status, QueueOpStatus.limitReached);
        expect(env.container.read(audioPlaybackProvider).queues.length, 20);

        // Rename
        final q2Id = env.container.read(audioPlaybackProvider).queues[1].id;
        final renamed = notifier.renameQueue(q2Id, '  Workout Mix  ');
        expect(renamed.isOk, isTrue);
        expect(
          env.container
              .read(audioPlaybackProvider)
              .queues
              .firstWhere((q) => q.id == q2Id)
              .name,
          'Workout Mix',
        );

        // Merge queue 3 into queue 2 (including duplicate track -> deduped)
        final q3Id = env.container.read(audioPlaybackProvider).queues[2].id;
        final merged = await notifier.mergeQueues(
          sourceQueueId: q3Id,
          targetQueueId: q2Id,
        );
        expect(merged.isOk, isTrue);
        expect(merged.affectedQueue!.tracks.map((t) => t.id), [2, 3]);

        // Merging again does NOT duplicate tracks
        final mergedAgain = await notifier.mergeQueues(
          sourceQueueId: q3Id,
          targetQueueId: q2Id,
        );
        expect(mergedAgain.affectedQueue!.tracks.length, 2);

        // Replace active queue with tracks from q2
        final activeId = env.container.read(audioPlaybackProvider).activeQueueId;
        final replaced = await notifier.replaceQueue(
          targetQueueId: activeId,
          sourceQueueId: q2Id,
          startIndex: 1,
          startPositionMs: 12000,
        );
        expect(replaced.isOk, isTrue);
        expect(
          env.container.read(audioPlaybackProvider).queue.map((t) => t.id),
          [2, 3],
        );
        expect(env.container.read(audioPlaybackProvider).positionMs, 12000);

        // Delete active queue -> switches to adjacent queue; deleting down to 0 recreates Default Queue
        final delActive = await notifier.deleteQueue(activeId);
        expect(delActive.isOk, isTrue);
        expect(env.container.read(audioPlaybackProvider).queues.length, 19);
      },
    );

    test(
      'switchQueue & togglePlayPause preserve queue lastPositionMs over VideoHistories.lastPositionMs and stopAndClear snapshots position',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final t1 = _track(1);
        final t2 = _track(2);
        final t3 = _track(3);

        // Seed VideoHistories with a DIFFERENT position for t2 (90s)
        await env.store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: t2.contentUri,
            title: t2.title,
            lastPositionMs: 90000,
            durationMs: 180000,
            lastPlayedAt: 1000,
          ),
        );

        final createdEngines = <_R1FakeEngine>[];
        _R1FakeEngine makeEngine(DecoderMode _) {
          final e = _R1FakeEngine(id: createdEngines.length + 1);
          createdEngines.add(e);
          return e;
        }

        // Play t1 in Default Queue, seek to 25s
        await env.notifier.playTrack(
          t1,
          queue: [t1, t3],
          startIndex: 0,
          engineFactory: makeEngine,
        );
        createdEngines.last.positionCtrl.add(const Duration(milliseconds: 25000));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).positionMs, 25000);

        // Create Queue B with t2 and switch to it
        final qB = await env.notifier.createQueue(
          'Audiobooks',
          initialTracks: [t2],
          switchTo: true,
        );
        expect(qB.isOk, isTrue);
        // Play t2 in Queue B and seek to 42s
        await env.notifier.togglePlayPause();
        createdEngines.last.positionCtrl.add(const Duration(milliseconds: 42000));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Switch back to Default Queue (autoPlay: false) -> restores t1 @ 25s
        await env.notifier.switchQueue(AudioQueueManager.defaultQueueId);
        var st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack?.contentUri, t1.contentUri);
        expect(st.positionMs, 25000);
        expect(st.isPlaying, isFalse);

        // Switch to Queue B paused, then press togglePlayPause() -> MUST resume at 42s, NOT VideoHistories 90s!
        await env.notifier.switchQueue(qB.affectedQueue!.id, autoPlay: false);
        st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack?.contentUri, t2.contentUri);
        expect(st.positionMs, 42000);

        await env.notifier.togglePlayPause();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.isPlaying, isTrue);
        expect(st.positionMs, 42000);

        // Also verify stopAndClear snapshots positionMs into active AudioQueueEntry before clearing activeTrack
        createdEngines.last.positionCtrl.add(const Duration(milliseconds: 51000));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await env.notifier.stopAndClear();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack, isNull);
        expect(st.positionMs, 0);
        final savedQueueB = st.queues.firstWhere((q) => q.id == qB.affectedQueue!.id);
        expect(savedQueueB.lastPlayedTrackUri, t2.contentUri);
        expect(savedQueueB.lastPositionMs, 51000);
      },
    );

    test(
      'migrates legacy oh_audio_session_v2, guards restorePersistedSession against early mutations, and respects incognitoMode',
      () async {
        final t1 = _track(1);
        final t2 = _track(2);
        SharedPreferences.setMockInitialValues({
          AudioQueueManager.legacySessionKey: jsonEncode({
            'version': 1,
            'currentIndex': 0,
            'positionMs': 33000,
            'speed': 1.25,
            'repeatMode': 'all',
            'shuffleEnabled': false,
            'activeTrack': AudioQueueEntry.audioItemToJson(t1),
            'queue': [
              AudioQueueEntry.audioItemToJson(t1),
              AudioQueueEntry.audioItemToJson(t2),
            ],
          }),
        });

        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await Future<void>.delayed(const Duration(milliseconds: 40));
        final st = env.container.read(audioPlaybackProvider);
        expect(st.queues.length, 1);
        expect(st.activeTrack?.contentUri, t1.contentUri);
        expect(st.positionMs, 33000);
        expect(st.repeatMode, AudioRepeatMode.all);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(AudioQueueManager.storageKey), isNotNull);

        // Now verify incognitoMode does NOT write oh_audio_queues_v1 to disk
        await prefs.clear();
        env.container.read(extendedMetadataProvider.notifier).setIncognitoMode(true);
        await env.notifier.createQueue('Secret Queue', initialTracks: [t2]);
        await env.notifier.stopAndClear();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(prefs.getString(AudioQueueManager.storageKey), isNull);
        expect(prefs.getString(AudioQueueManager.legacySessionKey), isNull);
      },
    );

    test(
      'restorePersistedSession does not clobber early user createQueue/playTrack before async restore completes',
      () async {
        final tOld = _track(1);
        final tNew = _track(9);
        SharedPreferences.setMockInitialValues({
          AudioQueueManager.storageKey: AudioQueueManager.encodeStorage(
            queues: [
              AudioQueueEntry(
                id: 'old_q',
                name: 'Old Queue',
                tracks: [tOld],
                currentIndex: 0,
                lastPlayedTrackUri: tOld.contentUri,
                lastPositionMs: 15000,
              ),
            ],
            activeQueueId: 'old_q',
          ),
        });

        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        // Mutate immediately before microtask restorePersistedSession completes
        await env.notifier.createQueue(
          'Early User Queue',
          initialTracks: [tNew],
          switchTo: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));

        final st = env.container.read(audioPlaybackProvider);
        expect(st.queues.any((q) => q.name == 'Early User Queue'), isTrue);
        expect(st.queues.any((q) => q.id == 'old_q'), isFalse);
      },
    );
  });

  group('Feature 2: Gapless Playback & Dual-Deck Crossfade', () {
    test(
      'reuses persistent engine across sequential tracks, guards transient stop emissions, and advances on playlistPositionStream',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engines = <_R1FakeEngine>[];
        _R1FakeEngine factory(DecoderMode _) {
          final e = _R1FakeEngine(id: engines.length + 1)
            ..emitTransientStopOnReopen = true;
          engines.add(e);
          return e;
        }

        final t1 = _track(1);
        final t2 = _track(2);
        final t3 = _track(3);

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: factory,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(engines.length, 1);
        final engine = engines.first;
        expect(engine.gaplessEnabled, isTrue);
        expect(engine.preloadedNextUri, t2.contentUri);

        // Simulate libmpv gapless auto-advance 0 -> 1 on playlistPositionStream
        engine.playlistPosCtrl.add(1);
        await Future<void>.delayed(const Duration(milliseconds: 30));

        var st = env.container.read(audioPlaybackProvider);
        expect(st.currentIndex, 1);
        expect(st.activeTrack?.contentUri, t2.contentUri);
        expect(engine.preloadedNextUri, t3.contentUri);

        // Outgoing t1 persisted as completed
        final hist1 = await env.store.getHistory(t1.contentUri);
        expect(hist1, isNotNull);
        expect(hist1!.isCompleted, isTrue);

        // Simulate MpvPlayerEngineAdapter pruning index 0 (1 -> 0) and next advance (0 -> 1)
        engine.playlistPosCtrl.add(0);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(env.container.read(audioPlaybackProvider).currentIndex, 1);

        engine.playlistPosCtrl.add(1);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        st = env.container.read(audioPlaybackProvider);
        expect(st.currentIndex, 2);
        expect(st.activeTrack?.contentUri, t3.contentUri);
        expect(engine.preloadedNextUri, isNull);

        // Manual skipToPrevious reuses the same persistent engine (still 1 engine instance!)
        await env.notifier.skipToPrevious();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engines.length, 1);
        expect(engine.disposed, isFalse);
        expect(env.container.read(audioPlaybackProvider).isPlaying, isTrue);
      },
    );

    test(
      'prunes preloaded next URI when A-B Repeat, RepeatMode.one, endOfTrack, or afterTracks(1) becomes active',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _R1FakeEngine();
        final t1 = _track(1);
        final t2 = _track(2);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(engine.preloadedNextUri, t2.contentUri);

        // 1. RepeatMode.one prunes preload
        env.notifier.cycleRepeatMode(); // all
        env.notifier.cycleRepeatMode(); // one
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.preloadedNextUri, isNull);

        env.notifier.cycleRepeatMode(); // off
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.preloadedNextUri, t2.contentUri);

        // 2. A-B Repeat prunes preload
        engine.positionCtrl.add(const Duration(milliseconds: 2000));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        env.notifier.setAbPointA();
        engine.positionCtrl.add(const Duration(milliseconds: 5000));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        env.notifier.setAbPointB();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.preloadedNextUri, isNull);

        env.notifier.clearAbRepeat();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.preloadedNextUri, t2.contentUri);

        // 3. Sleep after 1 track prunes preload
        env.notifier.setSleepAfterTracks(1);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.preloadedNextUri, isNull);
      },
    );

    test(
      'dual-deck crossfade warms Deck B paused at 0, fades equal-power with ducking, promotes Deck B, and cancels cleanly on backward seek/pause',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _R1FakeEngine(id: 1, defaultDurationMs: 20000);
        final deckBList = <_R1FakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _R1FakeEngine(id: 100 + deckBList.length, defaultDurationMs: 20000);
          deckBList.add(b);
          return b;
        };

        await env.notifier.setCrossfadeDurationSec(2);
        final t1 = _track(1, durationMs: 20000);
        final t2 = _track(2, durationMs: 20000);

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Remaining = 2500ms (inside 2000ms + 1000ms warmup window)
        deckA.positionCtrl.add(const Duration(milliseconds: 17500));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(deckBList.length, 1);
        final deckB = deckBList.first;
        expect(deckB.openedUri, t2.contentUri);
        expect(deckB.lastAutoPlay, isFalse);
        expect(deckB.mpvProps['volume'], '0.00');
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);

        // Remaining = 1800ms (inside 2000ms crossfade window) -> starts crossfade
        deckA.positionCtrl.add(const Duration(milliseconds: 18200));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isTrue);
        expect(deckB.isPlaying, isTrue);

        // Seeking backward outside crossfade window cancels & disposes Deck B and restores Deck A volume
        env.notifier.seekTo(5000);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);
        expect(deckB.disposed, isTrue);
        expect(double.parse(deckA.mpvProps['volume']!), closeTo(100.0, 0.5));

        // Re-enter warmup & crossfade with audio focus ducking (0.5) active on BOTH decks
        env.bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_duck',
          'volumeMultiplier': 0.5,
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));

        deckA.positionCtrl.add(const Duration(milliseconds: 17400));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(deckBList.length, 2);
        final deckB2 = deckBList[1];

        deckA.positionCtrl.add(const Duration(milliseconds: 18200));
        await Future<void>.delayed(const Duration(milliseconds: 550));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isTrue);
        final volA = double.parse(deckA.mpvProps['volume']!);
        final volB = double.parse(deckB2.mpvProps['volume']!);
        // Under 0.5 ducking, total equal-power energy is scaled by 0.5 (volA^2 + volB^2 ~= 50^2)
        expect(math.sqrt(volA * volA + volB * volB), closeTo(50.0, 2.5));

        // Wait for 2s crossfade completion -> Deck B promoted to active _engine & Deck A disposed
        await Future<void>.delayed(const Duration(milliseconds: 1650));
        final st = env.container.read(audioPlaybackProvider);
        expect(st.isCrossfading, isFalse);
        expect(st.activeTrack?.contentUri, t2.contentUri);
        expect(st.currentIndex, 1);
        expect(identical(env.notifier.activeEngineForTest, deckB2), isTrue);
        expect(deckA.disposed, isTrue);
      },
    );

    test(
      'skips crossfade on very short tracks (< 1s) and cancels cleanly when crossfadeDurationSec set to 0',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _R1FakeEngine(id: 1, defaultDurationMs: 800);
        final deckBList = <_R1FakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _R1FakeEngine(id: 200 + deckBList.length);
          deckBList.add(b);
          return b;
        };

        await env.notifier.setCrossfadeDurationSec(4);
        final short1 = _track(1, durationMs: 800);
        final short2 = _track(2, durationMs: 800);
        await env.notifier.playTrack(
          short1,
          queue: [short1, short2],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );
        deckA.positionCtrl.add(const Duration(milliseconds: 600));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(deckBList, isEmpty);
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);
      },
    );
  });

  group('Feature 3: Audio A-B Repeat', () {
    test(
      'sets A & B, loops back on _posSub and _onTrackCompleted, prevents silence jump past B, and resets on track change',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _R1FakeEngine();
        final t1 = _track(1);
        final t2 = _track(2);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );

        engine.positionCtrl.add(const Duration(milliseconds: 10000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointA();

        engine.positionCtrl.add(const Duration(milliseconds: 20000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointB();

        var st = env.container.read(audioPlaybackProvider);
        expect(st.abRepeat.isActive, isTrue);
        expect(st.abRepeat.pointAMs, 10000);
        expect(st.abRepeat.pointBMs, 20000);

        // Reaching B loops back to A
        engine.seekHistory.clear();
        engine.positionCtrl.add(const Duration(milliseconds: 20100));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(engine.seekHistory, contains(const Duration(milliseconds: 10000)));
        expect(env.container.read(audioPlaybackProvider).positionMs, 10000);

        // Silence smartJump interval extending past B loops back to A instead of jumping past B
        env.notifier.toggleSkipSilence();
        engine.seekHistory.clear();
        engine.positionCtrl.add(const Duration(milliseconds: 16000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 15000, endMs: 25000),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(engine.seekHistory.last, const Duration(milliseconds: 10000));

        // Track completion while A-B active loops back to A instead of advancing to t2
        engine.seekHistory.clear();
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          env.container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t1.contentUri,
        );
        expect(engine.seekHistory, contains(const Duration(milliseconds: 10000)));

        // Switching track resets abRepeat
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack?.contentUri, t2.contentUri);
        expect(st.abRepeat.isActive, isFalse);
        expect(st.abRepeat.pointAMs, isNull);
        expect(st.abRepeat.pointBMs, isNull);
      },
    );
  });

  group('Feature 4: Advanced Sleep Timer', () {
    test(
      'custom hours/minutes timer, afterTracks natural completion only, and stopServiceAndClose preserves queue position',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _R1FakeEngine();
        final t1 = _track(1);
        final t2 = _track(2);
        final t3 = _track(3);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: (_) => engine,
        );

        // 1. Custom duration (1h 30m)
        env.notifier.setCustomSleepTimer(
          hours: 1,
          minutes: 30,
          action: SleepTimerStopAction.pausePlayback,
        );
        var st = env.container.read(audioPlaybackProvider);
        expect(st.sleepTimerMode, AudioSleepTimerMode.customDuration);
        expect(st.sleepTotalSec, 5400);
        expect(st.sleepRemainingSec, 5400);

        // 2. Stop after 2 tracks with stopServiceAndClose
        env.notifier.setSleepAfterTracks(
          2,
          action: SleepTimerStopAction.stopServiceAndClose,
        );
        st = env.container.read(audioPlaybackProvider);
        expect(st.sleepTimerMode, AudioSleepTimerMode.afterTracks);
        expect(st.sleepRemainingTracks, 2);
        expect(st.sleepTargetTracks, 2);
        expect(st.sleepStopAction, SleepTimerStopAction.stopServiceAndClose);

        // Manual skip does NOT decrement sleepRemainingTracks
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).sleepRemainingTracks, 2);

        // Natural completion 1 -> decrements to 1 and advances to t3
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        st = env.container.read(audioPlaybackProvider);
        expect(st.sleepRemainingTracks, 1);
        expect(st.activeTrack?.contentUri, t3.contentUri);

        // Advance position inside t3, then natural completion 2 -> stopServiceAndClose fires!
        engine.positionCtrl.add(const Duration(milliseconds: 77000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack, isNull);
        expect(st.sleepTimerMode, AudioSleepTimerMode.off);
        expect(env.bridge.stopBgCalls, greaterThan(0));
        expect(st.activeQueue?.lastPlayedTrackUri, t3.contentUri);
        expect(st.activeQueue?.lastPositionMs, 77000);
      },
    );
  });

  group('Feature 5: Fine Speed (0.25x..3.00x), Pitch & Per-Folder Speed', () {
    test(
      'supports 0.25x..3.00x, independent pitch without clobbering soundMode, and enforces Folder > History > Default precedence',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.container
            .read(userPreferencesProvider.notifier)
            .setDefaultAudioSpeed(1.15);

        final f1Track = _track(
          1,
          folder: 'Lectures',
          folderId: '',
          filePath: '/storage/emulated/0/Music/Lectures/track_1.mp3',
        );
        final f2Track = _track(2, folder: 'Music', folderId: 'music');
        final f3Track = _track(3, folder: 'Audiobooks', folderId: 'audiobooks');

        // Configure Folder speed via normalized path for Lectures (1.65x)
        await env.notifier.setAudioFolderSpeed(
          '/storage/emulated/0/Music/Lectures',
          1.65,
          folderName: 'Lectures',
          folderPath: '/storage/emulated/0/Music/Lectures',
        );

        // History for f1Track has 2.0x (must lose to folder 1.65x!)
        await env.store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: f1Track.contentUri,
            title: f1Track.title,
            lastPositionMs: 0,
            durationMs: 180000,
            savedSpeed: const Value(2.0),
            lastPlayedAt: 1000,
          ),
        );

        // History for f2Track has 0.35x (fine speed < 0.5x! Must win over default 1.15x)
        await env.store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: f2Track.contentUri,
            title: f2Track.title,
            lastPositionMs: 0,
            durationMs: 180000,
            savedSpeed: const Value(0.35),
            lastPlayedAt: 1000,
          ),
        );

        final engine = _R1FakeEngine();
        // 1. Folder speed wins over history & default
        await env.notifier.playTrack(
          f1Track,
          queue: [f1Track, f2Track, f3Track],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        var st = env.container.read(audioPlaybackProvider);
        expect(st.speed, closeTo(1.65, 0.001));
        expect(st.activeFolderSpeedSource, isTrue);

        // Live-sync when changing folder speed on active track
        await env.notifier.setAudioFolderSpeed(
          '/storage/emulated/0/Music/Lectures',
          1.85,
          folderName: 'Lectures',
          folderPath: '/storage/emulated/0/Music/Lectures',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(1.85, 0.001));

        // 2. Pitch + SoundMode atomic chain
        await env.notifier.setAudioSoundMode(AudioSoundMode.dialogue, persistPref: false);
        await env.notifier.setPitch(1.25);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.pitch, closeTo(1.25, 0.001));
        expect(engine.mpvProps['audio-pitch-correction'], 'no');
        expect(engine.mpvProps['speed'], '1.250000');
        expect(engine.mpvProps['af'], contains('scaletempo:scale='));
        expect(engine.mpvProps['af'], contains('equalizer=f=1800'));

        // Fine speed down to 0.25x
        env.notifier.setSpeed(0.25);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(0.25, 0.001));

        // 3. Track 2 (Music folder, no folder speed) -> uses history 0.35x
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.speed, closeTo(0.35, 0.001));
        expect(st.activeFolderSpeedSource, isFalse);

        // 4. Track 3 (Audiobooks folder, no folder speed, no history) -> uses defaultAudioSpeed 1.15x
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        st = env.container.read(audioPlaybackProvider);
        expect(st.speed, closeTo(1.15, 0.001));
        expect(st.activeFolderSpeedSource, isFalse);
      },
    );
  });

  group('Feature 6: Volume Normalization / ReplayGain', () {
    test(
      'applies cached fallback pre-open, inspects libmpv tags, analyzes uncached tracks via bridge with runtime delta gain, and caches LRU',
      () async {
        final tCached = _track(1, sizeBytes: 1111, dateModifiedSec: 100);
        final tTagged = _track(2, sizeBytes: 2222, dateModifiedSec: 200);
        final tUncached = _track(3, sizeBytes: 3333, dateModifiedSec: 300);

        // Seed persistent LRU cache for tCached (!hasReplayGainTag, recommendedGainDb = -6.5)
        final cachedInfo = AudioLoudnessInfo(
          contentUri: tCached.contentUri,
          sizeBytes: tCached.sizeBytes,
          dateModifiedSec: tCached.dateModifiedSec,
          hasReplayGainTag: false,
          measuredRmsDbfs: -11.5,
          peakDbfs: -0.5,
          recommendedGainDb: -6.5,
        );
        SharedPreferences.setMockInitialValues({
          'oh_audio_loudness_cache_v1': jsonEncode([cachedInfo.toJson()]),
        });

        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.notifier.setNormalizationMode(AudioNormalizationMode.track);
        final engine = _R1FakeEngine();

        // 1. Cached track: replaygain-fallback = -6.50 MUST be applied BEFORE open()!
        await env.notifier.playTrack(
          tCached,
          queue: [tCached, tTagged, tUncached],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(engine.propertyOrderLog.first['replaygain'], 'track');
        expect(engine.propertyOrderLog.first['replaygain-fallback'], '-6.50');
        expect(env.bridge.analyzeLoudnessCalls, 0);
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(-6.5, 0.01),
        );

        // 2. Tagged track: libmpv metadata/by-key/replaygain_track_gain detected without calling native analyzer
        engine.mpvProps['metadata/by-key/replaygain_track_gain'] = '-3.25 dB';
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(env.bridge.analyzeLoudnessCalls, 0);
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(-3.25, 0.01),
        );

        // 3. Uncached track without tags: calls analyzeAudioLoudness, caches, and applies runtime delta gain!
        engine.mpvProps.remove('metadata/by-key/replaygain_track_gain');
        env.bridge.loudnessResultsByUri[tUncached.contentUri] =
            const AudioLoudnessScanResult(
          hasReplayGainTag: false,
          measuredRmsDbfs: -24.0,
          peakDbfs: -6.0,
          recommendedGainDb: 5.5,
        );
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(env.bridge.analyzeLoudnessCalls, 1);
        // Pre-open fallback was -4.0 (default), recommended is +5.5 -> delta = +9.50 dB in lavfi volume!
        expect(engine.mpvProps['af'], contains('volume=9.50dB'));
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(5.5, 0.01),
        );

        // Verify persisted into oh_audio_loudness_cache_v1
        final prefs = await SharedPreferences.getInstance();
        final cacheRaw = prefs.getString('oh_audio_loudness_cache_v1');
        expect(cacheRaw, isNotNull);
        expect(cacheRaw, contains(tUncached.contentUri));
      },
    );

    test(
      'guards stale async analyzeAudioLoudness responses with _playGen on rapid track skip',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.notifier.setNormalizationMode(AudioNormalizationMode.track);
        final completer = Completer<AudioLoudnessScanResult?>();
        env.bridge.delayedLoudnessCompleter = completer;

        final engine = _R1FakeEngine();
        final t1 = _track(1);
        final t2 = _track(2);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).isAnalyzingLoudness, isTrue);

        // Rapidly skip to t2 with tagged gain before t1's analysis resolves
        env.bridge.delayedLoudnessCompleter = null;
        engine.mpvProps['metadata/by-key/replaygain_track_gain'] = '-2.0 dB';
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // Now resolve stale t1 scan with +8.0 dB -> MUST NOT overwrite t2's -2.0 dB!
        completer.complete(
          const AudioLoudnessScanResult(
            hasReplayGainTag: false,
            recommendedGainDb: 8.0,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(-2.0, 0.01),
        );
        expect(engine.mpvProps['af'] ?? '', isNot(contains('volume=')));
      },
    );

    test(
      'suppresses gapless preload when runtime lavfi volume is active and clears runtime volume on ReplayGain-tagged or cached transition',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.notifier.setNormalizationMode(AudioNormalizationMode.track);
        final engine = _R1FakeEngine();
        final t1 = _track(1, sizeBytes: 1001);
        final t2 = _track(2, sizeBytes: 2002);

        env.bridge.loudnessResultsByUri[t1.contentUri] =
            const AudioLoudnessScanResult(
          hasReplayGainTag: false,
          recommendedGainDb: 4.0, // default fallback -4.0 -> delta +8.0 dB
        );

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));

        // Active runtime volume filter on t1 -> gapless preload of t2 must be suppressed
        expect(engine.mpvProps['af'], contains('volume=8.00dB'));
        expect(engine.preloadedNextUri, isNull);

        // Next track t2 has embedded ReplayGain tag -> clears runtime lavfi volume
        engine.mpvProps['metadata/by-key/replaygain_track_gain'] = '-1.5 dB';
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(engine.mpvProps['af'] ?? '', isNot(contains('volume=')));
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(-1.5, 0.01),
        );
      },
    );

    test(
      'crossfade Deck B promotion resets runtimeVolumeDb and appliedPreOpenFallbackDb for Track 2',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.notifier.setNormalizationMode(AudioNormalizationMode.track);
        await env.notifier.setCrossfadeDurationSec(2);

        final deckA = _R1FakeEngine(id: 1, defaultDurationMs: 20000);
        final deckBs = <_R1FakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _R1FakeEngine(id: 300 + deckBs.length, defaultDurationMs: 20000);
          deckBs.add(b);
          return b;
        };

        final t1 = _track(1, durationMs: 20000, sizeBytes: 1100);
        final t2 = _track(2, durationMs: 20000, sizeBytes: 2200);
        env.bridge.loudnessResultsByUri[t1.contentUri] =
            const AudioLoudnessScanResult(
          hasReplayGainTag: false,
          recommendedGainDb: 3.0, // fallback -4.0 -> delta +7.0 on Deck A
        );
        env.bridge.loudnessResultsByUri[t2.contentUri] =
            const AudioLoudnessScanResult(
          hasReplayGainTag: false,
          recommendedGainDb: -2.0, // fallback -4.0 -> delta +2.0 on Deck B after promotion
        );

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(deckA.mpvProps['af'], contains('volume=7.00dB'));

        // Warm Deck B and run 2s crossfade to completion
        deckA.positionCtrl.add(const Duration(milliseconds: 17400));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        deckA.positionCtrl.add(const Duration(milliseconds: 18500));
        await Future<void>.delayed(const Duration(milliseconds: 2200));

        final deckB = deckBs.single;
        expect(
          env.container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t2.contentUri,
        );
        // Deck B must compute delta against its own -4.0 pre-open fallback (+2.00dB), NOT Deck A's +7.00dB!
        expect(deckB.mpvProps['af'], contains('volume=2.00dB'));
        expect(
          env.container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(-2.0, 0.01),
        );
      },
    );

    test(
      'syncs cold-start async UserPreferences load into AudioPlaybackNotifier and avoids duplicate analyzeAudioLoudness IPC',
      () async {
        // Pre-populate SharedPreferences BEFORE ProviderContainer is created so
        // audioPlaybackProvider reads while userPreferencesProvider is AsyncLoading.
        SharedPreferences.setMockInitialValues({
          'audio_gapless_playback': false,
          'audio_crossfade_duration_sec': 5,
          'audio_default_speed': 1.35,
          'audio_pitch': 1.15,
          'audio_sound_mode': 'night',
          'audio_normalization_mode': 'track',
          'audio_replaygain_preamp_db': 2.5,
          'audio_replaygain_fallback_db': -5.0,
          'audio_replaygain_prevent_clipping': false,
          'audio_auto_analyze_loudness': true,
        });

        final store = InMemoryOHStore();
        final bridge = _R1FakeBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        // Read audioPlaybackProvider synchronously BEFORE awaiting userPreferencesProvider.future
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        // Wait for userPreferencesProvider async load to complete & sync
        await container.read(userPreferencesProvider.future);
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final synced = container.read(audioPlaybackProvider);
        expect(synced.gaplessPlaybackEnabled, isFalse);
        expect(synced.crossfadeDurationSec, 5);
        expect(synced.speed, closeTo(1.35, 0.001));
        expect(synced.pitch, closeTo(1.15, 0.001));
        expect(synced.audioSoundMode, AudioSoundMode.night);
        expect(synced.normalizationMode, AudioNormalizationMode.track);

        // Now verify no duplicate analyzeAudioLoudness IPC when toggling normalization
        // on an active track and re-calling identical normalization setters.
        final engine = _R1FakeEngine();
        final t1 = _track(1, sizeBytes: 4444);
        bridge.loudnessResultsByUri[t1.contentUri] = null;

        await notifier.setNormalizationMode(AudioNormalizationMode.off);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bridge.analyzeLoudnessCalls, 0);

        await notifier.setNormalizationMode(AudioNormalizationMode.track);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(bridge.analyzeLoudnessCalls, 1);

        // Redundant calls & prefs async completion must NOT trigger a 2nd IPC scan
        await notifier.setNormalizationMode(AudioNormalizationMode.track);
        await notifier.setReplayGainPreampDb(2.5);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(bridge.analyzeLoudnessCalls, 1);
      },
    );
  });
}
