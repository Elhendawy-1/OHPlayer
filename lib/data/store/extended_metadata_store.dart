import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'extended_metadata_models.dart';

export 'extended_metadata_models.dart';

class ExtendedMetadataNotifier extends Notifier<ExtendedMetadataState> {
  static const String _storageKey = 'oh_extended_metadata_v1';
  static const Duration persistDebounceDuration = Duration(milliseconds: 1500);

  Future<void> _persistQueue = Future<void>.value();
  Timer? _persistDebounceTimer;
  bool _hasPendingPersist = false;

  @override
  ExtendedMetadataState build() {
    ref.onDispose(() {
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _hasPendingPersist = false;
    });
    Future.microtask(_load);
    return const ExtendedMetadataState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && ref.mounted) {
        state = ExtendedMetadataState.fromBackupJson(decoded)
            .copyWith(incognitoMode: state.incognitoMode);
      }
    } catch (_) {}
  }

  void _enqueuePersist(ExtendedMetadataState snapshot) {
    _hasPendingPersist = false;
    _persistQueue = _persistQueue.then((_) async {
      try {
        final payload = jsonEncode(snapshot.toBackupJson());
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_storageKey, payload);
      } catch (_) {}
    });
  }

  void _commit(ExtendedMetadataState next, {bool immediate = true}) {
    state = next;
    if (immediate) {
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _enqueuePersist(next);
      return;
    }
    _hasPendingPersist = true;
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = Timer(persistDebounceDuration, () {
      _persistDebounceTimer = null;
      if (!ref.mounted || !_hasPendingPersist) return;
      _enqueuePersist(state);
    });
  }

  /// Immediately flushes any debounced metadata/watch-stats writes to disk.
  Future<void> flushNow() async {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    if (_hasPendingPersist && ref.mounted) {
      _enqueuePersist(state);
    }
    await _persistQueue;
  }

  void _updateFolder(
    String folderId,
    FolderExtraConfig Function(FolderExtraConfig current) transform,
  ) {
    if (folderId.isEmpty) return;
    final current = state.folderFor(folderId);
    final updated = transform(current);
    final nextFolders = Map<String, FolderExtraConfig>.of(state.folders)
      ..[folderId] = updated;
    _commit(state.copyWith(folders: nextFolders));
  }

  void setFolderPinned(String folderId, bool pinned) =>
      _updateFolder(folderId, (c) => c.copyWith(isPinned: pinned));

  void setFolderTag(String folderId, FolderTag tag) =>
      _updateFolder(folderId, (c) => c.copyWith(tag: tag));

  void setFolderVaultLocked(String folderId, bool locked) =>
      _updateFolder(folderId, (c) => c.copyWith(isVaultLocked: locked));

  void setFolderAlias(String folderId, String? alias) {
    final clean = alias?.trim();
    _updateFolder(
      folderId,
      (c) => (clean == null || clean.isEmpty)
          ? c.copyWith(clearCustomDisplayName: true)
          : c.copyWith(customDisplayName: clean),
    );
  }

  void updateFolderPresets(
    String folderId, {
    double? defaultSpeed,
    bool clearDefaultSpeed = false,
    bool? autoSkipSilence,
    bool clearAutoSkipSilence = false,
    String? preferredAudioLang,
    bool clearAudioLang = false,
    String? preferredSubLang,
    bool clearSubLang = false,
    int? customSkipOutroSec,
    bool clearSkipOutro = false,
  }) {
    _updateFolder(
      folderId,
      (c) => c.copyWith(
        defaultSpeed: defaultSpeed,
        clearDefaultSpeed: clearDefaultSpeed,
        autoSkipSilence: autoSkipSilence,
        clearAutoSkipSilence: clearAutoSkipSilence,
        preferredAudioLang: preferredAudioLang,
        clearAudioLang: clearAudioLang,
        preferredSubLang: preferredSubLang,
        clearSubLang: clearSubLang,
        customSkipOutroSec: customSkipOutroSec,
        clearSkipOutro: clearSkipOutro,
      ),
    );
  }

  void setFolderCustomCover(
    String folderId, {
    String? uri,
    int? timeMs,
    bool clear = false,
  }) {
    _updateFolder(
      folderId,
      (c) => clear
          ? c.copyWith(clearCustomCover: true)
          : c.copyWith(customCoverUri: uri, customCoverTimeMs: timeMs),
    );
  }

  void setVideoAlias(String contentUri, String? alias) {
    if (contentUri.isEmpty) return;
    final clean = alias?.trim();
    final current =
        state.videos[contentUri] ?? VideoExtraMeta(contentUri: contentUri);
    final updated = (clean == null || clean.isEmpty)
        ? current.copyWith(clearCustomTitle: true)
        : current.copyWith(customTitle: clean);
    final nextVideos = Map<String, VideoExtraMeta>.of(state.videos)
      ..[contentUri] = updated;
    _commit(state.copyWith(videos: nextVideos));
  }

  void setVideoCustomThumbnail(String contentUri, int? timeMs) {
    if (contentUri.isEmpty) return;
    final current =
        state.videos[contentUri] ?? VideoExtraMeta(contentUri: contentUri);
    final updated = timeMs == null
        ? current.copyWith(clearCustomThumbnail: true)
        : current.copyWith(customThumbnailTimeMs: timeMs < 0 ? 0 : timeMs);
    final nextVideos = Map<String, VideoExtraMeta>.of(state.videos)
      ..[contentUri] = updated;
    _commit(state.copyWith(videos: nextVideos));
  }

  void updateVideoMediaBadges(
    String contentUri, {
    bool? hasSubtitles,
    int? audioTrackCount,
  }) {
    if (contentUri.isEmpty) return;
    final current =
        state.videos[contentUri] ?? VideoExtraMeta(contentUri: contentUri);
    if (current.hasSubtitles == hasSubtitles &&
        current.audioTrackCount == audioTrackCount) {
      return;
    }
    final nextVideos = Map<String, VideoExtraMeta>.of(state.videos)
      ..[contentUri] = current.copyWith(
        hasSubtitles: hasSubtitles,
        audioTrackCount: audioTrackCount,
      );
    _commit(state.copyWith(videos: nextVideos), immediate: false);
  }

  void moveToTrash(List<TrashEntry> entries) {
    if (entries.isEmpty) return;
    final nextTrash = Map<String, TrashEntry>.of(state.trash);
    for (final entry in entries) {
      if (entry.contentUri.isNotEmpty) {
        nextTrash[entry.contentUri] = entry;
      }
    }
    _commit(state.copyWith(trash: nextTrash));
  }

  void restoreFromTrash(String contentUri) {
    if (!state.trash.containsKey(contentUri)) return;
    final nextTrash = Map<String, TrashEntry>.of(state.trash)
      ..remove(contentUri);
    _commit(state.copyWith(trash: nextTrash));
  }

  void removeFromTrash(String contentUri) {
    if (!state.trash.containsKey(contentUri)) return;
    final nextTrash = Map<String, TrashEntry>.of(state.trash)
      ..remove(contentUri);
    _commit(state.copyWith(trash: nextTrash));
  }

  void purgeExpiredTrash({int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final nextTrash = Map<String, TrashEntry>.of(state.trash)
      ..removeWhere((_, entry) => entry.isExpired(now));
    if (nextTrash.length != state.trash.length) {
      _commit(state.copyWith(trash: nextTrash));
    }
  }

  void setStudyNote(
    int bookmarkId, {
    required String noteText,
    String? screenshotDataUri,
  }) {
    final nextNotes = Map<int, StudyNoteExtra>.of(state.studyNotes);
    final clean = noteText.trim();
    if (clean.isEmpty && screenshotDataUri == null) {
      nextNotes.remove(bookmarkId);
    } else {
      nextNotes[bookmarkId] = StudyNoteExtra(
        bookmarkId: bookmarkId,
        noteText: clean,
        screenshotDataUri: screenshotDataUri,
      );
    }
    _commit(state.copyWith(studyNotes: nextNotes));
  }

  void removeStudyNote(int bookmarkId) {
    if (!state.studyNotes.containsKey(bookmarkId)) return;
    final nextNotes = Map<int, StudyNoteExtra>.of(state.studyNotes)
      ..remove(bookmarkId);
    _commit(state.copyWith(studyNotes: nextNotes));
  }

  void indexSubtitleDoc(SubtitleSearchDoc doc) {
    if (doc.contentUri.isEmpty) return;
    final nextIndex = Map<String, SubtitleSearchDoc>.of(state.subtitleIndex)
      ..[doc.contentUri] = doc;
    _commit(state.copyWith(subtitleIndex: nextIndex), immediate: false);
  }

  void clearSubtitleIndex() {
    if (state.subtitleIndex.isEmpty) return;
    _commit(state.copyWith(subtitleIndex: const {}));
  }

  void setIncognitoMode(bool enabled) {
    if (state.incognitoMode == enabled) return;
    // Session-only: deliberately NOT persisted.
    state = state.copyWith(incognitoMode: enabled);
  }

  AudioExtraMeta _mergeMigratedAudioMeta(
    AudioExtraMeta oldAudio,
    AudioExtraMeta? existingTarget,
    String newUri,
  ) {
    if (existingTarget == null) {
      return oldAudio.copyWith(contentUri: newUri);
    }
    final mergedCategories = <String>{
      ...existingTarget.favoriteCategoryIds,
      ...oldAudio.favoriteCategoryIds,
    }.toList();
    return AudioExtraMeta(
      contentUri: newUri,
      customCoverPath: oldAudio.customCoverPath ?? existingTarget.customCoverPath,
      customGradientId: oldAudio.customCoverPath != null
          ? null
          : (oldAudio.customGradientId ?? existingTarget.customGradientId),
      isFavorite: oldAudio.isFavorite || existingTarget.isFavorite,
      favoriteCategoryIds: mergedCategories,
    );
  }

  void migrateVideoUri(String oldUri, String newUri) {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    var changed = false;
    final nextVideos = Map<String, VideoExtraMeta>.of(state.videos);
    final oldMeta = nextVideos.remove(oldUri);
    if (oldMeta != null) {
      nextVideos[newUri] = oldMeta.copyWith(contentUri: newUri);
      changed = true;
    }
    final nextSubs = Map<String, SubtitleSearchDoc>.of(state.subtitleIndex);
    final oldSub = nextSubs.remove(oldUri);
    if (oldSub != null) {
      nextSubs[newUri] = SubtitleSearchDoc(
        contentUri: newUri,
        title: oldSub.title,
        cues: oldSub.cues,
      );
      changed = true;
    }
    final nextAudioMeta = Map<String, AudioExtraMeta>.of(state.audioMeta);
    final oldAudio = nextAudioMeta.remove(oldUri);
    if (oldAudio != null) {
      nextAudioMeta[newUri] = _mergeMigratedAudioMeta(
        oldAudio,
        nextAudioMeta[newUri],
        newUri,
      );
      changed = true;
    }
    if (changed) {
      _commit(
        state.copyWith(
          videos: nextVideos,
          subtitleIndex: nextSubs,
          audioMeta: nextAudioMeta,
        ),
      );
    }
  }

  void deleteVideoExtra(String contentUri) {
    if (contentUri.isEmpty) return;
    final nextVideos = Map<String, VideoExtraMeta>.of(state.videos)
      ..remove(contentUri);
    final nextTrash = Map<String, TrashEntry>.of(state.trash)
      ..remove(contentUri);
    final nextSubs = Map<String, SubtitleSearchDoc>.of(state.subtitleIndex)
      ..remove(contentUri);
    final nextAudioMeta = Map<String, AudioExtraMeta>.of(state.audioMeta)
      ..remove(contentUri);
    if (nextVideos.length != state.videos.length ||
        nextTrash.length != state.trash.length ||
        nextSubs.length != state.subtitleIndex.length ||
        nextAudioMeta.length != state.audioMeta.length) {
      _commit(
        state.copyWith(
          videos: nextVideos,
          trash: nextTrash,
          subtitleIndex: nextSubs,
          audioMeta: nextAudioMeta,
        ),
      );
    }
  }

  void migrateAudioUri(String oldUri, String newUri) {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    final nextAudioMeta = Map<String, AudioExtraMeta>.of(state.audioMeta);
    final oldAudio = nextAudioMeta.remove(oldUri);
    if (oldAudio == null) return;
    nextAudioMeta[newUri] = _mergeMigratedAudioMeta(
      oldAudio,
      nextAudioMeta[newUri],
      newUri,
    );
    _commit(state.copyWith(audioMeta: nextAudioMeta));
  }

  void deleteAudioExtra(String contentUri) {
    if (contentUri.isEmpty) return;
    if (!state.audioMeta.containsKey(contentUri)) return;
    final nextAudioMeta = Map<String, AudioExtraMeta>.of(state.audioMeta)
      ..remove(contentUri);
    _commit(state.copyWith(audioMeta: nextAudioMeta));
  }

  void removeFolderExtra(String folderId) {
    if (!state.folders.containsKey(folderId)) return;
    final nextFolders = Map<String, FolderExtraConfig>.of(state.folders)
      ..remove(folderId);
    _commit(state.copyWith(folders: nextFolders));
  }

  void migrateFolderExtra(String oldFolderId, String newFolderId) {
    if (oldFolderId == newFolderId ||
        oldFolderId.isEmpty ||
        newFolderId.isEmpty) {
      return;
    }
    var changed = false;
    final nextFolders = Map<String, FolderExtraConfig>.of(state.folders);
    if (nextFolders.containsKey(oldFolderId)) {
      final oldConfig = nextFolders.remove(oldFolderId)!;
      nextFolders[newFolderId] = oldConfig.copyWith(folderId: newFolderId);
      changed = true;
    }
    final nextWatched = Map<String, int>.of(state.folderActualWatchedSec);
    if (nextWatched.containsKey(oldFolderId)) {
      final prevSec = nextWatched.remove(oldFolderId) ?? 0;
      if (prevSec > 0) {
        nextWatched[newFolderId] = (nextWatched[newFolderId] ?? 0) + prevSec;
      }
      changed = true;
    }
    if (changed) {
      _commit(
        state.copyWith(
          folders: nextFolders,
          folderActualWatchedSec: nextWatched,
        ),
      );
    }
  }

  void recordActualWatchTime({
    required int seconds,
    String? folderId,
  }) {
    if (seconds <= 0 || state.incognitoMode) return;
    final nextWatched = state.actualWatchedSec + seconds;
    Map<String, int>? nextFolderWatched;
    if (folderId != null && folderId.isNotEmpty) {
      nextFolderWatched = Map<String, int>.of(state.folderActualWatchedSec);
      nextFolderWatched[folderId] =
          (nextFolderWatched[folderId] ?? 0) + seconds;
    }
    _commit(
      state.copyWith(
        actualWatchedSec: nextWatched,
        folderActualWatchedSec: nextFolderWatched,
      ),
      immediate: false,
    );
  }

  void addTimeSavedSeconds(int seconds) {
    if (seconds <= 0 || state.incognitoMode) return;
    _commit(
      state.copyWith(totalTimeSavedSec: state.totalTimeSavedSec + seconds),
      immediate: false,
    );
  }

  // --- Audio Custom Covers & Favorites / Categories ---

  void setAudioCustomCover(
    String contentUri, {
    String? filePath,
    String? gradientId,
    bool clear = false,
  }) {
    if (contentUri.isEmpty) return;
    final current = state.audioFor(contentUri);
    final AudioExtraMeta updated;
    if (clear) {
      updated = current.copyWith(
        clearCustomCoverPath: true,
        clearCustomGradientId: true,
      );
    } else if (filePath != null && filePath.isNotEmpty) {
      updated = current.copyWith(
        customCoverPath: filePath,
        clearCustomGradientId: true,
      );
    } else if (gradientId != null && gradientId.isNotEmpty) {
      updated = current.copyWith(
        customGradientId: gradientId,
        clearCustomCoverPath: true,
      );
    } else {
      return;
    }
    final nextMap = Map<String, AudioExtraMeta>.of(state.audioMeta)
      ..[contentUri] = updated;
    _commit(state.copyWith(audioMeta: nextMap));
  }

  void toggleAudioFavorite(String contentUri, {String? categoryId}) {
    if (contentUri.isEmpty) return;
    final current = state.audioFor(contentUri);
    final nextFav = !current.isFavorite;
    final nextCats = List<String>.of(current.favoriteCategoryIds);
    if (nextFav && categoryId != null && !nextCats.contains(categoryId)) {
      nextCats.add(categoryId);
    }
    final nextMap = Map<String, AudioExtraMeta>.of(state.audioMeta)
      ..[contentUri] = current.copyWith(
        isFavorite: nextFav,
        favoriteCategoryIds: nextCats,
      );
    _commit(state.copyWith(audioMeta: nextMap));
  }

  void setAudioFavoriteCategories(
    String contentUri,
    List<String> categoryIds, {
    bool markFavorite = true,
  }) {
    if (contentUri.isEmpty) return;
    final current = state.audioFor(contentUri);
    final dedup = categoryIds.where((e) => e.isNotEmpty).toSet().toList();
    final nextMap = Map<String, AudioExtraMeta>.of(state.audioMeta)
      ..[contentUri] = current.copyWith(
        isFavorite: markFavorite || dedup.isNotEmpty ? true : current.isFavorite,
        favoriteCategoryIds: dedup,
      );
    _commit(state.copyWith(audioMeta: nextMap));
  }

  void batchAddAudioToFavoriteCategory(
    List<String> contentUris, {
    String? categoryId,
  }) {
    if (contentUris.isEmpty) return;
    final nextMap = Map<String, AudioExtraMeta>.of(state.audioMeta);
    for (final uri in contentUris) {
      if (uri.isEmpty) continue;
      final current = nextMap[uri] ?? AudioExtraMeta(contentUri: uri);
      final cats = List<String>.of(current.favoriteCategoryIds);
      if (categoryId != null &&
          categoryId.isNotEmpty &&
          !cats.contains(categoryId)) {
        cats.add(categoryId);
      }
      nextMap[uri] = current.copyWith(
        isFavorite: true,
        favoriteCategoryIds: cats,
      );
    }
    _commit(state.copyWith(audioMeta: nextMap));
  }

  AudioFavoriteCategory? createAudioFavoriteCategory(
    String name, {
    String colorHex = '#3B82F6',
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cat = AudioFavoriteCategory(
      id: 'favcat_${now}_${state.audioFavoriteCategories.length}',
      name: trimmed,
      colorHex: colorHex,
      createdAtMs: now,
    );
    final nextCats = [...state.audioFavoriteCategories, cat];
    _commit(state.copyWith(audioFavoriteCategories: nextCats));
    return cat;
  }

  void renameAudioFavoriteCategory(String id, String newName) {
    final trimmed = newName.trim();
    if (id.isEmpty || trimmed.isEmpty) return;
    final nextCats = state.audioFavoriteCategories
        .map((c) => c.id == id ? c.copyWith(name: trimmed) : c)
        .toList();
    _commit(state.copyWith(audioFavoriteCategories: nextCats));
  }

  void deleteAudioFavoriteCategory(String id) {
    if (id.isEmpty) return;
    final nextCats =
        state.audioFavoriteCategories.where((c) => c.id != id).toList();
    final nextMap = Map<String, AudioExtraMeta>.of(state.audioMeta);
    nextMap.updateAll((uri, meta) {
      if (!meta.favoriteCategoryIds.contains(id)) return meta;
      return meta.copyWith(
        favoriteCategoryIds:
            meta.favoriteCategoryIds.where((c) => c != id).toList(),
      );
    });
    _commit(
      state.copyWith(
        audioFavoriteCategories: nextCats,
        audioMeta: nextMap,
      ),
    );
  }

  Map<String, dynamic> exportBackupMap() => state.toBackupJson();

  void restoreFromBackupMap(Map<String, dynamic> data) {
    _commit(
      ExtendedMetadataState.fromBackupJson(data)
          .copyWith(incognitoMode: state.incognitoMode),
    );
  }
}

final extendedMetadataProvider =
    NotifierProvider<ExtendedMetadataNotifier, ExtendedMetadataState>(
  ExtendedMetadataNotifier.new,
);

/// Selector-scoped provider exposing only library-relevant metadata (folders,
/// video aliases/badges, trash, incognito) so frequent watch-time ticks never
/// trigger full library recomputation.
final extendedLibraryMetadataProvider =
    Provider<ExtendedLibraryMetadataSlice>((ref) {
  return ref.watch(extendedMetadataProvider.select((s) => s.librarySlice));
});

/// Selector-scoped provider exposing watch-time & time-saved stats only.
final watchStatsMetadataProvider = Provider<WatchStatsMetadataSlice>((ref) {
  return ref.watch(extendedMetadataProvider.select((s) => s.watchStatsSlice));
});
