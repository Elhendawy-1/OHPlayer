import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/selection/selection_controller.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/library/recycle_bin_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecycleBinTestBridge extends OHPlatformBridge {
  int restoreCalls = 0;
  int permanentDeleteCalls = 0;
  final List<String> restoredIds = [];
  final List<String> deletedStagedPaths = [];

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<Map<String, dynamic>>> scanLocalVideos() async => const [];

  @override
  Future<NativeRecycleRestoreResult> restoreFromRecycleBin({
    required List<Map<String, dynamic>> entries,
    String conflictPolicy = 'ask',
    String? fallbackDir,
    String? opId,
  }) async {
    restoreCalls++;
    for (final i in entries) {
      restoredIds.add(i['id']?.toString() ?? '');
    }
    return NativeRecycleRestoreResult(
      success: true,
      succeededCount: entries.length,
      restoredEntries: [
        for (final i in entries)
          NativeRecycleRestoreEntry(
            id: i['id']?.toString() ?? '',
            oldUri: i['originalUri']?.toString() ?? '',
            newUri: i['originalUri']?.toString() ?? '',
            newPath: i['originalPath']?.toString() ?? '',
            displayName: i['displayName']?.toString() ?? '',
          ),
      ],
    );
  }

  @override
  Future<NativeRecycleDeleteResult> permanentlyDeleteStaged(
    List<String> stagedPaths,
  ) async {
    permanentDeleteCalls++;
    deletedStagedPaths.addAll(stagedPaths);
    return NativeRecycleDeleteResult(
      success: true,
      deletedCount: stagedPaths.length,
      deletedPaths: stagedPaths,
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
}

Widget _wrap(
  Widget child, {
  Locale locale = const Locale('en'),
  InMemoryOHStore? store,
  OHPlatformBridge? bridge,
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store ?? InMemoryOHStore()),
      if (bridge != null) platformBridgeProvider.overrideWithValue(bridge),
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Selection Bars (Active at 0 Selected, Select All <-> Deselect All)', () {
    testWidgets('SelectionTopBar & SelectionBottomActionBar disable batch actions at 0 without exiting', (tester) async {
      final controller = SelectionController()..enterWith('a');
      addTearDown(controller.dispose);
      var moveCalls = 0;
      var shareCalls = 0;
      var copyCalls = 0;
      var closed = false;

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              SelectionTopBar(
                selectedCount: controller.count,
                controller: controller,
                totalVisibleCount: 2,
                onClose: () {
                  closed = true;
                  controller.exit();
                },
                onSelectAll: () => controller.selectAll(const ['a', 'b']),
                onDeselectAll: controller.deselectAll,
              ),
              const Spacer(),
              SelectionBottomActionBar(
                controller: controller,
                onShare: () => shareCalls++,
                onCopy: () => copyCalls++,
                onMove: () => moveCalls++,
                onVault: () {},
                onDelete: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);

      await tester.tap(find.text('Deselect All'));
      await tester.pump();
      expect(find.text('0 selected'), findsOneWidget);
      expect(controller.isSelectionMode, isTrue);

      // Batch buttons must be disabled at 0 selected.
      await tester.tap(find.text('Share'));
      await tester.tap(find.text('Copy'));
      await tester.tap(find.text('Move'));
      await tester.pump();
      expect(shareCalls, 0);
      expect(copyCalls, 0);
      expect(moveCalls, 0);

      // Re-select via All -> buttons re-enable.
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.tap(find.text('Share'));
      await tester.tap(find.text('Copy'));
      await tester.tap(find.text('Move'));
      await tester.pump();
      expect(shareCalls, 1);
      expect(copyCalls, 1);
      expect(moveCalls, 1);

      // Explicit close exits selection mode.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(closed, isTrue);
      expect(controller.isSelectionMode, isFalse);
    });
  });

  group('MoveToFolderBottomSheet Phase 3.5 Browser & Inline Create Folder', () {
    testWidgets('Create New Folder inside picker keeps sheet open, refreshes, auto-selects, and confirms without leaving', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final subFoldersByDir = <String, List<TargetFolderOption>>{
        '/storage/emulated/0': [
          const TargetFolderOption(
            path: '/storage/emulated/0/Movies',
            displayName: 'Movies',
            relativePath: 'Movies',
          ),
          const TargetFolderOption(
            path: '/storage/emulated/0/BlockedFolder',
            displayName: 'BlockedFolder',
            relativePath: 'BlockedFolder',
          ),
        ],
        '/storage/emulated/0/Movies': [
          const TargetFolderOption(
            path: '/storage/emulated/0/Movies/Action',
            displayName: 'Action',
            relativePath: 'Movies/Action',
          ),
        ],
        '/storage/USB1': [
          const TargetFolderOption(
            path: '/storage/USB1/Trips',
            displayName: 'Trips',
            relativePath: 'Trips',
            treeUri: 'content://ext/tree/USB1',
            isExternal: true,
          ),
        ],
      };

      TargetFolderOption? confirmed;
      String? createdParentPath;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => MoveToFolderBottomSheet(
                      folders: const [],
                      excludeSubtreePath: '/storage/emulated/0/BlockedFolder',
                      storageVolumes: const [
                        StorageVolumeInfo(
                          name: 'Internal Storage',
                          path: '/storage/emulated/0',
                          isPrimary: true,
                        ),
                        StorageVolumeInfo(
                          name: 'USB Drive',
                          path: '/storage/USB1',
                          isPrimary: false,
                          isRemovable: true,
                          treeUri: 'content://ext/tree/USB1',
                        ),
                      ],
                      loadChildren: (dirPath, _) async =>
                          subFoldersByDir[dirPath] ?? const [],
                      onCreateFolderInCurrent: (parentPath, treeUri, name) async {
                        createdParentPath = parentPath;
                        final created = TargetFolderOption(
                          path: '$parentPath/$name',
                          displayName: name,
                          relativePath: 'Movies/$name',
                          treeUri: treeUri,
                        );
                        subFoldersByDir[parentPath] = [
                          ...(subFoldersByDir[parentPath] ?? const []),
                          created,
                        ];
                        return created;
                      },
                      onSelectFolder: (_) {},
                      onCreateFolderAndMove: (_, _) {},
                      onConfirm: (target) => confirmed = target,
                    ),
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      // Self/excluded subtree is blocked.
      expect(find.text('BlockedFolder'), findsNothing);
      expect(find.text('Movies'), findsWidgets);

      // Switch to external USB volume and back to Internal.
      await tester.tap(find.text('USB Drive'));
      await tester.pumpAndSettle();
      expect(find.text('Trips'), findsWidgets);
      await tester.tap(find.text('Internal Storage'));
      await tester.pumpAndSettle();

      // Navigate into Movies subfolder via chevron button.
      await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Action'), findsOneWidget);

      // Create new folder directly inside Movies.
      await tester.tap(find.text('New Folder Here'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sci-Fi');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      // Sheet MUST remain open, show new folder, and auto-select it for confirm!
      expect(createdParentPath, '/storage/emulated/0/Movies');
      expect(find.byType(MoveToFolderBottomSheet), findsOneWidget);
      expect(find.text('Sci-Fi'), findsOneWidget);
      expect(find.text('Move · Sci-Fi'), findsOneWidget);

      // Tap confirm -> pops and delivers newly created folder.
      await tester.tap(find.text('Move · Sci-Fi'));
      await tester.pumpAndSettle();
      expect(confirmed?.path, '/storage/emulated/0/Movies/Sci-Fi');
      expect(tester.takeException(), isNull);
    });
  });

  group('RecycleBinScreen (SQLite Stream, Multi-Select at 0, Restore Conflicts & Confirmations)', () {
    testWidgets('renders SQLite RecycleBinItems in EN & AR RTL with type icons, external badge, and 30-day countdown', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = InMemoryOHStore();
      addTearDown(store.close);
      const nowMs = 1700000000000;
      const deletedAt = nowMs - (3 * 24 * 60 * 60 * 1000);

      await store.upsertRecycleBinItems([
        RecycleBinItemsCompanion.insert(
          id: 'rb_1',
          originalUri: 'content://ext/1',
          originalPath: '/storage/USB1/Movies/dune.mkv',
          originalParentPath: '/storage/USB1/Movies',
          originalFolderName: 'Movies',
          displayName: 'dune.mkv',
          itemType: 'video',
          sizeBytes: const Value(50 * 1024 * 1024),
          storageVolumeId: const Value('USB-128'),
          storageTreeUri: const Value('content://ext/tree/USB-128'),
          stagedPath: '/app/.recycle_bin/rb_1/dune.mkv',
          deletedAt: deletedAt,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(deletedAt),
        ),
        RecycleBinItemsCompanion.insert(
          id: 'rb_2',
          originalUri: 'content://media/audio/2',
          originalPath: '/storage/emulated/0/Podcasts/ep1.mp3',
          originalParentPath: '/storage/emulated/0/Podcasts',
          originalFolderName: 'Podcasts',
          displayName: 'ep1.mp3',
          itemType: 'audio',
          sizeBytes: const Value(5 * 1024 * 1024),
          stagedPath: '/app/.recycle_bin/rb_2/ep1.mp3',
          deletedAt: deletedAt - 1000,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(deletedAt - 1000),
        ),
      ]);

      await tester.pumpWidget(
        _wrap(
          const RecycleBinScreen(nowMs: nowMs),
          store: store,
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Recycle Bin'), findsOneWidget);
      expect(find.text('dune.mkv'), findsOneWidget);
      expect(find.text('ep1.mp3'), findsOneWidget);
      expect(find.text('USB-128'), findsOneWidget);
      expect(find.text('OH Player Trash'), findsNWidgets(2));
      expect(find.text('Device Gallery Trash'), findsNothing);
      expect(find.textContaining('27 days left'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      // Arabic RTL render at 360x800 with zero overflow
      await tester.pumpWidget(
        _wrap(
          const RecycleBinScreen(nowMs: nowMs),
          store: store,
          locale: const Locale('ar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('سلة المحذوفات'), findsOneWidget);
      expect(find.text('dune.mkv'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('multi-select stays active at 0, handles conflict dialog on restore, confirms delete forever & empty bin', (tester) async {
      const nowMs = 1700000000000;
      final items = [
        RecycleBinEntryView(
          id: 'id_1',
          displayName: 'video_a.mp4',
          itemType: RecycleBinItemType.video,
          originalLocation: 'Movies',
          sizeBytes: 10 * 1024 * 1024,
          deletedAtMs: nowMs,
          expiresAtMs: VideoFileOperationMath.computeExpiresAtMs(nowMs),
        ),
        RecycleBinEntryView(
          id: 'id_2',
          displayName: 'CourseFolder',
          itemType: RecycleBinItemType.folder,
          originalLocation: 'Courses',
          sizeBytes: 25 * 1024 * 1024,
          deletedAtMs: nowMs - 1000,
          expiresAtMs: VideoFileOperationMath.computeExpiresAtMs(nowMs - 1000),
        ),
      ];

      final restorePolicies = <FileConflictPolicy>[];
      var deleteCalls = 0;
      var emptyCalls = 0;
      final selCtrl = SelectionController();
      addTearDown(selCtrl.dispose);

      await tester.pumpWidget(
        _wrap(
          RecycleBinScreen(
            items: items,
            nowMs: nowMs,
            selectionController: selCtrl,
            onRestore: (entries, {conflictPolicy = FileConflictPolicy.ask, restoreToFallback = false}) async {
              restorePolicies.add(conflictPolicy);
              if (conflictPolicy == FileConflictPolicy.ask) {
                return RecycleBinRestoreOutcome(
                  status: RecycleBinRestoreStatus.conflict,
                  conflictingNames: entries.map((e) => e.displayName).toList(),
                );
              }
              return RecycleBinRestoreOutcome(
                status: RecycleBinRestoreStatus.restored,
                restoredCount: entries.length,
              );
            },
            onDeleteForever: (entries) async {
              deleteCalls += entries.length;
              return entries.length;
            },
            onEmptyBin: () async {
              emptyCalls++;
              return items.length;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Long-press enters multi-select.
      await tester.longPress(find.text('video_a.mp4'));
      await tester.pumpAndSettle();
      expect(selCtrl.isSelectionMode, isTrue);
      expect(find.text('1 selected'), findsOneWidget);

      // Tapping again drops count to 0 but keeps selection mode active!
      await tester.tap(find.text('video_a.mp4'));
      await tester.pumpAndSettle();
      expect(selCtrl.isSelectionMode, isTrue);
      expect(find.text('0 selected'), findsOneWidget);

      // Select All -> tap Restore Selected -> conflict dialog -> Keep Both.
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Restore Selected'));
      await tester.pumpAndSettle();
      expect(find.text('Name Conflict'), findsOneWidget);
      await tester.tap(find.text('Keep Both'));
      await tester.pumpAndSettle();

      expect(restorePolicies, [FileConflictPolicy.ask, FileConflictPolicy.keepBoth]);
      expect(selCtrl.isSelectionMode, isFalse);

      // Single item Delete Forever shows destructive confirmation dialog.
      await tester.tap(find.byTooltip('Delete Forever').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete Forever?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete Forever'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 1);

      // Empty Bin requires destructive confirmation.
      await tester.tap(find.text('Empty Bin'));
      await tester.pumpAndSettle();
      expect(find.text('Empty Recycle Bin?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Empty Bin'));
      await tester.pumpAndSettle();
      expect(emptyCalls, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'default RecycleBinScreen() without callbacks routes Restore, Delete Forever & Empty Bin through LibraryNotifier + native bridge (C1)',
      (tester) async {
        const nowMs = 1700000000000;
        final store = InMemoryOHStore();
        final bridge = _RecycleBinTestBridge();
        addTearDown(store.close);
        addTearDown(bridge.dispose);

        await store.upsertRecycleBinItems([
          RecycleBinItemsCompanion.insert(
            id: 'rb_c1_a',
            originalUri: 'content://media/video/1',
            originalPath: '/storage/emulated/0/Movies/alpha.mp4',
            originalParentPath: '/storage/emulated/0/Movies',
            originalFolderName: 'Movies',
            displayName: 'alpha.mp4',
            itemType: 'video',
            sizeBytes: const Value(5 * 1024 * 1024),
            stagedPath: '/app/.recycle_bin/rb_c1_a',
            deletedAt: nowMs,
            expiresAt: VideoFileOperationMath.computeExpiresAtMs(nowMs),
          ),
          RecycleBinItemsCompanion.insert(
            id: 'rb_c1_b',
            originalUri: 'content://media/video/2',
            originalPath: '/storage/emulated/0/Movies/beta.mp4',
            originalParentPath: '/storage/emulated/0/Movies',
            originalFolderName: 'Movies',
            displayName: 'beta.mp4',
            itemType: 'video',
            sizeBytes: const Value(7 * 1024 * 1024),
            stagedPath: '/app/.recycle_bin/rb_c1_b',
            deletedAt: nowMs - 1000,
            expiresAt: VideoFileOperationMath.computeExpiresAtMs(nowMs - 1000),
          ),
          RecycleBinItemsCompanion.insert(
            id: 'rb_c1_c',
            originalUri: 'content://media/video/3',
            originalPath: '/storage/emulated/0/Movies/gamma.mp4',
            originalParentPath: '/storage/emulated/0/Movies',
            originalFolderName: 'Movies',
            displayName: 'gamma.mp4',
            itemType: 'video',
            sizeBytes: const Value(9 * 1024 * 1024),
            stagedPath: '/app/.recycle_bin/rb_c1_c',
            deletedAt: nowMs - 2000,
            expiresAt: VideoFileOperationMath.computeExpiresAtMs(nowMs - 2000),
          ),
        ]);

        await tester.pumpWidget(
          _wrap(
            const RecycleBinScreen(nowMs: nowMs),
            store: store,
            bridge: bridge,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Default Restore calls native bridge via LibraryNotifier
        await tester.tap(find.byTooltip('Restore').first);
        await tester.pumpAndSettle();
        expect(bridge.restoreCalls, 1);
        expect(bridge.restoredIds, ['rb_c1_a']);
        expect((await store.getAllRecycleBinItems()).length, 2);

        // 2. Default Delete Forever calls permanentlyDeleteStaged via LibraryNotifier
        final delBtnFinder = find
            .widgetWithIcon(IconButton, Icons.delete_forever_rounded)
            .first;
        final delBtn = tester.widget<IconButton>(delBtnFinder);
        expect(delBtn.onPressed, isNotNull);
        await tester.tap(delBtnFinder);
        await tester.pumpAndSettle();
        expect(find.text('Delete Forever?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete Forever'));
        await tester.pumpAndSettle();
        expect(bridge.permanentDeleteCalls, 1);
        expect(bridge.deletedStagedPaths, contains('/app/.recycle_bin/rb_c1_b'));

        // 3. Default Empty Bin calls LibraryNotifier.emptyRecycleBin()
        await tester.tap(find.text('Empty Bin'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Empty Bin'));
        await tester.pumpAndSettle();
        expect(bridge.permanentDeleteCalls, 2);
        expect(bridge.deletedStagedPaths, contains('/app/.recycle_bin/rb_c1_c'));
        expect(await store.getAllRecycleBinItems(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('distinguishes Device Gallery Trash (native_mediastore) from OH Player Trash (app_staged)', (tester) async {
      const nowMs = 1700000000000;
      final store = InMemoryOHStore();
      addTearDown(store.close);

      await store.upsertRecycleBinItems([
        RecycleBinItemsCompanion.insert(
          id: 'rb_native_1',
          originalUri: 'content://media/external/video/media/42',
          originalPath: '/storage/emulated/0/DCIM/camera.mp4',
          originalParentPath: '/storage/emulated/0/DCIM',
          originalFolderName: 'DCIM',
          displayName: 'camera.mp4',
          itemType: 'video',
          sizeBytes: const Value(12 * 1024 * 1024),
          stagedPath: '',
          trashMode: const Value('native_mediastore'),
          deletedAt: nowMs,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(nowMs),
        ),
        RecycleBinItemsCompanion.insert(
          id: 'rb_staged_1',
          originalUri: 'content://com.android.externalstorage.documents/tree/USB/doc/1',
          originalPath: '/storage/USB1/Movies/movie.mkv',
          originalParentPath: '/storage/USB1/Movies',
          originalFolderName: 'Movies',
          displayName: 'movie.mkv',
          itemType: 'video',
          sizeBytes: const Value(20 * 1024 * 1024),
          stagedPath: '/app/.recycle_bin/rb_staged_1/movie.mkv',
          trashMode: const Value('app_staged'),
          deletedAt: nowMs - 1000,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(nowMs - 1000),
        ),
      ]);

      await tester.pumpWidget(
        _wrap(
          const RecycleBinScreen(nowMs: nowMs),
          store: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('camera.mp4'), findsOneWidget);
      expect(find.text('movie.mkv'), findsOneWidget);
      expect(find.text('Device Gallery Trash'), findsOneWidget);
      expect(find.text('OH Player Trash'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
