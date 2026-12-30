import 'dart:async';
import 'dart:convert';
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
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/audio/global_audio_mini_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DeterministicAudioEngine implements PlayerEngineAdapter {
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

class _TestAudioBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  int stopBgCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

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
    _events.close();
  }
}

AudioItem _sampleTrack(int id, {String title = '', String artist = ''}) =>
    AudioItem(
      id: id,
      contentUri: 'qa://audio/sample_$id.mp3',
      title: title.isEmpty ? 'Sample Track $id' : title,
      artist: artist.isEmpty ? 'Artist $id' : artist,
      album: 'Album $id',
      durationMs: 180000,
      sizeBytes: 3600000,
      formatBadge: 'MP3',
      folderId: 'music',
      folderName: 'Music',
      mimeType: 'audio/mpeg',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('GlobalAudioMiniBar widget craft & controls', () {
    testWidgets(
      'displays artwork, live equalizer when playing, WCAG contrast-safe play button, skip next, and close across themes & RTL',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final bridge = _TestAudioBridge();
        addTearDown(bridge.dispose);
        final store = InMemoryOHStore();
        addTearDown(store.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        final t1 = _sampleTrack(
          1,
          title: 'Very Long Arabic Podcast Episode Title That Must Ellipsize',
          artist: 'Unknown Artist',
        );
        final t2 = _sampleTrack(2, title: 'Episode Two', artist: 'Host Two');

        // Bright custom yellow accent to verify WCAG dark on-accent icon contrast
        const brightYellowAccent = 0xFFFFEB3B;
        final theme = OHTheme.light(
          AccentPreset.warmGold,
          customAccentHex: brightYellowAccent,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: theme,
              locale: const Locale('ar'),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: GlobalAudioMiniBar(
                      navBarStyle: NavBarStyle.floatingPill,
                      engineFactory: (_) => _DeterministicAudioEngine(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );

        await notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => _DeterministicAudioEngine(),
        );
        await tester.pumpAndSettle();

        // Sleek 64px height and live playing indicator shown
        final rect = tester.getRect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
        );
        expect(rect.height, closeTo(GlobalAudioMiniBarLayout.barHeight, 0.5));
        expect(
          find.byKey(const ValueKey('global_audio_mini_playing_indicator')),
          findsOneWidget,
        );

        // Verify localized Arabic fallback for "Unknown Artist"
        expect(find.text('فنان غير معروف'), findsOneWidget);

        // Verify WCAG contrast-safe icon color (dark icon on bright yellow circle)
        final pauseIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('global_audio_mini_play_pause')),
            matching: find.byType(Icon),
          ),
        );
        expect(
          pauseIcon.color,
          OHTheme.contrastSafeOnColor(const Color(brightYellowAccent)),
        );
        expect(pauseIcon.color, Colors.black);

        // Skip Next button advances to Episode Two
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_next')));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t2.contentUri,
        );
        expect(find.text('Episode Two'), findsOneWidget);

        // Pause hides live equalizer badge while keeping mini-bar visible
        await tester
            .tap(find.byKey(const ValueKey('global_audio_mini_play_pause')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('global_audio_mini_playing_indicator')),
          findsNothing,
        );

        // Tap bar -> opens FullAudioPlayerSheet with working Sleep Timer
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_bar')));
        await tester.pumpAndSettle();
        expect(find.byType(FullAudioPlayerSheet), findsOneWidget);

        await tester.tap(find.byIcon(Icons.bedtime_rounded));
        await tester.pumpAndSettle();
        final preset30 = find.byKey(
          const ValueKey('audio_sleep_preset_minutes30'),
        );
        expect(preset30, findsOneWidget);
        await tester.tap(preset30);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          container.read(audioPlaybackProvider).sleepTimerMode,
          AudioSleepTimerMode.minutes30,
        );

        await notifier.stopAndClear();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles extreme text scaling (2.0x) and reduced motion cleanly without overflow or setState-during-build',
      (tester) async {
        final bridge = _TestAudioBridge();
        addTearDown(bridge.dispose);
        final store = InMemoryOHStore();
        addTearDown(store.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        final track = _sampleTrack(1, title: 'Large Font Resilience Check');
        await notifier.playTrack(
          track,
          queue: [track],
          startIndex: 0,
          engineFactory: (_) => _DeterministicAudioEngine(),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.emeraldMint),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(2.0),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: GlobalAudioMiniBar(
                        navBarStyle: NavBarStyle.dockedBar,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // Dismiss immediately under disableAnimations: true (must NOT throw setState during build!)
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_close')));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AudioPlaybackNotifier stopAndClear, session persistence & Riverpod 3 rebuild safety', () {
    test(
      'stopAndClear clears activeTrack synchronously and does not resurrect dismissed track on next cold start',
      () async {
        final bridge = _TestAudioBridge();
        addTearDown(bridge.dispose);
        final store = InMemoryOHStore();
        addTearDown(store.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        final t1 = _sampleTrack(1);
        final t2 = _sampleTrack(2);
        await notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => _DeterministicAudioEngine(),
        );
        expect(container.read(audioPlaybackProvider).activeTrack, isNotNull);

        // Trigger stopAndClear WITHOUT awaiting -> activeTrack must clear synchronously!
        final stopFuture = notifier.stopAndClear();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);
        await stopFuture;
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Verify persisted session explicitly stored activeTrack == null
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('oh_audio_session_v2');
        if (raw != null) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          expect(map['activeTrack'], isNull);
        }

        // Simulate fresh cold-start ProviderContainer -> dismissed track must NOT resurrect!
        final coldContainer = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(coldContainer.dispose);
        coldContainer.read(audioPlaybackProvider);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(coldContainer.read(audioPlaybackProvider).activeTrack, isNull);
      },
    );

    test(
      'audioStopSignalProvider stops & clears activeTrack whether playing or paused',
      () async {
        final bridge = _TestAudioBridge();
        addTearDown(bridge.dispose);
        final store = InMemoryOHStore();
        addTearDown(store.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        final t1 = _sampleTrack(1);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _DeterministicAudioEngine(),
        );
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);

        // Video starts while playing -> clears activeTrack immediately
        container.read(audioStopSignalProvider.notifier).trigger();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

        // Play again, pause (activeTrack stays non-null), then video starts -> clears activeTrack
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _DeterministicAudioEngine(),
        );
        await notifier.togglePlayPause();
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);
        expect(container.read(audioPlaybackProvider).activeTrack, isNotNull);

        container.read(audioStopSignalProvider.notifier).trigger();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
      },
    );

    test(
      'invalidating platformBridgeProvider rebuilds AudioPlaybackNotifier without double-disposing positionNotifier',
      () async {
        final bridge1 = _TestAudioBridge();
        final bridge2 = _TestAudioBridge();
        addTearDown(bridge1.dispose);
        addTearDown(bridge2.dispose);
        final store = InMemoryOHStore();
        addTearDown(store.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge1),
          ],
        );
        addTearDown(container.dispose);

        final firstPos =
            container.read(audioPlaybackProvider.notifier).positionNotifier;
        firstPos.value = 1234;

        // Swap platformBridgeProvider override to force AudioPlaybackNotifier.build() re-run
        container.updateOverrides([
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge2),
        ]);
        container.invalidate(platformBridgeProvider);

        final rebuiltNotifier = container.read(audioPlaybackProvider.notifier);
        expect(() => rebuiltNotifier.seekTo(5000), returnsNormally);
        expect(rebuiltNotifier.positionNotifier.value, 5000);
      },
    );
  });
}
