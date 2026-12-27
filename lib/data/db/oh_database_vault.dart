part of 'oh_database.dart';

mixin _OHDatabaseVaultMixin on _$OHDatabase implements OHDataStore {
  // --- Custom Named Bookmarks ---
  @override
  Future<int> addBookmark({
    required String contentUri,
    required int positionMs,
    required String label,
    int? createdAtMs,
  }) {
    return into(videoBookmarks).insert(
      VideoBookmarksCompanion.insert(
        contentUri: contentUri,
        positionMs: positionMs,
        label: label.trim().isEmpty ? 'Marker' : label.trim(),
        createdAt: createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<int> renameBookmark(int id, String newLabel) {
    final clean = newLabel.trim();
    if (clean.isEmpty) return Future.value(0);
    return (update(videoBookmarks)..where((t) => t.id.equals(id)))
        .write(VideoBookmarksCompanion(label: Value(clean)));
  }

  @override
  Future<int> deleteBookmark(int id) {
    return (delete(videoBookmarks)..where((t) => t.id.equals(id))).go();
  }

  @override
  Stream<List<VideoBookmark>> watchAllBookmarks() => select(videoBookmarks).watch();

  @override
  Future<List<VideoBookmark>> getBookmarksByUri(String contentUri) {
    return (select(videoBookmarks)
          ..where((t) => t.contentUri.equals(contentUri))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .get();
  }

  @override
  Stream<List<VideoBookmark>> watchBookmarksForVideo(String contentUri) {
    return (select(videoBookmarks)
          ..where((t) => t.contentUri.equals(contentUri))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .watch();
  }

  // --- Private Vault ---
  @override
  Future<void> addVaultEntry(VaultEntriesCompanion entry) {
    return into(vaultEntries).insertOnConflictUpdate(entry);
  }

  @override
  Future<int> removeVaultEntry(String contentUri) {
    return (delete(vaultEntries)
          ..where((t) => t.contentUri.equals(contentUri)))
        .go();
  }

  @override
  Future<List<VaultEntry>> getAllVaultEntries() {
    return (select(vaultEntries)
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .get();
  }

  @override
  Stream<List<VaultEntry>> watchVaultEntries() {
    return (select(vaultEntries)
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .watch();
  }
}
