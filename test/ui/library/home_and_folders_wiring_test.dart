import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart'
    hide FileConflictCheckResult;
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/library/media_action_coordinator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestPrefsNotifier extends UserPreferencesNotifier {
  _TestPrefsNotifier([this._initial = const UserPreferences()]);
  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _WiringFakeBridge extends OHPlatformBridge {
  final List<List<Map<String, dynamic>>> moveToTrashCalls = [];
  final List<List<String>> legacyDeleteCalls = [];
  final List<List<Map<String, String>>> shareMediaCalls = [];
  final List<({String parent, String name})> createFolderCalls = [];
  final List<({List<Map<String, String>> items, String target, String policy})>
      moveCalls = [];
  final List<String> folderStatsCalls = [];

  bool simulateConflictOnMove = false;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<StorageVolumeInfo>> getExternalStorageVolumesTyped() async =>
      const [
        StorageVolumeInfo(
          name: 'Internal Storage',
          path: '/storage/emulated/0',
          storageType: 'internal',
          isRemovable: false,
          isMounted: true,
          isPrimary: true,
          totalBytes: 64 * 1024 * 1024 * 1024,
          availableBytes: 24 * 1024 * 1024 * 1024,
        ),
      ];

  @override
  Future<List<Map<String, dynamic>>> getTargetFolders() async => const [
        {
          'path': '/storage/emulated/0/Movies',
          'displayName': 'Movies',
          'relativePath': 'Movies',
          'videoCount': 3,
        },
        {
          'path': '/storage/emulated/0/Download',
          'displayName': 'Download',
          'relativePath': 'Download',
          'videoCount': 0,
        },
      ];

  @override
  Future<List<DirectoryEntryInfo>> browseDirectoryEnhanced({
    required String dirPath,
    String? treeUri,
    String? parentDocumentId,
    bool includeNonMedia = false,
  }) async {
    if (dirPath == '/storage/emulated/0') {
      return const [
        DirectoryEntryInfo(
          name: 'Movies',
          path: '/storage/emulated/0/Movies',
          isDirectory: true,
          modifiedAtSec: 1700000000,
        ),
        DirectoryEntryInfo(
          name: 'Download',
          path: '/storage/emulated/0/Download',
          isDirectory: true,
          modifiedAtSec: 1700000000,
        ),
      ];
    }
    return const [];
  }

  @override
  Future<NativeFolderCreateResult> createFolder({
    required String parentPath,
    required String folderName,
    String? parentTreeUri,
    String? parentDocumentId,
  }) async {
    createFolderCalls.add((parent: parentPath, name: folderName));
    final base = parentPath.isEmpty ? '/storage/emulated/0' : parentPath;
    return NativeFolderCreateResult(
      success: true,
      path: '$base/$folderName',
      displayName: folderName,
    );
  }

  @override
  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async {
    createFolderCalls.add((parent: parentPath, name: folderName));
    final base = parentPath.isEmpty ? '/storage/emulated/0' : parentPath;
    return {
      'path': '$base/$folderName',
      'displayName': folderName,
      'relativePath': folderName,
      'videoCount': 0,
    };
  }

  @override
  Future<FileConflictCheckResult> checkFileConflicts({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
  }) async {
    if (!simulateConflictOnMove || items.isEmpty) {
      return const FileConflictCheckResult(hasConflicts: false);
    }
    final first = items.first;
    final name = first['displayName'] ?? 'video.mp4';
    return FileConflictCheckResult(
      hasConflicts: true,
      conflicts: [
        FileConflictItem(
          sourceUri: first['contentUri'] ?? '',
          sourcePath: first['filePath'] ?? '',
          displayName: name,
          existingPath: '$targetDirPath/$name',
        ),
      ],
    );
  }

  @override
  Future<NativeFileBatchResult> moveItems({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    moveCalls
        .add((items: items, target: targetDirPath, policy: conflictPolicy));
    return NativeFileBatchResult(
      success: true,
      succeededCount: items.length,
      migratedUriMap: {
        for (final it in items)
          it['contentUri'] ?? '': '${it['contentUri']}_moved',
      },
    );
  }

  @override
  Future<NativeRecycleMoveResult> moveToRecycleBin({
    required List<Map<String, dynamic>> items,
    String? opId,
  }) async {
    moveToTrashCalls.add(items);
    final now = DateTime.now().millisecondsSinceEpoch;
    final exp = VideoFileOperationMath.computeExpiresAtMs(now);
    return NativeRecycleMoveResult(
      success: true,
      succeededCount: items.length,
      stagedEntries: [
        for (var i = 0; i < items.length; i++)
          NativeRecycleStagedEntry(
            id: 'rb_$i',
            originalUri: items[i]['contentUri']?.toString() ?? '',
            originalPath: items[i]['filePath']?.toString() ?? '',
            originalParentPath:
                items[i]['originalParentPath']?.toString() ?? '',
            originalFolderName:
                items[i]['originalFolderName']?.toString() ?? '',
            displayName: items[i]['displayName']?.toString() ?? 'video.mp4',
            itemType: items[i]['itemType']?.toString() ?? 'video',
            sizeBytes: (items[i]['sizeBytes'] as num?)?.toInt() ?? 0,
            durationMs: (items[i]['durationMs'] as num?)?.toInt() ?? 0,
            stagedPath: '/app/.recycle_bin/rb_$i/video.mp4',
            metadataSnapshotJson:
                items[i]['metadataSnapshotJson']?.toString() ?? '{}',
            deletedAt: now,
            expiresAt: exp,
          ),
      ],
    );
  }

  @override
  Future<Map<String, dynamic>> deleteVideos({
    required List<Map<String, String>> items,
  }) async {
    legacyDeleteCalls
        .add(items.map((e) => e['contentUri'] ?? '').toList());
    return {
      'success': true,
      'deletedCount': items.length,
      'failedCount': 0,
      'needsApproval': false,
    };
  }

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, String>> items,
    String chooserTitle = 'Share',
  }) async {
    shareMediaCalls.add(items);
    return NativeShareResult(success: true, sharedCount: items.length);
  }

  @override
  Future<FolderStatsInfo> getFolderStats({
    required String folderPath,
    String? treeUri,
    String? documentId,
  }) async {
    folderStatsCalls.add(folderPath);
    return const FolderStatsInfo(
      videoCount: 3,
      audioCount: 0,
      subfolderCount: 1,
      totalSizeBytes: 350 * 1024 * 1024,
      modifiedAtSec: 1700000000,
    );
  }
}

class _FakeMediaSourceService extends MediaSourceService {
  _FakeMediaSourceService(super.bridge, this._videos);
  final List<VideoItem> _videos;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> requestVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => _videos;
}

List<VideoItem> _sampleVideos() => const [
      VideoItem(
        id: 1,
        contentUri: 'content://media/external/video/media/1',
        displayName: 'Hero Clip.mp4',
        title: 'Hero Clip',
        folderId: 'f_movies',
        folderName: 'Movies',
        filePath: '/storage/emulated/0/Movies/Hero Clip.mp4',
        durationMs: 100000,
        sizeBytes: 120 * 1024 * 1024,
        dateAddedSec: 1700000300,
        mimeType: 'video/mp4',
        width: 1920,
        height: 1080,
      ),
      VideoItem(
        id: 2,
        contentUri: 'content://media/external/video/media/2',
        displayName: 'Shelf Clip.mp4',
        title: 'Shelf Clip',
        folderId: 'f_movies',
        folderName: 'Movies',
        filePath: '/storage/emulated/0/Movies/Shelf Clip.mp4',
        durationMs: 200000,
        sizeBytes: 240 * 1024 * 1024,
        dateAddedSec: 1700000200,
        mimeType: 'video/mp4',
        width: 1920,
        height: 1080,
      ),
      VideoItem(
        id: 3,
        contentUri: 'content://media/external/video/media/3',
        displayName: 'Unwatched Clip.mp4',
        title: 'Unwatched Clip',
        folderId: 'f_courses',
        folderName: 'Courses',
        filePath: '/storage/emulated/0/Movies/Courses/Unwatched Clip.mp4',
        durationMs: 300000,
        sizeBytes: 80 * 1024 * 1024,
        dateAddedSec: 1700000100,
        mimeType: 'video/mp4',
        width: 1280,
        height: 720,
      ),
    ];

Future<void> _pumpWithProviders(
  WidgetTester tester, {
  required Widget child,
  required _WiringFakeBridge bridge,
  required InMemoryOHStore store,
  required List<VideoItem> videos,
  Locale locale = const Locale('en'),
  Size surfaceSize = const Size(360, 800),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dataStoreProvider.overrideWithValue(store),
        platformBridgeProvider.overrideWithValue(bridge),
        mediaSourceServiceProvider
            .overrideWithValue(_FakeMediaSourceService(bridge, videos)),
        userPreferencesProvider.overrideWith(_TestPrefsNotifier.new),
        extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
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
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('HomeLibraryScreen Wave 2E-3 wiring', () {
    testWidgets(
      'shows latest watched video as #1 in Continue Watching shelf alongside Hero Banner and renders cleanly in EN 360x800 & AR RTL 390x844',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await store.upsertHistory(
          VideoHistoriesCompanion(
            contentUri: Value(videos[0].contentUri),
            title: Value(videos[0].title),
            folderName: Value(videos[0].folderName),
            lastPositionMs: const Value(30000),
            durationMs: const Value(100000),
            lastPlayedAt: const Value(1700000500000),
          ),
        );
        await store.upsertHistory(
          VideoHistoriesCompanion(
            contentUri: Value(videos[1].contentUri),
            title: Value(videos[1].title),
            folderName: Value(videos[1].folderName),
            lastPositionMs: const Value(120000),
            durationMs: const Value(200000),
            lastPlayedAt: const Value(1700000400000),
          ),
        );

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          locale: const Locale('en'),
          surfaceSize: const Size(360, 800),
          child: HomeLibraryScreen(
            language: AppLanguage.english,
            onToggleLanguage: (_) {},
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Continue Watching'), findsOneWidget);
        final shelf = find.byKey(const Key('continue_watching_shelf'));
        expect(shelf, findsOneWidget);
        final firstCard = find.byKey(
          ValueKey('continue_watching_card_${videos[0].contentUri}'),
        );
        final secondCard = find.byKey(
          ValueKey('continue_watching_card_${videos[1].contentUri}'),
        );
        expect(firstCard, findsOneWidget);
        expect(secondCard, findsOneWidget);
        expect(
          tester.getTopLeft(firstCard).dx,
          lessThan(tester.getTopLeft(secondCard).dx),
        );

        // Re-render in Arabic RTL at 390x844
        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          locale: const Locale('ar'),
          surfaceSize: const Size(390, 844),
          child: HomeLibraryScreen(
            language: AppLanguage.arabic,
            onToggleLanguage: (_) {},
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('متابعة المشاهدة'), findsOneWidget);
        expect(
          tester.getTopLeft(firstCard).dx,
          greaterThan(tester.getTopLeft(secondCard).dx),
        );
      },
    );

    testWidgets(
      'multi-selection stays active at 0 items until explicit Close, and Select All / Deselect All toggles',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          child: HomeLibraryScreen(
            language: AppLanguage.english,
            onToggleLanguage: (_) {},
          ),
        );

        final firstCard = find.text('Unwatched Clip').first;
        await tester.ensureVisible(firstCard);
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();

        expect(find.byType(SelectionTopBar), findsOneWidget);
        expect(find.text('1 selected'), findsOneWidget);

        // Tap same item to deselect -> stays active at 0 selected!
        await tester.tap(firstCard);
        await tester.pumpAndSettle();
        expect(find.byType(SelectionTopBar), findsOneWidget);
        expect(find.text('0 selected'), findsOneWidget);

        // Tap Select All ("All") -> selects all 3
        await tester.tap(
          find.descendant(
            of: find.byType(SelectionTopBar),
            matching: find.text('All'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('3 selected'), findsOneWidget);

        // Tap Deselect All -> returns to 0 selected, stays in selection mode
        await tester.tap(find.text('Deselect All'));
        await tester.pumpAndSettle();
        expect(find.byType(SelectionTopBar), findsOneWidget);
        expect(find.text('0 selected'), findsOneWidget);

        // Explicit Close exits selection mode
        await tester.tap(
          find.descendant(
            of: find.byType(SelectionTopBar),
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SelectionTopBar), findsNothing);
      },
    );

    testWidgets(
      'Sort icon button opens showMediaSortSheet and updates videoSortConfig',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          child: HomeLibraryScreen(
            language: AppLanguage.english,
            onToggleLanguage: (_) {},
          ),
        );

        final sortBtn = find.byIcon(Icons.sort_rounded);
        await tester.ensureVisible(sortBtn);
        await tester.tap(sortBtn);
        await tester.pumpAndSettle();

        expect(find.text('Size'), findsOneWidget);
        await tester.tap(find.text('Size'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeLibraryScreen)),
        );
        expect(
          container.read(libraryProvider).videoSortConfig.field,
          MediaSortField.size,
        );
      },
    );
  });

  group('MediaActionCoordinator Wave 2E-3 flows', () {
    testWidgets(
      'Move picker supports inline Create-New-Folder, keeps sheet open, triggers conflict dialog, and calls moveItems with chosen policy',
      (tester) async {
        final bridge = _WiringFakeBridge()..simulateConflictOnMove = true;
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          child: Consumer(
            builder: (context, ref, _) => Center(
              child: ElevatedButton(
                onPressed: () => MediaActionCoordinator.openTransferVideosSheet(
                  context,
                  ref,
                  [videos.first],
                  isCopyMode: false,
                ),
                child: const Text('OpenMove'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OpenMove'));
        await tester.pumpAndSettle();

        // Inline Create New Folder inside Move picker
        final newFolderBtn = find.byIcon(Icons.create_new_folder_rounded);
        expect(newFolderBtn, findsOneWidget);
        await tester.tap(newFolderBtn);
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).last, 'NewCourse');
        await tester.tap(find.text('Apply'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(bridge.createFolderCalls.length, 1);
        expect(bridge.createFolderCalls.first.name, 'NewCourse');
        expect(find.byType(MoveToFolderBottomSheet), findsOneWidget);

        // Confirm move -> triggers conflict dialog because simulateConflictOnMove=true
        await tester.tap(find.byType(FilledButton).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Replace'), findsOneWidget);
        await tester.tap(find.text('Replace'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(bridge.moveCalls.length, 1);
        expect(bridge.moveCalls.first.policy, 'replace');
      },
    );

    testWidgets(
      'Delete routes through Recycle Bin (never hard delete) and Share invokes bridge.shareMedia',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          child: Consumer(
            builder: (context, ref, _) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () =>
                      MediaActionCoordinator.confirmDeleteVideosToRecycleBin(
                    context,
                    ref,
                    [videos.first],
                  ),
                  child: const Text('DeleteVideo'),
                ),
                ElevatedButton(
                  onPressed: () => MediaActionCoordinator.shareVideos(
                    context,
                    ref,
                    [videos.first],
                  ),
                  child: const Text('ShareVideo'),
                ),
              ],
            ),
          ),
        );

        await tester.tap(find.text('DeleteVideo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(bridge.moveToTrashCalls.length, 1);
        expect(bridge.legacyDeleteCalls, isEmpty);

        await tester.tap(find.text('ShareVideo'));
        await tester.pumpAndSettle();
        expect(bridge.shareMediaCalls.length, 1);
        expect(
          bridge.shareMediaCalls.first.first['contentUri'],
          videos.first.contentUri,
        );
      },
    );
  });

  group('FoldersScreen Wave 2E-3 wiring', () {
    testWidgets(
      'renders localized Recycle Bin tile (EN & AR RTL), opens non-blocking Folder Info, and creates nested folder in Tree View',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          locale: const Locale('en'),
          surfaceSize: const Size(360, 800),
          child: FoldersScreen(
            onOpenVault: () {},
            onOpenPlaylists: () {},
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Recycle Bin'), findsOneWidget);

        // Open Movies folder -> tap Folder Info -> calls getFolderStats
        await tester.tap(find.text('Movies').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.info_outline_rounded));
        await tester.pumpAndSettle();
        expect(bridge.folderStatsCalls, isNotEmpty);
        Navigator.of(tester.element(find.byType(FoldersScreen))).pop();
        await tester.pumpAndSettle();

        // Return to root and switch to Tree View
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tree'));
        await tester.pumpAndSettle();

        final nestedBtn = find.byIcon(Icons.create_new_folder_outlined);
        expect(nestedBtn, findsWidgets);
        await tester.tap(nestedBtn.first);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'NestedSub');
        await tester.tap(find.byType(ElevatedButton).last);
        await tester.pumpAndSettle();
        expect(bridge.createFolderCalls.last.name, 'NestedSub');
      },
    );

    testWidgets(
      'renders localized Arabic RTL Recycle Bin tile cleanly at 390x844',
      (tester) async {
        final bridge = _WiringFakeBridge();
        final store = InMemoryOHStore();
        final videos = _sampleVideos();

        await _pumpWithProviders(
          tester,
          bridge: bridge,
          store: store,
          videos: videos,
          locale: const Locale('ar'),
          surfaceSize: const Size(390, 844),
          child: FoldersScreen(
            key: const ValueKey('folders_ar'),
            onOpenVault: () {},
            onOpenPlaylists: () {},
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('سلة المحذوفات'), findsOneWidget);
      },
    );
  });
}
