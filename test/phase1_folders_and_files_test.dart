import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/folder_tree_builder.dart';
import 'package:oh_player/data/media/storage_cleaner_analyzer.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/oh_dialogs.dart';
import 'package:oh_player/ui/folders/folder_settings_sheet.dart';
import 'package:oh_player/ui/folders/folder_tree_view.dart';
import 'package:oh_player/ui/folders/storage_cleaner_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

const _sampleVideos = [
  VideoItem(
    id: 1,
    contentUri: 'qa://movies/a.mkv',
    displayName: 'A.mkv',
    title: 'Movie A',
    folderId: 'movies',
    folderName: 'Movies',
    durationMs: 60000,
    sizeBytes: 50000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/x-matroska',
    dateAddedSec: 200,
    filePath: '/storage/emulated/0/Movies/A.mkv',
    isCompleted: true,
  ),
  VideoItem(
    id: 2,
    contentUri: 'qa://downloads/a_copy.mkv',
    displayName: 'A_copy.mkv',
    title: 'Movie A Copy',
    folderId: 'downloads',
    folderName: 'Download',
    durationMs: 60000,
    sizeBytes: 50000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/x-matroska',
    dateAddedSec: 150,
    filePath: '/storage/emulated/0/Download/A_copy.mkv',
  ),
  VideoItem(
    id: 3,
    contentUri: 'qa://courses/l1.mp4',
    displayName: 'L1.mp4',
    title: 'Lecture 1',
    folderId: 'courses',
    folderName: 'Courses',
    durationMs: 120000,
    sizeBytes: 10000000,
    width: 1280,
    height: 720,
    mimeType: 'video/mp4',
    dateAddedSec: 100,
    filePath: '/storage/emulated/0/Courses/Flutter/Section 01/L1.mp4',
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 1: Domain Engines & ExtendedMetadataStore', () {
    test('ExtendedMetadataNotifier updates pin, tag, alias, presets, trash & backup', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final n = container.read(extendedMetadataProvider.notifier);
      n.setFolderPinned('courses', true);
      n.setFolderTag('courses', FolderTag.course);
      n.setFolderAlias('courses', 'My Courses');
      n.updateFolderPresets(
        'courses',
        defaultSpeed: 1.5,
        autoSkipSilence: true,
        preferredAudioLang: 'ar',
        preferredSubLang: 'en',
      );
      n.setVideoAlias('qa://movies/a.mkv', 'Clean Movie A');

      final st = container.read(extendedMetadataProvider);
      final folder = st.folderFor('courses');
      expect(folder.isPinned, isTrue);
      expect(folder.tag, FolderTag.course);
      expect(folder.customDisplayName, 'My Courses');
      expect(folder.defaultSpeed, 1.5);
      expect(folder.autoSkipSilence, isTrue);
      expect(folder.preferredAudioLang, 'ar');
      expect(folder.preferredSubLang, 'en');
      expect(st.videoFor('qa://movies/a.mkv')?.customTitle, 'Clean Movie A');

      // Backup round-trip
      final backup = n.exportBackupMap();
      final restored = ExtendedMetadataState.fromBackupJson(backup);
      expect(restored.folderFor('courses').defaultSpeed, 1.5);
      expect(restored.videoFor('qa://movies/a.mkv')?.customTitle, 'Clean Movie A');
    });

    test('FolderTreeBuilder creates nested hierarchy and resolves breadcrumbs', () {
      final root = FolderTreeBuilder.build(_sampleVideos);
      expect(root.children.map((c) => c.name), containsAll(['Courses', 'Download', 'Movies']));

      final sec1 = FolderTreeBuilder.findNodeByPath(
        root,
        const ['Courses', 'Flutter', 'Section 01'],
      );
      expect(sec1.name, 'Section 01');
      expect(sec1.directVideos.length, 1);
      expect(sec1.totalSizeBytes, 10000000);
    });

    test('StorageCleanerAnalyzer finds duplicates, largest files, and watched videos', () {
      final report = StorageCleanerAnalyzer.analyze(_sampleVideos);
      expect(report.duplicateGroups.length, 1);
      expect(report.duplicateGroups.first.reclaimableBytes, 50000000);
      expect(report.largestVideos.first.sizeBytes, 50000000);
      expect(report.watchedVideos.length, 1);
      expect(report.totalWatchedReclaimableBytes, 50000000);
    });
  });

  group('Phase 1: UI Widgets (EN & AR RTL)', () {
    testWidgets('FolderTreeView navigates into nested subfolder via breadcrumb', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          FolderTreeView(
            videos: _sampleVideos,
            folders: const [],
            onPlayVideo: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Courses'), findsOneWidget);
      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      expect(find.text('Flutter'), findsOneWidget);
      await tester.tap(find.text('Flutter'));
      await tester.pumpAndSettle();
      expect(find.text('Section 01'), findsOneWidget);
      await tester.tap(find.text('Section 01'));
      await tester.pumpAndSettle();
      expect(find.text('Lecture 1'), findsOneWidget);
    });

    testWidgets('FolderSettingsSheet renders in Arabic RTL cleanly', (tester) async {
      const folder = FolderSummary(
        folderId: 'courses',
        folderName: 'Courses',
        videoCount: 4,
        totalDurationMs: 240000,
        totalSizeBytes: 50000000,
        coverUri: null,
        isExcluded: false,
        customSkipIntroSec: 30,
      );
      await tester.pumpWidget(
        _wrapApp(
          FolderSettingsSheet(
            folder: folder,
            onToggleExcluded: () {},
            onSkipIntroChanged: (_) {},
            onRenameFolder: (_) {},
            onDeleteFolder: (_) {},
          ),
          locale: const Locale('ar'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('قواعد التشغيل التلقائية'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('إدارة المجلد'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('إدارة المجلد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StorageCleanerScreen renders 3 tabs cleanly', (tester) async {
      await tester.pumpWidget(_wrapApp(const StorageCleanerScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Storage Cleaner'), findsOneWidget);
      expect(find.textContaining('Duplicates'), findsOneWidget);
      expect(find.text('Largest'), findsOneWidget);
      expect(find.textContaining('Watched'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OhDangerDoubleConfirmDialog gates deleteAll when acknowledge required', (tester) async {
      FolderDeleteChoice? result;
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await OhDangerDoubleConfirmDialog.show(
                  context,
                  title: 'Delete Folder?',
                  summary: '5 videos · 2 GB',
                  emptyOnlyLabel: 'Empty only',
                  deleteAllLabel: 'Delete all',
                  cancelLabel: 'Cancel',
                  acknowledgeLabel: 'I understand',
                  requireAcknowledge: true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Initially disabled until acknowledged
      await tester.tap(find.text('Delete all'));
      await tester.pumpAndSettle();
      expect(result, isNull);

      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete all'));
      await tester.pumpAndSettle();
      expect(result, FolderDeleteChoice.deleteAll);
    });
  });
}
