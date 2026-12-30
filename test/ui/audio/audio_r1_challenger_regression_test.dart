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
import 'package:oh_player/player/audio/audio_loudness_models.dart';
import 'package:oh_player/player/audio/mpv_audio_pipeline.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tools/ab_repeat_controller.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ChallengerFakeEngine implements PlayerEngineAdapter {
  _ChallengerFakeEngine({this.id = 0, this.defaultDurationMs = 180000});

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
  int pauseCount = 0;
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
      'replaygain-clip': mpvProps['replaygain-clip'] ?? '',
    });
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
    pauseCount++;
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

class _ChallengerFakeBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int startBgCalls = 0;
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
  }) async {}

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
      _ChallengerFakeBridge bridge,
    })> _createEnv() async {
  final store = InMemoryOHStore();
  final bridge = _ChallengerFakeBridge();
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

  group('Challenger Area 1: Multi-Queue Edge Cases', () {
    test(
      'enforces 20-queue boundary, merges empty/overlapping queues, replaces with empty list, and deletes last queue',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final notifier = env.notifier;
        final t1 = _track(1);
        final t2 = _track(2);
        final t3 = _track(3);

        // Build 20 queues (1 default + 19 created)
        for (var i = 2; i <= 20; i++) {
          final res = await notifier.createQueue(
            'Q$i',
            initialTracks: i == 2 ? [t1, t2] : (i == 3 ? [t2, t3] : const []),
            switchTo: false,
          );
          expect(res.isOk, isTrue);
        }
        expect(env.container.read(audioPlaybackProvider).queues.length, 20);

        // 21st rejected
        final q21 = await notifier.createQueue('Q21');
        expect(q21.status, QueueOpStatus.limitReached);
        expect(env.container.read(audioPlaybackProvider).queues.length, 20);

        // Merge empty queue Q4 into Q2 -> no change
        final queues = env.container.read(audioPlaybackProvider).queues;
        final q2Id = queues[1].id;
        final q3Id = queues[2].id;
        final q4Id = queues[3].id;
        final mergeEmptyIntoPopulated = await notifier.mergeQueues(
          sourceQueueId: q4Id,
          targetQueueId: q2Id,
        );
        expect(mergeEmptyIntoPopulated.isOk, isTrue);
        expect(mergeEmptyIntoPopulated.affectedQueue!.tracks.map((t) => t.id), [1, 2]);

        // Merge overlapping Q3 ([t2, t3]) into Q2 ([t1, t2]) -> [t1, t2, t3]
        final mergeOverlap = await notifier.mergeQueues(
          sourceQueueId: q3Id,
          targetQueueId: q2Id,
        );
        expect(mergeOverlap.isOk, isTrue);
        expect(mergeOverlap.affectedQueue!.tracks.map((t) => t.id), [1, 2, 3]);

        // Merge populated Q2 into empty Q4 -> [t1, t2, t3]
        final mergeIntoEmpty = await notifier.mergeQueues(
          sourceQueueId: q2Id,
          targetQueueId: q4Id,
        );
        expect(mergeIntoEmpty.isOk, isTrue);
        expect(mergeIntoEmpty.affectedQueue!.tracks.map((t) => t.id), [1, 2, 3]);

        // Play in active default queue, then replace active queue with empty list
        final engine = _ChallengerFakeEngine();
        await notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).activeTrack, isNotNull);

        final activeId = env.container.read(audioPlaybackProvider).activeQueueId;
        final replacedEmpty = await notifier.replaceQueue(
          targetQueueId: activeId,
          tracks: const [],
        );
        expect(replacedEmpty.isOk, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final afterEmptyReplace = env.container.read(audioPlaybackProvider);
        expect(afterEmptyReplace.queue, isEmpty);
        expect(afterEmptyReplace.activeTrack, isNull);
        expect(afterEmptyReplace.isPlaying, isFalse);

        // Delete all queues down to 1, then delete the last queue -> recreates fresh Default Queue
        while (env.container.read(audioPlaybackProvider).queues.length > 1) {
          final idToRemove =
              env.container.read(audioPlaybackProvider).queues.last.id;
          final del = await notifier.deleteQueue(idToRemove);
          expect(del.isOk, isTrue);
        }
        final lastId = env.container.read(audioPlaybackProvider).queues.single.id;
        final delLast = await notifier.deleteQueue(lastId);
        expect(delLast.isOk, isTrue);
        final finalSt = env.container.read(audioPlaybackProvider);
        expect(finalSt.queues.length, 1);
        expect(finalSt.activeQueueId, AudioQueueManager.defaultQueueId);
        expect(finalSt.queue, isEmpty);
      },
    );

    test(
      'stopAndClear() preserves active queue lastPlayedTrackUri & lastPositionMs across queue ops and cold restart resume',
      () async {
        final t1 = _track(1);
        final t2 = _track(2);
        final engine = _ChallengerFakeEngine();

        final env1 = await _createEnv();
        await env1.notifier.playTrack(
          t2,
          queue: [t1, t2],
          startIndex: 1,
          engineFactory: (_) => engine,
        );
        engine.positionCtrl.add(const Duration(milliseconds: 51000));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Stop & clear (e.g., user dismissed mini-bar or sleep timer stopped service)
        await env1.notifier.stopAndClear();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // Bug probe A: creating a new queue while stopped MUST NOT wipe Default Queue's saved position (51000)!
        await env1.notifier.createQueue(
          'Workout',
          initialTracks: [t1],
          switchTo: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final defAfterCreate = env1.container
            .read(audioPlaybackProvider)
            .queues
            .firstWhere((q) => q.id == AudioQueueManager.defaultQueueId);
        expect(defAfterCreate.lastPlayedTrackUri, t2.contentUri);
        expect(defAfterCreate.lastPositionMs, 51000);

        // Read persisted prefs to simulate cold restart (note: switch back to default first or test fresh container)
        await env1.notifier.switchQueue(AudioQueueManager.defaultQueueId);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await env1.notifier.stopAndClear();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final prefs = await SharedPreferences.getInstance();
        final savedJson = prefs.getString(AudioQueueManager.storageKey);
        expect(savedJson, isNotNull);

        env1.container.dispose();
        env1.bridge.dispose();
        await env1.store.close();

        // Cold restart: fresh ProviderContainer reading same SharedPreferences
        SharedPreferences.setMockInitialValues({
          AudioQueueManager.storageKey: savedJson!,
        });
        final env2 = await _createEnv();
        addTearDown(() async {
          env2.container.dispose();
          env2.bridge.dispose();
          await env2.store.close();
        });

        await Future<void>.delayed(const Duration(milliseconds: 40));
        var st2 = env2.container.read(audioPlaybackProvider);
        // Mini-bar remains dismissed after stopAndClear cold restart
        expect(st2.activeTrack, isNull);
        expect(st2.activeQueue?.lastPlayedTrackUri, t2.contentUri);
        expect(st2.activeQueue?.lastPositionMs, 51000);

        // Bug probe B: calling switchQueue(activeQueueId, autoPlay: false) after cold restart
        // MUST preserve t2 @ 51000ms on Default Queue (must not wipe saved index/position via _snapshotActiveQueue)!
        await env2.notifier.switchQueue(
          AudioQueueManager.defaultQueueId,
          autoPlay: false,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        st2 = env2.container.read(audioPlaybackProvider);
        expect(st2.activeQueue?.lastPlayedTrackUri, t2.contentUri);
        expect(st2.activeQueue?.lastPositionMs, 51000);

        // Also test switching to another queue and back to Default Queue after cold restart
        await env2.notifier.createQueue('Temp', switchTo: true);
        await env2.notifier.switchQueue(
          AudioQueueManager.defaultQueueId,
          autoPlay: false,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        st2 = env2.container.read(audioPlaybackProvider);
        expect(st2.activeTrack?.contentUri, t2.contentUri);
        expect(st2.positionMs, 51000);
      },
    );
  });

  group('Challenger Area 2: Gapless & Crossfade Boundaries', () {
    test(
      'activating RepeatMode.one or afterTracks(1) mid-crossfade cancels crossfade and does NOT advance to next track',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _ChallengerFakeEngine(id: 1, defaultDurationMs: 20000);
        final deckBs = <_ChallengerFakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _ChallengerFakeEngine(
            id: 100 + deckBs.length,
            defaultDurationMs: 20000,
          );
          deckBs.add(b);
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

        // Warm Deck B and start crossfade
        deckA.positionCtrl.add(const Duration(milliseconds: 17400));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        deckA.positionCtrl.add(const Duration(milliseconds: 18500));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isTrue);

        // User enables RepeatMode.one mid-crossfade (without further position ticks!)
        env.notifier.cycleRepeatMode(); // all
        env.notifier.cycleRepeatMode(); // one
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);
        expect(deckBs.first.disposed, isTrue);

        // Wait past crossfade duration -> MUST stay on t1, NOT promote t2!
        await Future<void>.delayed(const Duration(milliseconds: 2200));
        expect(
          env.container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t1.contentUri,
        );
      },
    );

    test(
      'activating afterTracks(1) mid-crossfade cancels crossfade and stops on Track 1 without advancing activeTrack to Track 2',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _ChallengerFakeEngine(id: 1, defaultDurationMs: 20000);
        final deckBs = <_ChallengerFakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _ChallengerFakeEngine(
            id: 150 + deckBs.length,
            defaultDurationMs: 20000,
          );
          deckBs.add(b);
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

        // Warm Deck B and start crossfade
        deckA.positionCtrl.add(const Duration(milliseconds: 17400));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        deckA.positionCtrl.add(const Duration(milliseconds: 18500));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isTrue);

        // User activates Sleep After 1 Track mid-crossfade
        env.notifier.setSleepAfterTracks(
          1,
          action: SleepTimerStopAction.pausePlayback,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);
        expect(deckBs.first.disposed, isTrue);

        // Wait past crossfade window -> must remain on t1, not advance to t2
        await Future<void>.delayed(const Duration(milliseconds: 2200));
        expect(
          env.container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t1.contentUri,
        );
      },
    );

    test(
      'short track duration (< 2 * crossfade) clamps effective crossfade to duration ~/ 3 and cancels on manual skip',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _ChallengerFakeEngine(id: 1, defaultDurationMs: 6000);
        final deckBs = <_ChallengerFakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _ChallengerFakeEngine(
            id: 200 + deckBs.length,
            defaultDurationMs: 6000,
          );
          deckBs.add(b);
          return b;
        };

        // Requested crossfade = 5s (2 * 5s = 10s > 6s track) -> clamped to 6000 ~/ 3 = 2000ms
        await env.notifier.setCrossfadeDurationSec(5);
        final t1 = _track(1, durationMs: 6000);
        final t2 = _track(2, durationMs: 6000);
        final t3 = _track(3, durationMs: 6000);

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // At 2500ms (remaining 3500ms > 2000 + 1000), must NOT warm Deck B yet
        deckA.positionCtrl.add(const Duration(milliseconds: 2500));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(deckBs, isEmpty);

        // At 3500ms (remaining 2500ms <= 2000 + 1000), warms Deck B
        deckA.positionCtrl.add(const Duration(milliseconds: 3500));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(deckBs.length, 1);
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);

        // At 4200ms (remaining 1800ms <= 2000ms), starts crossfade
        deckA.positionCtrl.add(const Duration(milliseconds: 4200));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isTrue);

        // Manual skipToNext cancels crossfade, disposes Deck B, and plays t2 cleanly
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(env.container.read(audioPlaybackProvider).isCrossfading, isFalse);
        expect(deckBs.first.disposed, isTrue);
        expect(
          env.container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t2.contentUri,
        );
      },
    );

    test(
      'equal-power crossfade multiplies BOTH audio focus ducking and sleep fade-out multipliers',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final deckA = _ChallengerFakeEngine(id: 1, defaultDurationMs: 20000);
        final deckBs = <_ChallengerFakeEngine>[];
        env.notifier.crossfadeEngineFactoryOverride = (_) {
          final b = _ChallengerFakeEngine(
            id: 300 + deckBs.length,
            defaultDurationMs: 20000,
          );
          deckBs.add(b);
          return b;
        };

        await env.notifier.setCrossfadeDurationSec(2);
        await env.notifier.setVolumeBoostPercent(160);
        final t1 = _track(1, durationMs: 20000);
        final t2 = _track(2, durationMs: 20000);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => deckA,
        );

        // Apply 0.5 ducking and 5s remaining on sleep timer (0.5 sleep fade multiplier)
        env.bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_duck',
          'volumeMultiplier': 0.5,
        });
        env.notifier.startSleepTimerSecondsForTest(6);
        env.notifier.tickSleepTimerForTest(1000); // remaining 5000ms -> fade = 0.5
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Expected total effective volume magnitude = 160 * 0.5 * 0.5 = 40.0
        deckA.positionCtrl.add(const Duration(milliseconds: 17400));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        deckA.positionCtrl.add(const Duration(milliseconds: 18500));
        await Future<void>.delayed(const Duration(milliseconds: 550));

        final deckB = deckBs.first;
        final volA = double.parse(deckA.mpvProps['volume']!);
        final volB = double.parse(deckB.mpvProps['volume']!);
        expect(math.sqrt(volA * volA + volB * volB), closeTo(40.0, 2.5));
      },
    );
  });

  group('Challenger Area 3: A-B Repeat Edge Cases', () {
    test(
      'clamps B near EOF, loops back on EOF completion, clamps SilenceSkipController smartJump against B, and resets on queue switch',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _ChallengerFakeEngine(defaultDurationMs: 10000);
        final t1 = _track(1, durationMs: 10000);
        final t2 = _track(2, durationMs: 10000);

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );

        // Set A at 9800ms, B at 9950ms (span < 500ms near EOF 10000ms) -> clamped to [9500, 10000]
        engine.positionCtrl.add(const Duration(milliseconds: 9800));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointA();
        engine.positionCtrl.add(const Duration(milliseconds: 9950));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointB();

        var st = env.container.read(audioPlaybackProvider);
        expect(st.abRepeat.pointAMs, 9500);
        expect(st.abRepeat.pointBMs, 10000);

        // Completed event at EOF while A-B active loops back to A=9500
        engine.seekHistory.clear();
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.seekHistory, contains(const Duration(milliseconds: 9500)));

        // Re-set A=2000, B=8000 and test SilenceSkipController smartJump with interval ending past B (4000..9500)
        engine.positionCtrl.add(const Duration(milliseconds: 2000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointA();
        engine.positionCtrl.add(const Duration(milliseconds: 8000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setAbPointB();

        env.notifier.toggleSkipSilence();
        engine.seekHistory.clear();
        engine.positionCtrl.add(const Duration(milliseconds: 4500));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.ingestSilenceIntervalsForTest(const [
          SilenceInterval(startMs: 4000, endMs: 9500),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        // Must NEVER jump past B (8000); loops back to A (2000)
        expect(engine.seekHistory.last, const Duration(milliseconds: 2000));
        expect(engine.seekHistory.every((d) => d.inMilliseconds < 8000), isTrue);

        // Queue switch resets A-B Repeat
        final q2 = await env.notifier.createQueue(
          'Q2',
          initialTracks: [t2],
          switchTo: true,
        );
        expect(q2.isOk, isTrue);
        st = env.container.read(audioPlaybackProvider);
        expect(st.abRepeat, const ABRepeatState());
      },
    );
  });

  group('Challenger Area 4: Sleep Timer Boundaries', () {
    test(
      'custom 0h 0m disables timer, 23h 59m formats HH:MM:SS, afterTracks(1) ignores manual next/prev and pauses/stops cleanly on natural completion',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _ChallengerFakeEngine();
        final t1 = _track(1);
        final t2 = _track(2);
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // 23h 59m boundary
        env.notifier.setCustomSleepTimer(hours: 23, minutes: 59);
        var st = env.container.read(audioPlaybackProvider);
        expect(st.sleepTimerMode, AudioSleepTimerMode.customDuration);
        expect(st.sleepTotalSec, 86340);
        expect(
          SleepTimerController.formatRemaining(
            SleepTimerCountdown(
              remainingMs: st.sleepRemainingSec * 1000,
              totalMinutes: 23 * 60 + 59,
            ),
          ),
          '23:59:00',
        );

        // 0h 0m boundary disables timer
        env.notifier.setCustomSleepTimer(hours: 0, minutes: 0);
        st = env.container.read(audioPlaybackProvider);
        expect(st.sleepTimerMode, AudioSleepTimerMode.off);
        expect(st.sleepRemainingSec, 0);

        // afterTracks(1) with pausePlayback does NOT decrement on manual next() or previous()
        env.notifier.setSleepAfterTracks(
          1,
          action: SleepTimerStopAction.pausePlayback,
        );
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).sleepRemainingTracks, 1);

        await env.notifier.skipToPrevious();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).sleepRemainingTracks, 1);

        // Natural completion of t1 pauses without advancing to t2
        engine.positionCtrl.add(const Duration(milliseconds: 44000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        st = env.container.read(audioPlaybackProvider);
        expect(st.sleepTimerMode, AudioSleepTimerMode.off);
        expect(st.isPlaying, isFalse);
        expect(st.activeTrack?.contentUri, t1.contentUri);

        // Now verify stopServiceAndClose calls stopBackgroundAudio and preserves queue track & position
        await env.notifier.togglePlayPause();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        engine.positionCtrl.add(const Duration(milliseconds: 65000));
        await Future<void>.delayed(const Duration(milliseconds: 15));
        env.notifier.setSleepAfterTracks(
          1,
          action: SleepTimerStopAction.stopServiceAndClose,
        );
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        st = env.container.read(audioPlaybackProvider);
        expect(st.activeTrack, isNull);
        expect(env.bridge.stopBgCalls, greaterThan(0));
        expect(st.activeQueue?.lastPlayedTrackUri, t1.contentUri);
        expect(st.activeQueue?.lastPositionMs, 65000);
      },
    );
  });

  group('Challenger Area 5: Fine Speed, Pitch & Folder Rename', () {
    test(
      'verifies 0.25x & 3.0x boundaries, pitch 0.5x..2.0x + night mode + runtimeVolumeDb without clobbering scaletempo or lavfi, and folder rename preserving customSpeed',
      () async {
        // Pure pipeline combinations
        final lowChain = MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.night,
          speed: 0.25,
          pitch: 2.0,
          runtimeVolumeDb: -6.25,
        );
        expect(lowChain, contains('scaletempo:scale=0.125000'));
        expect(lowChain, contains('equalizer=f=65'));
        expect(lowChain, contains('volume=-6.25dB'));

        final highChain = MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.night,
          speed: 3.0,
          pitch: 0.5,
          runtimeVolumeDb: 4.5,
        );
        expect(highChain, contains('scaletempo:scale=6.000000'));
        expect(highChain, contains('equalizer=f=8500'));
        expect(highChain, contains('volume=4.50dB'));

        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final engine = _ChallengerFakeEngine();
        await env.notifier.setAudioFolderSpeed(
          'talks_old',
          1.45,
          folderName: 'Talks',
          folderPath: '/storage/emulated/0/Music/Talks',
        );

        // Folder rename via migrateFolderPath preserves customSpeed
        await env.store.migrateFolderPath(
          oldFolderId: 'talks_old',
          newFolderId: 'talks_renamed',
          newFolderName: 'Talks Renamed',
          oldFolderPath: '/storage/emulated/0/Music/Talks',
          newFolderPath: '/storage/emulated/0/Music/Talks Renamed',
        );
        final migratedCfg =
            await env.store.getAudioFolderConfig('talks_renamed');
        expect(migratedCfg?.customSpeed, closeTo(1.45, 0.001));

        // Play track from renamed folder -> loads migrated customSpeed 1.45x
        final tRenamed = _track(
          1,
          folder: 'Talks Renamed',
          folderId: 'talks_renamed',
          filePath: '/storage/emulated/0/Music/Talks Renamed/track_1.mp3',
        );
        await env.notifier.playTrack(
          tRenamed,
          queue: [tRenamed],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(1.45, 0.001));

        // Speed clamping at 0.25x & 3.0x
        env.notifier.setSpeed(0.10);
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(0.25, 0.001));
        env.notifier.setSpeed(5.0);
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(3.0, 0.001));

        // Pitch + Night mode applied simultaneously
        await env.notifier.setAudioSoundMode(AudioSoundMode.night, persistPref: false);
        await env.notifier.setPitch(0.5);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.mpvProps['audio-pitch-correction'], 'no');
        expect(engine.mpvProps['speed'], '0.500000');
        expect(engine.mpvProps['ad-lavc-o'], 'drc_scale=1.0');
        expect(engine.mpvProps['af'], contains('scaletempo:scale=6.000000'));
        expect(engine.mpvProps['af'], contains('equalizer=f=65'));
      },
    );

    test(
      'manual speed override within a custom-speed folder is preserved on next track in the same folder even if next track had prior VideoHistory savedSpeed',
      () async {
        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final t1 = _track(
          1,
          folder: 'Podcasts',
          folderId: 'podcasts',
          filePath: '/storage/emulated/0/Music/Podcasts/ep1.mp3',
        );
        final t2 = _track(
          2,
          folder: 'Podcasts',
          folderId: 'podcasts',
          filePath: '/storage/emulated/0/Music/Podcasts/ep2.mp3',
        );

        await env.notifier.setAudioFolderSpeed(
          'podcasts',
          1.75,
          folderName: 'Podcasts',
          folderPath: '/storage/emulated/0/Music/Podcasts',
        );
        // Simulate t2 having previously been played at folder speed (1.75x saved in history)
        await env.store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: t2.contentUri,
            title: t2.title,
            lastPositionMs: 0,
            durationMs: 180000,
            savedSpeed: const Value(1.75),
            lastPlayedAt: 1000,
          ),
        );

        final engine = _ChallengerFakeEngine();
        await env.notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => engine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(1.75, 0.001));

        // User manually overrides speed to 1.20x mid-session inside the same folder
        env.notifier.setSpeed(1.20);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(1.20, 0.001));

        // Advance to t2 in the SAME folder -> should keep 1.20x session override, not revert to t2's old 1.75x history
        await env.notifier.skipToNext();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(env.container.read(audioPlaybackProvider).speed, closeTo(1.20, 0.001));
      },
    );
  });

  group('Challenger Area 6: ReplayGain & Loudness LRU Cache (500 entries)', () {
    test(
      'sets replaygain-clip=no when preventClipping is true, yes when false, and evicts LRU entry past 500 entries',
      () async {
        // Seed 500 entries in SharedPreferences
        final seeded = <Map<String, dynamic>>[
          for (var i = 1; i <= 500; i++)
            AudioLoudnessInfo(
              contentUri: 'file:///storage/emulated/0/Music/Cache/t_$i.mp3',
              sizeBytes: 1000 + i,
              dateModifiedSec: 1700000000,
              hasReplayGainTag: false,
              recommendedGainDb: -2.0,
            ).toJson(),
        ];
        SharedPreferences.setMockInitialValues({
          'oh_audio_loudness_cache_v1': jsonEncode(seeded),
        });

        final env = await _createEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        await env.notifier.setNormalizationMode(AudioNormalizationMode.track);
        await env.notifier.setReplayGainPreventClipping(true);
        final engines = <_ChallengerFakeEngine>[];
        _ChallengerFakeEngine makeEngine(DecoderMode _) {
          final e = _ChallengerFakeEngine(id: engines.length + 1);
          engines.add(e);
          return e;
        }

        // Touch entry #1 so entry #2 becomes the LRU entry
        final t1 = _track(
          1,
          folder: 'Cache',
          filePath: '/storage/emulated/0/Music/Cache/t_1.mp3',
          sizeBytes: 1001,
          dateModifiedSec: 1700000000,
        ).copyWith(
          contentUri: 'file:///storage/emulated/0/Music/Cache/t_1.mp3',
        );
        await env.notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: makeEngine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(engines.last.propertyOrderLog.first['replaygain-clip'], 'no');
        expect(env.bridge.analyzeLoudnessCalls, 0);

        // Now play uncached entry #501 -> inserts 501st entry and evicts entry #2 (LRU), keeping #1!
        final t501 = _track(
          501,
          folder: 'Cache',
          filePath: '/storage/emulated/0/Music/Cache/t_501.mp3',
          sizeBytes: 1501,
          dateModifiedSec: 1700000000,
        ).copyWith(
          contentUri: 'file:///storage/emulated/0/Music/Cache/t_501.mp3',
        );
        env.bridge.loudnessResultsByUri[t501.contentUri] =
            const AudioLoudnessScanResult(
          hasReplayGainTag: false,
          measuredRmsDbfs: -15.0,
          peakDbfs: -1.0,
          recommendedGainDb: -3.0,
        );
        await env.notifier.setReplayGainPreventClipping(false);
        await env.notifier.playTrack(
          t501,
          queue: [t501],
          startIndex: 0,
          engineFactory: makeEngine,
        );
        await Future<void>.delayed(const Duration(milliseconds: 45));
        expect(engines.last.propertyOrderLog.last['replaygain-clip'], 'yes');
        expect(env.bridge.analyzeLoudnessCalls, 1);

        final prefs = await SharedPreferences.getInstance();
        final rawAfter = prefs.getString('oh_audio_loudness_cache_v1')!;
        final decoded = (jsonDecode(rawAfter) as List)
            .map((e) => AudioLoudnessInfo.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        expect(decoded.length, 500);
        expect(
          decoded.any((e) => e.contentUri == t1.contentUri),
          isTrue,
        );
        expect(
          decoded.any(
            (e) =>
                e.contentUri ==
                'file:///storage/emulated/0/Music/Cache/t_2.mp3',
          ),
          isFalse,
        );
        expect(
          decoded.any((e) => e.contentUri == t501.contentUri),
          isTrue,
        );
      },
    );
  });
}
