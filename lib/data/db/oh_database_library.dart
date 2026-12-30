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

  // --- Audio Folder Config ---
  @override
  Future<void> upsertAudioFolderConfig(AudioFolderConfigsCompanion entry) {
    return into(audioFolderConfigs).insertOnConflictUpdate(entry);
  }

  @override
  Future<AudioFolderConfig?> getAudioFolderConfig(String folderId) {
    return (select(audioFolderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
        .getSingleOrNull();
  }

  @override
  Future<List<AudioFolderConfig>> getAllAudioFolderConfigs() {
    return (select(audioFolderConfigs)
          ..orderBy([(t) => OrderingTerm.asc(t.folderName)]))
        .get();
  }

  @override
  Stream<List<AudioFolderConfig>> watchAudioFolderConfigs() {
    return (select(audioFolderConfigs)
          ..orderBy([(t) => OrderingTerm.asc(t.folderName)]))
        .watch();
  }

  @override
  Future<int> setAudioFolderFilter(
    String folderId, {
    required String folderName,
    String folderPath = '',
    required bool isIncluded,
    required bool isExcluded,
  }) {
    if (folderId.isEmpty) return Future.value(0);
    final now = DateTime.now().millisecondsSinceEpoch;
    return transaction(() async {
      final updated = await (update(audioFolderConfigs)
            ..where((t) => t.folderId.equals(folderId)))
          .write(
        AudioFolderConfigsCompanion(
          folderName: Value(folderName.isEmpty ? folderId : folderName),
          folderPath: folderPath.isNotEmpty
              ? Value(folderPath)
              : const Value.absent(),
          isIncluded: Value(isIncluded),
          isExcluded: Value(isExcluded),
          updatedAt: Value(now),
        ),
      );
      if (updated > 0) return updated;
      await upsertAudioFolderConfig(
        AudioFolderConfigsCompanion.insert(
          folderId: folderId,
          folderName: folderName.isEmpty ? folderId : folderName,
          folderPath: Value(folderPath),
          isIncluded: Value(isIncluded),
          isExcluded: Value(isExcluded),
          updatedAt: now,
        ),
      );
      return 1;
    });
  }

  @override
  Future<int> setAudioFolderSpeed(
    String folderId, {
    required String folderName,
    String folderPath = '',
    double? customSpeed,
  }) {
    if (folderId.isEmpty) return Future.value(0);
    final safeSpeed = customSpeed?.clamp(0.25, 3.0).toDouble();
    final now = DateTime.now().millisecondsSinceEpoch;
    return transaction(() async {
      final existing = await getAudioFolderConfig(folderId);
      if (existing != null) {
        final effectiveName = folderName.isNotEmpty
            ? folderName
            : (existing.folderName.isNotEmpty ? existing.folderName : folderId);
        return (update(audioFolderConfigs)
              ..where((t) => t.folderId.equals(folderId)))
            .write(
          AudioFolderConfigsCompanion(
            folderName: Value(effectiveName),
            folderPath: folderPath.isNotEmpty
                ? Value(folderPath)
                : const Value.absent(),
            customSpeed: Value(safeSpeed),
            updatedAt: Value(now),
          ),
        );
      }
      await upsertAudioFolderConfig(
        AudioFolderConfigsCompanion.insert(
          folderId: folderId,
          folderName: folderName.isEmpty ? folderId : folderName,
          folderPath: Value(folderPath),
          customSpeed: Value(safeSpeed),
          updatedAt: now,
        ),
      );
      return 1;
    });
  }

  @override
  Future<int> deleteAudioFolderConfig(String folderId) {
    return (delete(audioFolderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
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
  Future<int> createPlaylist(String name, {String mediaType = 'video'}) {
    final clean = name.trim();
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    final now = DateTime.now().millisecondsSinceEpoch;
    return into(playlists).insert(
      PlaylistsCompanion.insert(
        name: clean.isEmpty ? 'Playlist' : clean,
        createdAt: now,
        updatedAt: now,
        mediaType: Value(safeType),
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
  Future<List<Playlist>> getPlaylistsByMediaType(String mediaType) {
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    return (select(playlists)
          ..where((t) => t.mediaType.equals(safeType))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  @override
  Stream<List<Playlist>> watchPlaylistsByMediaType(String mediaType) {
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    return (select(playlists)
          ..where((t) => t.mediaType.equals(safeType))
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
          mode: InsertMode.insertOrIgnore,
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

  // --- Recycle Bin ---
  @override
  Future<void> upsertRecycleBinItem(RecycleBinItemsCompanion entry) {
    return into(recycleBinItems).insertOnConflictUpdate(entry);
  }

  @override
  Future<void> upsertRecycleBinItems(List<RecycleBinItemsCompanion> entries) {
    if (entries.isEmpty) return Future.value();
    return transaction(() async {
      for (final entry in entries) {
        await into(recycleBinItems).insertOnConflictUpdate(entry);
      }
    });
  }

  @override
  Future<RecycleBinItem?> getRecycleBinItem(String id) {
    return (select(recycleBinItems)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  @override
  Future<List<RecycleBinItem>> getAllRecycleBinItems() {
    return (select(recycleBinItems)
          ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
        .get();
  }

  @override
  Stream<List<RecycleBinItem>> watchRecycleBinItems() {
    return (select(recycleBinItems)
          ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
        .watch();
  }

  @override
  Future<List<RecycleBinItem>> getExpiredRecycleBinItems(int nowMs) {
    return (select(recycleBinItems)
          ..where((t) => t.expiresAt.isSmallerOrEqualValue(nowMs))
          ..orderBy([(t) => OrderingTerm.asc(t.expiresAt)]))
        .get();
  }

  @override
  Future<int> deleteRecycleBinItem(String id) {
    return (delete(recycleBinItems)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<int> deleteRecycleBinItems(List<String> ids) {
    if (ids.isEmpty) return Future.value(0);
    return (delete(recycleBinItems)..where((t) => t.id.isIn(ids))).go();
  }

  @override
  Future<int> clearRecycleBin() => delete(recycleBinItems).go();

  // --- External Storage Grants (SAF) ---
  @override
  Future<void> upsertExternalStorageGrant(
    ExternalStorageGrantsCompanion entry,
  ) {
    return into(externalStorageGrants).insertOnConflictUpdate(entry);
  }

  @override
  Future<ExternalStorageGrant?> getExternalStorageGrant(String treeUri) {
    return (select(externalStorageGrants)
          ..where((t) => t.treeUri.equals(treeUri)))
        .getSingleOrNull();
  }

  @override
  Future<List<ExternalStorageGrant>> getAllExternalStorageGrants() {
    return (select(externalStorageGrants)
          ..orderBy([(t) => OrderingTerm.desc(t.lastConnectedAt)]))
        .get();
  }

  @override
  Stream<List<ExternalStorageGrant>> watchExternalStorageGrants() {
    return (select(externalStorageGrants)
          ..orderBy([(t) => OrderingTerm.desc(t.lastConnectedAt)]))
        .watch();
  }

  @override
  Future<int> updateExternalStorageGrantStats(
    String treeUri, {
    required int totalBytes,
    required int availableBytes,
    required int lastConnectedAt,
  }) {
    return (update(externalStorageGrants)
          ..where((t) => t.treeUri.equals(treeUri)))
        .write(
      ExternalStorageGrantsCompanion(
        totalBytes: Value(totalBytes),
        availableBytes: Value(availableBytes),
        lastConnectedAt: Value(lastConnectedAt),
      ),
    );
  }

  @override
  Future<int> deleteExternalStorageGrant(String treeUri) {
    return (delete(externalStorageGrants)
          ..where((t) => t.treeUri.equals(treeUri)))
        .go();
  }

  // --- Background Tasks ---
  @override
  Future<void> upsertBackgroundTask(BackgroundTasksCompanion entry) {
    return into(backgroundTasks).insertOnConflictUpdate(entry);
  }

  @override
  Future<BackgroundTask?> getBackgroundTask(String id) {
    return (select(backgroundTasks)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  @override
  Future<List<BackgroundTask>> getAllBackgroundTasks() {
    return (select(backgroundTasks)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  @override
  Stream<List<BackgroundTask>> watchBackgroundTasks() {
    return (select(backgroundTasks)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  @override
  Future<int> deleteBackgroundTask(String id) {
    return (delete(backgroundTasks)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<int> deleteTerminalBackgroundTasks() {
    return (delete(backgroundTasks)
          ..where(
            (t) => t.status.isIn(const ['completed', 'failed', 'cancelled']),
          ))
        .go();
  }

  // --- File Operations Metadata Maintenance ---
  Future<void> _migrateSingleVideoUriInTx({
    required String oldUri,
    required String newUri,
    String? newTitle,
    String? newFolderName,
  }) async {
    if (oldUri.isEmpty || newUri.isEmpty) return;
    final cleanTitle = newTitle?.trim();
    final hasNewTitle = cleanTitle != null && cleanTitle.isNotEmpty;

    // Handle in-place rename/metadata update where MediaStore URI stays unchanged.
    if (oldUri == newUri) {
      if (!hasNewTitle && newFolderName == null) return;
      final hist = await getHistory(oldUri);
      if (hist != null) {
        await (update(videoHistories)
              ..where((t) => t.contentUri.equals(oldUri)))
            .write(
          VideoHistoriesCompanion(
            title: hasNewTitle ? Value(cleanTitle) : const Value.absent(),
            folderName: newFolderName != null
                ? Value(newFolderName)
                : const Value.absent(),
          ),
        );
      }
      if (hasNewTitle) {
        final vault = await (select(vaultEntries)
              ..where((t) => t.contentUri.equals(oldUri)))
            .getSingleOrNull();
        if (vault != null) {
          await (update(vaultEntries)
                ..where((t) => t.contentUri.equals(oldUri)))
              .write(VaultEntriesCompanion(title: Value(cleanTitle)));
        }
      }
      return;
    }

    final hist = await getHistory(oldUri);
    if (hist != null) {
      await into(videoHistories).insertOnConflictUpdate(
        VideoHistoriesCompanion.insert(
          contentUri: newUri,
          title: hasNewTitle ? cleanTitle : hist.title,
          lastPositionMs: hist.lastPositionMs,
          durationMs: hist.durationMs,
          savedSpeed: Value(hist.savedSpeed),
          audioTrackId: Value(hist.audioTrackId),
          subtitleTrackId: Value(hist.subtitleTrackId),
          subtitleDelayMs: Value(hist.subtitleDelayMs),
          lastPlayedAt: hist.lastPlayedAt,
          isCompleted: Value(hist.isCompleted),
          mediaType: Value(hist.mediaType),
          folderName: Value(newFolderName ?? hist.folderName),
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
          title: hasNewTitle ? cleanTitle : vault.title,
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
      await (delete(favoriteVideos)..where((t) => t.contentUri.equals(oldUri)))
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
  }

  @override
  Future<void> migrateVideoUri(
    String oldUri,
    String newUri, {
    String? newTitle,
    String? newFolderName,
  }) async {
    await transaction(
      () => _migrateSingleVideoUriInTx(
        oldUri: oldUri,
        newUri: newUri,
        newTitle: newTitle,
        newFolderName: newFolderName,
      ),
    );
  }

  @override
  Future<void> migrateVideoUrisBatch(
    List<
        ({
          String oldUri,
          String newUri,
          String? newTitle,
          String? newFolderName,
        })> migrations,
  ) async {
    if (migrations.isEmpty) return;
    await transaction(() async {
      for (final item in migrations) {
        await _migrateSingleVideoUriInTx(
          oldUri: item.oldUri,
          newUri: item.newUri,
          newTitle: item.newTitle,
          newFolderName: item.newFolderName,
        );
      }
    });
  }

  @override
  Future<void> migrateFolderPath({
    required String oldFolderId,
    required String newFolderId,
    required String newFolderName,
    String? oldFolderPath,
    String? newFolderPath,
    Map<String, String> movedUriMap = const {},
    Map<String, String> renamedTitles = const {},
  }) async {
    if (oldFolderId.isEmpty || newFolderId.isEmpty) return;
    final cleanFolderName =
        newFolderName.trim().isEmpty ? newFolderId : newFolderName.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    await transaction(() async {
      final oldCfg = await getFolderConfig(oldFolderId);
      if (oldCfg != null) {
        await upsertFolderConfig(
          FolderConfigsCompanion.insert(
            folderId: newFolderId,
            folderName: cleanFolderName,
            isExcluded: Value(oldCfg.isExcluded),
            customSkipIntroSec: Value(oldCfg.customSkipIntroSec),
          ),
        );
        if (oldFolderId != newFolderId) {
          await deleteFolderConfig(oldFolderId);
        }
      }

      final oldAudioCfg = await getAudioFolderConfig(oldFolderId);
      if (oldAudioCfg != null) {
        await upsertAudioFolderConfig(
          AudioFolderConfigsCompanion.insert(
            folderId: newFolderId,
            folderName: cleanFolderName,
            folderPath: Value(newFolderPath ?? oldAudioCfg.folderPath),
            isIncluded: Value(oldAudioCfg.isIncluded),
            isExcluded: Value(oldAudioCfg.isExcluded),
            customSpeed: Value(oldAudioCfg.customSpeed),
            updatedAt: now,
          ),
        );
        if (oldFolderId != newFolderId) {
          await deleteAudioFolderConfig(oldFolderId);
        }
      }

      for (final entry in movedUriMap.entries) {
        await _migrateSingleVideoUriInTx(
          oldUri: entry.key,
          newUri: entry.value,
          newTitle: renamedTitles[entry.key],
          newFolderName: cleanFolderName,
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
