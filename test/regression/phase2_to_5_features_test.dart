import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/backup/offline_backup_service.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/playlists/smart_playlists_builder.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/search/universal_search_engine.dart';
import 'package:oh_player/data/store/extended_metadata_models.dart';
import 'package:oh_player/data/study/study_progress_analyzer.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/library/recycle_bin_screen.dart';
import 'package:oh_player/ui/search/universal_search_screen.dart';
import 'package:oh_player/ui/settings/quick_profiles_card.dart';
import 'package:oh_player/ui/study/course_progress_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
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

const _videos = [
  VideoItem(
    id: 1,
    contentUri: 'qa://movies/dune_4k.mkv',
    displayName: 'Dune.4K.mkv',
    title: 'Dune 4K',
    folderId: 'movies',
    folderName: 'Movies',
    durationMs: 3600000,
    sizeBytes: 5000000000,
    width: 3840,
    height: 2160,
    mimeType: 'video/x-matroska',
    dateAddedSec: 200,
    isCompleted: true,
  ),
  VideoItem(
    id: 2,
    contentUri: 'qa://courses/l1.mp4',
    displayName: 'Flutter.mp4',
    title: 'Flutter Lecture 1',
    folderId: 'courses',
    folderName: 'Courses',
    durationMs: 1800000,
    sizeBytes: 250000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/mp4',
    dateAddedSec: 150,
    lastPositionMs: 600000,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 2–5 Domain Engines', () {
    test('UniversalSearchEngine matches videos, bookmarks & subtitle cues', () {
      final hits = UniversalSearchEngine.search(
        query: 'spice',
        videos: _videos,
        folders: const [],
        playlists: const [],
        bookmarks: const [
          VideoBookmark(
            id: 1,
            contentUri: 'qa://movies/dune_4k.mkv',
            positionMs: 120000,
            label: 'Spice harvester scene',
            createdAt: 1000,
          ),
        ],
        subtitleIndex: const {
          'qa://movies/dune_4k.mkv': SubtitleSearchDoc(
            contentUri: 'qa://movies/dune_4k.mkv',
            title: 'Dune 4K',
            cues: [(startMs: 42000, text: 'The spice must flow.')],
          ),
        },
      );
      expect(hits.any((h) => h.type == SearchResultType.bookmark), isTrue);
      expect(hits.any((h) => h.type == SearchResultType.subtitleCue), isTrue);
    });

    test('SmartPlaylistsBuilder computes 4K, long, unwatched & continue lists', () {
      final lists = SmartPlaylistsBuilder.build(_videos);
      final byKind = {for (final l in lists) l.kind: l.videos};
      expect(byKind[SmartPlaylistKind.ultraHd4k]!.length, 1);
      expect(byKind[SmartPlaylistKind.longVideos]!.length, 2);
      expect(byKind[SmartPlaylistKind.unwatched]!.length, 1);
      expect(byKind[SmartPlaylistKind.continueWatching]!.length, 1);
    });

    test('OfflineBackupService encodes v2 and restores v1 & v2 .ohbackup JSON safely', () {
      const ext = ExtendedMetadataState(
        folders: {
          'courses': FolderExtraConfig(
            folderId: 'courses',
            isPinned: true,
            tag: FolderTag.course,
            defaultSpeed: 1.5,
          ),
        },
      );
      final json = OfflineBackupService.encodeBackup(
        extendedMetadata: ext,
        preferences: const {'skipSilenceEnabled': true},
        favoriteUris: const ['qa://movies/dune_4k.mkv'],
        audioQueuesJson: '{"activeId":"default"}',
        audioStatsJson: '{"totalListeningSec":120}',
        audioCustomizationJson: '{"splitMultiArtists":true}',
        audioLyricsJson: '{"userRaw":{}}',
        playlists: const [
          {'name': 'Study', 'mediaType': 'audio', 'uris': ['qa://audio/1.mp3']},
        ],
        bookmarks: const [
          {'contentUri': 'qa://movies/dune_4k.mkv', 'positionMs': 5000, 'label': 'Intro'},
        ],
        audioFolderConfigs: const [
          {'folderId': 'music', 'customSpeed': 1.25},
        ],
      );
      final decoded = OfflineBackupService.decodeBackup(json);
      expect(decoded.ok, isTrue);
      expect(decoded.schemaVersion, 2);
      expect(decoded.errorCode, isNull);
      expect(decoded.extendedMetadata!.folderFor('courses').defaultSpeed, 1.5);
      expect(decoded.favoriteUris, ['qa://movies/dune_4k.mkv']);
      expect(decoded.audioQueuesJson, '{"activeId":"default"}');
      expect(decoded.audioStatsJson, '{"totalListeningSec":120}');
      expect(decoded.audioCustomizationJson, '{"splitMultiArtists":true}');
      expect(decoded.audioLyricsJson, '{"userRaw":{}}');
      expect(decoded.playlists.length, 1);
      expect(decoded.bookmarks.length, 1);
      expect(decoded.audioFolderConfigs.length, 1);
      expect(decoded.payload?.schemaVersion, 2);

      // Backward compatibility with legacy v1 backups
      final legacyV1 = OfflineBackupService.decodeBackup(
        '{"app":"OHPlayer","schemaVersion":1,"preferences":{"a":1},"favoriteUris":["u1"]}',
      );
      expect(legacyV1.ok, isTrue);
      expect(legacyV1.schemaVersion, 1);
      expect(legacyV1.favoriteUris, ['u1']);
      expect(legacyV1.audioQueuesJson, isNull);

      final bad = OfflineBackupService.decodeBackup('{"app":"Other"}');
      expect(bad.ok, isFalse);
      expect(bad.errorCode, 'invalid_format');

      final futureVersion = OfflineBackupService.decodeBackup(
        '{"app":"OHPlayer","schemaVersion":99}',
      );
      expect(futureVersion.ok, isFalse);
      expect(futureVersion.errorCode, 'unsupported_version');
    });

    test('StudyProgressAnalyzer calculates completion % and Markdown export', () {
      final progress = StudyProgressAnalyzer.computeProgress(_videos);
      expect(progress.totalCount, 2);
      expect(progress.completedCount, 1);
      expect(progress.completionPercent, 50);
      expect(progress.remainingAtSpeedMs(1.5), 800000);

      final md = StudyProgressAnalyzer.exportNotesAsMarkdown(
        title: 'Flutter Lecture 1',
        bookmarks: const [
          VideoBookmark(
            id: 1,
            contentUri: 'qa://courses/l1.mp4',
            positionMs: 65000,
            label: 'Riverpod Providers',
            createdAt: 1000,
          ),
        ],
        notesByBookmarkId: const {
          1: StudyNoteExtra(
            bookmarkId: 1,
            noteText: 'Use NotifierProvider for mutable state.',
          ),
        },
      );
      expect(md, contains('# Flutter Lecture 1'));
      expect(md, contains('**[01:05]** Riverpod Providers'));
      expect(md, contains('Use NotifierProvider'));
    });
  });

  group('Phase 2–5 UI Widgets (EN & AR RTL)', () {
    testWidgets('UniversalSearchScreen renders cleanly', (tester) async {
      await tester.pumpWidget(_wrap(UniversalSearchScreen(onPlayVideo: (_) {})));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecycleBinScreen renders empty state in Arabic RTL', (tester) async {
      await tester.pumpWidget(_wrap(const RecycleBinScreen(), locale: const Locale('ar')));
      await tester.pumpAndSettle();
      expect(find.textContaining('سلة المحذوفات'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('QuickProfilesCard renders 3 profiles cleanly', (tester) async {
      await tester.pumpWidget(_wrap(const QuickProfilesCard()));
      await tester.pumpAndSettle();
      expect(find.text('Default'), findsOneWidget);
      expect(find.text('Study'), findsOneWidget);
      expect(find.text('Night'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CourseProgressCard shows 1/2 (50%) and 1.5x time', (tester) async {
      await tester.pumpWidget(_wrap(const CourseProgressCard(videos: _videos)));
      await tester.pumpAndSettle();
      expect(find.textContaining('1/2 (50%)'), findsOneWidget);
      expect(find.textContaining('1.5x'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
