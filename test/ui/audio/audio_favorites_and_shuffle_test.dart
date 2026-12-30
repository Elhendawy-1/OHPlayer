import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_favorite_categories_sheet.dart';
import 'package:oh_player/ui/audio/audio_favorites_view.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/stats/audio_stats_tab.dart';
import 'package:oh_player/ui/stats/watch_stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FavTestBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();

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
    _events.close();
  }
}

class _FavTestMediaService extends MediaSourceService {
  _FavTestMediaService(super.bridge, {List<AudioItem>? tracks})
      : _tracks = tracks ?? defaultTracks;

  final List<AudioItem> _tracks;

  static const List<AudioItem> defaultTracks = [
    AudioItem(
      id: 1,
      contentUri: 'file:///storage/emulated/0/Music/Podcasts/ep1.mp3',
      title: 'Deep Focus Episode 1',
      artist: 'Host Alpha',
      album: 'Focus Series',
      durationMs: 185000,
      sizeBytes: 4200000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/Podcasts/ep1.mp3',
      folderId: 'podcasts',
      folderName: 'Podcasts',
      mimeType: 'audio/mpeg',
    ),
    AudioItem(
      id: 2,
      contentUri: 'file:///storage/emulated/0/Music/Podcasts/ep2.mp3',
      title: 'Deep Focus Episode 2',
      artist: 'Host Alpha',
      album: 'Focus Series',
      durationMs: 240000,
      sizeBytes: 5100000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/Podcasts/ep2.mp3',
      folderId: 'podcasts',
      folderName: 'Podcasts',
      mimeType: 'audio/mpeg',
    ),
    AudioItem(
      id: 3,
      contentUri: 'file:///storage/emulated/0/Music/Classical/symphony.flac',
      title: 'Beethoven Symphony No. 9',
      artist: 'Vienna Orchestra',
      album: 'Masterpieces',
      durationMs: 540000,
      sizeBytes: 38400000,
      formatBadge: 'FLAC',
      filePath: '/storage/emulated/0/Music/Classical/symphony.flac',
      folderId: 'classical',
      folderName: 'Classical',
      mimeType: 'audio/flac',
    ),
  ];

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => _tracks;
}

Future<ProviderContainer> _pumpAudioSection(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  ThemeData? theme,
  List<AudioItem>? tracks,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final store = InMemoryOHStore();
  final bridge = _FavTestBridge();
  final mediaService = _FavTestMediaService(bridge, tracks: tracks);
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
        theme: theme ?? OHTheme.amoled(AccentPreset.galaxyBlue),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: AudioSectionScreen(
            key: UniqueKey(),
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

  group('R2/R3/R4 Audio Favorites, Pinned Folder & Shuffle All', () {
    testWidgets(
      'Direct heart toggle, long-press categories sheet, and 3-dot Add/Remove from Favorites work on every track',
      (tester) async {
        final container = await _pumpAudioSection(tester);
        final uri1 = _FavTestMediaService.defaultTracks[0].contentUri;
        final uri3 = _FavTestMediaService.defaultTracks[2].contentUri;

        // Direct heart button on Track 1 toggles favorite ON -> OFF
        final favBtn1 = find.byKey(ValueKey('audio_track_fav_btn_$uri1'));
        expect(favBtn1, findsOneWidget);
        expect(
          container.read(extendedMetadataProvider).audioFor(uri1).isFavorite,
          isFalse,
        );

        await tester.tap(favBtn1);
        await tester.pumpAndSettle();
        expect(
          container.read(extendedMetadataProvider).audioFor(uri1).isFavorite,
          isTrue,
        );

        // Long-press heart opens AudioFavoriteCategoriesSheet
        await tester.longPress(favBtn1);
        await tester.pumpAndSettle();
        expect(find.byType(AudioFavoriteCategoriesSheet), findsOneWidget);
        Navigator.of(
          tester.element(find.byType(AudioFavoriteCategoriesSheet)),
        ).pop();
        await tester.pumpAndSettle();

        // 3-dot menu on unfavorited Track 3 shows "Add to Favorites"
        final moreBtns = find.byIcon(Icons.more_vert_rounded);
        await tester.tap(moreBtns.at(2));
        await tester.pumpAndSettle();
        expect(find.text('Add to Favorites'), findsOneWidget);
        await tester.tap(find.text('Add to Favorites'));
        await tester.pumpAndSettle();
        expect(
          container.read(extendedMetadataProvider).audioFor(uri3).isFavorite,
          isTrue,
        );

        // Reopen 3-dot menu on Track 3 -> now shows "Remove from Favorites"
        await tester.tap(find.byIcon(Icons.more_vert_rounded).at(2));
        await tester.pumpAndSettle();
        expect(find.text('Remove from Favorites'), findsOneWidget);
        await tester.tap(find.text('Remove from Favorites'));
        await tester.pumpAndSettle();
        expect(
          container.read(extendedMetadataProvider).audioFor(uri3).isFavorite,
          isFalse,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Pinned Favorites card appears at top of Audio Folders tab with accurate count, disabled/enabled Play & Shuffle, and opens Favorites with category filters',
      (tester) async {
        final container = await _pumpAudioSection(tester);
        final ext = container.read(extendedMetadataProvider.notifier);
        final t1 = _FavTestMediaService.defaultTracks[0];
        final t2 = _FavTestMediaService.defaultTracks[1];
        final t3 = _FavTestMediaService.defaultTracks[2];

        // Switch to Audio Folders tab with 0 favorites
        await tester.tap(find.text('Audio Folders'));
        await tester.pumpAndSettle();

        final pinnedCard = find.byKey(const ValueKey('audio_pinned_favorites_card'));
        expect(pinnedCard, findsOneWidget);
        // Verify pinned card is positioned above physical folders
        final pinnedTop = tester.getTopLeft(pinnedCard).dy;
        final classicalTop = tester.getTopLeft(find.text('Classical')).dy;
        expect(pinnedTop, lessThan(classicalTop));

        // Quick Play and Shuffle buttons are disabled when 0 favorites
        final playBtnEmpty = tester.widget<IconButton>(
          find.byKey(const ValueKey('audio_pinned_favorites_play_btn')),
        );
        final shuffleBtnEmpty = tester.widget<IconButton>(
          find.byKey(const ValueKey('audio_pinned_favorites_shuffle_btn')),
        );
        expect(playBtnEmpty.onPressed, isNull);
        expect(shuffleBtnEmpty.onPressed, isNull);

        // Tap pinned card -> opens empty Favorites state
        await tester.tap(pinnedCard);
        await tester.pumpAndSettle();
        expect(find.byType(AudioFavoritesView), findsOneWidget);
        expect(
          find.byKey(const ValueKey('audio_favorites_empty_state')),
          findsOneWidget,
        );

        // Go back to Audio Folders tab
        await tester.tap(find.byKey(const ValueKey('audio_detail_back_btn')));
        await tester.pumpAndSettle();

        // Add favorites + 2 custom categories
        final catStudy = ext.createAudioFavoriteCategory('Study')!;
        final catRelax = ext.createAudioFavoriteCategory('Relax')!;
        ext.setAudioFavoriteCategories(t1.contentUri, [catStudy.id]);
        ext.setAudioFavoriteCategories(t2.contentUri, [catStudy.id]);
        ext.setAudioFavoriteCategories(t3.contentUri, [catRelax.id]);
        await tester.pumpAndSettle();

        // Count updates to 3 tracks and Quick Play / Shuffle become enabled
        expect(
          find.descendant(of: pinnedCard, matching: find.text('3 tracks')),
          findsOneWidget,
        );
        final playBtnReady = tester.widget<IconButton>(
          find.byKey(const ValueKey('audio_pinned_favorites_play_btn')),
        );
        final shuffleBtnReady = tester.widget<IconButton>(
          find.byKey(const ValueKey('audio_pinned_favorites_shuffle_btn')),
        );
        expect(playBtnReady.onPressed, isNotNull);
        expect(shuffleBtnReady.onPressed, isNotNull);

        // Quick Shuffle on Pinned Favorites Card starts shuffled playback of all 3 favorites
        await tester.tap(
          find.byKey(const ValueKey('audio_pinned_favorites_shuffle_btn')),
        );
        await tester.pumpAndSettle();
        final afterPinnedShuffle = container.read(audioPlaybackProvider);
        expect(afterPinnedShuffle.shuffleEnabled, isTrue);
        expect(afterPinnedShuffle.activeTrack, isNotNull);
        expect(afterPinnedShuffle.queue.length, 3);

        // Quick Play on Pinned Favorites Card starts at first favorite
        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('audio_pinned_favorites_play_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(audioPlaybackProvider).activeTrack?.contentUri,
          t1.contentUri,
        );
        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pumpAndSettle();

        // Open Pinned Favorites view -> shows category filter bar and all 3 tracks
        await tester.tap(pinnedCard);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('audio_fav_categories_bar')), findsOneWidget);
        expect(find.text('Deep Focus Episode 1'), findsOneWidget);
        expect(find.text('Deep Focus Episode 2'), findsOneWidget);
        expect(find.text('Beethoven Symphony No. 9'), findsOneWidget);

        // Filter by Study -> only Episode 1 & 2 shown
        await tester.tap(find.byKey(ValueKey('fav_cat_chip_${catStudy.id}')));
        await tester.pumpAndSettle();
        expect(find.text('Deep Focus Episode 1'), findsOneWidget);
        expect(find.text('Deep Focus Episode 2'), findsOneWidget);
        expect(find.text('Beethoven Symphony No. 9'), findsNothing);

        // Shuffle All inside filtered Favorites plays strictly the filtered Study subset
        await tester.tap(
          find.byKey(const ValueKey('audio_favorites_shuffle_all_btn')),
        );
        await tester.pumpAndSettle();
        final favShuffleState = container.read(audioPlaybackProvider);
        expect(favShuffleState.shuffleEnabled, isTrue);
        expect(favShuffleState.queue.length, 2);
        expect(
          favShuffleState.queue.map((t) => t.contentUri),
          containsAll([t1.contentUri, t2.contentUri]),
        );

        // Filter by Relax, then unfavorite the only Relax track -> category empty state appears
        final relaxChip = find.byKey(ValueKey('fav_cat_chip_${catRelax.id}'));
        await tester.ensureVisible(relaxChip);
        await tester.pumpAndSettle();
        await tester.tap(relaxChip);
        await tester.pumpAndSettle();
        expect(find.text('Beethoven Symphony No. 9'), findsOneWidget);
        await tester.tap(
          find.byKey(ValueKey('audio_track_fav_btn_${t3.contentUri}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_favorites_category_empty_state')),
          findsOneWidget,
        );

        // Delete active category while selected -> cleanly resets back to All showing remaining 2 favorites
        ext.deleteAudioFavoriteCategory(catRelax.id);
        await tester.pumpAndSettle();
        final favView = find.byType(AudioFavoritesView);
        expect(
          find.descendant(of: favView, matching: find.text('Deep Focus Episode 1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: favView, matching: find.text('Deep Focus Episode 2')),
          findsOneWidget,
        );

        // Go back -> pinned count is now 2
        await tester.tap(find.byKey(const ValueKey('audio_detail_back_btn')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: pinnedCard, matching: find.text('2 tracks')),
          findsOneWidget,
        );

        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Shuffle All starts shuffled playback in Tracks tab and inside each Audio Folder, and Header Stats opens Audio Stats tab',
      (tester) async {
        final container = await _pumpAudioSection(tester);

        // 1. Tracks tab -> Shuffle All
        final tracksShuffleBtn = find.byKey(
          const ValueKey('audio_tracks_shuffle_all_btn'),
        );
        expect(tracksShuffleBtn, findsOneWidget);
        await tester.tap(tracksShuffleBtn);
        await tester.pumpAndSettle();
        final tracksState = container.read(audioPlaybackProvider);
        expect(tracksState.shuffleEnabled, isTrue);
        expect(tracksState.activeTrack, isNotNull);
        expect(tracksState.queue.length, 3);

        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pumpAndSettle();

        // 2. Inside Podcasts audio folder -> Shuffle All
        await tester.tap(find.text('Audio Folders'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Podcasts'));
        await tester.pumpAndSettle();

        final folderShuffleBtn = find.byKey(
          const ValueKey('audio_folder_shuffle_all_btn'),
        );
        expect(folderShuffleBtn, findsOneWidget);
        await tester.tap(folderShuffleBtn);
        await tester.pumpAndSettle();
        final folderState = container.read(audioPlaybackProvider);
        expect(folderState.shuffleEnabled, isTrue);
        expect(folderState.queue.length, 2);
        expect(
          folderState.queue.every((t) => t.folderId == 'podcasts'),
          isTrue,
        );

        // Back out of folder detail, tap Header Audio Stats button -> opens WatchStatsScreen on Audio Stats tab
        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('audio_detail_back_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('audio_header_stats_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(WatchStatsScreen), findsOneWidget);
        expect(find.byType(AudioStatsTab), findsOneWidget);

        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Renders cleanly without overflow at 320x640 in EN Light and AR RTL AMOLED across Tracks, Folders, and Favorites',
      (tester) async {
        // EN Light 320x640
        final containerEn = await _pumpAudioSection(
          tester,
          size: const Size(320, 640),
          locale: const Locale('en'),
          theme: OHTheme.light(AccentPreset.galaxyBlue),
        );
        final extEn = containerEn.read(extendedMetadataProvider.notifier);
        final cat = extEn.createAudioFavoriteCategory('Long Category Name')!;
        extEn.setAudioFavoriteCategories(
          _FavTestMediaService.defaultTracks[0].contentUri,
          [cat.id],
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Audio Folders'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('audio_pinned_favorites_card')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioFavoritesView), findsOneWidget);
        expect(tester.takeException(), isNull);

        // AR RTL AMOLED 320x640
        final containerAr = await _pumpAudioSection(
          tester,
          size: const Size(320, 640),
          locale: const Locale('ar'),
          theme: OHTheme.amoled(AccentPreset.cinemaRed),
        );
        final extAr = containerAr.read(extendedMetadataProvider.notifier);
        final catAr = extAr.createAudioFavoriteCategory('محاضرات مهمة')!;
        extAr.setAudioFavoriteCategories(
          _FavTestMediaService.defaultTracks[0].contentUri,
          [catAr.id],
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Switch to Audio Folders in Arabic
        await tester.tap(find.text('مجلدات الصوت'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('audio_pinned_favorites_card')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Open Favorites in Arabic
        await tester.tap(find.byKey(const ValueKey('audio_pinned_favorites_card')));
        await tester.pumpAndSettle();
        expect(find.byType(AudioFavoritesView), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
