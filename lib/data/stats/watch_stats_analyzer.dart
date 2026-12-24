import '../media/library_categorizer.dart';
import '../media/video_models.dart';

class FolderWatchStat {
  const FolderWatchStat({
    required this.folderId,
    required this.folderName,
    required this.videoCount,
    required this.watchedMs,
  });

  final String folderId;
  final String folderName;
  final int videoCount;
  final int watchedMs;
}

class WatchStatsSummary {
  const WatchStatsSummary({
    required this.totalWatchedMs,
    required this.completedCount,
    required this.timeSavedSec,
    required this.totalLibraryCount,
    required this.moviesCount,
    required this.seriesCount,
    required this.otherCount,
    required this.topFolders,
  });

  final int totalWatchedMs;
  final int completedCount;
  final int timeSavedSec;
  final int totalLibraryCount;
  final int moviesCount;
  final int seriesCount;
  final int otherCount;
  final List<FolderWatchStat> topFolders;
}

class WatchStatsAnalyzer {
  const WatchStatsAnalyzer._();

  static WatchStatsSummary analyze(
    List<VideoItem> videos, {
    int actualWatchedSec = 0,
    Map<String, int> folderActualWatchedSec = const {},
    int extraTimeSavedSec = 0,
  }) {
    var completedCount = 0;
    var moviesCount = 0;
    var seriesCount = 0;
    var otherCount = 0;

    final folderMap = <String, ({String name, int count, int watchedMs})>{};

    for (final v in videos) {
      final cat = LibraryCategorizer.classify(v);
      switch (cat) {
        case MediaCategory.movies:
          moviesCount++;
        case MediaCategory.series:
          seriesCount++;
        case MediaCategory.other:
        case MediaCategory.all:
          otherCount++;
      }

      if (v.isCompleted) {
        completedCount++;
      }

      final cur = folderMap[v.folderId];
      final trackedMs = (folderActualWatchedSec[v.folderId] ?? 0) * 1000;
      folderMap[v.folderId] = (
        name: cur?.name ?? v.folderName,
        count: (cur?.count ?? 0) + 1,
        watchedMs: trackedMs > 0 ? trackedMs : 0,
      );
    }

    folderActualWatchedSec.forEach((folderId, sec) {
      if (sec <= 0 || folderMap.containsKey(folderId)) return;
      folderMap[folderId] = (
        name: folderId,
        count: 0,
        watchedMs: sec * 1000,
      );
    });

    final topFolders = folderMap.entries
        .map(
          (e) => FolderWatchStat(
            folderId: e.key,
            folderName: e.value.name,
            videoCount: e.value.count,
            watchedMs: e.value.watchedMs,
          ),
        )
        .where((f) => f.watchedMs > 0)
        .toList()
      ..sort((a, b) => b.watchedMs.compareTo(a.watchedMs));

    return WatchStatsSummary(
      totalWatchedMs: actualWatchedSec > 0 ? actualWatchedSec * 1000 : 0,
      completedCount: completedCount,
      timeSavedSec: extraTimeSavedSec > 0 ? extraTimeSavedSec : 0,
      totalLibraryCount: videos.length,
      moviesCount: moviesCount,
      seriesCount: seriesCount,
      otherCount: otherCount,
      topFolders: topFolders.take(5).toList(),
    );
  }
}
