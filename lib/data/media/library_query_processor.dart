import '../db/oh_database.dart';
import 'video_models.dart';

class LibraryQueryProcessor {
  const LibraryQueryProcessor._();

  static const int shortClipThresholdMs = 5000;
  static const int longVideoThresholdMs = 20 * 60 * 1000;

  static List<VideoItem> mergeHistory(
    List<VideoItem> videos,
    Map<String, VideoHistory> historyMap,
  ) {
    return videos.map((video) {
      final history = historyMap[video.contentUri];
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
        .where((v) => !excludedFolderIds.contains(v.folderId) && v.isInProgress)
        .toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return list.take(12).toList();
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

    switch (sort) {
      case VideoSortOption.dateDesc:
        filtered.sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
      case VideoSortOption.nameAsc:
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case VideoSortOption.durationDesc:
        filtered.sort((a, b) => b.durationMs.compareTo(a.durationMs));
      case VideoSortOption.sizeDesc:
        filtered.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
      case VideoSortOption.recentlyPlayed:
        filtered.sort((a, b) {
          final cmp = b.lastPlayedAt.compareTo(a.lastPlayedAt);
          return cmp != 0 ? cmp : b.dateAddedSec.compareTo(a.dateAddedSec);
        });
    }
    return filtered;
  }

  static ({List<FolderSummary> visible, List<FolderSummary> excluded})
      groupByFolders({
    required List<VideoItem> videos,
    required Map<String, FolderConfig> folderConfigs,
    int hideShortClipsUnderMs = shortClipThresholdMs,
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
      );
    }).toList()
      ..sort(
        (a, b) =>
            a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
      );

    final visible = grouped.where((f) => !f.isExcluded).toList();
    final excluded = grouped.where((f) => f.isExcluded).toList();
    return (visible: visible, excluded: excluded);
  }
}
