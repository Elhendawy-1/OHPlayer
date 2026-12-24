import 'dart:convert';

class VideoChapter {
  const VideoChapter({
    required this.index,
    required this.title,
    required this.startMs,
    required this.endMs,
  });

  final int index;
  final String title;
  final int startMs;
  final int endMs;
}

class ChapterExtractor {
  const ChapterExtractor._();

  static int findCurrentChapterIndex(
    List<VideoChapter> chapters,
    int positionMs,
  ) {
    if (chapters.isEmpty) return -1;
    for (var i = 0; i < chapters.length; i++) {
      final ch = chapters[i];
      if (positionMs >= ch.startMs && positionMs < ch.endMs) return i;
    }
    for (var i = chapters.length - 1; i >= 0; i--) {
      if (chapters[i].startMs <= positionMs) return i;
    }
    return -1;
  }

  static List<VideoChapter> parseMpvChapterListJson(
    String? rawJson,
    int totalDurationMs,
  ) {
    if (rawJson == null || rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      final rawItems = <({String title, int startMs})>[];
      for (var i = 0; i < decoded.length; i++) {
        final item = decoded[i];
        if (item is! Map) continue;
        final timeSec = (item['time'] as num?)?.toDouble();
        if (timeSec == null) continue;
        final rawTitle = item['title']?.toString().trim();
        final title = (rawTitle != null && rawTitle.isNotEmpty)
            ? rawTitle
            : 'Chapter ${i + 1}';
        rawItems.add((
          title: title,
          startMs: (timeSec * 1000).round().clamp(0, 1 << 31),
        ));
      }
      if (rawItems.isEmpty) return const [];
      rawItems.sort((a, b) => a.startMs.compareTo(b.startMs));
      final chapters = <VideoChapter>[];
      for (var i = 0; i < rawItems.length; i++) {
        final startMs = rawItems[i].startMs;
        final endMs = (i + 1 < rawItems.length)
            ? rawItems[i + 1].startMs
            : (totalDurationMs > startMs ? totalDurationMs : startMs);
        chapters.add(
          VideoChapter(
            index: i,
            title: rawItems[i].title,
            startMs: startMs,
            endMs: endMs,
          ),
        );
      }
      return chapters;
    } catch (_) {
      return const [];
    }
  }

  static List<VideoChapter> buildDemoChapters(int durationMs) {
    final safeDur = durationMs < 20000 ? 20000 : durationMs;
    final q = safeDur ~/ 4;
    return [
      VideoChapter(index: 0, title: 'Opening & Title', startMs: 0, endMs: q),
      VideoChapter(
        index: 1,
        title: 'Act I — Arrival',
        startMs: q,
        endMs: q * 2,
      ),
      VideoChapter(
        index: 2,
        title: 'Act II — Turning Point',
        startMs: q * 2,
        endMs: q * 3,
      ),
      VideoChapter(
        index: 3,
        title: 'Finale & Credits',
        startMs: q * 3,
        endMs: safeDur,
      ),
    ];
  }
}
