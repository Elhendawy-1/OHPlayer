part of 'oh_database.dart';

mixin _OHDatabaseLibraryMixin on _$OHDatabase implements OHDataStore {
  // --- Folder Config ---
  @override
  Future<void> upsertFolderConfig(FolderConfigsCompanion entry) {
    return into(folderConfigs).insertOnConflictUpdate(entry);
  }

  @override
  Stream<List<FolderConfig>> watchFolderConfigs() {
    return select(folderConfigs).watch();
  }

  @override
  Future<FolderConfig?> getFolderConfig(String folderId) {
    return (select(folderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
        .getSingleOrNull();
  }

  @override
  Future<int> setFolderExcluded(String folderId, bool excluded) {
    return transaction(() async {
      final updated = await (update(folderConfigs)
            ..where((t) => t.folderId.equals(folderId)))
          .write(FolderConfigsCompanion(isExcluded: Value(excluded)));
      if (updated > 0) return updated;
      await upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: folderId,
          folderName: folderId,
          isExcluded: Value(excluded),
        ),
      );
      return 1;
    });
  }

  @override
  Future<int> updateFolderSkipIntro(String folderId, int? skipIntroSec) {
    return transaction(() async {
      final updated = await (update(folderConfigs)
            ..where((t) => t.folderId.equals(folderId)))
          .write(
              FolderConfigsCompanion(customSkipIntroSec: Value(skipIntroSec)));
      if (updated > 0) return updated;
      await upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: folderId,
          folderName: folderId,
          customSkipIntroSec: Value(skipIntroSec),
        ),
      );
      return 1;
    });
  }

  @override
  Future<int> deleteFolderConfig(String folderId) {
    return (delete(folderConfigs)..where((t) => t.folderId.equals(folderId)))
        .go();
  }

  // --- Favorites ---
  @override
  Future<bool> toggleFavorite(String contentUri) async {
    if (contentUri.isEmpty) return false;
    return transaction(() async {
      final existing = await (select(favoriteVideos)
            ..where((t) => t.contentUri.equals(contentUri)))
          .getSingleOrNull();
      if (existing != null) {
        await (delete(favoriteVideos)
              ..where((t) => t.contentUri.equals(contentUri)))
            .go();
        return false;
      }
      await into(favoriteVideos).insertOnConflictUpdate(
        FavoriteVideosCompanion.insert(
          contentUri: contentUri,
          addedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      return true;
    });
  }

  @override
  Stream<Set<String>> watchFavoriteUris() {
    return select(favoriteVideos)
        .watch()
        .map((rows) => rows.map((r) => r.contentUri).toSet());
  }

  // --- Playlists ---
  @override
  Future<int> createPlaylist(String name) {
    final clean = name.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    return into(playlists).insert(
      PlaylistsCompanion.insert(
        name: clean.isEmpty ? 'Playlist' : clean,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<int> renamePlaylist(int playlistId, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) return Future.value(0);
    return (update(playlists)..where((t) => t.id.equals(playlistId))).write(
      PlaylistsCompanion(
        name: Value(clean),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<int> deletePlaylist(int playlistId) async {
    return transaction(() async {
      await (delete(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId)))
          .go();
      return (delete(playlists)..where((t) => t.id.equals(playlistId))).go();
    });
  }

  @override
  Stream<List<Playlist>> watchPlaylists() {
    return (select(playlists)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  @override
  Stream<List<PlaylistItem>> watchAllPlaylistItems() {
    return (select(playlistItems)
          ..orderBy([
            (t) => OrderingTerm.asc(t.position),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  @override
  Future<int> addVideosToPlaylist(
    int playlistId,
    List<String> contentUris,
  ) async {
    if (contentUris.isEmpty) return 0;
    return transaction(() async {
      final playlist = await (select(playlists)
            ..where((t) => t.id.equals(playlistId)))
          .getSingleOrNull();
      if (playlist == null) return 0;
      final existing = await (select(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId)))
          .get();
      final existingSet = existing.map((e) => e.contentUri).toSet();
      var nextPos = existing.isEmpty
          ? 0
          : existing
                  .map((e) => e.position)
                  .reduce((a, b) => a > b ? a : b) +
              1;
      final now = DateTime.now().millisecondsSinceEpoch;
      var added = 0;
      for (final uri in contentUris) {
        if (uri.isEmpty || !existingSet.add(uri)) continue;
        await into(playlistItems).insert(
          PlaylistItemsCompanion.insert(
            playlistId: playlistId,
            contentUri: uri,
            position: nextPos++,
            addedAt: now,
          ),
        );
        added++;
      }
      if (added > 0) {
        await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
          PlaylistsCompanion(updatedAt: Value(now)),
        );
      }
      return added;
    });
  }

  @override
  Future<int> removeVideoFromPlaylist(
    int playlistId,
    String contentUri,
  ) async {
    return transaction(() async {
      final removed = await (delete(playlistItems)
            ..where(
              (t) =>
                  t.playlistId.equals(playlistId) &
                  t.contentUri.equals(contentUri),
            ))
          .go();
      if (removed > 0) {
        await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
          PlaylistsCompanion(
            updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
      }
      return removed;
    });
  }

  @override
  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    await transaction(() async {
      final items = await (select(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId))
            ..orderBy([
              (t) => OrderingTerm.asc(t.position),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
      if (oldIndex < 0 ||
          oldIndex >= items.length ||
          newIndex < 0 ||
          newIndex >= items.length ||
          oldIndex == newIndex) {
        return;
      }
      final mutable = List<PlaylistItem>.of(items);
      final moved = mutable.removeAt(oldIndex);
      mutable.insert(newIndex, moved);
      for (var i = 0; i < mutable.length; i++) {
        if (mutable[i].position != i) {
          await (update(playlistItems)
                ..where((t) => t.id.equals(mutable[i].id)))
              .write(PlaylistItemsCompanion(position: Value(i)));
        }
      }
      await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
        PlaylistsCompanion(
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    });
  }

  // --- File Operations Metadata Maintenance ---
  @override
  Future<void> migrateVideoUri(String oldUri, String newUri) async {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    await transaction(() async {
      final hist = await getHistory(oldUri);
      if (hist != null) {
        await into(videoHistories).insertOnConflictUpdate(
          VideoHistoriesCompanion.insert(
            contentUri: newUri,
            title: hist.title,
            lastPositionMs: hist.lastPositionMs,
            durationMs: hist.durationMs,
            savedSpeed: Value(hist.savedSpeed),
            audioTrackId: Value(hist.audioTrackId),
            subtitleTrackId: Value(hist.subtitleTrackId),
            subtitleDelayMs: Value(hist.subtitleDelayMs),
            lastPlayedAt: hist.lastPlayedAt,
            isCompleted: Value(hist.isCompleted),
          ),
        );
        await deleteHistoryByUri(oldUri);
      }

      await (update(videoBookmarks)..where((t) => t.contentUri.equals(oldUri)))
          .write(VideoBookmarksCompanion(contentUri: Value(newUri)));

      final vault = await (select(vaultEntries)
            ..where((t) => t.contentUri.equals(oldUri)))
          .getSingleOrNull();
      if (vault != null) {
        await into(vaultEntries).insertOnConflictUpdate(
          VaultEntriesCompanion.insert(
            contentUri: newUri,
            title: vault.title,
            durationMs: vault.durationMs,
            addedAt: vault.addedAt,
          ),
        );
        await removeVaultEntry(oldUri);
      }

      final fav = await (select(favoriteVideos)
            ..where((t) => t.contentUri.equals(oldUri)))
          .getSingleOrNull();
      if (fav != null) {
        await into(favoriteVideos).insertOnConflictUpdate(
          FavoriteVideosCompanion.insert(
            contentUri: newUri,
            addedAt: fav.addedAt,
          ),
        );
        await (delete(favoriteVideos)
              ..where((t) => t.contentUri.equals(oldUri)))
            .go();
      }

      final oldPlaylistRows = await (select(playlistItems)
            ..where((t) => t.contentUri.equals(oldUri)))
          .get();
      final affectedPlaylists = <int>{};
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final row in oldPlaylistRows) {
        affectedPlaylists.add(row.playlistId);
        final alreadyHasNew = await (select(playlistItems)
              ..where(
                (t) =>
                    t.playlistId.equals(row.playlistId) &
                    t.contentUri.equals(newUri),
              ))
            .getSingleOrNull();
        if (alreadyHasNew != null) {
          await (delete(playlistItems)..where((t) => t.id.equals(row.id))).go();
        } else {
          await (update(playlistItems)..where((t) => t.id.equals(row.id)))
              .write(PlaylistItemsCompanion(contentUri: Value(newUri)));
        }
      }
      for (final pid in affectedPlaylists) {
        await (update(playlists)..where((t) => t.id.equals(pid))).write(
          PlaylistsCompanion(updatedAt: Value(now)),
        );
      }
    });
  }

  @override
  Future<void> deleteVideoMetadata(String contentUri) async {
    if (contentUri.isEmpty) return;
    await transaction(() async {
      await deleteHistoryByUri(contentUri);
      await (delete(videoBookmarks)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      await removeVaultEntry(contentUri);
      await (delete(favoriteVideos)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      final oldPlaylistRows = await (select(playlistItems)
            ..where((t) => t.contentUri.equals(contentUri)))
          .get();
      final affectedPlaylists =
          oldPlaylistRows.map((r) => r.playlistId).toSet();
      await (delete(playlistItems)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final pid in affectedPlaylists) {
        await (update(playlists)..where((t) => t.id.equals(pid))).write(
          PlaylistsCompanion(updatedAt: Value(now)),
        );
      }
    });
  }
}
