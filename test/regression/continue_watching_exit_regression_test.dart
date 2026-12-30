import 'dart:async';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/player/mini_player_controller.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestBridge extends OHPlatformBridge {
  final List<List<ContinueWatchingWidgetItem>> widgetSyncBatches = [];
  int widgetClearCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> isAndroidEmulator() async => false;

  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<void> setKidsLock(bool enabled) async {}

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
  Future<Map<String, dynamic>> enterPip({
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async =>
      const {'supported': false, 'fallback': 'mini_player'};

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    widgetSyncBatches.add(List<ContinueWatchingWidgetItem>.of(items));
    return true;
  }

  @override
  Future<bool> clearContinueWatchingWidget() async {
    widgetClearCalls++;
    return true;
  }

  @override
  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async => null;
}

class _FakeMediaSource extends MediaSourceService {
  _FakeMediaSource(super.bridge, this._videos);
  final List<VideoItem> _videos;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> requestVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => _videos;
}

class _TestPrefsNotifier extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() async => const UserPreferences();
}

class _ControllableAudioNotifier extends AudioPlaybackNotifier {
  @override
  AudioPlaybackState build() => const AudioPlaybackState();

  void setTestTrack(AudioItem? track) {
    state = track == null
        ? state.copyWith(clearActiveTrack: true, isPlaying: false)
        : state.copyWith(activeTrack: track, isPlaying: true);
  }
}

class _SpuriousZeroOnResumeEngine implements PlayerEngineAdapter {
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
    durationCtrl.add(const Duration(seconds: 180));
    playingCtrl.add(autoPlay);
    // Simulate libmpv emitting 0ms before completing the initial start seek.
    positionCtrl.add(Duration.zero);
  }

  @override
  Future<void> play() async => playingCtrl.add(true);
  @override
  Future<void> pause() async => playingCtrl.add(false);
  @override
  Future<void> seek(Duration position) async => positionCtrl.add(position);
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

List<VideoItem> _testVideos() => const [
      VideoItem(
        id: 1,
        contentUri: 'qa://movies/video_one.mp4',
        displayName: 'Video One.mp4',
        title: 'Video One',
        folderId: 'movies',
        folderName: 'Movies',
        filePath: '/storage/emulated/0/Movies/Video One.mp4',
        durationMs: 180000,
        sizeBytes: 120 * 1024 * 1024,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1700000300,
      ),
      VideoItem(
        id: 2,
        contentUri: 'qa://movies/video_two.mp4',
        displayName: 'Video Two.mp4',
        title: 'Video Two',
        folderId: 'movies',
        folderName: 'Movies',
        filePath: '/storage/emulated/0/Movies/Video Two.mp4',
        durationMs: 240000,
        sizeBytes: 200 * 1024 * 1024,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1700000200,
      ),
      VideoItem(
        id: 3,
        contentUri: 'qa://movies/video_three.mp4',
        displayName: 'Video Three.mp4',
        title: 'Video Three',
        folderId: 'movies',
        folderName: 'Movies',
        filePath: '/storage/emulated/0/Movies/Video Three.mp4',
        durationMs: 300000,
        sizeBytes: 300 * 1024 * 1024,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1700000100,
      ),
    ];

/// Minimal host wiring [HomeLibraryScreen] to real [PlayerScreen] navigation
/// so widget tests exercise the exact watch -> exit -> Home refresh pipeline.
class _HomeWithPlayerHost extends ConsumerWidget {
  const _HomeWithPlayerHost({
    required this.language,
    required this.bridge,
    this.isVaultLaunch = false,
  });

  final AppLanguage language;
  final OHPlatformBridge bridge;
  final bool isVaultLaunch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<LibraryState>(libraryProvider, (prev, next) {
      final preview = next.selectedPreviewVideo;
      if (preview != null &&
          prev?.selectedPreviewVideo?.contentUri != preview.contentUri) {
        ref.read(libraryProvider.notifier).dismissVideoPreview();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlayerScreen(
              args: PlayerLaunchArgs(
                contentUri: preview.contentUri,
                title: preview.title,
                displayName: preview.displayName,
                initialDurationMs: preview.durationMs,
                folderId: preview.folderId,
                folderName: preview.folderName,
                isVaultPlayback: isVaultLaunch,
              ),
              platformBridge: bridge,
              hardwareController: NoopSystemHardwareController(),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: Duration(milliseconds: preview.durationMs),
              ),
            ),
          ),
        );
      }
    });

    return Scaffold(
      body: HomeLibraryScreen(
        language: language,
        onToggleLanguage: (_) {},
      ),
    );
  }
}

Future<ProviderContainer> _pumpHost(
  WidgetTester tester, {
  required InMemoryOHStore store,
  required _TestBridge bridge,
  required List<VideoItem> videos,
  Locale locale = const Locale('en'),
  Size surfaceSize = const Size(390, 844),
  double bottomInset = 0.0,
  bool isVaultLaunch = false,
  _ControllableAudioNotifier? audioNotifier,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(bottom: bottomInset);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
  });

  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey('scope_${identityHashCode(bridge)}'),
      overrides: [
        dataStoreProvider.overrideWithValue(store),
        platformBridgeProvider.overrideWithValue(bridge),
        mediaSourceServiceProvider
            .overrideWithValue(_FakeMediaSource(bridge, videos)),
        userPreferencesProvider.overrideWith(_TestPrefsNotifier.new),
        extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
        if (audioNotifier != null)
          audioPlaybackProvider.overrideWith(() => audioNotifier),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: _HomeWithPlayerHost(
          language: locale.languageCode == 'ar'
              ? AppLanguage.arabic
              : AppLanguage.english,
          bridge: bridge,
          isVaultLaunch: isVaultLaunch,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(HomeLibraryScreen)),
  );
}

Future<void> _pumpUntilPlayerPopped(WidgetTester tester) async {
  for (var i = 0; i < 12 && find.byType(PlayerScreen).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  await tester.pump();
}

Future<void> _watchAndExitViaBackButton(
  WidgetTester tester,
  ProviderContainer container,
  VideoItem video, {
  Duration watchDuration = const Duration(seconds: 3),
}) async {
  container.read(libraryProvider.notifier).openVideoPreview(video);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  expect(find.byType(PlayerScreen), findsOneWidget);

  // Advance playback well past the 1s Continue Watching threshold.
  await tester.pump(watchDuration);

  // Reveal HUD controls and tap the top-left Back button.
  await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byIcon(Icons.arrow_back_rounded));
  await tester.pump();
  await _pumpUntilPlayerPopped(tester);
  expect(find.byType(PlayerScreen), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('Continue Watching immediate exit & ordering regressions', () {
    testWidgets(
      'exiting a single watched video immediately shows it as #1 in Continue Watching shelf on HomeLibraryScreen (EN & AR RTL)',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
        );

        // Initially no Continue Watching section.
        expect(find.text('Continue Watching'), findsNothing);
        expect(find.byKey(const Key('continue_watching_shelf')), findsNothing);

        // Watch a single video and exit via Back button.
        await _watchAndExitViaBackButton(tester, container, videos[1]);

        // Video Two MUST immediately appear as #1 in Continue Watching shelf
        // without opening a second video.
        expect(find.text('Continue Watching'), findsOneWidget);
        expect(
          find.byKey(const Key('continue_watching_shelf')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('continue_watching_card_${videos[1].contentUri}')),
          findsOneWidget,
        );
        expect(
          container.read(libraryProvider).continueWatching.map((v) => v.title),
          ['Video Two'],
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'system back (PopScope) persists progress immediately before pop animation finishes',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
        );

        container.read(libraryProvider.notifier).openVideoPreview(videos[0]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(seconds: 3));

        // Simulate Android system back via Navigator.maybePop (through PopScope).
        final nav = Navigator.of(tester.element(find.byType(PlayerScreen)));
        final popped = await nav.maybePop();
        expect(popped, isTrue);

        // Even right after the first frame (mid-pop transition), history is
        // already persisted and LibraryState.continueWatching is updated!
        await tester.pump(const Duration(milliseconds: 50));
        final saved = await store.getHistory(videos[0].contentUri);
        expect(saved, isNotNull);
        expect(saved!.lastPositionMs, greaterThanOrEqualTo(1000));
        expect(
          container.read(libraryProvider).continueWatching.first.contentUri,
          videos[0].contentUri,
        );

        // Finish route transition and verify shelf shows Video One cleanly.
        await _pumpUntilPlayerPopped(tester);
        expect(find.byType(PlayerScreen), findsNothing);
        expect(find.text('Continue Watching'), findsOneWidget);
        expect(
          find.byKey(ValueKey('continue_watching_card_${videos[0].contentUri}')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'watching video 1 then video 2 puts video 2 first and video 1 second, and re-watching video 1 moves it back to first',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
        );

        // Watch Video One -> shelf has [Video One].
        await _watchAndExitViaBackButton(tester, container, videos[0]);
        expect(
          container.read(libraryProvider).continueWatching.map((v) => v.title),
          ['Video One'],
        );

        // Ensure strictly advancing wall-clock millisecond for Video Two.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );

        // Watch Video Two -> shelf has [Video Two, Video One].
        await _watchAndExitViaBackButton(tester, container, videos[1]);
        expect(
          container.read(libraryProvider).continueWatching.map((v) => v.title),
          ['Video Two', 'Video One'],
        );

        final cardOne = find.byKey(
          ValueKey('continue_watching_card_${videos[0].contentUri}'),
        );
        final cardTwo = find.byKey(
          ValueKey('continue_watching_card_${videos[1].contentUri}'),
        );
        expect(cardOne, findsOneWidget);
        expect(cardTwo, findsOneWidget);
        // In LTR, #1 (Video Two) sits to the left of #2 (Video One).
        expect(
          tester.getTopLeft(cardTwo).dx,
          lessThan(tester.getTopLeft(cardOne).dx),
        );

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );

        // Re-watch Video One -> moves back to #1 ahead of Video Two.
        await _watchAndExitViaBackButton(tester, container, videos[0]);
        expect(
          container.read(libraryProvider).continueWatching.map((v) => v.title),
          ['Video One', 'Video Two'],
        );
        expect(
          tester.getTopLeft(cardOne).dx,
          lessThan(tester.getTopLeft(cardTwo).dx),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Arabic RTL compact screens (320px & 360px) immediately show single watched video in متابعة المشاهدة with zero overflow',
      (tester) async {
        for (final width in [320.0, 360.0]) {
          final store = InMemoryOHStore();
          final bridge = _TestBridge();
          final videos = _testVideos();
          addTearDown(() async {
            bridge.dispose();
            await store.close();
          });

          final container = await _pumpHost(
            tester,
            store: store,
            bridge: bridge,
            videos: videos,
            locale: const Locale('ar'),
            surfaceSize: Size(width, 720),
          );

          await _watchAndExitViaBackButton(tester, container, videos[0]);

          expect(find.text('متابعة المشاهدة'), findsOneWidget);
          expect(
            find.byKey(
              ValueKey('continue_watching_card_${videos[0].contentUri}'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'minimizing to floating MiniPlayer and closing persists progress immediately',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
        );

        container.read(libraryProvider.notifier).openVideoPreview(videos[0]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(seconds: 3));

        // Reveal controls and tap PiP (bridge returns supported:false -> falls back to MiniPlayer).
        await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byIcon(Icons.picture_in_picture_alt_rounded));
        await tester.pump();
        await _pumpUntilPlayerPopped(tester);

        expect(find.byType(PlayerScreen), findsNothing);
        expect(container.read(miniPlayerProvider), isNotNull);
        // Progress is already in Continue Watching upon minimizing!
        expect(
          container.read(libraryProvider).continueWatching.map((v) => v.title),
          ['Video One'],
        );

        // Advance mini-player and close it -> final position persisted.
        await tester.pump(const Duration(seconds: 2));
        final posBeforeClose =
            container.read(miniPlayerProvider)!.state.positionMs;
        container.read(miniPlayerProvider.notifier).close();
        await tester.pump();

        final saved = await store.getHistory(videos[0].contentUri);
        expect(saved, isNotNull);
        expect(saved!.lastPositionMs, greaterThanOrEqualTo(posBeforeClose - 200));
      },
    );
  });

  group('Privacy invariants (Incognito & Vault) and startup seek guard', () {
    testWidgets(
      'Incognito Mode playback NEVER leaks into Continue Watching or history on exit',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
        );

        // Turn on Incognito Mode before watching.
        container.read(extendedMetadataProvider.notifier).setIncognitoMode(true);
        await tester.pump();

        await _watchAndExitViaBackButton(tester, container, videos[0]);

        expect(await store.getHistory(videos[0].contentUri), isNull);
        expect(container.read(libraryProvider).continueWatching, isEmpty);
        expect(find.text('Continue Watching'), findsNothing);
        expect(bridge.widgetSyncBatches, isEmpty);
      },
    );

    testWidgets(
      'Private Vault playback NEVER leaks into Continue Watching or history on exit',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final videos = _testVideos();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        final container = await _pumpHost(
          tester,
          store: store,
          bridge: bridge,
          videos: videos,
          isVaultLaunch: true,
        );

        await _watchAndExitViaBackButton(tester, container, videos[0]);

        expect(await store.getHistory(videos[0].contentUri), isNull);
        expect(container.read(libraryProvider).continueWatching, isEmpty);
        expect(find.text('Continue Watching'), findsNothing);
        expect(bridge.widgetSyncBatches, isEmpty);
      },
    );

    test(
      'Resuming a watched video ignores spurious 0ms initial engine emission before start seek lands',
      () async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        final container = ProviderContainer();
        addTearDown(() async {
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        await store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: 'qa://movies/resume_guard.mp4',
            title: 'Resume Guard',
            lastPositionMs: 45000,
            durationMs: 180000,
            lastPlayedAt: 1000,
          ),
        );

        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://movies/resume_guard.mp4',
            title: 'Resume Guard',
            initialDurationMs: 180000,
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => _SpuriousZeroOnResumeEngine(),
        );

        await ctrl.init();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // Spurious Duration.zero on open must NOT wipe resumed 45s position!
        expect(ctrl.state.positionMs, 45000);

        ctrl.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final saved = await store.getHistory('qa://movies/resume_guard.mp4');
        expect(saved, isNotNull);
        expect(saved!.lastPositionMs, 45000);
        expect(saved.isCompleted, isFalse);
      },
    );
  });

  group('HomeLibraryScreen reactive bottom scroll padding for audio mini-bar', () {
    testWidgets(
      'adds +80px audio clearance + bottom system inset reactively in list & grid views (matches GlobalAudioMiniBarLayout)',
      (tester) async {
        const track = AudioItem(
          id: 99,
          contentUri: 'file:///Music/track.mp3',
          title: 'Midnight Drive',
          artist: 'Synthwave',
          album: 'OST',
          durationMs: 210000,
          sizeBytes: 4000000,
          formatBadge: 'MP3',
        );

        for (final bottomInset in [0.0, 48.0]) {
          final store = InMemoryOHStore();
          final bridge = _TestBridge();
          final videos = _testVideos();
          final audioNotifier = _ControllableAudioNotifier();
          addTearDown(() async {
            bridge.dispose();
            await store.close();
          });

          final container = await _pumpHost(
            tester,
            store: store,
            bridge: bridge,
            videos: videos,
            bottomInset: bottomInset,
            audioNotifier: audioNotifier,
          );

          double currentListBottomPadding() {
            final sliverPadding = tester.widget<SliverPadding>(
              find.byType(SliverPadding).last,
            );
            return (sliverPadding.padding as EdgeInsets).bottom;
          }

          // Without active audio track -> base 108px + bottomInset.
          expect(currentListBottomPadding(), 108.0 + bottomInset);

          // Activate audio track -> +80px clearance + bottomInset (clears floatingPill 86+64+inset).
          audioNotifier.setTestTrack(track);
          await tester.pump();
          expect(currentListBottomPadding(), 188.0 + bottomInset);

          // Switch to Grid view -> still 188px + bottomInset.
          container.read(libraryProvider.notifier).toggleGridView();
          await tester.pump();
          expect(currentListBottomPadding(), 188.0 + bottomInset);

          // Clear active track -> returns to 108px + bottomInset.
          audioNotifier.setTestTrack(null);
          await tester.pump();
          expect(currentListBottomPadding(), 108.0 + bottomInset);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
