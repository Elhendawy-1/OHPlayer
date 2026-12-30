import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControlledAudioEngine implements PlayerEngineAdapter {
  Duration? openedAt;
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

  bool isPlaying = false;
  double rate = 1.0;
  double pitch = 1.0;
  double volume = 100.0;
  bool gaplessEnabled = false;
  String? preloadedNextUri;
  bool lastAutoPlay = true;
  final Map<String, String> mpvProps = {};
  final List<double> rateHistory = [];
  final List<double> volumeHistory = [];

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
    openedAt = startPosition;
    rate = speed;
    lastAutoPlay = autoPlay;
    isPlaying = autoPlay;
    playingCtrl.add(autoPlay);
    durationCtrl.add(const Duration(minutes: 3));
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
    positionCtrl.add(position);
  }

  @override
  Future<void> setRate(double speed) async {
    rate = speed;
    rateHistory.add(speed);
  }

  @override
  Future<void> setPitch(double pitch) async {
    this.pitch = pitch;
  }

  @override
  Future<void> setVolume(double volumePercent) async {
    volume = volumePercent;
    volumeHistory.add(volumePercent);
  }

  @override
  Future<void> setGaplessAudio(bool enabled) async {
    gaplessEnabled = enabled;
  }

  @override
  Future<void> preloadNextUri(String? uri) async {
    preloadedNextUri = uri;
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

class _FakeAudioBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int startBgCalls = 0;
  int updateBgCalls = 0;
  int stopBgCalls = 0;
  String? lastSilenceAnalysisId;
  int widgetUpdateCalls = 0;
  Map<String, dynamic>? lastStartPayload;

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<String> getAudioOutputName() async => 'Bluetooth';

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
    lastStartPayload = {
      'title': title,
      'artist': artist,
      'album': album,
      'mediaType': mediaType,
      'isPlaying': isPlaying,
      'hasPrev': hasPrev,
      'hasNext': hasNext,
    };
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
  }) async {
    lastSilenceAnalysisId = analysisId;
    lastOptions = config;
  }

  @override
  Future<void> cancelSilenceAnalysis(String analysisId) async {}

  Map<String,Object>? lastOptions;

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    widgetUpdateCalls++;
    return true;
  }

  @override
  Future<bool> clearContinueWatchingWidget() async => true;
}

AudioItem _track(int id, {String folder = 'Podcasts'}) => AudioItem(
      id: id,
      contentUri: 'file:///storage/emulated/0/Music/$folder/track_$id.mp3',
      title: 'Track $id',
      artist: 'Artist $id',
      album: folder,
      durationMs: 180000,
      sizeBytes: 4000000,
      formatBadge: 'MP3',
      folderId: folder.toLowerCase(),
      folderName: folder,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('speech results seek even on the active track, keeping playback running', () async {
    final bridge = _FakeAudioBridge();
    final container = ProviderContainer(overrides:[
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      platformBridgeProvider.overrideWithValue(bridge),
    ]);
    addTearDown(bridge.eventCtrl.close);
    addTearDown(container.dispose);
    final notifier=container.read(audioPlaybackProvider.notifier);
    notifier.requestNotificationPermissionOverride=()async=>true;
    final engine = _ControlledAudioEngine();
    await notifier.playTrack(
      _track(1),
      engineFactory: (_) => engine,
      searchPositionMs: 4500,
    );
    expect(engine.openedAt, const Duration(milliseconds: 4500));
    engine.positionCtrl.add(Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds:20));
    expect(container.read(audioPlaybackProvider).positionMs,4500);
    await notifier.playTrack(_track(1),searchPositionMs:8600);
    expect(container.read(audioPlaybackProvider).positionMs,8600);
    expect(container.read(audioPlaybackProvider).isPlaying,isTrue);
  });

  group('AudioPlaybackNotifier Wave 2B Enhancements', () {
    test(
      'Skip Silence keeps position & completion streams alive (_silenceGen != _playGen) and handles unsupported notice',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeAudioBridge();
        late _ControlledAudioEngine engine;

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        await notifier.playTrack(
          _track(1),
          engineFactory: (_) => engine = _ControlledAudioEngine(),
        );

        await container.read(userPreferencesProvider.future);
        await container.read(userPreferencesProvider.notifier).setSkipSilenceSpeechPaddingMs(270);
        // Toggle skip silence ON — previously incremented _playGen and froze all streams!
        notifier.toggleSkipSilence();
        expect(container.read(audioPlaybackProvider).skipSilenceEnabled, isTrue);

        expect(bridge.lastOptions?['speechPaddingMs'], 270);
        // Position updates MUST still flow cleanly after toggling skip silence!
        engine.positionCtrl.add(const Duration(milliseconds: 12000));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).positionMs, 12000);

        // Ingest silence interval >= 1200ms and verify smartJump skips forward and tracks savedSilenceMs
        bridge.eventCtrl.add({
          'type':'silenceIntervals',
          'analysisId':bridge.lastSilenceAnalysisId,
          'intervals':[[15000,18000]],
        });
        engine.positionCtrl.add(const Duration(milliseconds: 15200));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          container.read(audioPlaybackProvider).savedSilenceMs,
          greaterThan(0),
        );

        // Handle silenceAnalysisDone(supported:false) cleanly
        bridge.eventCtrl.add({
          'type': 'silenceAnalysisDone',
          'analysisId': bridge.lastSilenceAnalysisId,
          'supported': false,
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          container.read(audioPlaybackProvider).skipSilenceUnsupported,
          isTrue,
        );
        expect(
          container.read(audioPlaybackProvider).transientNotice,
          'skip_silence_unsupported',
        );

        // Completion stream MUST still work after skip silence toggle!
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isCompleted, isTrue);
      },
    );

    test(
      'Shuffle bag records history so skipToPrevious returns to the exact prior shuffled track',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeAudioBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        final tracks = [_track(1), _track(2), _track(3), _track(4)];
        await notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: (_) => _ControlledAudioEngine(),
        );
        notifier.toggleShuffle();

        final firstUri =
            container.read(audioPlaybackProvider).activeTrack!.contentUri;
        await notifier.skipToNext();
        final secondUri =
            container.read(audioPlaybackProvider).activeTrack!.contentUri;
        expect(secondUri, isNot(firstUri));

        await notifier.skipToNext();
        final thirdUri =
            container.read(audioPlaybackProvider).activeTrack!.contentUri;
        expect(thirdUri, isNot(secondUri));
        expect(thirdUri, isNot(firstUri));

        // Previous should step back in exact reverse shuffle order: 3rd -> 2nd -> 1st
        await notifier.skipToPrevious();
        expect(
          container.read(audioPlaybackProvider).activeTrack!.contentUri,
          secondUri,
        );
        await notifier.skipToPrevious();
        expect(
          container.read(audioPlaybackProvider).activeTrack!.contentUri,
          firstUri,
        );
      },
    );

    test(
      'Sleep timer fades audio volume smoothly during final 10 seconds and pauses at 0',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeAudioBridge();
        late _ControlledAudioEngine engine;

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        await notifier.playTrack(
          _track(1),
          engineFactory: (_) => engine = _ControlledAudioEngine(),
        );
        notifier.startSleepTimerSecondsForTest(12);

        // Tick 4s -> 8s remaining (inside 10s fade window -> ~80% volume)
        notifier.tickSleepTimerForTest(4000);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.volume, closeTo(80.0, 1.0));
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);

        // Tick 4s -> 4s remaining (~40% volume)
        notifier.tickSleepTimerForTest(4000);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.volume, closeTo(40.0, 1.0));

        // Tick remaining 4s -> pauses playback and restores volume after pause
        notifier.tickSleepTimerForTest(4000);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(engine.isPlaying, isFalse);
        expect(
          container.read(audioPlaybackProvider).sleepTimerMode,
          AudioSleepTimerMode.off,
        );
        expect(engine.volume, closeTo(100.0, 1.0));
      },
    );

    test(
      'Audio Focus (duck, transient loss + gain, permanent loss) & Becoming Noisy + MediaSession lifecycle',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeAudioBridge();
        late _ControlledAudioEngine engine;

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        await notifier.playTrack(
          _track(1, folder: 'Lectures'),
          queue: [_track(1, folder: 'Lectures'), _track(2, folder: 'Lectures')],
          startIndex: 0,
          engineFactory: (_) => engine = _ControlledAudioEngine(),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // Service started with rich metadata and NOT torn down on onAppResumed
        expect(bridge.startBgCalls, 1);
        expect(bridge.lastStartPayload?['mediaType'], 'audio');
        expect(bridge.lastStartPayload?['hasNext'], isTrue);

        await notifier.onAppResumed();
        expect(bridge.stopBgCalls, 0);

        // History written with mediaType='audio' and real folderName
        final hist = await store.getHistory(_track(1, folder: 'Lectures').contentUri);
        expect(hist, isNotNull);
        expect(hist!.mediaType, 'audio');
        expect(hist.folderName, 'Lectures');

        // 1. Ducking lowers volume, gain restores it
        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_duck',
          'volumeMultiplier': 0.25,
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.volume, closeTo(25.0, 0.5));

        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_gain',
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(engine.volume, closeTo(100.0, 0.5));

        // 2. Transient focus loss pauses, gain auto-resumes
        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_transient_loss',
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_gain',
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);

        // 3. Becoming noisy (headphones unplugged) pauses and does NOT auto-resume on gain
        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_becoming_noisy',
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

        bridge.eventCtrl.add({
          'type': 'media_command',
          'command': 'audio_focus_gain',
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

        // 4. MpvAudioPipeline applied on audio engine
        await notifier.setAudioSoundMode(AudioSoundMode.dialogue, persistPref: false);
        expect(engine.mpvProps['af'], contains('equalizer'));
      },
    );

    test(
      'External storage disconnect pauses active external audio track, saves resume position & sets notice',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeAudioBridge();
        late _ControlledAudioEngine engine;

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(bridge.eventCtrl.close);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        const usbTrack = AudioItem(
          id: 99,
          contentUri:
              'content://com.android.externalstorage.documents/document/8B7C-1DF7%3AMusic%2Fusb_track.mp3',
          title: 'USB Track',
          artist: 'Artist',
          album: 'USB',
          durationMs: 240000,
          sizeBytes: 5000000,
          formatBadge: 'MP3',
          filePath: '/storage/8B7C-1DF7/Music/usb_track.mp3',
          folderId: 'usb_music',
          folderName: 'Music',
          mimeType: 'audio/mpeg',
        );

        await notifier.playTrack(
          usbTrack,
          engineFactory: (_) => engine = _ControlledAudioEngine(),
        );
        engine.positionCtrl.add(const Duration(seconds: 35));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);

        // Emit USB disconnect event
        bridge.eventCtrl.add({
          'type': 'storageVolumeChanged',
          'event': 'storageDisconnected',
          'uuid': '8B7C-1DF7',
          'path': '/storage/8B7C-1DF7',
          'name': 'USB Drive',
        });
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);
        expect(
          container.read(audioPlaybackProvider).transientNotice,
          'external_storage_disconnected',
        );
        final saved = await store.getHistory(usbTrack.contentUri);
        expect(saved, isNotNull);
        expect(saved!.lastPositionMs, 35000);
      },
    );
  });
}
