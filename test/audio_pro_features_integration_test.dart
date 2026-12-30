import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/audio_artwork_cache.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'helpers/test_media_fixtures.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/stats/audio_stats_store.dart';
import 'package:oh_player/data/store/audio_customization_store.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';
import 'package:oh_player/ui/audio/audio_cover_viewer_screen.dart';
import 'package:oh_player/ui/audio/audio_cutter_sheet.dart';
import 'package:oh_player/ui/audio/audio_favorite_categories_sheet.dart';
import 'package:oh_player/ui/audio/audio_folder_tree_view.dart';
import 'package:oh_player/ui/audio/audio_lyrics_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/audio/audio_tabs_customize_sheet.dart';
import 'package:oh_player/ui/audio/audio_tag_editor_sheet.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal valid 1x1 PNG bytes for artwork cache & viewer verification.
final Uint8List _sample1x1Png = Uint8List.fromList(const <int>[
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

/// Valid 24x24 PNG bytes distinct from `_sample1x1Png` so custom cover
/// priority can be distinguished from embedded bytes deterministically.
final Uint8List _sample24x24Png = Uint8List.fromList(
  img.encodePng(img.Image(width: 24, height: 24)),
);

class _ControllableEngine implements PlayerEngineAdapter {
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
  bool disposed = false;
  String? openedUri;
  Duration? lastStartPos;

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
    openedUri = uri;
    lastStartPos = startPosition;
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

class _FakeProBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> eventCtrl =
      StreamController<Map<String, dynamic>>.broadcast();

  int artworkFetchCount = 0;
  Uint8List? artworkToReturn = _sample1x1Png;
  bool throwOnArtwork = false;
  AudioShortcutLaunch? initialShortcut;

  final List<Map<String, dynamic>> notificationActionCalls = [];
  final List<Map<String, dynamic>> widgetUpdateCalls = [];
  final List<Map<String, dynamic>> writeTagCalls = [];
  final List<Map<String, dynamic>> pinShortcutCalls = [];
  final List<Map<String, dynamic>> renameFolderCalls = [];
  final List<Map<String, dynamic>> cutCalls = [];

  AudioLyricsReadResult lyricsReadResult = AudioLyricsReadResult(
    found: true,
    text: TestMediaFixtures.sampleSyncedLrc('qa://audio/surah_al_mulk.mp3'),
    source: 'embedded',
  );

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) async {
    artworkFetchCount++;
    if (throwOnArtwork) {
      throw StateError('Simulated artwork decode error');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return artworkToReturn;
  }

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) async {
    return lyricsReadResult;
  }

  @override
  Future<AudioTagWriteResult> writeAudioTags({
    required String uri,
    String filePath = '',
    String? title,
    String? artist,
    String? album,
    String? albumArtist,
    String? genre,
    int? year,
    int? trackNumber,
    String? comment,
    String? coverPath,
    bool clearCover = false,
  }) async {
    writeTagCalls.add({
      'uri': uri,
      'clearCover': clearCover,
      'title': title,
      'artist': artist,
      'album': album,
      'genre': genre,
      'year': year,
    });
    return const AudioTagWriteResult(
      success: true,
      writtenToFile: false,
      updatedMediaStore: false,
    );
  }

  @override
  Future<AudioWaveformResult> extractAudioWaveform(
    String uri, {
    int sampleCount = 72,
  }) async {
    return AudioWaveformResult.fallback(
      uri,
      sampleCount: sampleCount,
      durationMs: 120000,
    );
  }

  @override
  Future<AudioCutResult> cutAudioFile({
    required String uri,
    required int startMs,
    required int endMs,
    required String outputName,
    String format = 'm4a',
    int fadeInMs = 0,
    int fadeOutMs = 0,
  }) async {
    cutCalls.add({
      'uri': uri,
      'startMs': startMs,
      'endMs': endMs,
      'outputName': outputName,
      'format': format,
    });
    return AudioCutResult(
      success: true,
      outputUri: 'content://audio/cuts/$outputName.$format',
      outputPath: '/storage/emulated/0/Music/OHPlayer Cuts/$outputName.$format',
      sizeBytes: 64000,
      durationMs: endMs - startMs,
    );
  }

  @override
  Future<bool> updateAudioNotificationActions({
    required bool isFavorite,
    required bool shuffleEnabled,
    required String repeatMode,
    required bool showFavorite,
    required bool showShuffle,
    required bool showRepeat,
  }) async {
    notificationActionCalls.add({
      'isFavorite': isFavorite,
      'shuffleEnabled': shuffleEnabled,
      'repeatMode': repeatMode,
      'showFavorite': showFavorite,
      'showShuffle': showShuffle,
      'showRepeat': showRepeat,
    });
    return true;
  }

  @override
  Future<bool> updateAudioWidget({
    required String uri,
    required String title,
    required String artist,
    required String album,
    required bool isPlaying,
    required bool isFavorite,
    required bool shuffleEnabled,
    required String repeatMode,
    required int positionMs,
    required int durationMs,
    String? customCoverPath,
  }) async {
    widgetUpdateCalls.add({
      'uri': uri,
      'title': title,
      'customCoverPath': customCoverPath,
      'isPlaying': isPlaying,
      'isFavorite': isFavorite,
      'shuffleEnabled': shuffleEnabled,
      'repeatMode': repeatMode,
    });
    return true;
  }

  @override
  Future<AudioShortcutResult> pinAudioShortcut({
    required String shortcutId,
    required String label,
    required String targetType,
    required String targetId,
  }) async {
    pinShortcutCalls.add({
      'shortcutId': shortcutId,
      'label': label,
      'targetType': targetType,
      'targetId': targetId,
    });
    return const AudioShortcutResult(supported: true, requested: true);
  }

  @override
  Future<AudioFolderRenameResult> renameAudioFolder({
    required String folderPath,
    required String newName,
  }) async {
    renameFolderCalls.add({
      'folderPath': folderPath,
      'newName': newName,
    });
    return const AudioFolderRenameResult(
      success: false,
      renamedOnDisk: false,
      error: 'alias_only',
    );
  }

  @override
  Future<AudioShortcutLaunch?> getInitialShortcutLaunch() async =>
      initialShortcut;

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async =>
      true;

  @override
  Future<bool> clearContinueWatchingWidget() async => true;
}

class _FakeProMediaService extends MediaSourceService {
  _FakeProMediaService(super.bridge, {List<AudioItem>? tracks})
      : tracks = tracks ?? TestMediaFixtures.sampleAudio();

  List<AudioItem> tracks;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<bool> requestAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => tracks;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [];
}

Future<ProviderContainer> _pumpAudioSection(
  WidgetTester tester, {
  required InMemoryOHStore store,
  required _FakeProBridge bridge,
  required _FakeProMediaService mediaService,
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(mediaService),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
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
        home: Scaffold(
          body: AudioSectionScreen(
            skipBackwardSeconds: 10,
            skipForwardSeconds: 10,
            engineFactory: (_) => QaPreviewPlayerEngineAdapter(
              initialDuration: const Duration(minutes: 3),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. AudioArtworkCache deadlock fix', () {
    test('getArtwork completes without self-await deadlock, deduplicates concurrent calls, and handles errors', () async {
      final bridge = _FakeProBridge();
      addTearDown(bridge.eventCtrl.close);
      final cache = AudioArtworkCache(bridge: bridge);

      // Concurrent calls for the same key must complete promptly and hit bridge only once.
      final results = await Future.wait([
        cache.getArtwork('qa://audio/1.mp3', albumId: 101),
        cache.getArtwork('qa://audio/1.mp3', albumId: 101),
        cache.getArtwork('qa://audio/1.mp3', albumId: 101),
      ]).timeout(const Duration(seconds: 2));

      expect(results[0], equals(_sample1x1Png));
      expect(results[1], equals(_sample1x1Png));
      expect(results[2], equals(_sample1x1Png));
      expect(bridge.artworkFetchCount, 1);
      expect(cache.contains('qa://audio/1.mp3', albumId: 101), isTrue);

      // Subsequent lookup serves from cache without calling bridge again.
      final cached = await cache
          .getArtwork('qa://audio/1.mp3', albumId: 101)
          .timeout(const Duration(seconds: 1));
      expect(cached, equals(_sample1x1Png));
      expect(bridge.artworkFetchCount, 1);

      // Error path must also complete cleanly as null without hanging.
      bridge.throwOnArtwork = true;
      final errResult = await cache
          .getArtwork('qa://audio/broken.mp3', albumId: 999)
          .timeout(const Duration(seconds: 2));
      expect(errResult, isNull);
      expect(cache.contains('qa://audio/broken.mp3', albumId: 999), isTrue);
    });
  });

  group('2. Customizable Tabs & AudioTabsCustomizeSheet live wiring', () {
    testWidgets(
      'AudioSectionScreen renders all 7 customizable tabs, hides & reorders tabs live, and reconciles hidden active tab',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = await _pumpAudioSection(
          tester,
          store: store,
          bridge: bridge,
          mediaService: mediaService,
        );

        // All 7 default tabs rendered cleanly
        for (final tab in AudioCustomizationState.defaultTabOrder) {
          expect(
            find.byKey(ValueKey('audio_tab_${tab.key}')),
            findsOneWidget,
          );
        }

        // Switch active tab to Genres (scroll horizontal single-row tab bar into view)
        final genresTabInitial = find.byKey(const ValueKey('audio_tab_genres'));
        await tester.ensureVisible(genresTabInitial);
        await tester.pumpAndSettle();
        await tester.tap(genresTabInitial);
        await tester.pumpAndSettle();

        // Open AudioTabsCustomizeSheet from AppBar customize icon
        await tester.tap(find.byKey(const ValueKey('audio_customize_tabs_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioTabsCustomizeSheet), findsOneWidget);

        // Hide Genres tab via switch inside AudioTabsCustomizeSheet
        final genresSwitch = find.byKey(const ValueKey('audio_tab_switch_genres'));
        await tester.ensureVisible(genresSwitch);
        await tester.tap(genresSwitch);
        await tester.pumpAndSettle();

        // Reorder Artists ahead of Tracks
        container.read(audioCustomizationProvider.notifier).reorderTab(2, 0);
        await tester.pumpAndSettle();

        // Close sheet
        Navigator.of(
          tester.element(find.byType(AudioTabsCustomizeSheet)),
        ).pop();
        await tester.pumpAndSettle();

        // Genres tab is hidden live & Artists appears before Tracks
        expect(find.byKey(const ValueKey('audio_tab_genres')), findsNothing);
        final artistsPos = tester.getTopLeft(
          find.byKey(const ValueKey('audio_tab_artists')),
        );
        final tracksPos = tester.getTopLeft(
          find.byKey(const ValueKey('audio_tab_tracks')),
        );
        expect(artistsPos.dx, lessThan(tracksPos.dx));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('3. Artists (multi-artist split), Albums & Genres tabs', () {
    testWidgets(
      'Artists tab splits Mishary Rashid & Maher Al-Muaiqly; Albums & Genres render and drill down cleanly',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        await _pumpAudioSection(
          tester,
          store: store,
          bridge: bridge,
          mediaService: mediaService,
        );

        // 1. Artists tab -> multi-artist split
        final artistsTab = find.byKey(const ValueKey('audio_tab_artists'));
        await tester.ensureVisible(artistsTab);
        await tester.pumpAndSettle();
        await tester.tap(artistsTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_artist_card_Mishary Rashid')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_artist_card_Maher Al-Muaiqly')),
          findsOneWidget,
        );

        // Drill down into Mishary Rashid
        await tester.tap(
          find.byKey(const ValueKey('audio_artist_card_Mishary Rashid')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Surah Al-Mulk'), findsOneWidget);
        expect(find.text('Surah Ar-Rahman'), findsOneWidget);

        // Go back
        await tester.tap(find.byKey(const ValueKey('audio_tag_detail_back_btn')));
        await tester.pumpAndSettle();

        // 2. Albums tab -> drill down
        final albumsTab = find.byKey(const ValueKey('audio_tab_albums'));
        await tester.ensureVisible(albumsTab);
        await tester.pumpAndSettle();
        await tester.tap(albumsTab);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_album_card_Selected Recitations')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('audio_album_card_Selected Recitations')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Surah Al-Mulk'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('audio_tag_detail_back_btn')));
        await tester.pumpAndSettle();

        // 3. Genres tab -> drill down
        final genresTab = find.byKey(const ValueKey('audio_tab_genres'));
        await tester.ensureVisible(genresTab);
        await tester.pumpAndSettle();
        await tester.tap(genresTab);
        await tester.pumpAndSettle();
        final quranGenre = find.byKey(const ValueKey('audio_genre_card_Quran'));
        await tester.ensureVisible(quranGenre);
        expect(quranGenre, findsOneWidget);
        await tester.tap(quranGenre);
        await tester.pumpAndSettle();
        expect(find.text('Surah Al-Mulk'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('4. Playlists tab Auto Smart Playlists + Save & Pin Shortcut', () {
    testWidgets(
      'Playlists tab renders all 4 Auto Smart Playlists, drills down, saves as regular Drift playlist, and pins shortcut',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = await _pumpAudioSection(
          tester,
          store: store,
          bridge: bridge,
          mediaService: mediaService,
        );

        // Seed play stats so Most Played & Recently Played are populated
        final sample = mediaService.tracks.first;
        container.read(audioListeningStatsProvider.notifier).recordTrackPlayStart(
              track: sample,
              folderId: sample.folderId,
              folderName: sample.folderName,
            );
        await tester.pumpAndSettle();

        final playlistsTab = find.byKey(const ValueKey('audio_tab_playlists'));
        await tester.ensureVisible(playlistsTab);
        await tester.pumpAndSettle();
        await tester.tap(playlistsTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_smart_playlist_card_most_played')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_smart_playlist_card_recently_played')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_smart_playlist_card_recently_added')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_smart_playlist_card_never_played')),
          findsOneWidget,
        );

        // Drill down into Recently Added
        await tester.tap(
          find.byKey(const ValueKey('audio_smart_playlist_card_recently_added')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Midnight Jazz Podcast'), findsOneWidget);

        // Save as regular playlist -> persisted in Drift
        await tester.tap(
          find.byKey(const ValueKey('audio_smart_save_playlist_btn')),
        );
        await tester.pumpAndSettle();
        final playlists = await store.getPlaylistsByMediaType('audio');
        expect(playlists.length, 1);
        expect(playlists.first.name, 'Recently Added');

        // Pin shortcut
        await tester.tap(
          find.byKey(const ValueKey('audio_smart_pin_shortcut_btn')),
        );
        await tester.pumpAndSettle();
        expect(bridge.pinShortcutCalls.length, 1);
        expect(bridge.pinShortcutCalls.first['targetType'], 'smart_playlist');
        expect(bridge.pinShortcutCalls.first['targetId'], 'recently_added');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('5. Folders tab Flat vs Hierarchical Tree View + Pinned Favorites', () {
    testWidgets(
      'Folders tab toggles between Flat and Hierarchical Tree View while keeping Pinned Favorites card',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        await _pumpAudioSection(
          tester,
          store: store,
          bridge: bridge,
          mediaService: mediaService,
        );

        await tester.tap(find.byKey(const ValueKey('audio_tab_folders')));
        await tester.pumpAndSettle();

        // Starts in Flat mode with Pinned Favorites card
        expect(find.byType(AudioFolderTreeView), findsNothing);
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );
        expect(find.text('Mishary'), findsOneWidget);

        // Switch to Hierarchical Tree View
        await tester.tap(find.byKey(const ValueKey('audio_folders_tree_toggle')));
        await tester.pumpAndSettle();

        expect(find.byType(AudioFolderTreeView), findsOneWidget);
        expect(
          find.byKey(const ValueKey('audio_folder_tree_breadcrumbs')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );

        // Drill into Music -> Quran -> Mishary
        await tester.tap(find.byKey(const ValueKey('audio_folder_tree_node_Music')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran/Mishary')),
          findsOneWidget,
        );

        // Switch back to Flat Folders
        await tester.tap(find.byKey(const ValueKey('audio_folders_flat_toggle')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioFolderTreeView), findsNothing);
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('6. Multi-select Invert Select & Batch Edit Tags live update', () {
    testWidgets(
      'Invert Select flips selection accurately and Batch Edit Tags updates metadata live across views',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final fourTracks = TestMediaFixtures.sampleAudio().take(4).toList();
        final mediaService = _FakeProMediaService(bridge, tracks: fourTracks);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = await _pumpAudioSection(
          tester,
          store: store,
          bridge: bridge,
          mediaService: mediaService,
        );

        // Long-press first track -> 1 selected
        await tester.longPress(find.text('Midnight Jazz Podcast'));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);

        // Tap Invert Selection -> flips to 3 selected (4 - 1)
        await tester.tap(find.byKey(const ValueKey('audio_selection_invert_btn')));
        await tester.pumpAndSettle();
        expect(find.text('3 selected'), findsOneWidget);

        // Tap Batch Edit Tags -> opens AudioTagEditorSheet in Batch mode
        await tester.tap(
          find.byKey(const ValueKey('audio_selection_edit_tags_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AudioTagEditorSheet), findsOneWidget);
        expect(find.text('Edit Tags (3 tracks)'), findsOneWidget);

        // Update Genre to 'Focus' for all 3 selected tracks
        await tester.enterText(
          find.byKey(const ValueKey('tag_field_genre')),
          'Focus',
        );
        await tester.tap(find.byKey(const ValueKey('tag_editor_save_btn')));
        await tester.pumpAndSettle();

        // Store reflects tag overrides on tracks 2, 3, 4 ONLY (track 1 untouched)
        final customState = container.read(audioCustomizationProvider);
        expect(customState.tagOverrideFor(fourTracks[0].contentUri), isNull);
        expect(
          customState.tagOverrideFor(fourTracks[1].contentUri)?.genre,
          'Focus',
        );
        expect(
          customState.tagOverrideFor(fourTracks[2].contentUri)?.genre,
          'Focus',
        );
        expect(
          customState.tagOverrideFor(fourTracks[3].contentUri)?.genre,
          'Focus',
        );

        // Genres tab immediately displays the newly edited 'Focus' genre live!
        final genresTabAfterEdit =
            find.byKey(const ValueKey('audio_tab_genres'));
        await tester.ensureVisible(genresTabAfterEdit);
        await tester.pumpAndSettle();
        await tester.tap(genresTabAfterEdit);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_genre_card_Focus')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('7. FullAudioPlayerSheet Lyrics + Line-Based A-B Repeat & Pro Actions', () {
    testWidgets(
      'FullAudioPlayerSheet opens AudioLyricsSheet, triggers Line-Based A-B Repeat, updates abRepeat, and opens Cover/Tags/Cutter',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final track = TestMediaFixtures.sampleAudio()[3]; // Surah Al-Mulk
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          track,
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(milliseconds: 492000),
          ),
          queue: [track],
        );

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
              home: const Scaffold(body: FullAudioPlayerSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Lyrics sheet from player's Lyrics button
        final lyricsBtn = find.byKey(const ValueKey('audio_player_lyrics_btn'));
        await tester.ensureVisible(lyricsBtn);
        await tester.tap(lyricsBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AudioLyricsSheet), findsOneWidget);

        // 2. Trigger Line-Based A-B Repeat (lines 1..2 -> 5800ms..24100ms)
        await tester.tap(find.byKey(const ValueKey('lyrics_ab_toggle_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lyric_line_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lyric_line_2')));
        await tester.pumpAndSettle();

        final ab = container.read(audioPlaybackProvider).abRepeat;
        expect(ab.isActive, isTrue);
        expect(ab.pointAMs, 5800);
        expect(ab.pointBMs, 24100);

        // Clear A-B via Lyrics sheet
        await tester.tap(find.byKey(const ValueKey('lyrics_ab_clear_btn')));
        await tester.pumpAndSettle();
        expect(container.read(audioPlaybackProvider).abRepeat.isActive, isFalse);

        // Close Lyrics sheet
        Navigator.of(tester.element(find.byType(AudioLyricsSheet))).pop();
        await tester.pumpAndSettle();

        // 3. Tapping Album Art swaps in inline Spotify-style Live Lyrics card;
        // long-pressing Album Art opens AudioCoverViewerScreen.
        final artTap = find.byKey(const ValueKey('audio_player_artwork_tap'));
        await tester.ensureVisible(artTap);
        await tester.tap(artTap);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_player_inline_lyrics_card')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('audio_inline_lyrics_back_cover_btn')),
        );
        await tester.pumpAndSettle();
        await tester.longPress(
          find.byKey(const ValueKey('audio_player_artwork_tap')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AudioCoverViewerScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(AudioCoverViewerScreen))).pop();
        await tester.pumpAndSettle();

        // 4. Edit Tags button updates activeTrack live
        final tagsBtn = find.byKey(const ValueKey('audio_player_tags_btn'));
        await tester.ensureVisible(tagsBtn);
        await tester.tap(tagsBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AudioTagEditorSheet), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('tag_field_title')),
          'Surah Al-Mulk (HQ)',
        );
        await tester.tap(find.byKey(const ValueKey('tag_editor_save_btn')));
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeTrack?.title,
          'Surah Al-Mulk (HQ)',
        );

        // 5. Cut Audio button opens AudioCutterSheet
        final cutBtn = find.byKey(const ValueKey('audio_player_cut_btn'));
        await tester.ensureVisible(cutBtn);
        await tester.tap(cutBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AudioCutterSheet), findsOneWidget);
        Navigator.of(tester.element(find.byType(AudioCutterSheet))).pop();
        await tester.pumpAndSettle();

        await notifier.stopAndClear();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('8. Playback rich media commands, notification/widget sync & OHMainShell shortcuts', () {
    test('media commands toggleFavorite/toggleShuffle/cycleRepeat update state & sync notification/widget', () async {
      final store = InMemoryOHStore();
      final bridge = _FakeProBridge();
      addTearDown(store.close);
      addTearDown(bridge.eventCtrl.close);

      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
        ],
      );
      addTearDown(container.dispose);

      final track = TestMediaFixtures.sampleAudio().first;
      final notifier = container.read(audioPlaybackProvider.notifier);
      await notifier.playTrack(
        track,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(
          initialDuration: const Duration(minutes: 3),
        ),
        queue: TestMediaFixtures.sampleAudio().take(2).toList(),
      );

      bridge.notificationActionCalls.clear();
      bridge.widgetUpdateCalls.clear();

      // toggleFavorite media command
      bridge.eventCtrl.add({'type': 'media_command', 'command': 'toggleFavorite'});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
        container.read(extendedMetadataProvider).audioFor(track.contentUri).isFavorite,
        isTrue,
      );
      expect(bridge.notificationActionCalls.last['isFavorite'], isTrue);
      expect(bridge.widgetUpdateCalls.last['isFavorite'], isTrue);

      // toggleShuffle media command
      bridge.eventCtrl.add({'type': 'media_command', 'command': 'toggleShuffle'});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(container.read(audioPlaybackProvider).shuffleEnabled, isTrue);
      expect(bridge.notificationActionCalls.last['shuffleEnabled'], isTrue);

      // cycleRepeat media command
      bridge.eventCtrl.add({'type': 'media_command', 'command': 'cycleRepeat'});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
        container.read(audioPlaybackProvider).repeatMode,
        AudioRepeatMode.all,
      );
      expect(bridge.notificationActionCalls.last['repeatMode'], 'all');

      await notifier.stopAndClear();
    });

    testWidgets(
      'OHMainShell handles shortcutLaunchEvents and routes directly into AudioSectionScreen Smart Playlist',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        // Mark onboarding tips seen so dialog does not block shortcut routing
        SharedPreferences.setMockInitialValues({
          'hasSeenOnboardingTips': true,
          'lastSeenAppVersion': AppConstants.currentAppVersion,
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider.overrideWithValue(mediaService),
            ],
            child: MaterialApp(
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

        // Emit warm shortcut launch for Recently Added smart playlist
        bridge.eventCtrl.add({
          'type': 'shortcut_launch',
          'targetType': 'smart_playlist',
          'targetId': 'recently_added',
          'label': 'Recently Added',
        });
        await tester.pumpAndSettle();

        // OHMainShell switched to AudioSectionScreen and opened Recently Added detail view
        expect(find.byType(AudioSectionScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('audio_smart_detail_back_btn')),
          findsOneWidget,
        );
        expect(find.text('Midnight Jazz Podcast'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('9. Phase 2 — Hardware Back inside Audio drill-downs hosted in OHMainShell', () {
    testWidgets(
      'system back pops Artist, Smart Playlist, Flat Folder, Nested Tree Folder (1 level at a time), and Multi-Select without leaving Audio tab',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        SharedPreferences.setMockInitialValues({
          'hasSeenOnboardingTips': true,
          'lastSeenAppVersion': AppConstants.currentAppVersion,
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider.overrideWithValue(mediaService),
            ],
            child: MaterialApp(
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

        // Switch to Audio tab via bottom navigation dock
        await tester.tap(find.text('Audio'));
        await tester.pumpAndSettle();
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // 1. Multi-select -> Hardware Back exits selection mode, stays in Audio
        await tester.longPress(find.text('Midnight Jazz Podcast'));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsNothing);
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // 2. Artist drill-down -> Hardware Back returns to Artists grid, stays in Audio
        final shellArtistsTab = find.byKey(const ValueKey('audio_tab_artists'));
        await tester.ensureVisible(shellArtistsTab);
        await tester.pumpAndSettle();
        await tester.tap(shellArtistsTab);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_artist_card_Mishary Rashid')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_tag_detail_back_btn')),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_tag_detail_back_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_artist_card_Mishary Rashid')),
          findsOneWidget,
        );
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // 3. Smart Playlist drill-down -> Hardware Back returns to Playlists tab
        final playlistsTab = find.byKey(const ValueKey('audio_tab_playlists'));
        await tester.ensureVisible(playlistsTab);
        await tester.pumpAndSettle();
        await tester.tap(playlistsTab);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_smart_playlist_card_recently_added')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_smart_detail_back_btn')),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_smart_detail_back_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('audio_smart_playlist_card_recently_added')),
          findsOneWidget,
        );
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // 4. Flat Folder drill-down -> Hardware Back returns to Folders list
        final shellFoldersTab = find.byKey(const ValueKey('audio_tab_folders'));
        await tester.ensureVisible(shellFoldersTab);
        await tester.pumpAndSettle();
        await tester.tap(shellFoldersTab);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mishary'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_detail_back_btn')),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_detail_back_btn')),
          findsNothing,
        );
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // 5. Nested Tree Folder -> Hardware Back pops ONE segment at a time (no double-pop!)
        await tester.tap(find.byKey(const ValueKey('audio_folders_tree_toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('audio_folder_tree_node_Music')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran/Mishary')),
          findsOneWidget,
        );

        // First Back pops Quran -> Music (Mishary disappears, Quran visible again)
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran')),
          findsOneWidget,
        );
        expect(find.byType(AudioSectionScreen), findsOneWidget);

        // Second Back pops Music -> root (Music node visible again)
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_folder_tree_node_Music')),
          findsOneWidget,
        );
        expect(find.byType(AudioSectionScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('10. Phase 2 — Auto-stopping Cutter preview isolation', () {
    test(
      'startPreviewSegment pauses main playback, auto-stops at endMs, preserves queue & abRepeat, and does not resume main playback',
      () async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        final createdEngines = <_ControllableEngine>[];
        PlayerEngineAdapter factory(DecoderMode _) {
          final e = _ControllableEngine();
          createdEngines.add(e);
          return e;
        }

        final tracks = TestMediaFixtures.sampleAudio().take(2).toList();
        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;

        await notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: factory,
        );
        notifier.setAbRepeatRange(10000, 20000);
        expect(container.read(audioPlaybackProvider).isPlaying, isTrue);
        expect(container.read(audioPlaybackProvider).abRepeat.pointAMs, 10000);
        expect(container.read(audioPlaybackProvider).abRepeat.pointBMs, 20000);

        var previewEndedCount = 0;
        await notifier.startPreviewSegment(
          tracks[1],
          2000,
          5000,
          engineFactory: factory,
          onPreviewEnded: () => previewEndedCount++,
        );

        expect(notifier.isPreviewSegmentActive, isTrue);
        expect(createdEngines.length, 2);
        final previewEngine = createdEngines[1];
        expect(previewEngine.openedUri, tracks[1].contentUri);
        expect(previewEngine.lastStartPos, const Duration(milliseconds: 2000));

        // Main playback paused, queue & user A-B Repeat untouched
        final midState = container.read(audioPlaybackProvider);
        expect(midState.isPlaying, isFalse);
        expect(midState.activeTrack?.contentUri, tracks[0].contentUri);
        expect(midState.queue.length, 2);
        expect(midState.abRepeat.pointAMs, 10000);
        expect(midState.abRepeat.pointBMs, 20000);

        // Reaching endMs auto-stops preview cleanly
        previewEngine.positionCtrl.add(const Duration(milliseconds: 5050));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(notifier.isPreviewSegmentActive, isFalse);
        expect(previewEndedCount, 1);
        expect(previewEngine.disposed, isTrue);

        // Main playback stays paused, queue & A-B Repeat untouched
        final postState = container.read(audioPlaybackProvider);
        expect(postState.isPlaying, isFalse);
        expect(postState.activeTrack?.contentUri, tracks[0].contentUri);
        expect(postState.queue.length, 2);
        expect(postState.abRepeat.pointAMs, 10000);
        expect(postState.abRepeat.pointBMs, 20000);

        // Manual stopPreviewSegment also leaves main paused and state intact
        await notifier.startPreviewSegment(
          tracks[1],
          1000,
          8000,
          engineFactory: factory,
        );
        expect(notifier.isPreviewSegmentActive, isTrue);
        await notifier.stopPreviewSegment();
        expect(notifier.isPreviewSegmentActive, isFalse);
        expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

        await notifier.stopAndClear();
      },
    );
  });

  group('11. Phase 2 — Custom cover zoom priority, cache eviction & Favorite Categories unfavorite', () {
    test('AudioArtworkCache.evictUri removes cached artwork across all albumIds', () async {
      final bridge = _FakeProBridge();
      addTearDown(bridge.eventCtrl.close);
      final cache = AudioArtworkCache(bridge: bridge);

      await cache.getArtwork('qa://audio/1.mp3', albumId: 101);
      await cache.getArtwork('qa://audio/1.mp3', albumId: 202);
      expect(bridge.artworkFetchCount, 2);
      expect(cache.contains('qa://audio/1.mp3', albumId: 101), isTrue);
      expect(cache.contains('qa://audio/1.mp3', albumId: 202), isTrue);

      cache.evictUri('qa://audio/1.mp3');
      expect(cache.contains('qa://audio/1.mp3', albumId: 101), isFalse);
      expect(cache.contains('qa://audio/1.mp3', albumId: 202), isFalse);

      await cache.getArtwork('qa://audio/1.mp3', albumId: 101);
      expect(bridge.artworkFetchCount, 3);
    });

    testWidgets(
      'FullAudioPlayerSheet -> AudioCoverViewerScreen prioritizes customCoverPath over embedded bytes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tmpDir = Directory.systemTemp.createTempSync('oh_cover_test_');
        addTearDown(() => tmpDir.deleteSync(recursive: true));
        final customCoverFile = File('${tmpDir.path}/custom_24x24.png')
          ..writeAsBytesSync(_sample24x24Png);

        final store = InMemoryOHStore();
        final bridge = _FakeProBridge()..artworkToReturn = _sample1x1Png;
        final track = TestMediaFixtures.sampleAudio()[3];
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        // Set custom cover in audioCustomizationProvider tag override ONLY
        // while bridge also returns embedded 1x1 PNG artwork.
        container.read(audioCustomizationProvider.notifier).saveSingleTagOverride(
              AudioTagOverride(
                contentUri: track.contentUri,
                customCoverPath: customCoverFile.path,
              ),
            );

        final notifier = container.read(audioPlaybackProvider.notifier);
        notifier.requestNotificationPermissionOverride = () async => true;
        await notifier.playTrack(
          track,
          queue: [track],
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(minutes: 3),
          ),
        );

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
              home: const Scaffold(body: FullAudioPlayerSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.longPress(
          find.byKey(const ValueKey('audio_player_artwork_tap')),
        );
        await tester.pumpAndSettle();

        final viewer = tester.widget<AudioCoverViewerScreen>(
          find.byType(AudioCoverViewerScreen),
        );
        expect(viewer.customCoverPath, customCoverFile.path);
        // Header resolution metadata shows 24x24 (custom cover), NOT 1x1 (embedded)
        expect(find.textContaining('24'), findsWidgets);

        await notifier.stopAndClear();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioFavoriteCategoriesSheet toggling Favorite OFF clears isFavorite and categories cleanly',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        const uri = 'qa://audio/fav_toggle_test.mp3';
        final metaNotifier = container.read(extendedMetadataProvider.notifier);
        final cat = metaNotifier.createAudioFavoriteCategory('Workout');
        expect(cat, isNotNull);
        metaNotifier.setAudioFavoriteCategories(
          uri,
          [cat!.id],
          markFavorite: true,
        );
        expect(
          container.read(extendedMetadataProvider).audioFor(uri).isFavorite,
          isTrue,
        );
        expect(
          container
              .read(extendedMetadataProvider)
              .audioFor(uri)
              .favoriteCategoryIds,
          [cat.id],
        );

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
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => AudioFavoriteCategoriesSheet.show(
                        ctx,
                        contentUris: const [uri],
                        title: 'Test Track',
                      ),
                      child: const Text('Open Fav Sheet'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Fav Sheet'));
        await tester.pumpAndSettle();

        // Toggle Favorite OFF and save
        await tester.tap(
          find.byKey(const ValueKey('fav_cat_mark_favorite_switch')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('fav_cat_save_btn')));
        await tester.pumpAndSettle();

        final updated = container.read(extendedMetadataProvider).audioFor(uri);
        expect(updated.isFavorite, isFalse);
        expect(updated.favoriteCategoryIds, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('12. Phase 2 — Backup v2 store round-trips & compact Light Mode Arabic RTL', () {
    test('AudioListeningStatsNotifier & AudioPlaybackNotifier exportJson/importJson round-trip', () async {
      final store1 = InMemoryOHStore();
      final bridge1 = _FakeProBridge();
      addTearDown(store1.close);
      addTearDown(bridge1.eventCtrl.close);

      final c1 = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store1),
          platformBridgeProvider.overrideWithValue(bridge1),
        ],
      );
      addTearDown(c1.dispose);

      final tracks = TestMediaFixtures.sampleAudio().take(2).toList();
      final stats1 = c1.read(audioListeningStatsProvider.notifier);
      stats1.recordTrackPlayStart(
        track: tracks[0],
        folderId: tracks[0].folderId,
        folderName: tracks[0].folderName,
      );
      stats1.recordListeningTime(
        track: tracks[0],
        folderId: tracks[0].folderId,
        folderName: tracks[0].folderName,
        seconds: 120,
      );
      final statsJson = stats1.exportJson();

      final pb1 = c1.read(audioPlaybackProvider.notifier);
      pb1.requestNotificationPermissionOverride = () async => true;
      await pb1.playTrack(
        tracks[0],
        queue: tracks,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );
      await pb1.createQueue('Night Drive', switchTo: false);
      final queuesJson = pb1.exportQueuesJson();
      await pb1.stopAndClear();

      // Restore into a completely fresh container
      SharedPreferences.setMockInitialValues({});
      final store2 = InMemoryOHStore();
      final bridge2 = _FakeProBridge();
      addTearDown(store2.close);
      addTearDown(bridge2.eventCtrl.close);

      final c2 = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store2),
          platformBridgeProvider.overrideWithValue(bridge2),
        ],
      );
      addTearDown(c2.dispose);

      await c2.read(audioListeningStatsProvider.notifier).importJson(statsJson);
      final restoredStats = c2.read(audioListeningStatsProvider);
      expect(restoredStats.tracks[tracks[0].contentUri]?.playCount, 1);
      expect(restoredStats.tracks[tracks[0].contentUri]?.listeningSec, 120);

      await c2.read(audioPlaybackProvider.notifier).importQueuesJson(queuesJson);
      final restoredPb = c2.read(audioPlaybackProvider);
      expect(restoredPb.queues.any((q) => q.name == 'Night Drive'), isTrue);
    });

    testWidgets(
      'AudioSectionScreen renders cleanly at 360x640 in Light Mode Arabic RTL with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _FakeProBridge();
        final mediaService = _FakeProMediaService(bridge);
        addTearDown(store.close);
        addTearDown(bridge.eventCtrl.close);

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(mediaService),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: OHTheme.light(AccentPreset.galaxyBlue),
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
                  engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                    initialDuration: const Duration(minutes: 3),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('audio_customize_tabs_btn')), findsOneWidget);
        expect(find.byType(AudioSectionScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
