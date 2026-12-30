import '../db/oh_database.dart';
import 'video_file_operation_math.dart';
import 'video_models.dart';

class LibraryQueryProcessor {
  const LibraryQueryProcessor._();

  static const int shortClipThresholdMs = 5000;
  static const int longVideoThresholdMs = 20 * 60 * 1000;

  static String _normalizeUriOrPath(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    if (value.toLowerCase().startsWith('file://')) {
      try {
        value = Uri.parse(value).toFilePath();
      } catch (_) {
        value = Uri.decodeFull(value.substring(7));
      }
    }
    value = value.replaceAll('\\', '/');
    while (value.length > 1 && value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value.toLowerCase();
  }

  static List<VideoItem> mergeHistory(
    List<VideoItem> videos,
    Map<String, VideoHistory> historyMap,
  ) {
    if (historyMap.isEmpty) return videos;

    final normalizedFallback = <String, VideoHistory>{};
    for (final entry in historyMap.entries) {
      final normKey = _normalizeUriOrPath(entry.key);
      if (normKey.isEmpty) continue;
      final existing = normalizedFallback[normKey];
      if (existing == null || entry.value.lastPlayedAt > existing.lastPlayedAt) {
        normalizedFallback[normKey] = entry.value;
      }
    }

    return videos.map((video) {
      VideoHistory? history = historyMap[video.contentUri];
      if (history == null) {
        final normUri = _normalizeUriOrPath(video.contentUri);
        if (normUri.isNotEmpty) {
          history = normalizedFallback[normUri];
        }
      }
      if (history == null && video.filePath.trim().isNotEmpty) {
        final normPath = _normalizeUriOrPath(video.filePath);
        if (normPath.isNotEmpty) {
          history = normalizedFallback[normPath];
        }
      }
      if (history == null) return video;
      return video.copyWith(
        durationMs: video.durationMs == 0 && history.durationMs > 0
            ? history.durationMs
            : video.durationMs,
        lastPositionMs: history.lastPositionMs,
        lastPlayedAt: history.lastPlayedAt,
        savedSpeed: history.savedSpeed,
        isCompleted: history.isCompleted,
      );
    }).toList();
  }

  static List<VideoItem> extractContinueWatching(
    List<VideoItem> videos,
    Set<String> excludedFolderIds,
  ) {
    final list = videos
        .where(
          (v) =>
              v.contentUri.trim().isNotEmpty &&
              v.title.trim().isNotEmpty &&
              !excludedFolderIds.contains(v.folderId) &&
              v.isInProgress,
        )
        .toList()
      ..sort((a, b) {
        final playedCmp = b.lastPlayedAt.compareTo(a.lastPlayedAt);
        if (playedCmp != 0) return playedCmp;
        final titleCmp =
            a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (titleCmp != 0) return titleCmp;
        return a.id.compareTo(b.id);
      });
    return list.take(12).toList();
  }

  static int _effectiveVideoCreatedSec(VideoItem v) {
    if (v.dateCreatedSec > 0) return v.dateCreatedSec;
    if (v.dateModifiedSec > 0) return v.dateModifiedSec;
    return v.dateAddedSec;
  }

  static int _effectiveVideoModifiedSec(VideoItem v) {
    if (v.dateModifiedSec > 0) return v.dateModifiedSec;
    return v.dateAddedSec;
  }

  static int _effectiveAudioCreatedSec(AudioItem a) {
    if (a.dateAddedSec > 0) return a.dateAddedSec;
    return a.dateModifiedSec;
  }

  static int _effectiveAudioModifiedSec(AudioItem a) {
    if (a.dateModifiedSec > 0) return a.dateModifiedSec;
    return a.dateAddedSec;
  }

  static int _applyDirection(int ascCmp, SortDirection direction) =>
      direction == SortDirection.asc ? ascCmp : -ascCmp;

  static List<VideoItem> sortVideos(
    List<VideoItem> videos,
    MediaSortConfig config,
  ) {
    final sorted = List<VideoItem>.of(videos);
    sorted.sort((a, b) {
      final primary = switch (config.field) {
        MediaSortField.name =>
          a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        MediaSortField.dateCreated =>
          _effectiveVideoCreatedSec(a).compareTo(_effectiveVideoCreatedSec(b)),
        MediaSortField.dateModified => _effectiveVideoModifiedSec(a)
            .compareTo(_effectiveVideoModifiedSec(b)),
        MediaSortField.dateAdded => a.dateAddedSec.compareTo(b.dateAddedSec),
        MediaSortField.size => a.sizeBytes.compareTo(b.sizeBytes),
        MediaSortField.mediaType => () {
            final extCmp = a.containerBadge
                .toLowerCase()
                .compareTo(b.containerBadge.toLowerCase());
            if (extCmp != 0) return extCmp;
            return a.mimeType
                .toLowerCase()
                .compareTo(b.mimeType.toLowerCase());
          }(),
        MediaSortField.duration => a.durationMs.compareTo(b.durationMs),
        MediaSortField.recentlyPlayed => () {
            final cmp = a.lastPlayedAt.compareTo(b.lastPlayedAt);
            return cmp != 0 ? cmp : a.dateAddedSec.compareTo(b.dateAddedSec);
          }(),
      };
      final directed = _applyDirection(primary, config.direction);
      if (directed != 0) return directed;
      final nameTie = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      if (nameTie != 0) return nameTie;
      return a.id.compareTo(b.id);
    });
    return sorted;
  }

  static List<AudioItem> sortAudio(
    List<AudioItem> items,
    MediaSortConfig config, {
    Map<String, VideoHistory> historyMap = const {},
  }) {
    if (items.length <= 1) return List<AudioItem>.of(items);
    // Schwartzian precomputation: compute lowercase keys & history lookups O(N)
    // once instead of O(N log N) times inside sort comparators across 2,796+ tracks.
    final isMediaType = config.field == MediaSortField.mediaType;
    final isRecent = config.field == MediaSortField.recentlyPlayed;
    final keyed = List<
        ({
          AudioItem item,
          String titleLower,
          String fmtLower,
          String mimeLower,
          int playedAt,
        })>.generate(
      items.length,
      (i) {
        final item = items[i];
        return (
          item: item,
          titleLower: item.title.toLowerCase(),
          fmtLower: isMediaType ? item.formatBadge.toLowerCase() : '',
          mimeLower: isMediaType ? item.mimeType.toLowerCase() : '',
          playedAt: isRecent ? (historyMap[item.contentUri]?.lastPlayedAt ?? 0) : 0,
        );
      },
      growable: false,
    );

    keyed.sort((ka, kb) {
      final a = ka.item;
      final b = kb.item;
      final primary = switch (config.field) {
        MediaSortField.name => ka.titleLower.compareTo(kb.titleLower),
        MediaSortField.dateCreated =>
          _effectiveAudioCreatedSec(a).compareTo(_effectiveAudioCreatedSec(b)),
        MediaSortField.dateModified => _effectiveAudioModifiedSec(a)
            .compareTo(_effectiveAudioModifiedSec(b)),
        MediaSortField.dateAdded => a.dateAddedSec.compareTo(b.dateAddedSec),
        MediaSortField.size => a.sizeBytes.compareTo(b.sizeBytes),
        MediaSortField.mediaType => () {
            final fmtCmp = ka.fmtLower.compareTo(kb.fmtLower);
            if (fmtCmp != 0) return fmtCmp;
            return ka.mimeLower.compareTo(kb.mimeLower);
          }(),
        MediaSortField.duration => a.durationMs.compareTo(b.durationMs),
        MediaSortField.recentlyPlayed => () {
            final cmp = ka.playedAt.compareTo(kb.playedAt);
            return cmp != 0 ? cmp : a.dateAddedSec.compareTo(b.dateAddedSec);
          }(),
      };
      final directed = _applyDirection(primary, config.direction);
      if (directed != 0) return directed;
      final nameTie = ka.titleLower.compareTo(kb.titleLower);
      if (nameTie != 0) return nameTie;
      return a.id.compareTo(b.id);
    });
    return List<AudioItem>.generate(
      keyed.length,
      (i) => keyed[i].item,
      growable: false,
    );
  }

  static String _folderMediaTypeKey(FolderSummary folder) {
    if (folder.videoCount > 0 && folder.audioCount > 0) return 'mixed';
    if (folder.audioCount > 0 && folder.videoCount == 0) return 'audio';
    return 'video';
  }

  static List<FolderSummary> sortFolders(
    List<FolderSummary> folders,
    MediaSortConfig config,
  ) {
    final sorted = List<FolderSummary>.of(folders);
    sorted.sort((a, b) {
      final primary = switch (config.field) {
        MediaSortField.name =>
          a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
        MediaSortField.dateCreated ||
        MediaSortField.dateModified ||
        MediaSortField.dateAdded ||
        MediaSortField.recentlyPlayed =>
          a.dateModifiedSec.compareTo(b.dateModifiedSec),
        MediaSortField.size => a.totalSizeBytes.compareTo(b.totalSizeBytes),
        MediaSortField.mediaType =>
          _folderMediaTypeKey(a).compareTo(_folderMediaTypeKey(b)),
        MediaSortField.duration =>
          a.totalDurationMs.compareTo(b.totalDurationMs),
      };
      final directed = _applyDirection(primary, config.direction);
      if (directed != 0) return directed;
      final nameTie =
          a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase());
      if (nameTie != 0) return nameTie;
      return a.folderId.compareTo(b.folderId);
    });
    return sorted;
  }

  static List<VideoItem> filterAndSort({
    required List<VideoItem> videos,
    required String query,
    required VideoFilterChip filter,
    required VideoSortOption sort,
    required Set<String> excludedFolderIds,
    String? selectedFolderId,
    int hideShortClipsUnderMs = shortClipThresholdMs,
    Set<String> favoriteUris = const {},
    MediaSortConfig? sortConfig,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final filtered = videos.where((video) {
      if (selectedFolderId != null) {
        if (video.folderId != selectedFolderId) return false;
      } else {
        if (excludedFolderIds.contains(video.folderId)) return false;
      }
      if (hideShortClipsUnderMs > 0 &&
          video.durationMs > 0 &&
          video.durationMs < hideShortClipsUnderMs) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final match = video.title.toLowerCase().contains(normalizedQuery) ||
            video.displayName.toLowerCase().contains(normalizedQuery) ||
            video.folderName.toLowerCase().contains(normalizedQuery);
        if (!match) return false;
      }
      return switch (filter) {
        VideoFilterChip.all => true,
        VideoFilterChip.favorites => favoriteUris.contains(video.contentUri),
        VideoFilterChip.unwatched =>
          !video.isCompleted && video.lastPositionMs <= 5000,
        VideoFilterChip.long20m => video.durationMs >= longVideoThresholdMs,
        VideoFilterChip.hd4k =>
          video.maxDimension >= 1900 || video.minDimension >= 1080,
      };
    }).toList();

    final effectiveSort = sortConfig ?? MediaSortConfig.fromLegacy(sort);
    return sortVideos(filtered, effectiveSort);
  }

  static ({List<FolderSummary> visible, List<FolderSummary> excluded})
      groupByFolders({
    required List<VideoItem> videos,
    required Map<String, FolderConfig> folderConfigs,
    int hideShortClipsUnderMs = shortClipThresholdMs,
    MediaSortConfig? sortConfig,
  }) {
    final eligible = videos.where((v) {
      return hideShortClipsUnderMs <= 0 ||
          v.durationMs == 0 ||
          v.durationMs >= hideShortClipsUnderMs;
    });

    final byFolder = <String, List<VideoItem>>{};
    for (final v in eligible) {
      byFolder.putIfAbsent(v.folderId, () => []).add(v);
    }

    final grouped = byFolder.entries.map((entry) {
      final items = List<VideoItem>.of(entry.value)
        ..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
      final cfg = folderConfigs[entry.key];
      final totalDuration = items.fold<int>(0, (sum, i) => sum + i.durationMs);
      final totalSize = items.fold<int>(0, (sum, i) => sum + i.sizeBytes);
      var latestMod = 0;
      var dirPath = '';
      for (final item in items) {
        final ts = _effectiveVideoModifiedSec(item);
        if (ts > latestMod) latestMod = ts;
        if (dirPath.isEmpty && item.filePath.isNotEmpty) {
          dirPath = VideoFileOperationMath.parentDirectoryPath(item.filePath);
        }
      }
      return FolderSummary(
        folderId: entry.key,
        folderName: items.isNotEmpty
            ? items.first.folderName
            : (cfg?.folderName ?? entry.key),
        videoCount: items.length,
        totalDurationMs: totalDuration,
        totalSizeBytes: totalSize,
        coverUri: items.isNotEmpty ? items.first.contentUri : null,
        isExcluded: cfg?.isExcluded == true,
        customSkipIntroSec: cfg?.customSkipIntroSec ?? 0,
        dirPath: dirPath,
        dateModifiedSec: latestMod,
      );
    }).toList();

    final sorted =
        sortFolders(grouped, sortConfig ?? MediaSortConfig.defaultFolder);
    final visible = sorted.where((f) => !f.isExcluded).toList();
    final excluded = sorted.where((f) => f.isExcluded).toList();
    return (visible: visible, excluded: excluded);
  }
}
