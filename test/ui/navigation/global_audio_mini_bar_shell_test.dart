import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/selection/active_selection_host.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/data/tasks/background_task_manager.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/audio/global_audio_mini_bar.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControlledTestEngine implements PlayerEngineAdapter {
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
    rate = speed;
    isPlaying = autoPlay;
    playingCtrl.add(autoPlay);
    durationCtrl.add(const Duration(minutes: 3));
    if (startPosition != null) {
      positionCtrl.add(startPosition);
    }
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
  }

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

class _ShellPrefsNotifier extends UserPreferencesNotifier {
  _ShellPrefsNotifier(this._initial);
  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _NoopUpdateNotifier extends AppUpdateNotifier {
  @override
  Future<void> checkForUpdate({bool manual = false}) async {}
}

class _FakeBackgroundTaskManager extends BackgroundTaskManager {
  _FakeBackgroundTaskManager(this._initial);
  final BackgroundTasksState _initial;

  @override
  BackgroundTasksState build() => _initial;
}

class _ShellTestBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Future<IncomingMediaPayload?> getInitialExternalPayload() async => null;

  @override
  Future<String?> getInitialExternalUri() async => null;

  @override
  Future<List<String>> getInitialExternalUriQueue() async => const [];

  @override
  Future<String?> getInitialQuickAction() async => null;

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
  Future<NativeRecyclePurgeResult> purgeExpiredRecycleBin({
    required List<String> expiredStagedPaths,
    List<String> activeStagedPaths = const [],
    bool sweepOrphans = false,
  }) async =>
      const NativeRecyclePurgeResult(success: true, expiredDeletedCount: 0);

  @override
  void dispose() {
    _events.close();
  }
}

class _ShellMediaSourceService extends MediaSourceService {
  _ShellMediaSourceService(
    super.bridge, {
    this.includeVideos = true,
  });

  final bool includeVideos;

  static const sampleVideos = [
    VideoItem(
      id: 101,
      contentUri: 'content://media/video/101',
      displayName: 'lecture_01.mp4',
      title: 'Lecture 01',
      folderId: 'courses',
      folderName: 'Courses',
      durationMs: 600000,
      sizeBytes: 24000000,
      width: 1920,
      height: 1080,
      mimeType: 'video/mp4',
      dateAddedSec: 1700000100,
    ),
  ];

  static const sampleAudio = [
    AudioItem(
      id: 1,
      contentUri: 'qa://audio/deep_focus_ep1.mp3',
      title: 'Deep Focus Session 01',
      artist: 'OH Studio',
      album: 'Focus Cast',
      durationMs: 185000,
      sizeBytes: 4200000,
      formatBadge: 'MP3',
      folderId: 'podcasts',
      folderName: 'Podcasts',
      mimeType: 'audio/mpeg',
    ),
    AudioItem(
      id: 2,
      contentUri: 'qa://audio/deep_focus_ep2.mp3',
      title: 'Deep Focus Session 02',
      artist: 'OH Studio',
      album: 'Focus Cast',
      durationMs: 210000,
      sizeBytes: 5100000,
      formatBadge: 'FLAC',
      folderId: 'podcasts',
      folderName: 'Podcasts',
      mimeType: 'audio/flac',
    ),
  ];

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> requestVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async =>
      includeVideos ? sampleVideos : const [];

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<bool> requestAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => sampleAudio;
}

Future<ProviderContainer> _pumpMainShell(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  ThemeData? theme,
  UserPreferences prefs = const UserPreferences(
    audioSectionEnabled: true,
    hasSeenOnboardingTips: true,
    autoCheckUpdatesOnStartup: false,
    navBarStyle: NavBarStyle.floatingPill,
  ),
  List<BackgroundTaskRecord> activeTasks = const [],
  bool includeVideos = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final bridge = _ShellTestBridge();
  addTearDown(bridge.dispose);
  final store = InMemoryOHStore();
  addTearDown(store.close);

  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(
        _ShellMediaSourceService(bridge, includeVideos: includeVideos),
      ),
      userPreferencesProvider.overrideWith(() => _ShellPrefsNotifier(prefs)),
      appUpdateProvider.overrideWith(_NoopUpdateNotifier.new),
      extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
      backgroundTaskManagerProvider.overrideWith(
        () => _FakeBackgroundTaskManager(
          BackgroundTasksState(tasks: activeTasks),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);

  final audioNotifier = container.read(audioPlaybackProvider.notifier);
  audioNotifier.requestNotificationPermissionOverride = () async => true;

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: theme ?? OHTheme.amoled(AccentPreset.galaxyBlue),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const OHMainShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _startSampleAudio(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final notifier = container.read(audioPlaybackProvider.notifier);
  await notifier.playTrack(
    _ShellMediaSourceService.sampleAudio.first,
    queue: _ShellMediaSourceService.sampleAudio,
    startIndex: 0,
    engineFactory: (_) => _ControlledTestEngine(),
  );
  await tester.pumpAndSettle();
}

Future<void> _cleanupAudio(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await container.read(audioPlaybackProvider.notifier).stopAndClear();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_whats_new_version': '99.99.99',
    });
  });

  group('OHMainShell Global Persistent Audio Mini-Bar', () {
    testWidgets(
      'persists across Audio -> Home -> Folders -> Settings with zero duplication and opens FullAudioPlayerSheet + Sleep Timer from every tab',
      (tester) async {
        final container = await _pumpMainShell(tester);

        // Hidden initially when no active track
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );

        // Start playback
        await _startSampleAudio(tester, container);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        expect(find.text('Deep Focus Session 01'), findsOneWidget);

        // Switch to Audio tab -> STILL exactly ONE GlobalAudioMiniBar (no tab-local duplicate!)
        await tester.tap(find.byIcon(Icons.headphones_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(GlobalAudioMiniBar), findsOneWidget);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // Switch to Home tab -> mini-bar remains visible above bottom nav
        await tester.tap(find.byIcon(Icons.home_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // Open FullAudioPlayerSheet from Home tab & test Sleep Timer
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_bar')));
        await tester.pumpAndSettle();
        expect(find.byType(FullAudioPlayerSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.bedtime_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('15m'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          container.read(audioPlaybackProvider).sleepTimerMode,
          AudioSleepTimerMode.minutes15,
        );
        // Turn off sleep timer so periodic 1s timer does not delay subsequent pumpAndSettle calls
        container
            .read(audioPlaybackProvider.notifier)
            .setSleepTimer(AudioSleepTimerMode.off);
        await tester.pump();
        // Close FullAudioPlayerSheet
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pumpAndSettle();

        // Switch to Folders tab -> mini-bar stays visible & opens FullAudioPlayerSheet
        await tester.tap(find.byIcon(Icons.folder_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_bar')));
        await tester.pumpAndSettle();
        expect(find.byType(FullAudioPlayerSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pumpAndSettle();

        // Switch to Settings tab -> mini-bar stays visible & opens FullAudioPlayerSheet
        await tester.tap(find.byIcon(Icons.settings_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_bar')));
        await tester.pumpAndSettle();
        expect(find.byType(FullAudioPlayerSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pumpAndSettle();

        await _cleanupAudio(tester, container);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'stays visible when paused, and disappears ONLY on Close (X), horizontal swipe, or audioStopSignalProvider',
      (tester) async {
        final container = await _pumpMainShell(tester);
        await _startSampleAudio(tester, container);

        // 1. Pause via mini-bar play/pause button -> MUST stay visible!
        await tester
            .tap(find.byKey(const ValueKey('global_audio_mini_play_pause')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);
        expect(container.read(audioPlaybackProvider).activeTrack, isNotNull);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);

        // Switch tabs while paused -> STILL visible on Settings!
        await tester.tap(find.byIcon(Icons.settings_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // 2. Tap Close (X) -> disappears and clears activeTrack
        await tester.tap(find.byKey(const ValueKey('global_audio_mini_close')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );

        // 3. Restart & dismiss via horizontal swipe (Dismissible)
        await _startSampleAudio(tester, container);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );
        await tester.drag(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          const Offset(360, 0),
        );
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        // 4. Restart, pause, then fire audioStopSignalProvider (simulating video start) -> clears & disappears!
        await _startSampleAudio(tester, container);
        await container.read(audioPlaybackProvider.notifier).togglePlayPause();
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        container.read(audioStopSignalProvider.notifier).trigger();
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).activeTrack, isNull);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hides gracefully during Selection Mode (library + audio host) and sub-screens, then restores cleanly',
      (tester) async {
        final container = await _pumpMainShell(tester);
        await _startSampleAudio(tester, container);
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // 1. Library Selection Mode hides mini-bar (never collides with SelectionBottomActionBar)
        container
            .read(libraryProvider.notifier)
            .enterSelectionWith(_ShellMediaSourceService.sampleVideos.first);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );
        expect(container.read(audioPlaybackProvider).activeTrack, isNotNull);

        // Exit library selection -> mini-bar smoothly returns
        container.read(libraryProvider.notifier).exitSelectionMode();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // 2. ActiveSelectionHost overlay (e.g., Audio tab selection) hides mini-bar
        container.read(activeSelectionHostProvider.notifier).setOverlay(
              ActiveSelectionOverlay(
                ownerId: 'audio_test',
                selectedCount: 1,
                onCancel: () {},
                barBuilder: (_) => const SizedBox(
                  key: ValueKey('mock_audio_sel_bar'),
                  height: 60,
                  child: Text('Audio Selection Active'),
                ),
              ),
            );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mock_audio_sel_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );

        container
            .read(activeSelectionHostProvider.notifier)
            .clearOverlay('audio_test');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        // 3. Sub-screen (Playlists) hides bottom nav AND mini-bar
        await tester.tap(find.byIcon(Icons.folder_rounded));
        await tester.pumpAndSettle();
        final playlistsTile = find.text('Playlists');
        await tester.scrollUntilVisible(
          playlistsTile,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(playlistsTile);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('shell_bottom_nav_bar')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsNothing,
        );

        // Back out of Playlists sub-screen -> both bottom nav and mini-bar return
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('shell_bottom_nav_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('global_audio_mini_bar')),
          findsOneWidget,
        );

        await _cleanupAudio(tester, container);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'stacks cleanly with ZERO overlap above bottom nav AND below Background Tasks pill in floatingPill & dockedBar',
      (tester) async {
        const runningTask = BackgroundTaskRecord(
          id: 'task_1',
          type: BackgroundTaskType.appUpdateDownload,
          title: 'Downloading OH Player v4.1',
          inputUri: 'https://example.com/oh.apk',
          status: BackgroundTaskStatus.running,
          progress: 0.42,
          startedAt: 1,
          updatedAt: 2,
        );

        for (final style in const [
          NavBarStyle.floatingPill,
          NavBarStyle.dockedBar,
        ]) {
          final container = await _pumpMainShell(
            tester,
            prefs: UserPreferences(
              audioSectionEnabled: true,
              hasSeenOnboardingTips: true,
              autoCheckUpdatesOnStartup: false,
              navBarStyle: style,
            ),
            activeTasks: const [runningTask],
          );

          final navRectBefore = tester.getRect(
            find.byKey(const ValueKey('shell_bottom_nav_bar')),
          );
          final tasksRectBefore = tester.getRect(
            find.byKey(const ValueKey('shell_background_tasks_pill')),
          );
          expect(tasksRectBefore.bottom, lessThanOrEqualTo(navRectBefore.top));

          // Start audio -> mini-bar appears above nav bar AND tasks pill shifts upward cleanly!
          await _startSampleAudio(tester, container);

          final navRect = tester.getRect(
            find.byKey(const ValueKey('shell_bottom_nav_bar')),
          );
          final miniBarRect = tester.getRect(
            find.byKey(const ValueKey('global_audio_mini_bar')),
          );
          final tasksRectAfter = tester.getRect(
            find.byKey(const ValueKey('shell_background_tasks_pill')),
          );

          // Exact vertical stacking invariant: tasks pill -> mini-bar -> nav bar
          expect(
            miniBarRect.bottom,
            lessThanOrEqualTo(navRect.top),
            reason: 'Mini-bar must sit strictly above $style nav bar',
          );
          expect(
            tasksRectAfter.bottom,
            lessThanOrEqualTo(miniBarRect.top),
            reason:
                'Background tasks pill must shift strictly above mini-bar in $style',
          );
          expect(
            tasksRectAfter.top,
            lessThan(tasksRectBefore.top),
            reason:
                'Tasks pill must move upward when mini-bar appears in $style',
          );

          await _cleanupAudio(tester, container);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'renders cleanly without overflow across 320px/360px/412px, RTL Arabic & LTR English, Light & AMOLED themes',
      (tester) async {
        final configs = [
          (
            size: const Size(320, 640),
            locale: const Locale('ar'),
            theme: OHTheme.light(AccentPreset.warmGold),
            style: NavBarStyle.floatingPill,
            includeVideos: false,
          ),
          (
            size: const Size(360, 740),
            locale: const Locale('ar'),
            theme: OHTheme.amoled(AccentPreset.cinemaRed),
            style: NavBarStyle.dockedBar,
            includeVideos: true,
          ),
          (
            size: const Size(412, 915),
            locale: const Locale('en'),
            theme: OHTheme.dark(
              AccentPreset.galaxyBlue,
              customAccentHex: 0xFFFEF08A,
            ),
            style: NavBarStyle.floatingPill,
            includeVideos: true,
          ),
        ];

        for (final cfg in configs) {
          final container = await _pumpMainShell(
            tester,
            size: cfg.size,
            locale: cfg.locale,
            theme: cfg.theme,
            includeVideos: cfg.includeVideos,
            prefs: UserPreferences(
              audioSectionEnabled: true,
              hasSeenOnboardingTips: true,
              autoCheckUpdatesOnStartup: false,
              navBarStyle: cfg.style,
            ),
          );
          await _startSampleAudio(tester, container);

          final navRect = tester.getRect(
            find.byKey(const ValueKey('shell_bottom_nav_bar')),
          );
          final miniRect = tester.getRect(
            find.byKey(const ValueKey('global_audio_mini_bar')),
          );
          expect(miniRect.bottom, lessThanOrEqualTo(navRect.top));
          expect(miniRect.left, greaterThanOrEqualTo(0));
          expect(miniRect.right, lessThanOrEqualTo(cfg.size.width));

          await _cleanupAudio(tester, container);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'reactive scroll clearance expands in Folders & Settings when audio mini-bar is active',
      (tester) async {
        final container = await _pumpMainShell(tester);

        // Check Settings tab ListView padding before and after audio starts
        await tester.tap(find.byIcon(Icons.settings_rounded));
        await tester.pumpAndSettle();
        final settingsListBefore = tester.widget<ListView>(
          find.byType(ListView).first,
        );
        final padBefore = (settingsListBefore.padding! as EdgeInsets).bottom;

        await _startSampleAudio(tester, container);

        final settingsListAfter = tester.widget<ListView>(
          find.byType(ListView).first,
        );
        final padAfter = (settingsListAfter.padding! as EdgeInsets).bottom;
        expect(
          padAfter - padBefore,
          closeTo(GlobalAudioMiniBarLayout.extraScrollClearance, 0.5),
        );

        // Check Folders tab scroll clearance also expands reactively
        await tester.tap(find.byIcon(Icons.folder_rounded));
        await tester.pumpAndSettle();
        final foldersPadActive = (tester
                .widget<SliverPadding>(
                  find.byKey(const ValueKey('folders_bottom_clearance_sliver')),
                )
                .padding as EdgeInsets)
            .bottom;

        await _cleanupAudio(tester, container);

        final foldersPadIdle = (tester
                .widget<SliverPadding>(
                  find.byKey(const ValueKey('folders_bottom_clearance_sliver')),
                )
                .padding as EdgeInsets)
            .bottom;
        expect(
          foldersPadActive - foldersPadIdle,
          closeTo(GlobalAudioMiniBarLayout.extraScrollClearance, 0.5),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
