import 'video_models.dart';

class ParsedEpisode {
  const ParsedEpisode({
    required this.season,
    required this.episode,
    required this.badge,
    required this.seriesKey,
  });

  final int? season;
  final int episode;
  final String badge;
  final String seriesKey;
}

class EpisodeGrouper {
  const EpisodeGrouper._();

  static final RegExp _patternSeasonEpisode = RegExp(
    r'(?:^|[\s._\-\[\(])S(\d{1,2})\s*E(\d{1,3})(?:$|[\s._\-\]\)])',
    caseSensitive: false,
  );
  static const Set<String> _aspectRatios = {
    '4x3',
    '16x9',
    '16x10',
    '21x9',
    '9x16',
    '3x2',
    '1x1',
  };

  static final RegExp _patternCross = RegExp(
    r'(?:^|[\s._\-\[\(])(\d{1,2})x(\d{1,3})(?:$|[\s._\-\]\)])',
    caseSensitive: false,
  );
  static final RegExp _patternEnglishEp = RegExp(
    r'(?:^|[\s._\-\[\(])(?:Episode|Ep)[\s._\-]*(\d{1,3})(?:$|[\s._\-\]\)])',
    caseSensitive: false,
  );
  static final RegExp _patternArabicEp = RegExp(
    r'(?:^|[\s._\-\[\(])(?:الحلقة|حلقة|ح)[\s._\-]*(\d{1,3})(?:$|[\s._\-\]\)])',
  );
  static final RegExp _extensionRegex = RegExp(r'\.[a-zA-Z0-9]{2,5}$');
  static final RegExp _trailingSeparators = RegExp(r'[\s._\-\[\(]+$');
  static final RegExp _leadingSeparators = RegExp(r'^[\s._\-\]\)]+');

  static ParsedEpisode? parse(String titleOrFileName) {
    final baseName = titleOrFileName.replaceAll(_extensionRegex, '').trim();
    if (baseName.isEmpty) return null;

    final seMatch = _patternSeasonEpisode.firstMatch(baseName);
    if (seMatch != null) {
      final season = int.tryParse(seMatch.group(1) ?? '');
      final episode = int.tryParse(seMatch.group(2) ?? '');
      if (episode == null) return null;
      final badge =
          'S${(season ?? 1).toString().padLeft(2, '0')}E${episode.toString().padLeft(2, '0')}';
      final prefix = _extractSeriesKey(baseName, seMatch.start);
      return ParsedEpisode(
        season: season,
        episode: episode,
        badge: badge,
        seriesKey: prefix,
      );
    }

    final crossMatch = _patternCross.firstMatch(baseName);
    if (crossMatch != null) {
      final rawRatio = '${crossMatch.group(1)}x${crossMatch.group(2)}';
      if (!_aspectRatios.contains(rawRatio)) {
        final season = int.tryParse(crossMatch.group(1) ?? '');
        final episode = int.tryParse(crossMatch.group(2) ?? '');
        if (episode != null) {
          final badge =
              'S${(season ?? 1).toString().padLeft(2, '0')}E${episode.toString().padLeft(2, '0')}';
          final prefix = _extractSeriesKey(baseName, crossMatch.start);
          return ParsedEpisode(
            season: season,
            episode: episode,
            badge: badge,
            seriesKey: prefix,
          );
        }
      }
    }

    final arMatch = _patternArabicEp.firstMatch(baseName);
    if (arMatch != null) {
      final episode = int.tryParse(arMatch.group(1) ?? '');
      if (episode == null) return null;
      final badge = 'E${episode.toString().padLeft(2, '0')}';
      final key = _extractArabicSeriesKey(baseName, arMatch.start, arMatch.end);
      return ParsedEpisode(
        season: null,
        episode: episode,
        badge: badge,
        seriesKey: key,
      );
    }

    final enMatch = _patternEnglishEp.firstMatch(baseName);
    if (enMatch != null) {
      final episode = int.tryParse(enMatch.group(1) ?? '');
      if (episode == null) return null;
      final badge = 'E${episode.toString().padLeft(2, '0')}';
      final prefix = _extractSeriesKey(baseName, enMatch.start);
      return ParsedEpisode(
        season: null,
        episode: episode,
        badge: badge,
        seriesKey: prefix,
      );
    }

    return null;
  }

  static ParsedEpisode? parseVideo(VideoItem video) =>
      parse(video.title) ?? parse(video.displayName);

  static List<VideoItem> sortEpisodes(List<VideoItem> items) {
    final copy = List<VideoItem>.of(items);
    copy.sort((a, b) {
      final pa = parseVideo(a);
      final pb = parseVideo(b);
      final aNull = pa == null ? 1 : 0;
      final bNull = pb == null ? 1 : 0;
      if (aNull != bNull) return aNull.compareTo(bNull);

      if (pa != null && pb != null && pa.seriesKey != pb.seriesKey) {
        return pa.seriesKey.compareTo(pb.seriesKey);
      }

      final sa = pa?.season ?? 0x7fffffff;
      final sb = pb?.season ?? 0x7fffffff;
      if (sa != sb) return sa.compareTo(sb);

      final ea = pa?.episode ?? 0x7fffffff;
      final eb = pb?.episode ?? 0x7fffffff;
      if (ea != eb) return ea.compareTo(eb);

      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return copy;
  }

  static VideoItem? findNextEpisode(
    VideoItem current,
    List<VideoItem> allInFolder,
  ) {
    if (allInFolder.length < 2) return null;
    final sorted = sortEpisodes(allInFolder);
    var currentIndex = sorted.indexWhere((e) => e.contentUri == current.contentUri);
    if (currentIndex < 0) {
      currentIndex = sorted.indexWhere((e) => e.id == current.id);
    }
    if (currentIndex < 0 || currentIndex + 1 >= sorted.length) return null;

    final currentParsed = parseVideo(current);
    final candidate = sorted[currentIndex + 1];
    if (currentParsed == null) return candidate;

    final candidateParsed = parseVideo(candidate);
    if (candidateParsed == null) return null;

    if (currentParsed.seriesKey.toLowerCase() !=
        candidateParsed.seriesKey.toLowerCase()) {
      return null;
    }
    return candidate;
  }

  static String _extractSeriesKey(String baseName, int matchStart) {
    final raw = baseName
        .substring(0, matchStart)
        .replaceAll(_trailingSeparators, '')
        .replaceAll('.', ' ')
        .replaceAll('_', ' ')
        .trim();
    return raw.toLowerCase();
  }

  static String _extractArabicSeriesKey(
    String baseName,
    int matchStart,
    int matchEnd,
  ) {
    final before = baseName
        .substring(0, matchStart)
        .replaceAll(_trailingSeparators, '')
        .trim();
    if (before.isNotEmpty) {
      return before.replaceAll('.', ' ').replaceAll('_', ' ').toLowerCase();
    }
    final after = baseName
        .substring(matchEnd.clamp(0, baseName.length))
        .replaceAll(_leadingSeparators, '')
        .trim();
    return after.replaceAll('.', ' ').replaceAll('_', ' ').toLowerCase();
  }
}
