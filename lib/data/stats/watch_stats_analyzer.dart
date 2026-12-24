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
    int extraTimeSavedSec = 0,
  }) {
    var totalWatchedMs = 0;
    var completedCount = 0;
    var speedSavedMs = 0.0;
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

      final watched = v.isCompleted
          ? (v.durationMs > 0 ? v.durationMs : v.lastPositionMs)
          : v.lastPositionMs;
      if (watched > 0) {
        totalWatchedMs += watched;
        if (v.savedSpeed > 1.01) {
          speedSavedMs += watched * (1.0 - (1.0 / v.savedSpeed));
        }
      }
      if (v.isCompleted) {
        completedCount++;
      }

      final cur = folderMap[v.folderId];
      folderMap[v.folderId] = (
        name: cur?.name ?? v.folderName,
        count: (cur?.count ?? 0) + 1,
        watchedMs: (cur?.watchedMs ?? 0) + (watched > 0 ? watched : 0),
      );
    }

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
      totalWatchedMs: totalWatchedMs,
      completedCount: completedCount,
      timeSavedSec: (speedSavedMs ~/ 1000) + extraTimeSavedSec,
      totalLibraryCount: videos.length,
      moviesCount: moviesCount,
      seriesCount: seriesCount,
      otherCount: otherCount,
      topFolders: topFolders.take(5).toList(),
    );
  }
}
