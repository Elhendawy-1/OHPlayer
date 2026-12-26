import 'package:flutter/foundation.dart';

import 'video_models.dart';

class DuplicateVideoGroup {
  const DuplicateVideoGroup({
    required this.key,
    required this.keep,
    required this.duplicates,
  });

  final String key;
  final VideoItem keep;
  final List<VideoItem> duplicates;

  int get reclaimableBytes =>
      duplicates.fold<int>(0, (sum, v) => sum + v.sizeBytes);
}

class StorageCleanerReport {
  const StorageCleanerReport({
    required this.duplicateGroups,
    required this.largestVideos,
    required this.watchedVideos,
    required this.totalLibraryBytes,
    required this.totalDuplicateReclaimableBytes,
    required this.totalWatchedReclaimableBytes,
  });

  final List<DuplicateVideoGroup> duplicateGroups;
  final List<VideoItem> largestVideos;
  final List<VideoItem> watchedVideos;
  final int totalLibraryBytes;
  final int totalDuplicateReclaimableBytes;
  final int totalWatchedReclaimableBytes;

  int get totalReclaimableBytes =>
      totalDuplicateReclaimableBytes + totalWatchedReclaimableBytes;
}

StorageCleanerReport _analyzeStorageCleanerPayload(
  ({List<VideoItem> videos, int maxLargestCount}) payload,
) {
  return StorageCleanerAnalyzer.analyze(
    payload.videos,
    maxLargestCount: payload.maxLargestCount,
  );
}

/// Top-level isolate-safe entrypoint for running [StorageCleanerAnalyzer] off
/// the UI thread on large libraries without blocking frame rendering.
Future<StorageCleanerReport> analyzeStorageCleanerInIsolate(
  List<VideoItem> videos, {
  int maxLargestCount = 25,
  int isolateThreshold = 200,
}) async {
  if (videos.isEmpty || videos.length < isolateThreshold || kIsWeb) {
    return StorageCleanerAnalyzer.analyze(
      videos,
      maxLargestCount: maxLargestCount,
    );
  }
  return compute(
    _analyzeStorageCleanerPayload,
    (
      videos: List<VideoItem>.of(videos),
      maxLargestCount: maxLargestCount,
    ),
  );
}

/// 100% offline library storage analyzer: finds exact-size + duration
/// duplicates, largest files, and completed watched videos.
abstract final class StorageCleanerAnalyzer {
  StorageCleanerAnalyzer._();

  static StorageCleanerReport analyze(
    List<VideoItem> videos, {
    int maxLargestCount = 25,
  }) {
    final totalLibraryBytes = videos.fold<int>(
      0,
      (sum, v) => sum + (v.sizeBytes > 0 ? v.sizeBytes : 0),
    );

    // Group duplicates by (sizeBytes, durationSec)
    final buckets = <String, List<VideoItem>>{};
    for (final v in videos) {
      if (v.sizeBytes <= 0) continue;
      final durSec = v.durationMs ~/ 1000;
      final key = '${v.sizeBytes}:$durSec';
      buckets.putIfAbsent(key, () => []).add(v);
    }

    final duplicateGroups = <DuplicateVideoGroup>[];
    var dupReclaimable = 0;
    buckets.forEach((key, list) {
      if (list.length < 2) return;
      final sorted = List<VideoItem>.of(list)
        ..sort((a, b) {
          final pathA =
              (a.filePath.isNotEmpty ? a.filePath : a.displayName).length;
          final pathB =
              (b.filePath.isNotEmpty ? b.filePath : b.displayName).length;
          final cmpPath = pathA.compareTo(pathB);
          if (cmpPath != 0) return cmpPath;
          return b.dateAddedSec.compareTo(a.dateAddedSec);
        });
      final keep = sorted.first;
      final dupes = sorted.sublist(1);
      final group = DuplicateVideoGroup(
        key: key,
        keep: keep,
        duplicates: dupes,
      );
      duplicateGroups.add(group);
      dupReclaimable += group.reclaimableBytes;
    });

    duplicateGroups.sort(
      (a, b) => b.reclaimableBytes.compareTo(a.reclaimableBytes),
    );

    final largestVideos = List<VideoItem>.of(videos)
      ..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    final topLargest = largestVideos.length > maxLargestCount
        ? largestVideos.sublist(0, maxLargestCount)
        : largestVideos;

    final watchedVideos = videos.where((v) => v.isCompleted).toList()
      ..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    final watchedReclaimable =
        watchedVideos.fold<int>(0, (sum, v) => sum + v.sizeBytes);

    return StorageCleanerReport(
      duplicateGroups: duplicateGroups,
      largestVideos: topLargest,
      watchedVideos: watchedVideos,
      totalLibraryBytes: totalLibraryBytes,
      totalDuplicateReclaimableBytes: dupReclaimable,
      totalWatchedReclaimableBytes: watchedReclaimable,
    );
  }
}
