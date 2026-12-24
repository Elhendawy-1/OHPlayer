import 'episode_grouper.dart';
import 'video_models.dart';

class LibraryCategorizer {
  const LibraryCategorizer._();

  static const List<String> _courseKeywords = [
    'course',
    'tutorial',
    'lecture',
    'lesson',
    'compose',
    'kotlin',
    'flutter',
    'كورس',
    'درس',
    'محاضرة',
  ];

  static final RegExp _seriesFolderWord = RegExp(
    r'\b(?:series|shows?|tv|anime)\b',
    caseSensitive: false,
  );

  static bool isSeriesVideo(VideoItem video) {
    if (EpisodeGrouper.parse(video.title) != null ||
        EpisodeGrouper.parse(video.displayName) != null) {
      return true;
    }
    final f = video.folderName.toLowerCase();
    return _seriesFolderWord.hasMatch(f) || f.contains('مسلسل');
  }

  static bool isOtherVideo(VideoItem video) {
    if (isSeriesVideo(video)) return false;
    final hay = '${video.title} ${video.folderName}'.toLowerCase();
    if (_courseKeywords.any(hay.contains)) return true;
    final f = video.folderName.toLowerCase();
    return video.durationMs >= 1 &&
        video.durationMs <= 180000 &&
        (f.contains('whatsapp') || f.contains('status'));
  }

  static MediaCategory classify(VideoItem video) {
    if (isSeriesVideo(video)) return MediaCategory.series;
    if (isOtherVideo(video)) return MediaCategory.other;
    return MediaCategory.movies;
  }

  static List<VideoItem> filterByCategory(
    List<VideoItem> videos,
    MediaCategory category,
  ) {
    if (category == MediaCategory.all) return videos;
    return videos.where((v) => classify(v) == category).toList();
  }

  static List<SeriesGroup> buildSeriesGroups(List<VideoItem> videos) {
    final seriesVideos = videos.where(isSeriesVideo).toList();
    if (seriesVideos.isEmpty) return const [];

    final grouped = <String, List<VideoItem>>{};
    for (final video in seriesVideos) {
      final parsed = EpisodeGrouper.parse(video.title) ??
          EpisodeGrouper.parse(video.displayName);
      final key = (parsed != null && parsed.seriesKey.trim().isNotEmpty)
          ? parsed.seriesKey
          : video.folderName.toLowerCase();
      grouped.putIfAbsent(key, () => []).add(video);
    }

    final result = grouped.entries.map((entry) {
      final sorted = EpisodeGrouper.sortEpisodes(entry.value);
      final watched = sorted.where((e) => e.isCompleted).length;
      VideoItem? next;
      for (final e in sorted) {
        if (e.isInProgress) {
          next = e;
          break;
        }
      }
      next ??= sorted.cast<VideoItem?>().firstWhere(
            (e) => e != null && !e.isCompleted,
            orElse: () => sorted.first,
          );
      final effectiveNext = next ?? sorted.first;
      final prettyTitle = entry.key
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) {
            final runes = w.runes.toList();
            final first = String.fromCharCode(runes.first).toUpperCase();
            return first + String.fromCharCodes(runes.skip(1));
          })
          .join(' ');
      return SeriesGroup(
        seriesKey: entry.key,
        displayTitle:
            prettyTitle.isNotEmpty ? prettyTitle : sorted.first.folderName,
        episodes: sorted,
        coverUri: effectiveNext.contentUri,
        watchedCount: watched,
        nextEpisode: effectiveNext,
      );
    }).toList();

    result.sort(
      (a, b) =>
          a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()),
    );
    return result;
  }
}
