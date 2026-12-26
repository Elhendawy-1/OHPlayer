import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/widget/continue_watching_widget_sync_service.dart';

class _RecordingWidgetBridge extends OHPlatformBridge {
  final List<
      ({
        List<ContinueWatchingWidgetItem> items,
        int maxItems,
        int? accentColorInt,
      })> updates = [];
  int clearCalls = 0;

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    updates.add((
      items: List<ContinueWatchingWidgetItem>.of(items),
      maxItems: maxItems,
      accentColorInt: accentColorInt,
    ));
    return true;
  }

  @override
  Future<bool> clearContinueWatchingWidget() async {
    clearCalls++;
    return true;
  }
}

VideoHistoriesCompanion _history({
  required String uri,
  required String title,
  required int positionMs,
  required int durationMs,
  required int lastPlayedAt,
  bool isCompleted = false,
  String mediaType = 'video',
  String folderName = '',
}) {
  return VideoHistoriesCompanion(
    contentUri: Value(uri),
    title: Value(title),
    lastPositionMs: Value(positionMs),
    durationMs: Value(durationMs),
    lastPlayedAt: Value(lastPlayedAt),
    isCompleted: Value(isCompleted),
    mediaType: Value(mediaType),
    folderName: Value(folderName),
  );
}

void main() {
  late InMemoryOHStore store;
  late _RecordingWidgetBridge bridge;

  setUp(() {
    store = InMemoryOHStore();
    bridge = _RecordingWidgetBridge();
  });

  tearDown(() async {
    bridge.dispose();
    await store.close();
  });

  group('ContinueWatchingWidgetSyncService', () {
    test('combines video and audio history ordered by lastPlayedAt desc', () async {
      await store.upsertHistory(_history(
        uri: 'content://video/1',
        title: 'Episode 1',
        positionMs: 120000,
        durationMs: 600000,
        lastPlayedAt: 1000,
        mediaType: 'video',
        folderName: 'Series',
      ));
      await store.upsertHistory(_history(
        uri: 'content://audio/2',
        title: 'Podcast Ep 42',
        positionMs: 45000,
        durationMs: 900000,
        lastPlayedAt: 3000,
        mediaType: 'audio',
        folderName: 'Podcasts',
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/3',
        title: 'Movie Night',
        positionMs: 600000,
        durationMs: 3600000,
        lastPlayedAt: 2000,
        mediaType: 'video',
        folderName: 'Movies',
      ));

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
        readMaxItems: () => 5,
        readAccentColorInt: () => 0xFF4C9AFF,
      );
      addTearDown(svc.dispose);

      await svc.syncNow(force: true);

      expect(bridge.clearCalls, 0);
      expect(bridge.updates, hasLength(1));
      final pushed = bridge.updates.single;
      expect(pushed.maxItems, 5);
      expect(pushed.accentColorInt, 0xFF4C9AFF);
      expect(
        pushed.items.map((e) => (e.uri, e.mediaType, e.folderName)).toList(),
        [
          ('content://audio/2', 'audio', 'Podcasts'),
          ('content://video/3', 'video', 'Movies'),
          ('content://video/1', 'video', 'Series'),
        ],
      );
    });

    test('excludes completed (>= 95% and isCompleted) and zero-position items', () async {
      await store.upsertHistory(_history(
        uri: 'content://video/completed_flag',
        title: 'Done Flag',
        positionMs: 50000,
        durationMs: 100000,
        lastPlayedAt: 5000,
        isCompleted: true,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/almost_done',
        title: '95 Percent',
        positionMs: 95000,
        durationMs: 100000,
        lastPlayedAt: 4000,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/not_started',
        title: 'Zero Position',
        positionMs: 0,
        durationMs: 100000,
        lastPlayedAt: 3000,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/in_progress',
        title: 'Still Watching',
        positionMs: 94999,
        durationMs: 100000,
        lastPlayedAt: 2000,
        folderName: 'Cinema',
      ));

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
      );
      addTearDown(svc.dispose);

      final items = await svc.buildWidgetItems();
      expect(items, hasLength(1));
      expect(items.single.uri, 'content://video/in_progress');
    });

    test('strictly excludes vaulted, vault-locked folder, trashed, and excluded folder items', () async {
      await store.upsertHistory(_history(
        uri: 'content://video/vault_item',
        title: 'Secret Video',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 9000,
        folderName: 'Personal',
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/locked_folder_item',
        title: 'Locked Folder Video',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 8000,
        folderName: 'PrivateFolder',
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/recycled_item',
        title: 'Recycled Video',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 7000,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/recycled_folder_child',
        title: 'Child Of Trashed Folder',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 6500,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/legacy_trashed',
        title: 'Legacy Trash',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 6000,
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/hidden_video',
        title: 'Hidden Folder Video',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 5000,
        folderName: 'HiddenVideos',
      ));
      await store.upsertHistory(_history(
        uri: 'content://audio/hidden_audio',
        title: 'Hidden Audio',
        positionMs: 10000,
        durationMs: 100000,
        lastPlayedAt: 4000,
        mediaType: 'audio',
        folderName: 'VoiceNotes',
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/public_ok',
        title: 'Public Documentary',
        positionMs: 30000,
        durationMs: 100000,
        lastPlayedAt: 1000,
        folderName: 'Docs',
      ));

      await store.addVaultEntry(VaultEntriesCompanion(
        contentUri: const Value('content://video/vault_item'),
        title: const Value('Secret Video'),
        durationMs: const Value(100000),
        addedAt: const Value(9000),
      ));

      await store.upsertRecycleBinItem(RecycleBinItemsCompanion(
        id: const Value('rb_1'),
        originalUri: const Value('content://video/recycled_item'),
        originalPath: const Value('/storage/emulated/0/Movies/recycled.mp4'),
        originalParentPath: const Value('/storage/emulated/0/Movies'),
        originalFolderName: const Value('Movies'),
        displayName: const Value('recycled.mp4'),
        itemType: const Value('video'),
        stagedPath: const Value('/data/recycle/rb_1/recycled.mp4'),
        deletedAt: const Value(7000),
        expiresAt: const Value(999999999),
      ));

      await store.upsertRecycleBinItem(RecycleBinItemsCompanion(
        id: const Value('rb_folder'),
        originalUri: const Value('file:///storage/emulated/0/Movies/OldTrip'),
        originalPath: const Value('/storage/emulated/0/Movies/OldTrip'),
        originalParentPath: const Value('/storage/emulated/0/Movies'),
        originalFolderName: const Value('Movies'),
        displayName: const Value('OldTrip'),
        itemType: const Value('folder'),
        stagedPath: const Value('/data/recycle/rb_folder/OldTrip'),
        childManifestJson: Value(jsonEncode([
          {'originalUri': 'content://video/recycled_folder_child'},
        ])),
        deletedAt: const Value(6500),
        expiresAt: const Value(999999999),
      ));

      await store.upsertFolderConfig(const FolderConfigsCompanion(
        folderId: Value('bucket_hidden'),
        folderName: Value('HiddenVideos'),
        isExcluded: Value(true),
      ));

      await store.setAudioFolderFilter(
        'audio_voice',
        folderName: 'VoiceNotes',
        folderPath: '/storage/emulated/0/Recordings/VoiceNotes',
        isIncluded: false,
        isExcluded: true,
      );

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
        readLockedFolderIds: () => const {'bucket_locked'},
        readLegacyTrashedUris: () => const {'content://video/legacy_trashed'},
        readMediaContext: () => const {
          'content://video/locked_folder_item': WidgetMediaContext(
            folderId: 'bucket_locked',
            folderName: 'PrivateFolder',
          ),
          'content://audio/hidden_audio': WidgetMediaContext(
            folderId: 'audio_voice',
            folderName: 'VoiceNotes',
            filePath: '/storage/emulated/0/Recordings/VoiceNotes/note1.m4a',
          ),
        },
      );
      addTearDown(svc.dispose);

      final items = await svc.buildWidgetItems();
      expect(items, hasLength(1));
      expect(items.single.uri, 'content://video/public_ok');
    });

    test('clears widget when filtered queue is empty', () async {
      await store.upsertHistory(_history(
        uri: 'content://video/only_completed',
        title: 'Finished',
        positionMs: 100000,
        durationMs: 100000,
        lastPlayedAt: 1000,
        isCompleted: true,
      ));

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
      );
      addTearDown(svc.dispose);

      await svc.syncNow(force: true);
      expect(bridge.clearCalls, 1);
      expect(bridge.updates, isEmpty);
    });

    test('clamps widgetMaxItems to 1..10 and caps pushed list', () async {
      for (var i = 1; i <= 12; i++) {
        await store.upsertHistory(_history(
          uri: 'content://video/$i',
          title: 'Video $i',
          positionMs: 10000,
          durationMs: 100000,
          lastPlayedAt: i * 100,
          folderName: 'Movies',
        ));
      }

      var configuredMax = 3;
      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
        readMaxItems: () => configuredMax,
      );
      addTearDown(svc.dispose);

      await svc.syncNow(force: true);
      expect(bridge.updates.last.maxItems, 3);
      expect(bridge.updates.last.items, hasLength(3));
      expect(bridge.updates.last.items.first.uri, 'content://video/12');

      configuredMax = 25; // Exceeds 10 -> clamped to 10
      await svc.syncNow(force: true);
      expect(bridge.updates.last.maxItems, 10);
      expect(bridge.updates.last.items, hasLength(10));

      configuredMax = 0; // Below 1 -> clamped to 1
      await svc.syncNow(force: true);
      expect(bridge.updates.last.maxItems, 1);
      expect(bridge.updates.last.items, hasLength(1));
    });

    test('never leaks numeric MediaStore bucket IDs as folderName', () async {
      await store.upsertFolderConfig(const FolderConfigsCompanion(
        folderId: Value('-1739773001'),
        folderName: Value('Camera'),
        isExcluded: Value(false),
      ));

      await store.upsertHistory(_history(
        uri: 'content://video/bucket_mapped',
        title: 'Sunset',
        positionMs: 15000,
        durationMs: 60000,
        lastPlayedAt: 2000,
        folderName: '-1739773001',
      ));
      await store.upsertHistory(_history(
        uri: 'content://video/bucket_unmapped',
        title: 'Unknown Bucket',
        positionMs: 15000,
        durationMs: 60000,
        lastPlayedAt: 1000,
        folderName: '987654321',
      ));

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
      );
      addTearDown(svc.dispose);

      final items = await svc.buildWidgetItems();
      expect(items, hasLength(2));
      expect(items[0].folderName, 'Camera');
      expect(items[1].folderName, '');
      expect(ContinueWatchingWidgetSyncService.sanitizeFolderName('-1739773001'), '');
      expect(ContinueWatchingWidgetSyncService.sanitizeFolderName('42'), '');
      expect(ContinueWatchingWidgetSyncService.sanitizeFolderName('Season 01'), 'Season 01');
    });

    test('debounces rapid non-forced playback ticks and flushes immediately on force', () async {
      var fakeNow = DateTime(2026, 1, 1, 12, 0, 0);
      await store.upsertHistory(_history(
        uri: 'content://video/1',
        title: 'Episode 1',
        positionMs: 10000,
        durationMs: 600000,
        lastPlayedAt: 1000,
        folderName: 'Anime',
      ));

      final svc = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
        debounceDuration: const Duration(seconds: 5),
        now: () => fakeNow,
      );
      addTearDown(svc.dispose);

      // First non-forced sync fires immediately
      await svc.syncNow(force: false);
      expect(bridge.updates, hasLength(1));
      expect(bridge.updates.last.items.single.positionMs, 10000);

      // Rapid tick 1s later is debounced (not pushed yet)
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      await store.upsertHistory(_history(
        uri: 'content://video/1',
        title: 'Episode 1',
        positionMs: 11000,
        durationMs: 600000,
        lastPlayedAt: 1001,
        folderName: 'Anime',
      ));
      await svc.syncNow(force: false);
      expect(bridge.updates, hasLength(1));

      // Pause/completion force=true cancels debounce and pushes immediately
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      await store.upsertHistory(_history(
        uri: 'content://video/1',
        title: 'Episode 1',
        positionMs: 12000,
        durationMs: 600000,
        lastPlayedAt: 1002,
        folderName: 'Anime',
      ));
      await svc.syncNow(force: true);
      expect(bridge.updates, hasLength(2));
      expect(bridge.updates.last.items.single.positionMs, 12000);

      // After debounce window passes, identical payload is deduped when force=false
      fakeNow = fakeNow.add(const Duration(seconds: 6));
      await svc.syncNow(force: false);
      expect(bridge.updates, hasLength(2));
    });
  });
}
