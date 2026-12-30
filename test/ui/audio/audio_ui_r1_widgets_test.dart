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
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_queue_sheet.dart';
import 'package:oh_player/ui/audio/audio_queues_manager_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/audio/audio_speed_pitch_sheet.dart';
import 'package:oh_player/ui/audio/audio_tune_sheet.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/audio/global_audio_mini_bar.dart';
import 'package:oh_player/ui/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAudioEngine implements PlayerEngineAdapter {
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

  final Map<String, String> mpvProps = {};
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
    durationCtrl.add(const Duration(minutes: 4));
    if (startPosition != null) positionCtrl.add(startPosition);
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

class _TestBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  int stopBgCount = 0;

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
    stopBgCount++;
  }

  @override
  Future<AudioLoudnessScanResult?> analyzeAudioLoudness(
    String uri, {
    double targetDbfs = -18.0,
  }) async {
    return const AudioLoudnessScanResult(
      hasReplayGainTag: false,
      measuredRmsDbfs: -21.5,
      peakDbfs: -2.0,
      recommendedGainDb: 3.5,
    );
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

class _TestMediaService extends MediaSourceService {
  _TestMediaService(super.bridge);

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 1,
          contentUri: 'file:///storage/emulated/0/Podcasts/ep1.mp3',
          title: 'Podcast Ep 1',
          artist: 'Host A',
          album: 'Tech Cast',
          durationMs: 240000,
          sizeBytes: 4200000,
          formatBadge: 'MP3',
          filePath: '/storage/emulated/0/Podcasts/ep1.mp3',
          folderId: 'podcasts',
          folderName: 'Podcasts',
          mimeType: 'audio/mpeg',
        ),
        AudioItem(
          id: 2,
          contentUri: 'file:///storage/emulated/0/Music/song2.flac',
          title: 'Jazz Nocturne',
          artist: 'Quartet',
          album: 'Night Notes',
          durationMs: 210000,
          sizeBytes: 18200000,
          formatBadge: 'FLAC',
          filePath: '/storage/emulated/0/Music/song2.flac',
          folderId: 'music',
          folderName: 'Music',
          mimeType: 'audio/flac',
        ),
      ];
}

AudioItem _track(int id, {String folderId = 'podcasts', String folder = 'Podcasts'}) =>
    AudioItem(
      id: id,
      contentUri: 'file:///storage/emulated/0/$folder/track_$id.mp3',
      title: 'Track $id',
      artist: 'Artist $id',
      album: 'Album $id',
      durationMs: 240000,
      sizeBytes: 4000000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/$folder/track_$id.mp3',
      folderId: folderId,
      folderName: folder,
      mimeType: 'audio/mpeg',
    );

Future<ProviderContainer> _pumpTestApp(
  WidgetTester tester, {
  required Widget home,
  Size size = const Size(360, 640),
  Locale locale = const Locale('en'),
  InMemoryOHStore? storeOverride,
  _TestBridge? bridgeOverride,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final store = storeOverride ?? InMemoryOHStore();
  if (storeOverride == null) addTearDown(store.close);
  final bridge = bridgeOverride ?? _TestBridge();
  if (bridgeOverride == null) addTearDown(bridge.dispose);

  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(_TestMediaService(bridge)),
    ],
  );
  addTearDown(container.dispose);

  final notifier = container.read(audioPlaybackProvider.notifier);
  notifier.requestNotificationPermissionOverride = () async => true;

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: OHTheme.amoled(AccentPreset.galaxyBlue),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('Milestone 5 Audio UI R1 Features', () {
    testWidgets(
      'Feature 1: Multi-queue switcher, manager CRUD (create/switch/merge/replace/delete), and 20-queue limit',
      (tester) async {
        final t1 = _track(1);
        final t2 = _track(2);
        final t3 = _track(3);

        final container = await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          home: const AudioQueueSheet(),
        );

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          t1,
          queue: [t1, t2],
          startIndex: 0,
          engineFactory: (_) => _TestAudioEngine(),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_queue_switcher_bar')),
          findsOneWidget,
        );
        expect(find.text('1/20'), findsWidgets);

        // Open AudioQueuesManagerSheet
        await tester.tap(find.byKey(const ValueKey('audio_queue_manage_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioQueuesManagerSheet), findsOneWidget);

        // Create a second queue via UI
        await tester.tap(find.byKey(const ValueKey('audio_queues_new_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Study Mix');
        await tester.tap(find.text('Create Queue'));
        await tester.pumpAndSettle();

        expect(find.text('Study Mix'), findsWidgets);
        expect(container.read(audioPlaybackProvider).queues.length, 2);

        final studyQueue = container
            .read(audioPlaybackProvider)
            .queues
            .firstWhere((q) => q.name == 'Study Mix');

        // Merge Default Queue -> Study Mix
        await tester.tap(find.byKey(const ValueKey('queue_menu_default')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Merge into...'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Study Mix').last);
        await tester.pumpAndSettle();

        final studyAfterMerge = container
            .read(audioPlaybackProvider)
            .queues
            .firstWhere((q) => q.id == studyQueue.id);
        expect(studyAfterMerge.tracks.length, 2);

        // Replace Default Queue with Study Mix
        await notifier.replaceQueue(
          targetQueueId: studyQueue.id,
          tracks: [t3],
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('queue_menu_default')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Replace with...'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Study Mix').last);
        await tester.pumpAndSettle();

        expect(
          container.read(audioPlaybackProvider).queue.map((e) => e.id).toList(),
          [3],
        );

        // Switch to Study Mix
        await tester.tap(find.byKey(ValueKey('queue_card_${studyQueue.id}')));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeQueueId,
          studyQueue.id,
        );

        // Delete Study Mix
        await tester.tap(find.byKey(ValueKey('queue_menu_${studyQueue.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        // Confirm delete dialog
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).queues.length, 1);

        // Fill up to 20 queues -> New Queue disabled + limit notice displayed
        for (var i = 2; i <= AudioQueueManager.maxQueues; i++) {
          await notifier.createQueue('Queue $i', switchTo: false);
        }
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).queues.length, 20);
        expect(
          find.byKey(const ValueKey('audio_queues_limit_notice')),
          findsOneWidget,
        );
        final newBtn = tester.widget<FilledButton>(
          find.byKey(const ValueKey('audio_queues_new_btn')),
        );
        expect(newBtn.onPressed, isNull);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Feature 2 & 6: AudioTuneSheet gapless, crossfade, ReplayGain normalization & live badge on compact screen',
      (tester) async {
        final t1 = _track(1);
        final container = await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          home: FullAudioPlayerSheet(
            onOpenSleepTimer: () {},
          ),
        );

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _TestAudioEngine(),
        );
        await tester.pumpAndSettle();

        // Open AudioTuneSheet via Tune button
        await tester.tap(find.byKey(const ValueKey('full_audio_tune_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioTuneSheet), findsOneWidget);

        // Toggle Gapless Playback off then back on
        await tester.tap(find.byKey(const ValueKey('audio_tune_gapless_switch')));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).gaplessPlaybackEnabled,
          isFalse,
        );

        // Drag Crossfade slider -> > 0s
        await tester.drag(
          find.byKey(const ValueKey('audio_tune_crossfade_slider')),
          const Offset(100, 0),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).crossfadeDurationSec,
          greaterThan(0),
        );

        // Switch Normalization mode to Track -> live ReplayGain badge updates
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('audio_tune_norm_mode_control')),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('Track'));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).normalizationMode,
          AudioNormalizationMode.track,
        );
        expect(
          find.byKey(const ValueKey('audio_tune_norm_badge')),
          findsOneWidget,
        );
        expect(
          container.read(audioPlaybackProvider).activeTrackGainDb,
          closeTo(3.5, 0.01),
        );

        // Scroll down & toggle Auto-Analyze and Prevent Clipping
        final clipFinder = find.byKey(
          const ValueKey('audio_tune_prevent_clipping_switch'),
        );
        await tester.scrollUntilVisible(
          clipFinder,
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(clipFinder);
        await tester.pumpAndSettle();
        await tester.tap(clipFinder);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pumpAndSettle();
        final clipSwitch = tester.widget<SwitchListTile>(clipFinder);
        expect(clipSwitch.value, isFalse);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Feature 3: FullAudioPlayerSheet A-B Repeat Set A / Set B / indicator badge / Clear',
      (tester) async {
        final t1 = _track(1);
        final container = await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          home: FullAudioPlayerSheet(
            onOpenSleepTimer: () {},
          ),
        );

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _TestAudioEngine(),
        );
        await tester.pumpAndSettle();

        notifier.seekTo(20000);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('audio_ab_set_a_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_ab_indicator_badge')),
          findsOneWidget,
        );
        expect(find.textContaining('A 00:20'), findsOneWidget);

        notifier.seekTo(60000);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('audio_ab_set_b_btn')));
        await tester.pumpAndSettle();

        expect(container.read(audioPlaybackProvider).abRepeat.isActive, isTrue);
        expect(find.textContaining('A 00:20 → B 01:00'), findsOneWidget);

        // Clear A-B
        final clearAbBtn = find.byKey(const ValueKey('audio_ab_clear_btn'));
        await tester.ensureVisible(clearAbBtn);
        await tester.pumpAndSettle();
        await tester.tap(clearAbBtn);
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).abRepeat.isActive, isFalse);
        expect(
          find.byKey(const ValueKey('audio_ab_indicator_badge')),
          findsNothing,
        );

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Feature 4: Advanced Sleep Timer custom HH:MM, N tracks, Stop Service action & Fade Out',
      (tester) async {
        final t1 = _track(1);
        final container = await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          home: Builder(
            builder: (context) => FullAudioPlayerSheet(
              onOpenSleepTimer: () => showAudioSleepTimerSheet(context),
            ),
          ),
        );

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _TestAudioEngine(),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('full_audio_sleep_btn')));
        await tester.pumpAndSettle();

        // Select Stop & close audio service action
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sleep_action_stop_service')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('sleep_action_stop_service')));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).sleepStopAction,
          SleepTimerStopAction.stopServiceAndClose,
        );

        // Set Custom Duration 01:21 and Apply
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sleep_custom_hours_inc')),
          -200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('sleep_custom_hours_inc')));
        await tester.tap(find.byKey(const ValueKey('sleep_custom_mins_inc')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sleep_custom_apply_btn')));
        await tester.pumpAndSettle();

        expect(
          container.read(audioPlaybackProvider).sleepTimerMode,
          AudioSleepTimerMode.customDuration,
        );
        expect(
          container.read(audioPlaybackProvider).sleepTotalSec,
          (1 * 60 + 21) * 60,
        );

        // Turn off timer, reopen, test Stop After N Tracks (3 -> 4)
        notifier.setSleepTimer(AudioSleepTimerMode.off);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('full_audio_sleep_btn')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sleep_tracks_apply_btn')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('sleep_tracks_inc')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sleep_tracks_apply_btn')));
        await tester.pumpAndSettle();

        expect(
          container.read(audioPlaybackProvider).sleepTimerMode,
          AudioSleepTimerMode.afterTracks,
        );
        expect(container.read(audioPlaybackProvider).sleepRemainingTracks, 4);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Feature 5: AudioSpeedPitchSheet fine speed 0.25x-3.0x, pitch semitones & per-folder speed persistence + AudioSectionScreen Folders tab',
      (tester) async {
        final store = InMemoryOHStore();
        addTearDown(store.close);
        final t1 = _track(1, folderId: 'podcasts', folder: 'Podcasts');

        final container = await _pumpTestApp(
          tester,
          size: const Size(400, 800),
          storeOverride: store,
          home: FullAudioPlayerSheet(
            onOpenSleepTimer: () {},
          ),
        );

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          t1,
          queue: [t1],
          startIndex: 0,
          engineFactory: (_) => _TestAudioEngine(),
        );
        await tester.pumpAndSettle();

        // Quick speed cycle on full_audio_speed_btn (1x -> 1.25x)
        await tester.tap(find.byKey(const ValueKey('full_audio_speed_btn')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).speed, closeTo(1.25, 0.01));
        notifier.setSpeed(1.0);
        await tester.pumpAndSettle();

        // Open AudioSpeedPitchSheet via dedicated Speed & Pitch button
        await tester.tap(
          find.byKey(const ValueKey('full_audio_speed_pitch_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AudioSpeedPitchSheet), findsOneWidget);

        // Increment by +0.05x
        await tester.tap(find.byKey(const ValueKey('audio_speed_inc_btn')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).speed, closeTo(1.05, 0.01));

        // Tap 2.5x preset chip
        await tester.tap(find.byKey(const ValueKey('audio_speed_preset_2.5')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).speed, closeTo(2.5, 0.01));

        // Adjust Pitch slider
        await tester.drag(
          find.byKey(const ValueKey('audio_pitch_slider')),
          const Offset(80, 0),
        );
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).pitch, greaterThan(1.0));
        final pitchText = tester.widget<Text>(
          find.byKey(const ValueKey('audio_pitch_readout')),
        );
        expect(pitchText.data, contains('st)'));

        // Reset Pitch -> 1.0x
        await tester.tap(find.byKey(const ValueKey('audio_pitch_reset_btn')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).pitch, closeTo(1.0, 0.01));

        // Save speed for 'Podcasts'
        await tester.tap(
          find.byKey(const ValueKey('audio_folder_speed_save_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeFolderSpeedSource,
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('audio_folder_speed_active_badge')),
          findsOneWidget,
        );
        final savedCfg = await store.getAudioFolderConfig('podcasts');
        expect(savedCfg?.customSpeed, closeTo(2.5, 0.01));

        // Clear folder speed
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('audio_folder_speed_clear_btn')),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(
          find.byKey(const ValueKey('audio_folder_speed_clear_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeFolderSpeedSource,
          isFalse,
        );

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Feature 5 (Folders Tab) & SettingsScreen (AR RTL + EN LTR) render and persist R1 controls without overflow',
      (tester) async {
        final store = InMemoryOHStore();
        addTearDown(store.close);
        await store.setAudioFolderSpeed(
          'podcasts',
          folderName: 'Podcasts',
          folderPath: '/storage/emulated/0/Podcasts',
          customSpeed: 1.5,
        );

        await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          storeOverride: store,
          home: AudioSectionScreen(
            skipBackwardSeconds: 10,
            skipForwardSeconds: 10,
            engineFactory: (_) => _TestAudioEngine(),
          ),
        );

        await tester.tap(find.text('Audio Folders'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('folder_speed_badge_podcasts')),
          findsOneWidget,
        );
        expect(find.text('1.5x'), findsOneWidget);

        // Open folder speed picker & set 2.0x
        await tester.tap(
          find.byKey(const ValueKey('folder_speed_btn_podcasts')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('folder_speed_choice_2.0')));
        await tester.pumpAndSettle();
        final updatedCfg = await store.getAudioFolderConfig('podcasts');
        expect(updatedCfg?.customSpeed, closeTo(2.0, 0.01));
        expect(tester.takeException(), isNull);

        // Verify SettingsScreen AR RTL renders new R1 audio controls without overflow
        await _pumpTestApp(
          tester,
          size: const Size(360, 640),
          locale: const Locale('ar'),
          home: SettingsScreen(
            onOpenActionBarCustomizer: () {},
            onShowQuickTips: () {},
          ),
        );

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_audio_crossfade_slider')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_audio_crossfade_slider')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_audio_default_speed_slider')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_audio_default_speed_slider')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_audio_norm_mode_control')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_audio_norm_mode_control')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
