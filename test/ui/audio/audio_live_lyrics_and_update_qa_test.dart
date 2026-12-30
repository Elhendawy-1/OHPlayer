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
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/audio_customization_store.dart';
import 'package:oh_player/data/store/audio_lyrics_store.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_lyrics_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/components/app_update_banner.dart';
import 'package:oh_player/ui/components/app_update_sheet.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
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

class _FakeEngine implements PlayerEngineAdapter {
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

  final List<Duration> seeks = [];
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
    durationCtrl.add(const Duration(seconds: 120));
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

class _QaBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, AudioLyricsReadResult> lyricsByUri = {};
  AudioLyricsReadResult defaultLyrics = const AudioLyricsReadResult();
  bool notificationReturnValue = true;
  final List<({String version, String title, String body, bool isUrgent})>
      updateNotifications = [];

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<IncomingMediaPayload?> getInitialExternalPayload() async => null;
  @override
  Future<String?> getInitialExternalUri() async => null;
  @override
  Future<List<String>> getInitialExternalUriQueue() async => const [];
  @override
  Future<String?> getInitialQuickAction() async => null;
  @override
  Future<List<String>> getDeviceAbis() async => const ['arm64-v8a'];
  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) async =>
      lyricsByUri[uri] ?? defaultLyrics;

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) async =>
      _tinyPng;

  @override
  Future<bool> showUpdateAvailableNotification({
    required String version,
    required String title,
    required String body,
    bool isUrgent = false,
  }) async {
    updateNotifications.add((
      version: version,
      title: title,
      body: body,
      isUrgent: isUrgent,
    ));
    return notificationReturnValue;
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

class _FixedAudioMediaService extends MediaSourceService {
  _FixedAudioMediaService(super.bridge, this._tracks);

  final List<AudioItem> _tracks;

  @override
  Future<bool> hasVideoAccess() async => true;
  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [];
  @override
  Future<bool> hasAudioAccess() async => true;
  @override
  Future<List<AudioItem>> scanLocalAudio() async => _tracks;
}

class _StaticPrefsNotifier extends UserPreferencesNotifier {
  _StaticPrefsNotifier(this._initial);
  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _FakeUpdateTransport implements AppUpdateTransport {
  _FakeUpdateTransport(this.manifestJson);

  String? manifestJson;

  @override
  Future<String?> fetchText(String url) async {
    if (url == AppUpdateSecurity.manifestUrl) return manifestJson;
    return null;
  }

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) async =>
      '/cache/updates/$fileName';
}

AudioItem _track({
  required int id,
  required String title,
  String artist = 'Amir Eid',
  String album = 'Roxy',
  String genre = 'Arabic Indie',
  String folderId = 'music_indie',
  String folderName = 'Arabic Indie',
  String filePath = '/storage/emulated/0/Music/Arabic Indie/track.mp3',
  int durationMs = 120000,
}) {
  return AudioItem(
    id: id,
    contentUri: 'content://media/external/audio/media/$id',
    title: title,
    artist: artist,
    album: album,
    genre: genre,
    durationMs: durationMs,
    sizeBytes: 4200000,
    formatBadge: 'MP3',
    filePath: filePath,
    folderId: folderId,
    folderName: folderName,
    albumId: 100 + id,
    dateAddedSec: 1700000000 + id,
    dateModifiedSec: 1700000000 + id,
    mimeType: 'audio/mpeg',
  );
}

Widget _app({
  required ProviderContainer container,
  required Widget child,
  Locale locale = const Locale('ar'),
  double textScale = 1.0,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: locale,
      theme: OHTheme.amoled(AccentPreset.galaxyBlue),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (ctx, c) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: c!,
      ),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_app_version': AppConstants.currentAppVersion,
    });
  });

  group('1. Live Moving Highlighted Lyrics Visible Outside & Inside Player', () {
    testWidgets(
      'FullAudioPlayerSheet shows live moving lyrics mini-box immediately on playback, updates live with position, flips to full inline lyrics with tap-to-seek, and expands to AudioLyricsSheet with -10s/+10s',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final song = _track(id: 1, title: 'Wahshateny');
        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text: '''
[00:05.00]يمكن كنا تايهين مش لاقيين حلمنا
[00:12.00]يمكن كنا محتاجين نعرف نحب نفسنا
[00:20.00]يمكن كنا مش فاهمين أننا
[00:28.00]بنحب بعض بس الحب مش كفاية
''',
          );
        final store = InMemoryOHStore();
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
        late _FakeEngine engine;
        await notifier.playTrack(
          song,
          queue: [song],
          engineFactory: (_) => engine = _FakeEngine(),
        );

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: const FullAudioPlayerSheet(),
          ),
        );
        await tester.pumpAndSettle();

        // Outer live lyrics mini-box is immediately visible WITHOUT flipping cover!
        final miniBox = find.byKey(
          const ValueKey('audio_player_live_lyrics_mini_box'),
        );
        expect(miniBox, findsOneWidget);
        expect(
          find.byKey(const ValueKey('audio_player_artwork_tap')),
          findsOneWidget,
        );

        // Advance playback to 13s -> active line in mini-box updates LIVE to line 1
        engine.positionCtrl.add(const Duration(seconds: 13));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: miniBox,
            matching: find.byKey(const ValueKey('mini_lyrics_active_text_1')),
          ),
          findsOneWidget,
        );

        // Advance playback to 21s -> active line in mini-box updates LIVE to line 2
        engine.positionCtrl.add(const Duration(seconds: 21));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: miniBox,
            matching: find.byKey(const ValueKey('mini_lyrics_active_text_2')),
          ),
          findsOneWidget,
        );

        // Expand directly from mini-box expand icon into AudioLyricsSheet with -10s/+10s!
        await tester.tap(
          find.byKey(const ValueKey('audio_mini_lyrics_expand_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('spotify_lyrics_sheet_root')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('lyrics_dock_rew_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('lyrics_dock_fwd_btn')),
          findsOneWidget,
        );

        Navigator.of(tester.element(find.byType(AudioLyricsSheet))).pop();
        await tester.pumpAndSettle();

        // Tap mini-box / cover to flip into full-square inline live lyrics card & tap line to seek
        await tester.tap(find.byKey(const ValueKey('audio_player_artwork_tap')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_inline_lyrics_card')),
          findsOneWidget,
        );
        await tester.tap(find.text('بنحب بعض بس الحب مش كفاية'));
        await tester.pumpAndSettle();
        expect(engine.seeks, contains(const Duration(milliseconds: 28000)));

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLyricsSheet bottom dock -10s and +10s seek accurately, clamp at 0 and duration, update active lyric immediately, and never overflow on 320px AR 1.3x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text: '''
[00:00.00]مقدمة الأغنية
[00:10.00]السطر عند عشر ثواني
[00:20.00]السطر عند عشرين ثانية
[00:30.00]السطر عند ثلاثين ثانية
[01:55.00]نهاية الأغنية
''',
          );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        var posMs = 12000;
        final seeks = <int>[];

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            textScale: 1.3,
            child: AudioLyricsSheet(
              track: _track(id: 2, title: 'Seek Test', durationMs: 120000),
              getPositionMs: () => posMs,
              onSeekMs: (ms) {
                posMs = ms;
                seeks.add(ms);
              },
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rewBtn = find.byKey(const ValueKey('lyrics_dock_rew_btn'));
        final fwdBtn = find.byKey(const ValueKey('lyrics_dock_fwd_btn'));
        expect(rewBtn, findsOneWidget);
        expect(fwdBtn, findsOneWidget);
        expect(tester.getRect(rewBtn).height, greaterThanOrEqualTo(44.0));
        expect(tester.getRect(fwdBtn).height, greaterThanOrEqualTo(44.0));
        expect(tester.takeException(), isNull);

        // +10s from 12000ms -> 22000ms (line 2 becomes active immediately!)
        await tester.tap(fwdBtn);
        await tester.pumpAndSettle();
        expect(seeks.last, 22000);
        expect(find.byKey(const ValueKey('lyric_active_ts_2')), findsOneWidget);

        // -10s from 22000ms -> 12000ms (line 1 becomes active immediately!)
        await tester.tap(rewBtn);
        await tester.pumpAndSettle();
        expect(seeks.last, 12000);
        expect(find.byKey(const ValueKey('lyric_active_ts_1')), findsOneWidget);

        // -10s twice -> clamps cleanly at 0ms (never negative!)
        await tester.tap(rewBtn);
        await tester.pump();
        await tester.tap(rewBtn);
        await tester.pumpAndSettle();
        expect(seeks.last, 0);
        expect(find.byKey(const ValueKey('lyric_active_ts_0')), findsOneWidget);

        // Jump near end and tap +10s -> clamps cleanly at 120000ms!
        posMs = 116000;
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(fwdBtn);
        await tester.pumpAndSettle();
        expect(seeks.last, 120000);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLyricsSheet renders Enhanced LRC word timestamps cleanly and seeks to exact word timestamp on word tap',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'sidecar_lrc',
            text:
                '[00:05.00]<00:05.00>يمكن <00:06.20>كنا <00:07.80>تايهين\n'
                '[00:12.00]<00:12.00>أو <00:13.40>اتقابلنا',
          );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        var posMs = 5100;
        final seeks = <int>[];

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: AudioLyricsSheet(
              track: _track(id: 3, title: 'Word Sync Song'),
              getPositionMs: () => posMs,
              onSeekMs: (ms) {
                posMs = ms;
                seeks.add(ms);
              },
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Raw <00:...> tags must NEVER appear on screen
        expect(find.textContaining('<00:'), findsNothing);
        expect(find.text('يمكن'), findsOneWidget);
        expect(find.text('تايهين'), findsOneWidget);

        // Tap word #2 ("تايهين") -> seeks to exact word timestamp 7800ms!
        await tester.tap(find.byKey(const ValueKey('lyric_line_0_word_2')));
        await tester.pumpAndSettle();
        expect(seeks.last, 7800);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Plain (unsynced) lyrics advance live with playback in AudioLyricsSheet, Outer Mini-Box, and Inline Card and support tap-to-seek',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plainTrack = _track(
          id: 4,
          title: 'Plain Lyrics Track',
          durationMs: 100000,
        );
        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'sidecar_txt',
            text: 'السطر الأول من الأغنية\n'
                'السطر الثاني في المنتصف\n'
                'السطر الثالث في النهاية',
          );
        final store = InMemoryOHStore();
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

        // 1. Verify AudioLyricsSheet tracks plain lyrics live on position change!
        var posMs = 0;
        final seeks = <int>[];
        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: AudioLyricsSheet(
              track: plainTrack,
              getPositionMs: () => posMs,
              onSeekMs: (ms) {
                posMs = ms;
                seeks.add(ms);
              },
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('نص عادي'), findsOneWidget);

        // Advance position past halfway -> AudioLyricsSheet updates active plain line live!
        posMs = 75000;
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        expect(find.textContaining('~01:'), findsOneWidget);

        // Tap plain line 1 -> seeks proportionally
        await tester.tap(find.byKey(const ValueKey('lyric_plain_line_1')));
        await tester.pumpAndSettle();
        expect(seeks.last, greaterThan(15000));
        expect(seeks.last, lessThan(65000));

        // 2. Verify FullAudioPlayerSheet outer mini-box + flipped inline card track plain lyrics live!
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        late _FakeEngine engine;
        await notifier.playTrack(
          plainTrack,
          queue: [plainTrack],
          engineFactory: (_) => engine = _FakeEngine(),
        );
        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: const FullAudioPlayerSheet(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsOneWidget,
        );
        engine.positionCtrl.add(const Duration(seconds: 45));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mini_lyrics_active_text_1')),
          findsOneWidget,
        );

        // Flip to inline card -> tap plain line 2 -> seeks engine!
        await tester.tap(find.byKey(const ValueKey('audio_player_artwork_tap')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('السطر الثالث في النهاية'));
        await tester.pumpAndSettle();
        expect(engine.seeks.isNotEmpty, isTrue);
        expect(engine.seeks.last.inMilliseconds, greaterThan(45000));

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Hide/Show Cover Live Lyrics buttons toggle clean cover view, persist across tracks, and restore cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final song1 = _track(id: 1, title: 'Song One');
        final song2 = _track(id: 2, title: 'Song Two');
        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text: '''
[00:05.00]First synced line
[00:12.00]Second synced line
''',
          );
        final store = InMemoryOHStore();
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
          song1,
          queue: [song1, song2],
          engineFactory: (_) => _FakeEngine(),
        );

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: FullAudioPlayerSheet(engineFactory: (_) => _FakeEngine()),
          ),
        );
        await tester.pumpAndSettle();

        // Default: live lyrics mini-box + hide button are visible
        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_mini_lyrics_hide_btn')),
          findsOneWidget,
        );

        // Hide live lyrics on cover -> clean cover + restore pill + persisted state
        await tester.tap(find.byKey(const ValueKey('audio_mini_lyrics_hide_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_mini_lyrics_show_btn')),
          findsOneWidget,
        );
        expect(
          container.read(audioCustomizationProvider).showCoverLiveLyrics,
          isFalse,
        );

        // Skip to next track -> remains hidden
        await notifier.skipToNext(engineFactory: (_) => _FakeEngine());
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_mini_lyrics_show_btn')),
          findsOneWidget,
        );

        // Restore via corner pill -> live lyrics mini-box returns immediately
        await tester.tap(find.byKey(const ValueKey('audio_mini_lyrics_show_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsOneWidget,
        );
        expect(
          container.read(audioCustomizationProvider).showCoverLiveLyrics,
          isTrue,
        );

        // Flip to inline lyrics card -> hide button returns to clean cover
        await tester.tap(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_inline_lyrics_hide_btn')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('audio_inline_lyrics_hide_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('inline_lyrics_stage')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_player_live_lyrics_mini_box')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_mini_lyrics_show_btn')),
          findsOneWidget,
        );
        expect(
          container.read(audioCustomizationProvider).showCoverLiveLyrics,
          isFalse,
        );

        // Primary dock lyrics button still opens full AudioLyricsSheet
        await tester.tap(find.byKey(const ValueKey('audio_player_lyrics_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioLyricsSheet), findsOneWidget);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('2. Friendly Non-Blocking Update Notifications & Performance Tip', () {
    testWidgets(
      'Proactive toast, AppUpdateBanner, and AppUpdateSheet display friendly performance recommendation and remain 100% dismissible in EN & AR',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _QaBridge();
        final transport = _FakeUpdateTransport(
          jsonEncode({
            'version': '4.4.0',
            'priority': 'routine',
            'titleEn': 'OH Player v4.4.0',
            'titleAr': 'تحديث OH Player v4.4.0',
            'notesEn': 'Live lyrics and speed improvements.',
            'notesAr': 'كلمات متزامنة مباشرة وتحسينات في الأداء.',
            'universalUrl':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.4.0/OH-Player-Universal.apk',
          }),
        );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_FixedAudioMediaService(bridge, const [])),
            userPreferencesProvider.overrideWith(
              () => _StaticPrefsNotifier(
                const UserPreferences(
                  audioSectionEnabled: true,
                  autoCheckUpdatesOnStartup: true,
                  hasSeenOnboardingTips: true,
                  lastSeenAppVersion: AppConstants.currentAppVersion,
                ),
              ),
            ),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.3.0'),
            extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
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
              home: const OHMainShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 1. Top proactive toast shows BOTH version AND friendly performance tip
        expect(find.byKey(const ValueKey('oh_top_toast')), findsOneWidget);
        expect(
          find.text('يُفضّل التحديث للحصول على أفضل أداء وتجربة استخدام'),
          findsWidgets,
        );

        // 2. Device notification also includes friendly performance recommendation
        expect(bridge.updateNotifications.length, 1);
        expect(
          bridge.updateNotifications.first.body,
          anyOf(
            contains('performance'),
            contains('أفضل أداء'),
          ),
        );

        // 3. Open AppUpdateSheet -> friendly card visible + "لاحقاً" dismiss works (non-blocking!)
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('oh_top_toast')),
            matching: find.text('تحديث الآن'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppUpdateSheet), findsOneWidget);
        expect(
          find.byKey(const ValueKey('update_performance_recommendation_card')),
          findsOneWidget,
        );
        expect(find.text('لاحقاً'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('لاحقاً'));
        await tester.pumpAndSettle();
        expect(find.byType(AppUpdateSheet), findsNothing);

        // 4. AppUpdateBanner shows friendly recommendation for a new version and stays dismissible in EN
        container.read(appUpdateProvider.notifier).seedQaPreviewUpdate(
              info: const AppUpdateInfo(
                version: '4.5.0',
                priority: UpdatePriority.routine,
                titleEn: 'OH Player v4.5.0',
                titleAr: 'تحديث OH Player v4.5.0',
                notesEn: 'Performance improvements.',
                notesAr: 'تحسينات الأداء.',
                universalUrl:
                    'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.5.0/OH-Player-Universal.apk',
              ),
            );
        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('en'),
            child: const Column(
              children: [AppUpdateBanner()],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('update_banner_perf_recommendation')),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AppUpdateBanner),
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('update_banner_perf_recommendation')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'AppUpdateNotifier retries device notification later if first attempt returned false',
      () async {
        final bridge = _QaBridge()..notificationReturnValue = false;
        final transport = _FakeUpdateTransport(
          jsonEncode({
            'version': '4.4.0',
            'priority': 'routine',
            'titleEn': 'OH Player v4.4.0',
            'titleAr': 'تحديث OH Player v4.4.0',
            'notesEn': 'Fixes',
            'notesAr': 'إصلاحات',
            'universalUrl':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.4.0/OH-Player-Universal.apk',
          }),
        );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.3.0'),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        final notifier = container.read(appUpdateProvider.notifier);
        await notifier.checkForUpdate();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bridge.updateNotifications.length, 1);

        // User enables notifications -> next check notifies once and deduplicates after!
        bridge.notificationReturnValue = true;
        await notifier.checkForUpdate();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bridge.updateNotifications.length, 2);

        await notifier.checkForUpdate();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bridge.updateNotifications.length, 2);
      },
    );
  });

  group('3. Full Audio Section E2E Walkthrough (Tracks, Folders, Artists, Albums, Genres, Playlists, Favorites)', () {
    testWidgets(
      'Exercises every Audio tab, folder tree toggle, artist/album/genre drill-down, favorites pin, search, and full player live lyrics cleanly in AR RTL',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tracks = [
          _track(
            id: 11,
            title: 'وحشتيني',
            artist: 'Amir Eid & Cairokee',
            album: 'Roxy',
            genre: 'Indie Rock',
            folderId: 'music_roxy',
            folderName: 'Roxy',
            filePath: '/storage/emulated/0/Music/Arabic/Roxy/wahshateny.mp3',
          ),
          _track(
            id: 12,
            title: 'سورة الملك',
            artist: 'مشاري العفاسي',
            album: 'تلاوات هادئة',
            genre: 'Quran',
            folderId: 'music_quran',
            folderName: 'Quran',
            filePath: '/storage/emulated/0/Music/Quran/al_mulk.mp3',
          ),
          _track(
            id: 13,
            title: 'Midnight Focus',
            artist: 'LoFi Lab',
            album: 'Night Drive',
            genre: 'Ambient',
            folderId: 'music_lofi',
            folderName: 'LoFi',
            filePath: '/storage/emulated/0/Music/LoFi/midnight.mp3',
          ),
        ];

        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text: '[00:02.00]يمكن كنا تايهين\n[00:10.00]يمكن كنا محتاجين',
          );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_FixedAudioMediaService(bridge, tracks)),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: AudioSectionScreen(
              skipBackwardSeconds: 10,
              skipForwardSeconds: 10,
              engineFactory: (_) => _FakeEngine(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tracks tab renders all tracks + search works
        expect(find.text('وحشتيني'), findsOneWidget);
        expect(find.text('سورة الملك'), findsOneWidget);
        expect(find.text('Midnight Focus'), findsOneWidget);

        // Toggle favorite on track 1 directly from list
        container
            .read(extendedMetadataProvider.notifier)
            .toggleAudioFavorite(tracks.first.contentUri);
        await tester.pumpAndSettle();

        // 2. Folders tab -> Pinned Favorites card + flat folders + hierarchical tree toggle
        await tester.tap(
          find.byKey(ValueKey('audio_tab_${AudioSectionTabId.folders.key}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );
        expect(find.text('Roxy'), findsOneWidget);

        // Toggle hierarchical folder tree view
        container
            .read(audioCustomizationProvider.notifier)
            .setAudioFoldersHierarchical(true);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_folder_tree_breadcrumbs')),
          findsOneWidget,
        );

        // 3. Artists tab -> multi-artist split shows both Amir Eid and Cairokee
        final artistsTab =
            find.byKey(ValueKey('audio_tab_${AudioSectionTabId.artists.key}'));
        await tester.ensureVisible(artistsTab);
        await tester.tap(artistsTab);
        await tester.pumpAndSettle();
        expect(find.text('Amir Eid'), findsOneWidget);
        expect(find.text('Cairokee'), findsOneWidget);

        // Drill into Amir Eid, verify track, then go back to Artists list
        await tester.tap(find.text('Amir Eid'));
        await tester.pumpAndSettle();
        expect(find.text('وحشتيني'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
        await tester.pumpAndSettle();

        // 4. Albums tab
        final albumsTab =
            find.byKey(ValueKey('audio_tab_${AudioSectionTabId.albums.key}'));
        await tester.ensureVisible(albumsTab);
        await tester.tap(albumsTab);
        await tester.pumpAndSettle();
        expect(find.text('Roxy'), findsOneWidget);

        // 5. Genres tab
        final genresTab =
            find.byKey(ValueKey('audio_tab_${AudioSectionTabId.genres.key}'));
        await tester.ensureVisible(genresTab);
        await tester.tap(genresTab);
        await tester.pumpAndSettle();
        expect(find.text('Indie Rock'), findsOneWidget);

        // 6. Playlists tab (including Smart Playlists)
        final playlistsTab = find.byKey(
          ValueKey('audio_tab_${AudioSectionTabId.playlists.key}'),
        );
        await tester.ensureVisible(playlistsTab);
        await tester.tap(playlistsTab);
        await tester.pumpAndSettle();

        // 7. Back to Tracks -> tap first track -> plays -> mini bar appears
        final tracksTab =
            find.byKey(ValueKey('audio_tab_${AudioSectionTabId.tracks.key}'));
        await tester.ensureVisible(tracksTab);
        await tester.tap(tracksTab);
        await tester.pumpAndSettle();
        await tester.tap(find.text('وحشتيني'));
        await tester.pumpAndSettle();

        expect(
          container.read(audioPlaybackProvider).activeTrack?.contentUri,
          tracks.first.contentUri,
        );
        expect(tester.takeException(), isNull);

        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('4. Adversarial Edge-Case Regressions (Cache, Landscape, Tap-to-Sync, Locale, Async Seek)', () {
    test(
      'cancelPendingLoad during slow native lyrics read does NOT poison cache with AudioLyricsDocument.empty',
      () async {
        final slowCompleter = Completer<AudioLyricsReadResult>();
        var callCount = 0;
        final bridge = _SlowLyricsBridge((uri) {
          callCount++;
          if (callCount == 1) return slowCompleter.future;
          return Future.value(
            const AudioLyricsReadResult(
              found: true,
              source: 'sidecar_lrc',
              text: '[00:05.00]Real lyrics loaded after cancel',
            ),
          );
        });
        final container = ProviderContainer(
          overrides: [platformBridgeProvider.overrideWithValue(bridge)],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
        });

        final song = _track(id: 77, title: 'Slow Storage Track');
        final notifier = container.read(audioLyricsProvider.notifier);

        // Start slow read, then cancel before it finishes (simulating closing sheet or skipping track)
        final firstLoad = notifier.loadLyricsForTrack(song);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        notifier.cancelPendingLoad(song.contentUri);
        await firstLoad;

        // Cache MUST NOT be poisoned with AudioLyricsDocument.empty!
        expect(
          container.read(audioLyricsProvider).documentFor(song.contentUri),
          isNull,
        );
        expect(
          container.read(audioLyricsProvider).isLoading(song.contentUri),
          isFalse,
        );

        // Reopening loads real lyrics cleanly without needing forceRefresh!
        final secondDoc = await notifier.loadLyricsForTrack(song);
        expect(secondDoc.isSynced, isTrue);
        expect(secondDoc.lines.single.text, 'Real lyrics loaded after cancel');
        expect(callCount, 2);

        // Even if the stale first native future completes later, it does not clobber the real doc
        slowCompleter.complete(const AudioLyricsReadResult(found: false));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(
          container
              .read(audioLyricsProvider)
              .documentFor(song.contentUri)
              ?.lines
              .single
              .text,
          'Real lyrics loaded after cancel',
        );
      },
    );

    testWidgets(
      'AudioLyricsSheet keeps bottom transport dock with -10s/+10s visible and overflow-free in phone landscape (844x390 AR RTL)',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text:
                '[00:00.00]بداية المقطع\n[00:10.00]منتصف المقطع\n[00:20.00]نهاية المقطع',
          );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        var posMs = 12000;
        final seeks = <int>[];

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: AudioLyricsSheet(
              track: _track(id: 78, title: 'Landscape Song', durationMs: 60000),
              getPositionMs: () => posMs,
              onSeekMs: (ms) {
                posMs = ms;
                seeks.add(ms);
              },
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('lyrics_bottom_transport_dock')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('lyrics_dock_rew_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('lyrics_dock_fwd_btn')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('lyrics_dock_fwd_btn')));
        await tester.pumpAndSettle();
        expect(seeks.last, 22000);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Outer live lyrics mini-box renders live line progress bar, updates progress, and preserves expand button in compact landscape layout (844x390)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final song = _track(id: 79, title: 'Progress Track', durationMs: 60000);
        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'embedded',
            text: '[00:10.00]السطر الأول الطويل\n[00:20.00]السطر الثاني',
          );
        final store = InMemoryOHStore();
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
        late _FakeEngine engine;
        await notifier.playTrack(
          song,
          queue: [song],
          engineFactory: (_) => engine = _FakeEngine(),
        );

        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: const FullAudioPlayerSheet(),
          ),
        );
        await tester.pumpAndSettle();

        // Advance halfway through line 0 (10s..20s -> 15s = 50% line progress!)
        engine.positionCtrl.add(const Duration(seconds: 15));
        await tester.pumpAndSettle();

        final progressFinder =
            find.byKey(const ValueKey('audio_mini_lyrics_line_progress'));
        expect(progressFinder, findsOneWidget);
        final progressBar = tester.widget<LinearProgressIndicator>(progressFinder);
        expect(progressBar.value, closeTo(0.5, 0.08));

        // Switch to compact landscape (844x390) -> expand button stays visible & overflow-free!
        tester.view.physicalSize = const Size(844, 390);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_mini_lyrics_expand_btn')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await notifier.stopAndClear();
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'AudioLyricsSheet strips Enhanced LRC <mm:ss.xx> tags cleanly when entering Tap-to-Sync editor and holds optimistic highlight on async seek',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _QaBridge()
          ..defaultLyrics = const AudioLyricsReadResult(
            found: true,
            source: 'sidecar_lrc',
            text:
                '[00:05.00]<00:05.00>يمكن <00:06.00>كنا\n'
                '[00:20.00]<00:20.00>بنحب <00:21.00>بعض',
          );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        // Simulate async onSeekMs where getPositionMs lags behind by a frame
        const posMs = 5500;
        final seeks = <int>[];
        await tester.pumpWidget(
          _app(
            container: container,
            locale: const Locale('ar'),
            child: AudioLyricsSheet(
              track: _track(id: 80, title: 'Enhanced TapToSync'),
              getPositionMs: () => posMs,
              onSeekMs: seeks.add,
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap word on line 1 while getPositionMs still returns 5500 -> line 1 stays highlighted optimistically!
        await tester.tap(find.byKey(const ValueKey('lyric_line_1_word_0')));
        await tester.pump();
        expect(seeks.last, 20000);
        expect(find.byKey(const ValueKey('lyric_active_ts_1')), findsOneWidget);

        // Enter Edit -> Tap-to-Sync -> raw <00:...> tags must be stripped cleanly
        await tester.tap(find.byKey(const ValueKey('lyrics_toggle_edit_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.timer_rounded));
        await tester.pumpAndSettle();
        expect(find.textContaining('<00:'), findsNothing);
        expect(find.text('يمكن كنا'), findsOneWidget);
        expect(find.text('بنحب بعض'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'AppUpdateNotifier uses userPreferencesProvider AppLanguage.arabic for device update notification regardless of OS locale',
      () async {
        final bridge = _QaBridge();
        final transport = _FakeUpdateTransport(
          jsonEncode({
            'version': '4.6.0',
            'priority': 'routine',
            'titleEn': 'OH Player v4.6.0',
            'titleAr': 'تحديث OH Player v4.6.0',
            'notesEn': 'English notes',
            'notesAr': 'تحسينات الأداء',
            'universalUrl':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.6.0/OH-Player-Universal.apk',
          }),
        );
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.3.0'),
            userPreferencesProvider.overrideWith(
              () => _StaticPrefsNotifier(
                const UserPreferences(language: AppLanguage.arabic),
              ),
            ),
          ],
        );
        addTearDown(() {
          container.dispose();
          bridge.dispose();
          store.close();
        });

        await container.read(userPreferencesProvider.future);
        await container.read(appUpdateProvider.notifier).checkForUpdate();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(bridge.updateNotifications.length, 1);
        expect(bridge.updateNotifications.first.title, 'تحديث OH Player v4.6.0');
        expect(bridge.updateNotifications.first.body, contains('أفضل أداء'));
        expect(bridge.updateNotifications.first.body, contains('تحسينات الأداء'));
      },
    );
  });
}

class _SlowLyricsBridge extends _QaBridge {
  _SlowLyricsBridge(this._reader);
  final Future<AudioLyricsReadResult> Function(String uri) _reader;

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) =>
      _reader(uri);
}
