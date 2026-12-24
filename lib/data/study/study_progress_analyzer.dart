import '../db/oh_database.dart';
import '../media/video_models.dart';
import '../store/extended_metadata_models.dart';

class CourseProgressSummary {
  const CourseProgressSummary({
    required this.totalCount,
    required this.completedCount,
    required this.remainingDurationMs,
  });

  final int totalCount;
  final int completedCount;
  final int remainingDurationMs;

  double get completionRatio =>
      totalCount <= 0 ? 0.0 : (completedCount / totalCount).clamp(0.0, 1.0);

  int get completionPercent => (completionRatio * 100).round();

  int remainingAtSpeedMs(double speed) {
    final safe = (!speed.isFinite || speed < 0.25) ? 1.0 : speed;
    return (remainingDurationMs / safe).round();
  }
}

/// Computes Course/Series progress metrics and exports timestamped study notes
/// as clean Markdown offline.
abstract final class StudyProgressAnalyzer {
  StudyProgressAnalyzer._();

  static CourseProgressSummary computeProgress(List<VideoItem> videos) {
    var completed = 0;
    var remainingMs = 0;
    for (final v in videos) {
      if (v.isCompleted) {
        completed++;
      } else {
        final left = v.durationMs - v.lastPositionMs;
        if (left > 0) remainingMs += left;
      }
    }
    return CourseProgressSummary(
      totalCount: videos.length,
      completedCount: completed,
      remainingDurationMs: remainingMs,
    );
  }

  static String exportNotesAsMarkdown({
    required String title,
    required List<VideoBookmark> bookmarks,
    Map<int, StudyNoteExtra> notesByBookmarkId = const {},
  }) {
    final buffer = StringBuffer()
      ..writeln('# $title')
      ..writeln();
    final sorted = List<VideoBookmark>.of(bookmarks)
      ..sort((a, b) => a.positionMs.compareTo(b.positionMs));
    for (final b in sorted) {
      final ts = _formatMs(b.positionMs);
      final extra = notesByBookmarkId[b.id]?.noteText.trim();
      buffer.writeln('- **[$ts]** ${b.label}');
      if (extra != null && extra.isNotEmpty) {
        buffer.writeln('  > $extra');
      }
    }
    return buffer.toString();
  }

  static String _formatMs(int ms) {
    final safeSec = (ms < 0 ? 0 : ms) ~/ 1000;
    final h = safeSec ~/ 3600;
    final m = (safeSec % 3600) ~/ 60;
    final s = safeSec % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }
}
