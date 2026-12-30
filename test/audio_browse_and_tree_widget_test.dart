import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/media/audio_tag_indexer.dart';
import 'package:oh_player/data/media/folder_tree_builder.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/playlists/audio_smart_playlists_builder.dart';
import 'package:oh_player/data/stats/audio_stats_models.dart';
import 'package:oh_player/data/store/audio_customization_store.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_browse_tag_views.dart';
import 'package:oh_player/ui/audio/audio_folder_tree_view.dart';
import 'package:oh_player/ui/audio/audio_tabs_customize_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp({
  required Widget child,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  ProviderContainer? container,
}) {
  final app = MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: theme ?? OHTheme.amoled(AccentPreset.galaxyBlue),
    home: Scaffold(body: child),
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(child: app);
}

const List<AudioItem> _sampleTracks = [
  AudioItem(
    id: 1,
    contentUri: 'content://audio/1',
    title: 'Surah Al-Fatihah',
    artist: 'Mishary Rashid, Maher Al-Muaiqly',
    album: 'Quran Recitations',
    genre: 'Quran',
    year: 2023,
    trackNumber: 1,
    durationMs: 120000,
    sizeBytes: 3000000,
    formatBadge: 'MP3',
    filePath: '/storage/emulated/0/Music/Quran/Mishary/fatihah.mp3',
    folderId: 'mishary',
    folderName: 'Mishary',
    dateAddedSec: 300,
  ),
  AudioItem(
    id: 2,
    contentUri: 'content://audio/2',
    title: 'Surah Al-Mulk',
    artist: 'Mishary Rashid',
    album: 'Quran Recitations',
    genre: 'Quran',
    year: 2023,
    trackNumber: 2,
    durationMs: 300000,
    sizeBytes: 6000000,
    formatBadge: 'MP3',
    filePath: '/storage/emulated/0/Music/Quran/Mishary/mulk.mp3',
    folderId: 'mishary',
    folderName: 'Mishary',
    dateAddedSec: 200,
  ),
  AudioItem(
    id: 3,
    contentUri: 'content://audio/3',
    title: 'Moonlight Adagio',
    artist: 'The Vienna Orchestra',
    album: 'Classical Evenings',
    genre: 'Classical',
    year: 2021,
    trackNumber: 1,
    durationMs: 420000,
    sizeBytes: 12000000,
    formatBadge: 'FLAC',
    filePath: '/storage/emulated/0/Music/Classical/moonlight.flac',
    folderId: 'classical',
    folderName: 'Classical',
    dateAddedSec: 100,
  ),
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AudioArtistsView, AudioAlbumsView, AudioGenresView', () {
    testWidgets('AudioArtistsView drills down, fires Play All / Shuffle / Favorite, and opens tag settings', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final index = AudioTagIndexer.index(_sampleTracks);
      List<AudioItem>? played;
      List<AudioItem>? shuffled;
      AudioItem? favToggled;
      var openedSettings = false;

      await tester.pumpWidget(
        _wrapApp(
          child: AudioArtistsView(
            groups: index.artists,
            splitConfig: const AudioTagSplitConfig(),
            onPlayTracks: (tracks, _) => played = tracks,
            onShuffleTracks: (tracks) => shuffled = tracks,
            onToggleFavorite: (t) => favToggled = t,
            onOpenTagSettings: () => openedSettings = true,
            audioMeta: {
              _sampleTracks[0].contentUri: AudioExtraMeta(
                contentUri: _sampleTracks[0].contentUri,
                isFavorite: true,
              ),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Quick settings chip works
      await tester.tap(find.byKey(const ValueKey('audio_tag_quick_settings_chip')));
      expect(openedSettings, isTrue);

      // Multi-artist split renders both Maher and Mishary
      expect(find.text('Maher Al-Muaiqly'), findsOneWidget);
      expect(find.text('Mishary Rashid'), findsOneWidget);

      // Never double-flips chevron_right_rounded
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      // Drill down into Mishary Rashid
      await tester.tap(find.byKey(const ValueKey('audio_artist_card_Mishary Rashid')));
      await tester.pumpAndSettle();

      expect(find.text('Surah Al-Fatihah'), findsOneWidget);
      expect(find.text('Surah Al-Mulk'), findsOneWidget);

      // Trigger Play All & Shuffle All
      await tester.tap(find.byKey(const ValueKey('audio_artist_detail_play_all')));
      expect(played?.length, 2);

      await tester.tap(find.byKey(const ValueKey('audio_artist_detail_shuffle_all')));
      expect(shuffled?.length, 2);

      // Favorite toggle works
      await tester.tap(find.byIcon(Icons.favorite_rounded).first);
      expect(favToggled?.contentUri, _sampleTracks[0].contentUri);

      // Back returns to artist list
      await tester.tap(find.byKey(const ValueKey('audio_tag_detail_back_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Maher Al-Muaiqly'), findsOneWidget);
    });

    testWidgets('AudioAlbumsView and AudioGenresView render cards and drill down cleanly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final index = AudioTagIndexer.index(_sampleTracks);

      await tester.pumpWidget(
        _wrapApp(
          child: AudioAlbumsView(
            groups: index.albums,
            splitConfig: const AudioTagSplitConfig(),
            onPlayTracks: (_, _) {},
            onShuffleTracks: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quran Recitations'), findsOneWidget);
      expect(find.text('Classical Evenings'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('audio_album_card_Quran Recitations')));
      await tester.pumpAndSettle();
      expect(find.text('Surah Al-Fatihah'), findsOneWidget);
      expect(find.text('Surah Al-Mulk'), findsOneWidget);

      // Switch to Genres view
      await tester.pumpWidget(
        _wrapApp(
          child: AudioGenresView(
            groups: index.genres,
            splitConfig: const AudioTagSplitConfig(),
            onPlayTracks: (_, _) {},
            onShuffleTracks: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Classical'), findsOneWidget);
      expect(find.text('Quran'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('audio_genre_card_Classical')));
      await tester.pumpAndSettle();
      expect(find.text('Moonlight Adagio'), findsOneWidget);
    });

    testWidgets('AudioArtistsView localizes Unknown Artist fallback in Arabic RTL list and drill-down header', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const unknownTrack = AudioItem(
        id: 99,
        contentUri: 'content://audio/99',
        title: 'Voice Memo',
        artist: '<unknown>',
        album: 'Recordings',
        durationMs: 65000,
        sizeBytes: 1200000,
        formatBadge: 'MP3',
      );
      final index = AudioTagIndexer.index(const [unknownTrack]);
      expect(index.artists.single.name, AudioTagIndexer.unknownArtistFallback);

      await tester.pumpWidget(
        _wrapApp(
          locale: const Locale('ar'),
          child: AudioArtistsView(
            groups: index.artists,
            splitConfig: const AudioTagSplitConfig(),
            onPlayTracks: (_, _) {},
            onShuffleTracks: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فنان غير معروف'), findsOneWidget);
      expect(find.text(AudioTagIndexer.unknownArtistFallback), findsNothing);

      // Drill down into Unknown Artist -> header also shows localized Arabic label
      await tester.tap(
        find.byKey(
          const ValueKey('audio_artist_card_${AudioTagIndexer.unknownArtistFallback}'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فنان غير معروف'), findsWidgets);
      expect(find.text(AudioTagIndexer.unknownArtistFallback), findsNothing);
    });

    testWidgets('AudioAlbumsView and AudioGenresView localize Unknown Album and Unknown Genre in Arabic RTL and support selectedGroupNotifier', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const unknownTrack = AudioItem(
        id: 101,
        contentUri: 'content://audio/101',
        title: 'Untitled Recording',
        artist: '<unknown>',
        album: '<unknown>',
        genre: '',
        durationMs: 90000,
        sizeBytes: 1500000,
        formatBadge: 'MP3',
      );
      final index = AudioTagIndexer.index(const [unknownTrack]);
      final albumNotifier = ValueNotifier<String?>(null);
      addTearDown(albumNotifier.dispose);

      await tester.pumpWidget(
        _wrapApp(
          locale: const Locale('ar'),
          child: AudioAlbumsView(
            groups: index.albums,
            splitConfig: const AudioTagSplitConfig(),
            selectedGroupNotifier: albumNotifier,
            onPlayTracks: (_, _) {},
            onShuffleTracks: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ألبوم غير معروف'), findsOneWidget);
      expect(find.text('فنان غير معروف'), findsOneWidget);
      expect(find.text(AudioTagIndexer.unknownAlbumFallback), findsNothing);

      await tester.tap(
        find.byKey(
          const ValueKey('audio_album_card_${AudioTagIndexer.unknownAlbumFallback}'),
        ),
      );
      await tester.pumpAndSettle();
      expect(albumNotifier.value, AudioTagIndexer.unknownAlbumFallback);
      expect(find.text('Untitled Recording'), findsOneWidget);

      // Programmatic Back via selectedGroupNotifier exits detail view cleanly
      albumNotifier.value = null;
      await tester.pumpAndSettle();
      expect(find.text('ألبوم غير معروف'), findsOneWidget);

      // Genres view localizes Unknown Genre
      final genreNotifier = ValueNotifier<String?>(null);
      addTearDown(genreNotifier.dispose);
      await tester.pumpWidget(
        _wrapApp(
          locale: const Locale('ar'),
          child: AudioGenresView(
            groups: index.genres,
            splitConfig: const AudioTagSplitConfig(),
            selectedGroupNotifier: genreNotifier,
            onPlayTracks: (_, _) {},
            onShuffleTracks: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('نوع غير معروف'), findsOneWidget);
      expect(find.text(AudioTagIndexer.unknownGenreFallback), findsNothing);
    });
  });

  group('AudioSmartPlaylistsSection', () {
    testWidgets('renders all 4 Auto Smart Playlist cards and fires all detail actions', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const nowMs = 1750000000000;
      final playlists = AudioSmartPlaylistsBuilder.build(
        tracks: _sampleTracks,
        stats: AudioListeningStatsState(
          tracks: {
            _sampleTracks[0].contentUri: AudioTrackStat(
              contentUri: _sampleTracks[0].contentUri,
              title: _sampleTracks[0].title,
              playCount: 7,
              listeningSec: 500,
              lastPlayedAtMs: nowMs - 60000,
            ),
          },
        ),
        nowMs: nowMs,
      );

      List<AudioItem>? played;
      List<AudioItem>? shuffled;
      List<AudioItem>? queued;
      AudioSmartPlaylist? saved;
      AudioSmartPlaylist? pinned;

      await tester.pumpWidget(
        _wrapApp(
          child: AudioSmartPlaylistsSection(
            playlists: playlists,
            onPlayTracks: (tracks, _) => played = tracks,
            onShuffleTracks: (tracks) => shuffled = tracks,
            onAddAllToQueue: (tracks) => queued = tracks,
            onSaveAsPlaylist: (pl) async => saved = pl,
            onPinShortcut: (pl) async => pinned = pl,
          ),
        ),
      );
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

      // Open Most Played detail view
      await tester.tap(
        find.byKey(const ValueKey('audio_smart_playlist_card_most_played')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Surah Al-Fatihah'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('audio_smart_detail_play_all')));
      expect(played?.length, 1);

      await tester.tap(find.byKey(const ValueKey('audio_smart_detail_shuffle_all')));
      expect(shuffled?.length, 1);

      await tester.tap(find.byKey(const ValueKey('audio_smart_add_queue_btn')));
      expect(queued?.length, 1);

      await tester.tap(find.byKey(const ValueKey('audio_smart_save_playlist_btn')));
      expect(saved?.kind, AudioSmartPlaylistKind.mostPlayed);

      await tester.tap(find.byKey(const ValueKey('audio_smart_pin_shortcut_btn')));
      expect(pinned?.kind, AudioSmartPlaylistKind.mostPlayed);
    });
  });

  group('AudioFolderTreeView', () {
    testWidgets('navigates nested folders, respects pinnedHeader at root, custom names, actions, and RTL chevrons', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      FolderTreeNode? renamedNode;
      FolderTreeNode? pinnedNode;
      AudioItem? favTrack;
      List<AudioItem>? played;
      var navCalls = 0;

      await tester.pumpWidget(
        _wrapApp(
          locale: const Locale('ar'),
          child: AudioFolderTreeView(
            tracks: _sampleTracks,
            pinnedHeader: const Text('PINNED_FAV_HEADER'),
            folderDisplayNameOverrides: const {
              'music/quran': 'تلاوات القرآن',
            },
            onPlayTracks: (tracks, _) => played = tracks,
            onShuffleTracks: (_) {},
            onRenameFolder: (node) => renamedNode = node,
            onPinFolderShortcut: (node) => pinnedNode = node,
            onToggleFavorite: (t) => favTrack = t,
            onNavigateFolder: () => navCalls++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Inner PopScope removed so AudioSectionScreen owns Back cleanly
      expect(find.byType(PopScope), findsNothing);

      // Root shows pinned header and Music folder, uses chevron_right_rounded only (RTL-safe!)
      expect(find.text('PINNED_FAV_HEADER'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      // Navigate into Music -> pinnedHeader hides, custom renamed Quran folder appears
      await tester.tap(find.byKey(const ValueKey('audio_folder_tree_node_Music')));
      await tester.pumpAndSettle();

      expect(find.text('PINNED_FAV_HEADER'), findsNothing);
      expect(find.text('تلاوات القرآن'), findsOneWidget);
      expect(find.text('Classical'), findsOneWidget);

      // Open 3-dot menu on Quran folder -> Rename
      await tester.tap(
        find.byKey(const ValueKey('audio_folder_tree_menu_Music/Quran')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.drive_file_rename_outline_rounded));
      await tester.pumpAndSettle();
      expect(renamedNode?.fullPath, 'Music/Quran');

      // Open 3-dot menu -> Pin Shortcut
      await tester.tap(
        find.byKey(const ValueKey('audio_folder_tree_menu_Music/Quran')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.push_pin_outlined));
      await tester.pumpAndSettle();
      expect(pinnedNode?.fullPath, 'Music/Quran');

      // Drill down into Quran -> Mishary -> direct tracks appear
      await tester.tap(
        find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('audio_folder_tree_node_Music/Quran/Mishary')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Surah Al-Fatihah'), findsOneWidget);
      expect(find.text('Surah Al-Mulk'), findsOneWidget);

      // Tap favorite heart on first track
      await tester.tap(
        find.byKey(const ValueKey('audio_tree_track_fav_content://audio/1')),
      );
      expect(favTrack?.contentUri, 'content://audio/1');

      // Tap direct track plays
      await tester.tap(find.text('Surah Al-Fatihah'));
      expect(played?.length, 2);

      // Tap root breadcrumb jumps back to root and restores pinned header
      await tester.tap(
        find.byKey(const ValueKey('audio_folder_tree_breadcrumb_root')),
      );
      await tester.pumpAndSettle();
      expect(find.text('PINNED_FAV_HEADER'), findsOneWidget);
      expect(navCalls, greaterThanOrEqualTo(4));
    });
  });

  group('AudioTabsCustomizeSheet', () {
    testWidgets('manages tab visibility guard, tag parsing, delimiters, and notification switches', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      var notifChangedCount = 0;

      await tester.pumpWidget(
        _wrapApp(
          container: container,
          child: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => AudioTabsCustomizeSheet.show(
                  ctx,
                  onNotificationActionsChanged: () => notifChangedCount++,
                ),
                child: const Text('OPEN_CUSTOMIZE'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OPEN_CUSTOMIZE'));
      await tester.pumpAndSettle();

      // Hide 6 tabs via switches
      for (final tab in AudioSectionTabId.values.skip(1)) {
        final finder = find.byKey(ValueKey('audio_tab_switch_${tab.key}'));
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        [AudioSectionTabId.tracks],
      );

      // Trying to hide the last visible tab keeps it visible & shows error notice
      final lastSwitch = find.byKey(const ValueKey('audio_tab_switch_tracks'));
      await tester.ensureVisible(lastSwitch);
      await tester.tap(lastSwitch);
      await tester.pumpAndSettle();
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        [AudioSectionTabId.tracks],
      );
      expect(
        find.text('At least one tab must remain visible'),
        findsOneWidget,
      );

      // Reset restores all 7 tabs
      await tester.tap(find.byKey(const ValueKey('audio_tabs_reset_btn')));
      await tester.pumpAndSettle();
      expect(
        container.read(audioCustomizationProvider).visibleTabs.length,
        AudioSectionTabId.values.length,
      );

      // Add a custom delimiter
      final input = find.byKey(const ValueKey('audio_delimiter_input_field'));
      await tester.ensureVisible(input);
      await tester.enterText(input, 'vs.');
      await tester.tap(find.byKey(const ValueKey('audio_delimiter_add_btn')));
      await tester.pumpAndSettle();
      expect(
        container.read(audioCustomizationProvider).artistDelimiters,
        contains('vs.'),
      );

      // Toggle Ignore Leading Articles
      final ignoreSwitch = find.byKey(
        const ValueKey('audio_ignore_articles_switch'),
      );
      await tester.ensureVisible(ignoreSwitch);
      await tester.tap(ignoreSwitch);
      await tester.pumpAndSettle();
      expect(
        container.read(audioCustomizationProvider).ignoreLeadingArticles,
        isFalse,
      );

      // Toggle Notification Repeat switch -> enables repeat, fires callback & reveals max-2 Android hint
      expect(find.byKey(const ValueKey('audio_notif_max_two_hint')), findsNothing);
      final repeatSwitch = find.byKey(const ValueKey('audio_notif_repeat_switch'));
      await tester.ensureVisible(repeatSwitch);
      await tester.tap(repeatSwitch);
      await tester.pumpAndSettle();
      expect(
        container.read(audioCustomizationProvider).notificationShowRepeat,
        isTrue,
      );
      expect(notifChangedCount, 1);
      expect(
        find.byKey(const ValueKey('audio_notif_max_two_hint')),
        findsOneWidget,
      );
    });
  });
}
