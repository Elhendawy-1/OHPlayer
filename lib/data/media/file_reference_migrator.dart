import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../db/oh_data_store.dart';
import '../db/oh_database.dart';

typedef ExtendedMetadataMigrateCallback = FutureOr<void> Function(
  String oldUri,
  String newUri, {
  String? newTitle,
});

typedef ExtendedMetadataDeleteCallback = FutureOr<void> Function(
  String contentUri,
);

typedef ExtendedFolderMigrateCallback = FutureOr<void> Function(
  String oldFolderId,
  String newFolderId, {
  String? newFolderName,
});

typedef ExtendedFolderDeleteCallback = FutureOr<void> Function(
  String folderId,
);

typedef WidgetSyncNeededCallback = FutureOr<void> Function();

@immutable
class MediaUriMigration {
  const MediaUriMigration({
    required this.oldUri,
    required this.newUri,
    this.newTitle,
    this.newFolderName,
  });

  final String oldUri;
  final String newUri;
  final String? newTitle;
  final String? newFolderName;
}

@immutable
class MediaMetadataSnapshot {
  const MediaMetadataSnapshot({
    this.history,
    this.bookmarks = const [],
    this.isFavorite = false,
    this.playlistMemberships = const [],
    this.vaultEntry,
  });

  final Map<String, dynamic>? history;
  final List<Map<String, dynamic>> bookmarks;
  final bool isFavorite;
  final List<Map<String, dynamic>> playlistMemberships;
  final Map<String, dynamic>? vaultEntry;

  bool get isEmpty =>
      history == null &&
      bookmarks.isEmpty &&
      !isFavorite &&
      playlistMemberships.isEmpty &&
      vaultEntry == null;

  Map<String, dynamic> toJson() => {
        if (history != null) 'history': history,
        if (bookmarks.isNotEmpty) 'bookmarks': bookmarks,
        if (isFavorite) 'isFavorite': true,
        if (playlistMemberships.isNotEmpty)
          'playlistMemberships': playlistMemberships,
        if (vaultEntry != null) 'vaultEntry': vaultEntry,
      };

  String toJsonString() => jsonEncode(toJson());

  factory MediaMetadataSnapshot.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['history'];
    final rawBookmarks = json['bookmarks'];
    final rawPlaylists = json['playlistMemberships'];
    final rawVault = json['vaultEntry'];

    return MediaMetadataSnapshot(
      history: rawHistory is Map
          ? Map<String, dynamic>.from(rawHistory)
          : null,
      bookmarks: rawBookmarks is List
          ? [
              for (final item in rawBookmarks)
                if (item is Map) Map<String, dynamic>.from(item),
            ]
          : const [],
      isFavorite: json['isFavorite'] == true,
      playlistMemberships: rawPlaylists is List
          ? [
              for (final item in rawPlaylists)
                if (item is Map) Map<String, dynamic>.from(item),
            ]
          : const [],
      vaultEntry: rawVault is Map
          ? Map<String, dynamic>.from(rawVault)
          : null,
    );
  }

  static MediaMetadataSnapshot fromJsonString(String raw) {
    if (raw.trim().isEmpty) return const MediaMetadataSnapshot();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return MediaMetadataSnapshot.fromJson(decoded);
      }
    } catch (_) {}
    return const MediaMetadataSnapshot();
  }
}

/// Deep coordinator for all file-reference mutations across SQLite tables,
/// extended metadata stores, Recycle Bin snapshots, and home-screen widgets.
///
/// Ensures single/batch renames, moves, folder renames, trash snapshots,
/// restore relinks, and permanent deletes never leave split-brain references.
class FileReferenceMigrator {
  const FileReferenceMigrator(
    this._store, {
    this.onExtendedMetadataMigrate,
    this.onExtendedMetadataDelete,
    this.onExtendedFolderMigrate,
    this.onExtendedFolderDelete,
    this.onWidgetSyncNeeded,
  });

  final OHDataStore _store;
  final ExtendedMetadataMigrateCallback? onExtendedMetadataMigrate;
  final ExtendedMetadataDeleteCallback? onExtendedMetadataDelete;
  final ExtendedFolderMigrateCallback? onExtendedFolderMigrate;
  final ExtendedFolderDeleteCallback? onExtendedFolderDelete;
  final WidgetSyncNeededCallback? onWidgetSyncNeeded;

  Future<void> _notifyWidgetSync() async {
    final cb = onWidgetSyncNeeded;
    if (cb != null) {
      await cb();
    }
  }

  /// Migrates metadata for a single renamed or moved video/audio file.
  Future<void> migrateSingle({
    required String oldUri,
    required String newUri,
    String? newTitle,
    String? newFolderName,
  }) async {
    if (oldUri.isEmpty || newUri.isEmpty) return;
    await _store.migrateVideoUri(
      oldUri,
      newUri,
      newTitle: newTitle,
      newFolderName: newFolderName,
    );
    final extMigrate = onExtendedMetadataMigrate;
    if (extMigrate != null) {
      await extMigrate(oldUri, newUri, newTitle: newTitle);
    }
    await _notifyWidgetSync();
  }

  /// Atomically migrates a batch of renamed or moved files.
  Future<void> migrateBatch(List<MediaUriMigration> migrations) async {
    final valid = migrations
        .where((m) => m.oldUri.isNotEmpty && m.newUri.isNotEmpty)
        .toList();
    if (valid.isEmpty) return;

    await _store.migrateVideoUrisBatch([
      for (final m in valid)
        (
          oldUri: m.oldUri,
          newUri: m.newUri,
          newTitle: m.newTitle,
          newFolderName: m.newFolderName,
        ),
    ]);

    final extMigrate = onExtendedMetadataMigrate;
    if (extMigrate != null) {
      for (final m in valid) {
        await extMigrate(m.oldUri, m.newUri, newTitle: m.newTitle);
      }
    }
    await _notifyWidgetSync();
  }

  /// Atomically migrates folder config + audio folder config + every moved
  /// child URI when a folder is renamed or moved.
  Future<void> migrateFolderRename({
    required String oldFolderId,
    required String newFolderId,
    required String newFolderName,
    String? oldFolderPath,
    String? newFolderPath,
    Map<String, String> movedUriMap = const {},
    Map<String, String> renamedTitles = const {},
  }) async {
    if (oldFolderId.isEmpty || newFolderId.isEmpty) return;
    await _store.migrateFolderPath(
      oldFolderId: oldFolderId,
      newFolderId: newFolderId,
      newFolderName: newFolderName,
      oldFolderPath: oldFolderPath,
      newFolderPath: newFolderPath,
      movedUriMap: movedUriMap,
      renamedTitles: renamedTitles,
    );

    final extFolderMigrate = onExtendedFolderMigrate;
    if (extFolderMigrate != null) {
      await extFolderMigrate(
        oldFolderId,
        newFolderId,
        newFolderName: newFolderName,
      );
    }
    final extMigrate = onExtendedMetadataMigrate;
    if (extMigrate != null) {
      for (final entry in movedUriMap.entries) {
        await extMigrate(
          entry.key,
          entry.value,
          newTitle: renamedTitles[entry.key],
        );
      }
    }
    await _notifyWidgetSync();
  }

  /// Captures a serializable snapshot of all live DB metadata for [contentUri]
  /// so Recycle Bin restores can relink progress, bookmarks, favorites, and
  /// playlist entries cleanly.
  Future<MediaMetadataSnapshot> captureSnapshot(String contentUri) async {
    if (contentUri.isEmpty) return const MediaMetadataSnapshot();
    final history = await _store.getHistory(contentUri);
    final bookmarks = await _store.getBookmarksByUri(contentUri);
    final favUris = await _store.watchFavoriteUris().first;
    final allPlaylistItems = await _store.watchAllPlaylistItems().first;
    final memberships = allPlaylistItems
        .where((i) => i.contentUri == contentUri)
        .map(
          (i) => <String, dynamic>{
            'playlistId': i.playlistId,
            'position': i.position,
            'addedAt': i.addedAt,
          },
        )
        .toList();
    final vaultList = await _store.getAllVaultEntries();
    VaultEntry? vault;
    for (final v in vaultList) {
      if (v.contentUri == contentUri) {
        vault = v;
        break;
      }
    }

    return MediaMetadataSnapshot(
      history: history == null
          ? null
          : {
              'title': history.title,
              'lastPositionMs': history.lastPositionMs,
              'durationMs': history.durationMs,
              'savedSpeed': history.savedSpeed,
              'audioTrackId': history.audioTrackId,
              'subtitleTrackId': history.subtitleTrackId,
              'subtitleDelayMs': history.subtitleDelayMs,
              'lastPlayedAt': history.lastPlayedAt,
              'isCompleted': history.isCompleted,
              'mediaType': history.mediaType,
              'folderName': history.folderName,
            },
      bookmarks: bookmarks
          .map(
            (b) => <String, dynamic>{
              'positionMs': b.positionMs,
              'label': b.label,
              'createdAt': b.createdAt,
            },
          )
          .toList(),
      isFavorite: favUris.contains(contentUri),
      playlistMemberships: memberships,
      vaultEntry: vault == null
          ? null
          : {
              'title': vault.title,
              'durationMs': vault.durationMs,
              'addedAt': vault.addedAt,
            },
    );
  }

  /// Builds a JSON snapshot string for a single file URI (or map of child URIs
  /// when trashing a folder).
  Future<String> buildMetadataSnapshotJson(
    String primaryUri, {
    List<String> childContentUris = const [],
  }) async {
    if (childContentUris.isNotEmpty) {
      final childrenMap = <String, dynamic>{};
      for (final uri in childContentUris) {
        if (uri.isEmpty) continue;
        final snap = await captureSnapshot(uri);
        if (!snap.isEmpty) {
          childrenMap[uri] = snap.toJson();
        }
      }
      return jsonEncode({'children': childrenMap});
    }
    final snap = await captureSnapshot(primaryUri);
    return snap.toJsonString();
  }

  /// Snapshots live metadata into [recycleBinEntry], writes the Recycle Bin
  /// record, detaches live metadata so trashed media vanishes from Continue
  /// Watching / Favorites / Playlists / Widget, and notifies listeners.
  Future<void> recordMovedToTrash({
    required RecycleBinItemsCompanion recycleBinEntry,
    List<String> childContentUris = const [],
  }) async {
    final primaryUri = recycleBinEntry.originalUri.present
        ? recycleBinEntry.originalUri.value
        : '';
    final existingJson = recycleBinEntry.metadataSnapshotJson.present
        ? recycleBinEntry.metadataSnapshotJson.value.trim()
        : '';

    final snapshotJson = (existingJson.isNotEmpty && existingJson != '{}')
        ? existingJson
        : await buildMetadataSnapshotJson(
            primaryUri,
            childContentUris: childContentUris,
          );

    await _store.upsertRecycleBinItem(
      recycleBinEntry.copyWith(metadataSnapshotJson: Value(snapshotJson)),
    );

    final urisToDetach = <String>{
      if (childContentUris.isEmpty && primaryUri.isNotEmpty) primaryUri,
      for (final uri in childContentUris)
        if (uri.isNotEmpty) uri,
    };

    final extDelete = onExtendedMetadataDelete;
    for (final uri in urisToDetach) {
      await _store.deleteVideoMetadata(uri);
      if (extDelete != null) {
        await extDelete(uri);
      }
    }

    await _notifyWidgetSync();
  }

  Future<void> _restoreSnapshotForUri({
    required MediaMetadataSnapshot snapshot,
    required String restoredUri,
    String? restoredTitle,
    String? restoredFolderName,
    required Set<int> existingPlaylistIds,
  }) async {
    if (restoredUri.isEmpty || snapshot.isEmpty) return;
    final cleanTitle = restoredTitle?.trim();
    final hasTitle = cleanTitle != null && cleanTitle.isNotEmpty;

    final hist = snapshot.history;
    if (hist != null) {
      await _store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: restoredUri,
          title: hasTitle
              ? cleanTitle
              : (hist['title']?.toString() ?? 'Video'),
          lastPositionMs: (hist['lastPositionMs'] as num?)?.toInt() ?? 0,
          durationMs: (hist['durationMs'] as num?)?.toInt() ?? 0,
          savedSpeed: Value((hist['savedSpeed'] as num?)?.toDouble() ?? 1.0),
          audioTrackId: Value(hist['audioTrackId']?.toString()),
          subtitleTrackId: Value(hist['subtitleTrackId']?.toString()),
          subtitleDelayMs: Value(
            (hist['subtitleDelayMs'] as num?)?.toInt() ?? 0,
          ),
          lastPlayedAt: (hist['lastPlayedAt'] as num?)?.toInt() ?? 0,
          isCompleted: Value(hist['isCompleted'] == true),
          mediaType: Value(hist['mediaType']?.toString() ?? 'video'),
          folderName: Value(
            restoredFolderName ?? hist['folderName']?.toString() ?? '',
          ),
        ),
      );
    }

    for (final b in snapshot.bookmarks) {
      await _store.addBookmark(
        contentUri: restoredUri,
        positionMs: (b['positionMs'] as num?)?.toInt() ?? 0,
        label: b['label']?.toString() ?? 'Marker',
        createdAtMs: (b['createdAt'] as num?)?.toInt(),
      );
    }

    if (snapshot.isFavorite) {
      final favs = await _store.watchFavoriteUris().first;
      if (!favs.contains(restoredUri)) {
        await _store.toggleFavorite(restoredUri);
      }
    }

    for (final membership in snapshot.playlistMemberships) {
      final pid = (membership['playlistId'] as num?)?.toInt();
      if (pid != null && existingPlaylistIds.contains(pid)) {
        await _store.addVideosToPlaylist(pid, [restoredUri]);
      }
    }

    final vault = snapshot.vaultEntry;
    if (vault != null) {
      await _store.addVaultEntry(
        VaultEntriesCompanion.insert(
          contentUri: restoredUri,
          title: hasTitle
              ? cleanTitle
              : (vault['title']?.toString() ?? 'Video'),
          durationMs: (vault['durationMs'] as num?)?.toInt() ?? 0,
          addedAt: (vault['addedAt'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  /// Relinks metadata from [trashedItem]'s snapshot onto its newly restored
  /// URI(s) and removes the Recycle Bin entry.
  Future<void> relinkRestoredFromTrash({
    required RecycleBinItem trashedItem,
    required String restoredUri,
    String? restoredTitle,
    String? restoredFolderName,
    Map<String, String> restoredChildUriMap = const {},
  }) async {
    final playlists = await _store.watchPlaylists().first;
    final existingPlaylistIds = playlists.map((p) => p.id).toSet();

    final rawJson = trashedItem.metadataSnapshotJson.trim();
    if (rawJson.isNotEmpty && rawJson != '{}') {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map<String, dynamic>) {
          final childrenRaw = decoded['children'];
          if (childrenRaw is Map && restoredChildUriMap.isNotEmpty) {
            for (final entry in restoredChildUriMap.entries) {
              final childData = childrenRaw[entry.key];
              if (childData is Map) {
                await _restoreSnapshotForUri(
                  snapshot: MediaMetadataSnapshot.fromJson(
                    Map<String, dynamic>.from(childData),
                  ),
                  restoredUri: entry.value,
                  restoredFolderName:
                      restoredFolderName ?? trashedItem.originalFolderName,
                  existingPlaylistIds: existingPlaylistIds,
                );
              }
            }
          } else {
            await _restoreSnapshotForUri(
              snapshot: MediaMetadataSnapshot.fromJson(decoded),
              restoredUri: restoredUri,
              restoredTitle: restoredTitle,
              restoredFolderName:
                  restoredFolderName ?? trashedItem.originalFolderName,
              existingPlaylistIds: existingPlaylistIds,
            );
          }
        }
      } catch (_) {}
    }

    await _store.deleteRecycleBinItem(trashedItem.id);

    final extMigrate = onExtendedMetadataMigrate;
    if (extMigrate != null &&
        trashedItem.originalUri.isNotEmpty &&
        restoredUri.isNotEmpty) {
      await extMigrate(
        trashedItem.originalUri,
        restoredUri,
        newTitle: restoredTitle,
      );
    }

    await _notifyWidgetSync();
  }

  /// Cleans up all live DB metadata, Recycle Bin entries, folder configs,
  /// extended metadata, and triggers widget sync on permanent delete.
  Future<void> cleanupPermanentDelete(
    List<String> contentUris, {
    List<String> recycleBinIds = const [],
    List<String> folderIds = const [],
  }) async {
    final extDelete = onExtendedMetadataDelete;
    for (final uri in contentUris) {
      if (uri.isEmpty) continue;
      await _store.deleteVideoMetadata(uri);
      if (extDelete != null) {
        await extDelete(uri);
      }
    }

    if (recycleBinIds.isNotEmpty) {
      await _store.deleteRecycleBinItems(recycleBinIds);
    }

    final extFolderDelete = onExtendedFolderDelete;
    for (final folderId in folderIds) {
      if (folderId.isEmpty) continue;
      await _store.deleteFolderConfig(folderId);
      await _store.deleteAudioFolderConfig(folderId);
      if (extFolderDelete != null) {
        await extFolderDelete(folderId);
      }
    }

    await _notifyWidgetSync();
  }
}
