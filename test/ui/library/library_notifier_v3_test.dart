import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingV3Bridge extends OHPlatformBridge {
  final List<List<Map<String, dynamic>>> moveToTrashCalls = [];
  final List<List<Map<String, dynamic>>> restoreCalls = [];
  final List<List<String>> permDeleteCalls = [];
  final List<List<String>> purgeExpiredCalls = [];
  final List<({String uri, String newName})> renameFileCalls = [];
  final List<({String folderPath, String newName})> renameFolderCalls = [];
  final List<({List<Map<String, String>> items, String target, String policy})>
      copyCalls = [];
  final List<({List<Map<String, String>> items, String target, String policy})>
      moveCalls = [];
  final List<List<ContinueWatchingWidgetItem>> widgetUpdates = [];
  int widgetClearCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    widgetUpdates.add(List<ContinueWatchingWidgetItem>.of(items));
    return true;
  }

  @override
  Future<bool> clearContinueWatchingWidget() async {
    widgetClearCalls++;
    return true;
  }

  @override
  Future<NativeRecycleMoveResult> moveToRecycleBin({
    required List<Map<String, dynamic>> items,
    String? opId,
  }) async {
    moveToTrashCalls.add(items);
    final now = DateTime.now().millisecondsSinceEpoch;
    final exp = VideoFileOperationMath.computeExpiresAtMs(now);
    final entries = <NativeRecycleStagedEntry>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final id = 'rb_${now}_$i';
      final name = item['displayName']?.toString() ?? 'video.mp4';
      entries.add(
        NativeRecycleStagedEntry(
          id: id,
          originalUri: item['contentUri']?.toString() ?? '',
          originalPath: item['filePath']?.toString() ?? '',
          originalParentPath: item['originalParentPath']?.toString() ?? '',
          originalFolderName: item['originalFolderName']?.toString() ?? '',
          displayName: name,
          itemType: item['itemType']?.toString() ?? 'video',
          sizeBytes: (item['sizeBytes'] as num?)?.toInt() ?? 0,
          durationMs: (item['durationMs'] as num?)?.toInt() ?? 0,
          stagedPath: '/app/.recycle_bin/$id/$name',
          metadataSnapshotJson: item['metadataSnapshotJson']?.toString() ?? '{}',
          deletedAt: now,
          expiresAt: exp,
        ),
      );
    }
    return NativeRecycleMoveResult(
      success: true,
      stagedEntries: entries,
      succeededCount: entries.length,
    );
  }

  @override
  Future<NativeRecycleRestoreResult> restoreFromRecycleBin({
    required List<Map<String, dynamic>> entries,
    String conflictPolicy = 'ask',
    String? fallbackDir,
    String? opId,
  }) async {
    restoreCalls.add(entries);
    return NativeRecycleRestoreResult(
      success: true,
      succeededCount: entries.length,
      restoredEntries: [
        for (final e in entries)
          NativeRecycleRestoreEntry(
            id: e['id']?.toString() ?? '',
            oldUri: e['originalUri']?.toString() ?? '',
            newUri: '${e['originalUri']}_restored',
            newPath: e['originalPath']?.toString() ?? '',
            displayName: e['displayName']?.toString() ?? '',
          ),
      ],
    );
  }

  @override
  Future<NativeRecycleDeleteResult> permanentlyDeleteStaged(
    List<String> stagedPaths,
  ) async {
    permDeleteCalls.add(stagedPaths);
    return NativeRecycleDeleteResult(
      success: true,
      deletedCount: stagedPaths.length,
      deletedPaths: stagedPaths,
    );
  }

  @override
  Future<NativeRecyclePurgeResult> purgeExpiredRecycleBin({
    required List<String> expiredStagedPaths,
    List<String> activeStagedPaths = const [],
    bool sweepOrphans = false,
  }) async {
    purgeExpiredCalls.add(expiredStagedPaths);
    return NativeRecyclePurgeResult(
      success: true,
      expiredDeletedCount: expiredStagedPaths.length,
      deletedPaths: expiredStagedPaths,
    );
  }

  @override
  Future<NativeRenameResult> renameFile({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
    String? treeUri,
  }) async {
    renameFileCalls.add((uri: contentUri, newName: newDisplayName));
    return NativeRenameResult(
      success: true,
      newUri: '${contentUri}_renamed',
      newPath: '/storage/emulated/0/Movies/$newDisplayName',
      newDisplayName: newDisplayName,
    );
  }

  @override
  Future<NativeRenameResult> renameFolderV2({
    required String folderPath,
    required String newFolderName,
    List<Map<String, String>> items = const [],
    String? treeUri,
    String? folderDocumentUri,
  }) async {
    renameFolderCalls.add((folderPath: folderPath, newName: newFolderName));
    return NativeRenameResult(
      success: true,
      newPath: '/storage/emulated/0/Movies/$newFolderName',
      newDisplayName: newFolderName,
      migratedUriMap: {
        for (final item in items)
          item['contentUri'] ?? '': '${item['contentUri']}_in_$newFolderName',
      },
    );
  }

  @override
  Future<NativeFileBatchResult> copyFiles({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    copyCalls.add((items: items, target: targetDirPath, policy: conflictPolicy));
    return NativeFileBatchResult(
      success: true,
      succeededCount: items.length,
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
    moveCalls.add((items: items, target: targetDirPath, policy: conflictPolicy));
    return NativeFileBatchResult(
      success: true,
      succeededCount: items.length,
      migratedUriMap: {
        for (final item in items)
          item['contentUri'] ?? '': '${item['contentUri']}_moved',
      },
    );
  }
}

class _MutableMediaService extends MediaSourceService {
  _MutableMediaService(super.bridge, this.videos);
  List<VideoItem> videos;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => List<VideoItem>.of(videos);
}

const _v1 = VideoItem(
  id: 1,
  contentUri: 'content://video/1',
  displayName: 'Alpha.mp4',
  title: 'Alpha',
  folderId: 'f_movies',
  folderName: 'Movies',
  durationMs: 600000,
  sizeBytes: 100000000,
  width: 1920,
  height: 1080,
  dateAddedSec: 100,
  filePath: '/storage/emulated/0/Movies/Alpha.mp4',
);

const _v2 = VideoItem(
  id: 2,
  contentUri: 'content://video/2',
  displayName: 'Beta.mp4',
  title: 'Beta',
  folderId: 'f_secret',
  folderName: 'HiddenDir',
  durationMs: 900000,
  sizeBytes: 250000000,
  width: 3840,
  height: 2160,
  dateAddedSec: 200,
  filePath: '/storage/emulated/0/HiddenDir/Beta.mp4',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('LibraryNotifier V3', () {
    test('multi-selection stays active at 0 items until explicit exit and avoids full recompute', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1, _v2]);
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final notifier = container.read(libraryProvider.notifier);
      final recomputesBefore = notifier.recomputeCountForTest;

      notifier.enterSelectionWith(_v1);
      expect(container.read(libraryProvider).isSelectionMode, isTrue);
      expect(container.read(libraryProvider).selectedUris, {'content://video/1'});

      // Unselecting the last item keeps isSelectionMode == true (Phase 3.9)
      notifier.toggleSelectVideo(_v1.contentUri);
      expect(container.read(libraryProvider).selectedUris, isEmpty);
      expect(container.read(libraryProvider).isSelectionMode, isTrue);

      // Select all -> deselect all keeps selection mode active
      notifier.selectAllVisible();
      expect(container.read(libraryProvider).selectedUris.length, 2);
      notifier.deselectAll();
      expect(container.read(libraryProvider).selectedUris, isEmpty);
      expect(container.read(libraryProvider).isSelectionMode, isTrue);

      // None of the selection toggles ran expensive _recompute()!
      expect(notifier.recomputeCountForTest, recomputesBefore);

      // Explicit exit leaves selection mode
      notifier.exitSelectionMode();
      expect(container.read(libraryProvider).isSelectionMode, isFalse);
      expect(container.read(libraryProvider).selectedUris, isEmpty);
    });

    test('deleteVideos stages to 30-day Recycle Bin, restores with metadata relink, and permanently deletes cleanly', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1, _v2]);
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      // Seed history + favorite for _v1
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: _v1.contentUri,
          title: _v1.title,
          lastPositionMs: 120000,
          durationMs: _v1.durationMs,
          lastPlayedAt: 5000,
          folderName: const Value('Movies'),
        ),
      );
      await store.toggleFavorite(_v1.contentUri);

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final notifier = container.read(libraryProvider.notifier);

      // Delete routes to Recycle Bin (NOT permanent delete)
      await notifier.deleteVideos(const [_v1]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bridge.moveToTrashCalls, hasLength(1));
      final trashed = await store.getAllRecycleBinItems();
      expect(trashed, hasLength(1));
      expect(trashed.single.originalUri, _v1.contentUri);
      expect(await store.getHistory(_v1.contentUri), isNull);
      expect(container.read(libraryProvider).trashCount, 1);

      // Restore relinks metadata to restored URI and removes Recycle Bin row
      final restoreRes = await notifier.restoreRecycleBinItems(
        trashed,
        conflictPolicy: FileConflictPolicy.keepBoth,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(restoreRes.success, isTrue);
      expect(await store.getAllRecycleBinItems(), isEmpty);
      final relinkedHistory =
          await store.getHistory('${_v1.contentUri}_restored');
      expect(relinkedHistory, isNotNull);
      expect(relinkedHistory!.lastPositionMs, 120000);

      // Re-trash and permanently delete -> physically cleans staged path + DB row
      await notifier.moveVideosToRecycleBin(const [_v2]);
      final trashedV2 = await store.getAllRecycleBinItems();
      expect(trashedV2, hasLength(1));

      final delRes = await notifier.permanentlyDeleteRecycleBinItems(trashedV2);
      expect(delRes.success, isTrue);
      expect(bridge.permDeleteCalls, hasLength(1));
      expect(await store.getAllRecycleBinItems(), isEmpty);
    });

    test('purgeExpiredRecycleBin removes only expired entries and passes active paths for orphan protection', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1]);

      final now = DateTime.now().millisecondsSinceEpoch;
      await store.upsertRecycleBinItems([
        RecycleBinItemsCompanion.insert(
          id: 'expired_1',
          originalUri: 'content://video/old',
          originalPath: '/Movies/old.mp4',
          originalParentPath: '/Movies',
          originalFolderName: 'Movies',
          displayName: 'old.mp4',
          itemType: 'video',
          stagedPath: '/trash/expired_1/old.mp4',
          deletedAt: now - 40 * 86400000,
          expiresAt: now - 10 * 86400000,
        ),
        RecycleBinItemsCompanion.insert(
          id: 'fresh_1',
          originalUri: 'content://video/fresh',
          originalPath: '/Movies/fresh.mp4',
          originalParentPath: '/Movies',
          originalFolderName: 'Movies',
          displayName: 'fresh.mp4',
          itemType: 'video',
          stagedPath: '/trash/fresh_1/fresh.mp4',
          deletedAt: now - 2 * 86400000,
          expiresAt: now + 28 * 86400000,
        ),
      ]);

      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final remaining = await store.getAllRecycleBinItems();
      expect(remaining, hasLength(1));
      expect(remaining.single.id, 'fresh_1');
      expect(bridge.purgeExpiredCalls.last, ['/trash/expired_1/old.mp4']);
    });

    test('renameVideo, copyVideosToFolder, moveVideosToFolder migrate DB metadata and trigger widget sync', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1, _v2]);
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: _v1.contentUri,
          title: _v1.title,
          lastPositionMs: 30000,
          durationMs: _v1.durationMs,
          lastPlayedAt: 9000,
          folderName: const Value('Movies'),
        ),
      );

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final notifier = container.read(libraryProvider.notifier);

      final renameRes = await notifier.renameVideo(_v1, 'Alpha Director Cut');
      expect(renameRes.ok, isTrue);
      expect(renameRes.usedAlias, isFalse);
      final migrated = await store.getHistory('${_v1.contentUri}_renamed');
      expect(migrated, isNotNull);
      expect(migrated!.title, 'Alpha Director Cut');
      expect(bridge.widgetUpdates, isNotEmpty);

      final copyRes = await notifier.copyVideosToFolder(
        const [_v2],
        '/storage/emulated/0/Download',
        conflictPolicy: FileConflictPolicy.skip,
      );
      expect(copyRes.success, isTrue);
      expect(bridge.copyCalls.single.policy, 'skip');

      final moveRes = await notifier.moveVideosToFolder(
        const [_v2],
        '/storage/emulated/0/Download',
        conflictPolicy: FileConflictPolicy.replace,
      );
      expect(moveRes.success, isTrue);
      expect(bridge.moveCalls.single.policy, 'replace');
    });

    test('excluded folders are consistently hidden from favorites, playlists, smartPlaylists, and continueWatching', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1, _v2]);
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      await store.toggleFavorite(_v1.contentUri);
      await store.toggleFavorite(_v2.contentUri);
      final plId = await store.createPlaylist('Favorites Mix');
      await store.addVideosToPlaylist(plId, [_v1.contentUri, _v2.contentUri]);
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: _v2.contentUri,
          title: _v2.title,
          lastPositionMs: 40000,
          durationMs: _v2.durationMs,
          lastPlayedAt: 9000,
          folderName: const Value('HiddenDir'),
        ),
      );
      await store.upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: _v2.folderId,
          folderName: _v2.folderName,
          isExcluded: const Value(true),
        ),
      );

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final state = container.read(libraryProvider);
      expect(state.favoriteVideos.map((v) => v.contentUri), [_v1.contentUri]);
      expect(state.playlists.single.videos.map((v) => v.contentUri), [_v1.contentUri]);
      expect(state.continueWatching, isEmpty);
      final smartUris = state.smartPlaylists
          .expand((sp) => sp.videos.map((v) => v.contentUri))
          .toSet();
      expect(smartUris, isNot(contains(_v2.contentUri)));
    });

    test('5-second playback watch-time ticks do NOT trigger LibraryNotifier._recompute()', () async {
      final store = InMemoryOHStore();
      final bridge = _RecordingV3Bridge();
      final media = _MutableMediaService(bridge, const [_v1]);
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
          mediaSourceServiceProvider.overrideWithValue(media),
        ],
      );
      addTearDown(container.dispose);

      container.read(libraryProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final notifier = container.read(libraryProvider.notifier);
      final countBefore = notifier.recomputeCountForTest;

      // Simulate 5-second watch-time & time-saved ticks during video playback
      final extNotifier = container.read(extendedMetadataProvider.notifier);
      extNotifier.recordActualWatchTime(seconds: 5, folderId: _v1.folderId);
      extNotifier.recordActualWatchTime(seconds: 5, folderId: _v1.folderId);
      extNotifier.addTimeSavedSeconds(3);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(notifier.recomputeCountForTest, countBefore);
    });
  });
}
