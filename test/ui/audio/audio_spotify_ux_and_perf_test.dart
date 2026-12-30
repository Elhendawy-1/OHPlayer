import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/audio_artwork_cache.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/audio_customization_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_lyrics_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/audio/audio_speed_pitch_sheet.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/audio/global_audio_mini_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Uint8List _tinyPng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE,
  0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54,
  0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00,
  0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
  0xAE, 0x42, 0x60, 0x82,
]);

const String _arabicSpotifySampleLrc = '''
[00:05.00]يمكن كنا تايهين مش لاقيين حلمنا
[00:12.00]يمكن كنا محتاجين نعرف نحب نفسنا
[00:20.00]يمكن كنا مش فاهمين أننا
[00:28.00]بنحب بعض بس الحب مش كفاية
''';

class _ControllableAudioEngine implements PlayerEngineAdapter {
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
  int playCalls = 0;
  final List<Duration> seeks = [];
  final List<String?> preloadedUris = [];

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
    isPlaying = autoPlay;
    playingCtrl.add(autoPlay);
    durationCtrl.add(const Duration(minutes: 3));
    if (startPosition != null) {
      positionCtrl.add(startPosition);
    }
  }

  @override
  Future<void> play() async {
    playCalls++;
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
    seeks.add(position);
    positionCtrl.add(position);
  }

  @override
  Future<void> setRate(double speed) async {}
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  Future<void> setVolume(double volumePercent) async {}
  @override
  Future<void> setGaplessAudio(bool enabled) async {}

  @override
  Future<void> preloadNextUri(String? uri) async {
    preloadedUris.add(uri);
  }

  @override
  Future<void> selectAudioTrack(String trackId) async {}
  @override
  Future<void> selectSubtitleTrack(String? trackId) async {}
  @override
  Future<Uint8List?> captureScreenshot() async => null;
  @override
  Future<void> setMpvProperty(String key, String value) async {}
  @override
  Future<String?> getMpvProperty(String key) async => null;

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

class _SpotifyUxBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int artworkCalls = 0;
  final List<int> artworkRequestedMaxDims = [];

  AudioLyricsReadResult lyricsResult = const AudioLyricsReadResult(
    found: true,
    text: _arabicSpotifySampleLrc,
    source: 'embedded',
  );
  Map<String, AudioLyricsReadResult> lyricsByUri = {};

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) async =>
      lyricsByUri[uri] ?? lyricsResult;

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) async {
    artworkCalls++;
    artworkRequestedMaxDims.add(maxDim);
    return _tinyPng;
  }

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
  Future<void> stopBackgroundAudio() async {}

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

class _CustomAudioMediaService extends MediaSourceService {
  _CustomAudioMediaService(super.bridge, this._tracks);

  final List<AudioItem> _tracks;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => _tracks;
}

AudioItem _makeAudio(int i, {String? title, String? artist}) => AudioItem(
      id: i,
      contentUri: 'content://media/external/audio/media/$i',
      title: title ?? 'Track $i',
      artist: artist ?? 'Artist ${i % 15}',
      album: 'Album ${i % 10}',
      genre: 'Indie',
      durationMs: 180000,
      sizeBytes: 3500000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/track_$i.mp3',
      folderId: 'music',
      folderName: 'Music',
      albumId: 100 + (i % 10),
      dateAddedSec: 1700000000 + i,
      dateModifiedSec: 1700000000 + i,
      mimeType: 'audio/mpeg',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. AudioSpeedPitchSheet UI & Checkmark-Free 4x2 Grid', () {
    testWidgets(
      'AudioSpeedPitchSheet renders symmetrical 4x2 speed pills and pitch semitones with zero checkmark gap, stable bounds on 3.0x, speed reset button, and 320x640 AR RTL 1.3x scale safety',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        final t1 = _makeAudio(1, title: 'نغمة تجريبية');
        await notifier.playTrack(
          t1,
          queue: [t1],
          engineFactory: (_) => _ControllableAudioEngine(),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: child!,
              ),
              home: const Scaffold(body: AudioSpeedPitchSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Zero ChoiceChips inside AudioSpeedPitchSheet (no invisible M3 checkmarks!)
        expect(
          find.descendant(
            of: find.byType(AudioSpeedPitchSheet),
            matching: find.byType(ChoiceChip),
          ),
          findsNothing,
        );

        // At 1.0x default speed, speed reset button is hidden
        expect(
          find.byKey(const ValueKey('audio_speed_reset_btn')),
          findsNothing,
        );

        // Measure 3.0x pill bounds BEFORE selection
        final pill3x = find.byKey(const ValueKey('audio_speed_preset_3.0'));
        final pill25x = find.byKey(const ValueKey('audio_speed_preset_2.5'));
        expect(pill3x, findsOneWidget);
        final rectBefore = tester.getRect(pill3x);
        final rect25 = tester.getRect(pill25x);
        expect((rectBefore.width - rect25.width).abs(), lessThan(0.5));
        expect(rectBefore.height, greaterThanOrEqualTo(44.0));

        // Tap 3.0x -> width remains identical (zero checkmark gap / layout shift!)
        await tester.tap(pill3x);
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).speed, closeTo(3.0, 0.01));
        final rectAfter = tester.getRect(pill3x);
        expect((rectAfter.width - rectBefore.width).abs(), lessThan(0.5));

        // Quick 1.0x reset button appears and restores 1.0x cleanly
        final resetSpeedBtn = find.byKey(const ValueKey('audio_speed_reset_btn'));
        expect(resetSpeedBtn, findsOneWidget);
        await tester.tap(resetSpeedBtn);
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).speed, closeTo(1.0, 0.01));
        expect(
          find.byKey(const ValueKey('audio_speed_reset_btn')),
          findsNothing,
        );

        // Pitch semitone preset +2 works with >=44dp height and zero overflow
        final pitchPlus2 = find.byKey(const ValueKey('audio_pitch_preset_2'));
        await tester.ensureVisible(pitchPlus2);
        await tester.pumpAndSettle();
        expect(tester.getRect(pitchPlus2).height, greaterThanOrEqualTo(44.0));
        await tester.tap(pitchPlus2);
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).pitch, closeTo(1.10, 0.01));
        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

  });

  group('2. Spotify-Standard Complementary Shuffle & Repeat State Machine', () {
    Future<
        ({
          ProviderContainer container,
          AudioPlaybackNotifier notifier,
          InMemoryOHStore store,
          _SpotifyUxBridge bridge,
        })> createPlaybackEnv() async {
      final store = InMemoryOHStore();
      final bridge = _SpotifyUxBridge();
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

    test(
      'Shuffle ON + Repeat OFF visits all N tracks once, disables hasNext on last track, and stops cleanly on EOF',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final tracks = [_makeAudio(1), _makeAudio(2), _makeAudio(3), _makeAudio(4)];
        late _ControllableAudioEngine activeEngine;
        await env.notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: (_) => activeEngine = _ControllableAudioEngine(),
        );

        env.notifier.toggleShuffle();
        expect(env.container.read(audioPlaybackProvider).shuffleEnabled, isTrue);
        expect(
          env.container.read(audioPlaybackProvider).repeatMode,
          AudioRepeatMode.off,
        );

        final visited = <String>{
          env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
        };
        for (var step = 0; step < 3; step++) {
          expect(env.container.read(audioPlaybackProvider).hasNext, isTrue);
          await env.notifier.skipToNext();
          visited.add(
            env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
          );
        }

        // All 4 unique tracks visited once; bag is now empty -> hasNext is false
        expect(visited.length, 4);
        final endState = env.container.read(audioPlaybackProvider);
        expect(endState.hasShuffleRemaining, isFalse);
        expect(endState.hasNext, isFalse);

        // Manual skipToNext at end of bag with Repeat OFF is a safe no-op
        final lastUri = endState.activeTrack!.contentUri;
        await env.notifier.skipToNext();
        expect(
          env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
          lastUri,
        );

        // Natural track completion stops playback cleanly at end of bag
        activeEngine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final afterEof = env.container.read(audioPlaybackProvider);
        expect(afterEof.isPlaying, isFalse);
        expect(afterEof.isCompleted, isTrue);
      },
    );

    test(
      'Shuffle ON + Repeat ALL reshuffles full N-track second cycle with no back-to-back boundary duplicate and cancels wrap if switched to Repeat Off',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final tracks = [_makeAudio(1), _makeAudio(2), _makeAudio(3)];
        late _ControllableAudioEngine activeEngine;
        await env.notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: (_) => activeEngine = _ControllableAudioEngine(),
        );

        // Enable Shuffle + Repeat All (complementary: both stay active!)
        env.notifier.toggleShuffle();
        env.notifier.cycleRepeatMode();
        expect(env.container.read(audioPlaybackProvider).shuffleEnabled, isTrue);
        expect(
          env.container.read(audioPlaybackProvider).repeatMode,
          AudioRepeatMode.all,
        );

        // Finish Cycle 1 (3 tracks)
        await env.notifier.skipToNext();
        await env.notifier.skipToNext();
        final lastOfCycle1 =
            env.container.read(audioPlaybackProvider).activeTrack!.contentUri;
        expect(
          env.container.read(audioPlaybackProvider).hasShuffleRemaining,
          isFalse,
        );
        // Repeat All keeps hasNext == true at end of Cycle 1
        expect(env.container.read(audioPlaybackProvider).hasNext, isTrue);

        // Advance into Cycle 2 -> must visit ALL 3 tracks in Cycle 2 and never
        // repeat lastOfCycle1 immediately back-to-back!
        final cycle2Visited = <String>[];
        for (var i = 0; i < 3; i++) {
          await env.notifier.skipToNext();
          cycle2Visited.add(
            env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
          );
        }
        expect(cycle2Visited.first, isNot(equals(lastOfCycle1)));
        expect(cycle2Visited.toSet().length, 3);

        // Now at the final track of Cycle 2 (_shuffleBag is empty!), switch
        // Repeat All -> Repeat One -> Repeat Off: hasNext must immediately drop
        // to false and preloadNextUri(null) must clear gapless wrap!
        env.notifier.cycleRepeatMode(); // -> RepeatMode.one
        env.notifier.cycleRepeatMode(); // -> RepeatMode.off
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final afterSwitchOff = env.container.read(audioPlaybackProvider);
        expect(afterSwitchOff.repeatMode, AudioRepeatMode.off);
        expect(afterSwitchOff.shuffleEnabled, isTrue);
        expect(afterSwitchOff.hasNext, isFalse);
        expect(activeEngine.preloadedUris.last, isNull);
      },
    );

    test(
      'Single-track queue with Repeat ALL loops back to 0ms on natural track completion',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final single = _makeAudio(1);
        late _ControllableAudioEngine engine;
        await env.notifier.playTrack(
          single,
          queue: [single],
          startIndex: 0,
          engineFactory: (_) => engine = _ControllableAudioEngine(),
        );
        env.notifier.cycleRepeatMode(); // RepeatMode.all
        engine.positionCtrl.add(const Duration(seconds: 120));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(engine.seeks, contains(Duration.zero));
        expect(engine.playCalls, greaterThanOrEqualTo(1));
        expect(env.container.read(audioPlaybackProvider).isCompleted, isFalse);
      },
    );

    test(
      'Shuffle ON + Repeat ONE repeats same song on natural completion while manual skipToNext jumps to a random song',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final tracks = [_makeAudio(1), _makeAudio(2), _makeAudio(3)];
        late _ControllableAudioEngine engine;
        await env.notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: (_) => engine = _ControllableAudioEngine(),
        );

        env.notifier.toggleShuffle();
        env.notifier.cycleRepeatMode(); // all
        env.notifier.cycleRepeatMode(); // one
        final beforeEof = env.container.read(audioPlaybackProvider);
        expect(beforeEof.shuffleEnabled, isTrue);
        expect(beforeEof.repeatMode, AudioRepeatMode.one);
        expect(beforeEof.hasNext, isTrue);

        // Natural EOF repeats Track 1
        engine.positionCtrl.add(const Duration(seconds: 90));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        engine.completedCtrl.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(
          env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
          tracks[0].contentUri,
        );
        expect(engine.seeks, contains(Duration.zero));

        // Manual Next jumps to a random track != Track 1 while preserving Repeat One
        await env.notifier.skipToNext();
        final afterManualNext = env.container.read(audioPlaybackProvider);
        expect(
          afterManualNext.activeTrack!.contentUri,
          isNot(equals(tracks[0].contentUri)),
        );
        expect(afterManualNext.repeatMode, AudioRepeatMode.one);
        expect(afterManualNext.shuffleEnabled, isTrue);
      },
    );

    test(
      'playNext prioritizes inserted track at top of shuffle bag and clearUpcomingQueue resets hasShuffleRemaining',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        final t1 = _makeAudio(1);
        final t2 = _makeAudio(2);
        final t3 = _makeAudio(3);
        final tPriority = _makeAudio(99, title: 'Priority Next');

        await env.notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: (_) => _ControllableAudioEngine(),
        );
        env.notifier.toggleShuffle();

        env.notifier.playNext(tPriority);
        expect(
          env.container.read(audioPlaybackProvider).hasShuffleRemaining,
          isTrue,
        );
        await env.notifier.skipToNext();
        expect(
          env.container.read(audioPlaybackProvider).activeTrack!.contentUri,
          tPriority.contentUri,
        );

        env.notifier.clearUpcomingQueue();
        final cleared = env.container.read(audioPlaybackProvider);
        expect(cleared.queue.length, 1);
        expect(cleared.hasShuffleRemaining, isFalse);
        expect(cleared.hasNext, isFalse);
      },
    );

    test(
      'addToQueue on empty queue with Shuffle ON keeps hasShuffleRemaining and hasNext false until a 2nd track is added',
      () async {
        final env = await createPlaybackEnv();
        addTearDown(() async {
          env.container.dispose();
          env.bridge.dispose();
          await env.store.close();
        });

        env.notifier.toggleShuffle();
        expect(env.container.read(audioPlaybackProvider).shuffleEnabled, isTrue);

        env.notifier.addToQueue(_makeAudio(1));
        final afterOne = env.container.read(audioPlaybackProvider);
        expect(afterOne.queue.length, 1);
        expect(afterOne.hasShuffleRemaining, isFalse);
        expect(afterOne.hasNext, isFalse);

        env.notifier.addToQueue(_makeAudio(2));
        final afterTwo = env.container.read(audioPlaybackProvider);
        expect(afterTwo.queue.length, 2);
        expect(afterTwo.hasShuffleRemaining, isTrue);
        expect(afterTwo.hasNext, isTrue);
      },
    );
  });

  group('3. Spotify-Style Inline Live Lyrics Card & Full-Screen Stage', () {
    testWidgets(
      'FullAudioPlayerSheet cover tap swaps to inline Spotify Live Lyrics card, seeks on line tap, returns to cover, and expands to full AudioLyricsSheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        late _ControllableAudioEngine engine;
        final track = _makeAudio(1, title: 'Wahshateny', artist: 'Amir Eid');
        await notifier.playTrack(
          track,
          queue: [track],
          engineFactory: (_) => engine = _ControllableAudioEngine(),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const Scaffold(body: FullAudioPlayerSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially shows cover artwork, not inline lyrics card
        expect(
          find.byKey(const ValueKey('audio_player_artwork_tap')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_player_inline_lyrics_card')),
          findsNothing,
        );

        // Tap cover -> swaps in-place to inline Spotify Live Lyrics card
        await tester.tap(find.byKey(const ValueKey('audio_player_artwork_tap')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_inline_lyrics_card')),
          findsOneWidget,
        );
        expect(find.text('يمكن كنا مش فاهمين أننا'), findsOneWidget);

        // Advance playback position to 21s -> active line updates live to 3rd line
        engine.positionCtrl.add(const Duration(seconds: 21));
        await tester.pumpAndSettle();

        // Tap a lyric line inside inline card -> seeks playback to its timestamp (12000ms)
        await tester.tap(find.text('يمكن كنا محتاجين نعرف نحب نفسنا'));
        await tester.pump();
        expect(engine.seeks, contains(const Duration(milliseconds: 12000)));

        // Expand button opens full-screen Spotify AudioLyricsSheet with bottom transport dock
        await tester.tap(
          find.byKey(const ValueKey('audio_inline_lyrics_expand_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('spotify_lyrics_sheet_root')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('lyrics_bottom_transport_dock')),
          findsOneWidget,
        );

        // Close full sheet -> back on inline card -> tap back-to-cover button -> cover restored
        Navigator.of(tester.element(find.byType(AudioLyricsSheet))).pop();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_inline_lyrics_back_cover_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_artwork_tap')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_player_inline_lyrics_card')),
          findsNothing,
        );
        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLyricsSheet renders Spotify bottom transport dock on tall screens and hides it during A-B line picking',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _SpotifyUxBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [platformBridgeProvider.overrideWithValue(bridge)],
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioLyricsSheet(
                  track: _makeAudio(1),
                  getPositionMs: () => 20500,
                  onSeekMs: (_) {},
                  onSetAbRepeatRange: (_, _) {},
                  onClearAbRepeat: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('lyrics_bottom_transport_dock')),
          findsOneWidget,
        );
        final arabicText = tester.widget<Text>(
          find.text('يمكن كنا مش فاهمين أننا'),
        );
        expect(arabicText.textDirection, TextDirection.rtl);

        // Entering A-B line picking hides bottom dock for maximum line visibility
        await tester.tap(find.byKey(const ValueKey('lyrics_ab_toggle_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('lyrics_bottom_transport_dock')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLyricsSheet bottom transport dock shows Play icon when a different track is actively playing',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        final otherTrack = _makeAudio(99, title: 'Other Active Track');
        final targetTrack = _makeAudio(1, title: 'Lyrics Target Track');
        await notifier.playTrack(
          otherTrack,
          queue: [otherTrack],
          engineFactory: (_) => _ControllableAudioEngine(),
        );
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioLyricsSheet(
                  track: targetTrack,
                  getPositionMs: () => 0,
                  onSeekMs: (_) {},
                  onSetAbRepeatRange: (_, _) {},
                  onClearAbRepeat: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dockFinder =
            find.byKey(const ValueKey('lyrics_bottom_transport_dock'));
        expect(dockFinder, findsOneWidget);
        expect(
          find.descendant(
            of: dockFinder,
            matching: find.byIcon(Icons.play_arrow_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: dockFinder,
            matching: find.byIcon(Icons.pause_rounded),
          ),
          findsNothing,
        );
        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Skipping tracks while Inline Live Lyrics Card and Full-Screen AudioLyricsSheet are open updates title, lyrics, and keeps Next/Prev active across synced and empty-lyrics tracks',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final t1 = _makeAudio(1, title: 'Song One', artist: 'Artist One');
        final t2 = _makeAudio(2, title: 'Song Two', artist: 'Artist Two');
        final t3 = _makeAudio(
          3,
          title: 'Song Three No Lyrics',
          artist: 'Artist Three',
        );

        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge()
          ..lyricsByUri = {
            t1.contentUri: const AudioLyricsReadResult(
              found: true,
              text: '[00:05.00]First song line one\n[00:15.00]First song line two',
              source: 'embedded',
            ),
            t2.contentUri: const AudioLyricsReadResult(
              found: true,
              text: '[00:04.00]Second song fresh lyrics\n[00:12.00]Second song chorus',
              source: 'embedded',
            ),
            t3.contentUri: const AudioLyricsReadResult(found: false),
          };
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        await notifier.playTrack(
          t1,
          queue: [t1, t2, t3],
          startIndex: 0,
          engineFactory: (_) => _ControllableAudioEngine(),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('en'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const Scaffold(body: FullAudioPlayerSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Inline Live Lyrics Card on Track 1
        await tester.tap(find.byKey(const ValueKey('audio_player_artwork_tap')));
        await tester.pumpAndSettle();
        expect(find.text('First song line one'), findsOneWidget);

        // 2. Skip to Track 2 while Inline Live Lyrics Card is open
        await tester.tap(find.byKey(const ValueKey('full_audio_next')));
        await tester.pumpAndSettle();
        expect(find.text('Second song fresh lyrics'), findsOneWidget);
        expect(find.text('First song line one'), findsNothing);

        // 3. Expand to Full-Screen AudioLyricsSheet (followActiveTrack: true)
        await tester.tap(
          find.byKey(const ValueKey('audio_inline_lyrics_expand_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Song Two'), findsWidgets);
        expect(find.text('Second song fresh lyrics'), findsWidgets);

        final dockFinder =
            find.byKey(const ValueKey('lyrics_bottom_transport_dock'));
        expect(dockFinder, findsOneWidget);

        // 4. Tap Next INSIDE _LyricsBottomTransportDock -> Track 3 (empty lyrics)
        await tester.tap(
          find.descendant(
            of: dockFinder,
            matching: find.byIcon(Icons.skip_next_rounded),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Song Three No Lyrics'), findsWidgets);
        expect(find.text('Second song fresh lyrics'), findsNothing);
        // Bottom transport dock MUST remain visible on empty-lyrics tracks!
        expect(dockFinder, findsOneWidget);

        // 5. Tap Previous INSIDE _LyricsBottomTransportDock -> back to Track 2
        await tester.tap(
          find.descendant(
            of: dockFinder,
            matching: find.byIcon(Icons.skip_previous_rounded),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Song Two'), findsWidgets);
        expect(find.text('Second song fresh lyrics'), findsWidgets);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLyricsSheet auto-scrolls smoothly with live playback, shows active timestamp pill on tap-to-seek, reveals resync pill on drag, supports plain lyrics tap-to-seek, and uses opaque theme gradient',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final longLrc = List<String>.generate(
          24,
          (i) {
            final totalSec = i * 5;
            final mm = (totalSec ~/ 60).toString().padLeft(2, '0');
            final ss = (totalSec % 60).toString().padLeft(2, '0');
            return '[$mm:$ss.00]سطر تجريبي طويل لاختبار التمرير التلقائي رقم ${i + 1}';
          },
        ).join('\n');

        final bridge = _SpotifyUxBridge()
          ..lyricsResult = AudioLyricsReadResult(
            found: true,
            text: longLrc,
            source: 'embedded',
          );
        addTearDown(bridge.dispose);

        var posMs = 0;
        final seeks = <int>[];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [platformBridgeProvider.overrideWithValue(bridge)],
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioLyricsSheet(
                  track: _makeAudio(55, title: 'Long Lyrics Song'),
                  getPositionMs: () => posMs,
                  onSeekMs: (ms) {
                    posMs = ms;
                    seeks.add(ms);
                  },
                  onSetAbRepeatRange: (_, _) {},
                  onClearAbRepeat: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Root gradient stops are 100% opaque (theme-adaptive, no bleed-through)
        final root = tester.widget<Container>(
          find.byKey(const ValueKey('spotify_lyrics_sheet_root')),
        );
        final grad = (root.decoration! as BoxDecoration).gradient! as LinearGradient;
        for (final c in grad.colors) {
          expect(c.a, closeTo(1.0, 1e-6));
        }

        final scrollCtrl = tester
            .widget<SingleChildScrollView>(
              find.byType(SingleChildScrollView).first,
            )
            .controller!;
        final initialOffset = scrollCtrl.offset;

        // 2. Advance live position to 00:50 -> line 10 active & auto-scrolled DOWN!
        posMs = 50000;
        await tester.pump(const Duration(milliseconds: 280));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lyric_active_ts_10')), findsOneWidget);
        expect(scrollCtrl.offset, greaterThan(initialOffset + 80));

        // 3. Manual drag reveals floating resync pill
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, 220),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lyrics_resync_btn')), findsOneWidget);

        // 4. Tapping a line instantly seeks, clears resync pill, and shows its timestamp!
        await tester.ensureVisible(find.byKey(const ValueKey('lyric_line_12')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lyric_line_12')));
        await tester.pumpAndSettle();
        expect(seeks.last, 60000);
        expect(find.byKey(const ValueKey('lyric_active_ts_12')), findsOneWidget);
        expect(find.byKey(const ValueKey('lyrics_resync_btn')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('4. AudioSectionScreen Collapsible Header, Single Tab Row & QuickPlay Sort', () {
    testWidgets(
      'AudioSectionScreen renders single horizontal tab row, auto-hides header on downward scroll, expands on upward scroll, and opens Sort from QuickPlayBar',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tracks = List<AudioItem>.generate(
          40,
          (i) => _makeAudio(i + 1, title: 'Song ${(40 - i).toString().padLeft(2, '0')}'),
        );
        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge();
        final mediaService = _CustomAudioMediaService(bridge, tracks);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(mediaService),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioSectionScreen(
                  skipBackwardSeconds: 10,
                  skipForwardSeconds: 10,
                  engineFactory: (_) => _ControllableAudioEngine(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. All 7 default tabs sit on ONE single horizontal row (identical dy!)
        final tabYs = <double>[
          for (final tab in AudioCustomizationState.defaultTabOrder)
            tester.getCenter(find.byKey(ValueKey('audio_tab_${tab.key}'))).dy,
        ];
        for (final y in tabYs) {
          expect((y - tabYs.first).abs(), lessThan(0.5));
        }

        // 2. Initially top header chrome is expanded (heightFactor == 1.0)
        final chromeFinder =
            find.byKey(const ValueKey('audio_collapsible_top_chrome'));
        expect(
          tester.widget<AnimatedAlign>(chromeFinder).heightFactor,
          1.0,
        );

        // 3. Scroll track list downward -> header auto-collapses (heightFactor == 0.0)
        // while single-row tab bar and Play All / Shuffle / Sort bar stay pinned!
        await tester.drag(
          find.byType(ListView).last,
          const Offset(0, -260),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedAlign>(chromeFinder).heightFactor,
          0.0,
        );
        expect(
          find.byKey(const ValueKey('audio_tabs_scroll_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_tracks_play_all_btn')),
          findsOneWidget,
        );

        // 4. Scroll upward -> header immediately expands back (heightFactor == 1.0)
        await tester.drag(
          find.byType(ListView).last,
          const Offset(0, 120),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedAlign>(chromeFinder).heightFactor,
          1.0,
        );

        // 5. Sort button inside slim AudioQuickPlayBar opens Media Sort sheet
        final sortBtn = find.byKey(const ValueKey('audio_tracks_sort_btn'));
        expect(sortBtn, findsOneWidget);
        await tester.tap(sortBtn);
        await tester.pumpAndSettle();
        expect(find.text('الاسم'), findsOneWidget);
        Navigator.of(tester.element(find.text('الاسم'))).pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('5. Low-End Phone Performance Optimizations', () {
    test(
      'MpvPlayerEngineAdapter caps audioOnly lowRamDevice demuxer buffers to 8MiB / 4MiB',
      () {
        final props = MpvPlayerEngineAdapter.computeStreamingCacheProperties(
          uri: 'content://media/external/audio/media/42',
          audioOnly: true,
          lowRamDevice: true,
        );
        expect(props['demuxer-max-bytes'], '8MiB');
        expect(props['demuxer-max-back-bytes'], '4MiB');
      },
    );

    testWidgets(
      'GlobalAudioMiniBar reuses cached 128px list thumbnail with zero extra platform fetches and 2500-track search filters cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tracks = List<AudioItem>.generate(
          2500,
          (i) => _makeAudio(
            i + 1,
            title: i == 1999 ? 'أغنية نادرة جدا' : 'Library Track ${i + 1}',
          ),
          growable: false,
        );
        final store = InMemoryOHStore();
        final bridge = _SpotifyUxBridge();
        final mediaService = _CustomAudioMediaService(bridge, tracks);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(mediaService),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        // Pre-warm 128px list thumbnail for Track 1 (simulating visible list row)
        final cache = container.read(audioArtworkCacheProvider);
        await cache.getArtwork(
          tracks.first.contentUri,
          albumId: tracks.first.albumId,
          maxDim: 128,
        );
        expect(bridge.artworkCalls, 1);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioSectionScreen(
                  skipBackwardSeconds: 10,
                  skipForwardSeconds: 10,
                  engineFactory: (_) => _ControllableAudioEngine(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final callsBeforePlay = bridge.artworkCalls;
        // Start playback on Track 1 -> GlobalAudioMiniBar mounts and MUST reuse
        // the cached 128px artwork with 0 extra platform getAudioArtwork calls!
        await container.read(audioPlaybackProvider.notifier).playTrack(
              tracks.first,
              queue: tracks,
              startIndex: 0,
              engineFactory: (_) => _ControllableAudioEngine(),
            );
        await tester.pumpAndSettle();
        expect(find.byType(GlobalAudioMiniBar), findsOneWidget);
        expect(bridge.artworkCalls, callsBeforePlay);

        // Pre-indexed zero-allocation search across 2,500 tracks finds track #2000 instantly
        await tester.enterText(find.byType(TextField), 'نادرة جدا');
        await tester.pump();
        expect(find.text('أغنية نادرة جدا'), findsOneWidget);
        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
