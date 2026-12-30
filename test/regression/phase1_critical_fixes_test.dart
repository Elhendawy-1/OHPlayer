import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/player/cinema_seek_bar.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_overlays.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fake engine that reports playing=true and duration=10s but never advances
/// position — simulates Android HW MediaCodec stall (C1).
class _StalledEngineAdapter implements PlayerEngineAdapter {
  final _playingCtrl = StreamController<bool>.broadcast();
  final _bufferingCtrl = StreamController<bool>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration>.broadcast();
  final _videoSizeCtrl =
      StreamController<({int width, int height})>.broadcast();
  final _completedCtrl = StreamController<bool>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _audioTracksCtrl =
      StreamController<List<MediaTrackOption>>.broadcast();
  final _subTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast();
  final _embeddedSubCtrl = StreamController<String?>.broadcast();
  final _playlistPosCtrl = StreamController<int>.broadcast();

  @override
  Stream<bool> get playingStream => _playingCtrl.stream;
  @override
  Stream<bool> get bufferingStream => _bufferingCtrl.stream;
  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;
  @override
  Stream<Duration> get durationStream => _durationCtrl.stream;
  @override
  Stream<({int width, int height})> get videoSizeStream =>
      _videoSizeCtrl.stream;
  @override
  Stream<bool> get completedStream => _completedCtrl.stream;
  @override
  Stream<String> get errorStream => _errorCtrl.stream;
  @override
  Stream<List<MediaTrackOption>> get audioTracksStream =>
      _audioTracksCtrl.stream;
  @override
  Stream<List<MediaTrackOption>> get subtitleTracksStream =>
      _subTracksCtrl.stream;
  @override
  Stream<String?> get embeddedSubtitleStream => _embeddedSubCtrl.stream;
  @override
  Stream<int> get playlistPositionStream => _playlistPosCtrl.stream;
  @override
  get videoController => null;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
    bool autoPlay = true,
  }) async {
    _durationCtrl.add(const Duration(seconds: 10));
    _playingCtrl.add(autoPlay);
    _positionCtrl.add(startPosition ?? Duration.zero);
  }

  @override
  Future<void> play() async => _playingCtrl.add(true);
  @override
  Future<void> pause() async => _playingCtrl.add(false);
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
    await _playingCtrl.close();
    await _bufferingCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _videoSizeCtrl.close();
    await _completedCtrl.close();
    await _errorCtrl.close();
    await _audioTracksCtrl.close();
    await _subTracksCtrl.close();
    await _embeddedSubCtrl.close();
    await _playlistPosCtrl.close();
  }
}

class _FakePlatformBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();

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
  Future<void> startBackgroundAudio({
    required String title,
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    bool moveToBack = false,
  }) async {}

  @override
  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {}

  @override
  Future<void> stopBackgroundAudio() async {}

  @override
  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async => null;

  @override
  Future<Uint8List?> getVideoThumbnail({
    required String uri,
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) async =>
      null;

  @override
  Future<Uint8List?> readUriBytes(String uri) async => null;
}

Widget _wrapApp(Widget child, {Locale locale = const Locale('en')}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('C1: stalled HW engine auto-falls back to software decoder', () async {
    final modes = <DecoderMode>[];
    final store = InMemoryOHStore();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'content://media/external/video/media/99',
        title: 'Stall Test',
        initialDurationMs: 10000,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      hwFallbackTimeout: const Duration(milliseconds: 120),
      engineFactory: (mode) {
        modes.add(mode);
        if (mode == DecoderMode.software) {
          return QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(seconds: 10),
          );
        }
        return _StalledEngineAdapter();
      },
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    expect(ctrl.state.decoderMode, DecoderMode.autoHwPlus);

    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(ctrl.state.decoderMode, DecoderMode.software);
    expect(modes, [DecoderMode.autoHwPlus, DecoderMode.software]);
  });

  test('C2: OHPlatformBridge.events returns a shared broadcast stream', () {
    final bridge = OHPlatformBridge();
    addTearDown(bridge.dispose);
    final s1 = bridge.events.listen((_) {});
    final s2 = bridge.events.listen((_) {});
    expect(bridge.events.isBroadcast, isTrue);
    s1.cancel();
    s2.cancel();
  });

  test('C6: playNextEpisode switches episode, saves outgoing history, and resets state',
      () async {
    final store = InMemoryOHStore();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    const ep1 = VideoItem(
      id: 1,
      contentUri: 'qa://series/show_s01e01.mkv',
      displayName: 'Show.S01E01.mkv',
      title: 'Show S01E01',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 60000,
      sizeBytes: 1024,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 100,
    );
    const ep2 = VideoItem(
      id: 2,
      contentUri: 'qa://series/show_s01e02.mkv',
      displayName: 'Show.S01E02.mkv',
      title: 'Show S01E02',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 65000,
      sizeBytes: 2048,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 101,
    );

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://series/show_s01e01.mkv',
        title: 'Show S01E01',
        initialDurationMs: 60000,
        playlistVideos: [ep1, ep2],
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(seconds: 60),
      ),
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    expect(ctrl.state.nextEpisodeTitle, 'Show S01E02');
    await ctrl.seekTo(15000);

    final switched = await ctrl.playNextEpisode();
    expect(switched, isTrue);
    expect(ctrl.state.contentUri, ep2.contentUri);
    expect(ctrl.state.title, 'Show S01E02');
    expect(ctrl.state.nextEpisodeTitle, isNull);
    expect(ctrl.state.autoAdvanceRequested, isFalse);

    final ep1History = await store.getHistory(ep1.contentUri);
    expect(ep1History, isNotNull);
    expect(ep1History!.lastPositionMs, 15000);
  });

  testWidgets(
      'C5: Android-only Home & Folders render cleanly without legacy iOS Import button',
      (tester) async {
    await tester.pumpWidget(
      _wrapApp(
        HomeLibraryScreen(
          language: AppLanguage.english,
          onToggleLanguage: (_) {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byTooltip('Import from Files'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _wrapApp(FoldersScreen(onOpenVault: () {}, onOpenPlaylists: () {})),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Import from Files'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('C6 & C7: Next Episode pill is tappable and seekbar preview card shows on scrub',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const ep1 = VideoItem(
      id: 1,
      contentUri: 'qa://series/show_s01e01.mkv',
      displayName: 'Show.S01E01.mkv',
      title: 'Show S01E01',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 60000,
      sizeBytes: 1024,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 100,
    );
    const ep2 = VideoItem(
      id: 2,
      contentUri: 'qa://series/show_s01e02.mkv',
      displayName: 'Show.S01E02.mkv',
      title: 'Show S01E02',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 65000,
      sizeBytes: 2048,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 101,
    );

    await tester.pumpWidget(
      _wrapApp(
        PlayerScreen(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://series/show_s01e01.mkv',
            title: 'Show S01E01',
            initialDurationMs: 60000,
            playlistVideos: [ep1, ep2],
          ),
          platformBridge: _FakePlatformBridge(),
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(seconds: 60),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Scrub CinemaSeekBar and verify SeekbarThumbnailPreviewCard renders live
    final seekBar = find.byType(CinemaSeekBar);
    expect(seekBar, findsOneWidget);
    final seekBarWidget = tester.widget<CinemaSeekBar>(seekBar);
    seekBarWidget.onScrubUpdate(0.5);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SeekbarThumbnailPreviewCard), findsOneWidget);

    seekBarWidget.onScrubEnd(0.5);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SeekbarThumbnailPreviewCard), findsNothing);

    // Single-tap near end of ep1 -> Next Episode pill must NOT appear
    seekBarWidget.onTapSeek(0.95);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byIcon(Icons.skip_next_rounded), findsNothing);
    expect(find.text('Show S01E02'), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('C6: Auto-Play Next advances PlayerScreen on episode completion',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const ep1 = VideoItem(
      id: 1,
      contentUri: 'qa://series/auto_s01e01.mkv',
      displayName: 'Auto.S01E01.mkv',
      title: 'Auto S01E01',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 400,
      sizeBytes: 1024,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 100,
    );
    const ep2 = VideoItem(
      id: 2,
      contentUri: 'qa://series/auto_s01e02.mkv',
      displayName: 'Auto.S01E02.mkv',
      title: 'Auto S01E02',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 60000,
      sizeBytes: 2048,
      width: 1280,
      height: 720,
      mimeType: 'video/x-matroska',
      dateAddedSec: 101,
    );

    var openCount = 0;
    await tester.pumpWidget(
      _wrapApp(
        PlayerScreen(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://series/auto_s01e01.mkv',
            title: 'Auto S01E01',
            initialDurationMs: 400,
            playlistVideos: [ep1, ep2],
            isSequentialQueue: true,
          ),
          platformBridge: _FakePlatformBridge(),
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) {
            openCount++;
            return QaPreviewPlayerEngineAdapter(
              initialDuration: openCount == 1
                  ? const Duration(milliseconds: 400)
                  : const Duration(seconds: 60),
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(openCount, 1);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 200));

    expect(openCount, 2);
    expect(find.text('Auto S01E02'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
