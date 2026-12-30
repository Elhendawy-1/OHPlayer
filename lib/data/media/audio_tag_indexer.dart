import 'package:flutter/foundation.dart';

import 'video_models.dart';

/// Configuration governing multi-artist splitting and article-ignoring sort keys
/// across the Audio Artists, Albums, and Genres browsers.
@immutable
class AudioTagSplitConfig {
  const AudioTagSplitConfig({
    this.splitMultiArtists = true,
    this.delimiters = defaultDelimiters,
    this.ignoreLeadingArticles = true,
  });

  static const List<String> defaultDelimiters = [
    ',',
    '&',
    '،',
    ';',
    '/',
    'feat.',
    'ft.',
    'featuring',
    'مع',
    ' و ',
  ];

  final bool splitMultiArtists;
  final List<String> delimiters;
  final bool ignoreLeadingArticles;

  AudioTagSplitConfig copyWith({
    bool? splitMultiArtists,
    List<String>? delimiters,
    bool? ignoreLeadingArticles,
  }) {
    return AudioTagSplitConfig(
      splitMultiArtists: splitMultiArtists ?? this.splitMultiArtists,
      delimiters: delimiters ?? this.delimiters,
      ignoreLeadingArticles:
          ignoreLeadingArticles ?? this.ignoreLeadingArticles,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioTagSplitConfig &&
            other.splitMultiArtists == splitMultiArtists &&
            other.ignoreLeadingArticles == ignoreLeadingArticles &&
            listEquals(other.delimiters, delimiters));
  }

  @override
  int get hashCode => Object.hash(
        splitMultiArtists,
        ignoreLeadingArticles,
        Object.hashAll(delimiters),
      );
}

@immutable
class AudioArtistGroup {
  const AudioArtistGroup({
    required this.name,
    required this.tracks,
    required this.trackCount,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.coverTrack,
    required this.albumCount,
  });

  final String name;
  final List<AudioItem> tracks;
  final int trackCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final AudioItem? coverTrack;
  final int albumCount;
}

@immutable
class AudioAlbumGroup {
  const AudioAlbumGroup({
    required this.name,
    required this.tracks,
    required this.trackCount,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.coverTrack,
    this.albumCount = 1,
    this.artist = '',
    this.year = 0,
  });

  final String name;
  final List<AudioItem> tracks;
  final int trackCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final AudioItem? coverTrack;
  final int albumCount;
  final String artist;
  final int year;
}

@immutable
class AudioGenreGroup {
  const AudioGenreGroup({
    required this.name,
    required this.tracks,
    required this.trackCount,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.coverTrack,
    required this.albumCount,
  });

  final String name;
  final List<AudioItem> tracks;
  final int trackCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final AudioItem? coverTrack;
  final int albumCount;
}

@immutable
class AudioTagIndex {
  const AudioTagIndex({
    this.artists = const [],
    this.albums = const [],
    this.genres = const [],
  });

  final List<AudioArtistGroup> artists;
  final List<AudioAlbumGroup> albums;
  final List<AudioGenreGroup> genres;

  bool get isEmpty => artists.isEmpty && albums.isEmpty && genres.isEmpty;
}

/// Pure, side-effect-free audio metadata indexer that splits multi-artist
/// credits, computes article-stripped sort keys (English & Arabic), and builds
/// immutable Artist, Album, and Genre groups.
abstract final class AudioTagIndexer {
  AudioTagIndexer._();

  static const String unknownArtistFallback = 'Unknown Artist';
  static const String unknownAlbumFallback = 'Unknown Album';
  static const String unknownGenreFallback = 'Unknown Genre';

  static final RegExp _multiSpace = RegExp(r'\s+');
  static final RegExp _hasLetterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static String? _cachedDelimiterKey;
  static RegExp? _cachedDelimiterPattern;

  static RegExp? _getCachedDelimiterPattern(List<String> delimiters) {
    final key = delimiters.join('\u0000');
    if (_cachedDelimiterKey == key) return _cachedDelimiterPattern;
    final built = _buildDelimiterPattern(delimiters);
    _cachedDelimiterKey = key;
    _cachedDelimiterPattern = built;
    return built;
  }

  static bool _isBlankOrUnknown(String raw, Set<String> unknownMarkers) {
    final lower = raw.trim().toLowerCase();
    return lower.isEmpty || unknownMarkers.contains(lower);
  }

  static String _collapseSpaces(String input) =>
      input.trim().replaceAll(_multiSpace, ' ');

  static String _stripUnmatchedBrackets(String token) {
    var result = token.trim();
    if (result.isEmpty) return result;

    const pairs = [
      ('(', ')'),
      ('[', ']'),
      ('{', '}'),
    ];
    for (final (open, close) in pairs) {
      while (result.startsWith(close)) {
        result = result.substring(1).trimLeft();
      }
      while (result.endsWith(open)) {
        result = result.substring(0, result.length - 1).trimRight();
      }
      final openCount = open.allMatches(result).length;
      final closeCount = close.allMatches(result).length;
      if (closeCount > openCount && result.endsWith(close)) {
        var extra = closeCount - openCount;
        while (extra > 0 && result.endsWith(close)) {
          result = result.substring(0, result.length - 1).trimRight();
          extra--;
        }
      }
      if (openCount > closeCount && result.startsWith(open)) {
        var extra = openCount - closeCount;
        while (extra > 0 && result.startsWith(open)) {
          result = result.substring(1).trimLeft();
          extra--;
        }
      }
    }
    return _collapseSpaces(result);
  }

  static RegExp? _buildDelimiterPattern(List<String> delimiters) {
    final cleaned = <String>[];
    final seen = <String>{};
    for (final raw in delimiters) {
      if (raw.trim().isEmpty) continue;
      final dedupKey = raw.toLowerCase();
      if (seen.add(dedupKey)) {
        cleaned.add(raw);
      }
    }
    if (cleaned.isEmpty) return null;

    // Sort longest first so multi-character delimiters (e.g. "featuring") match
    // before shorter overlapping ones (e.g. "feat." / "ft.").
    cleaned.sort((a, b) => b.length.compareTo(a.length));

    final parts = <String>[];
    for (final raw in cleaned) {
      final trimmed = raw.trim();
      final escaped = RegExp.escape(trimmed);
      final isWordLike = _hasLetterOrDigit.hasMatch(trimmed);

      if (!isWordLike) {
        parts.add(r'\s*' + escaped + r'\s*');
        continue;
      }

      final hasLeadingSpace = raw != raw.trimLeft();
      final hasTrailingSpace = raw != raw.trimRight();
      final prefix = hasLeadingSpace ? r'\s+' : r'(?:^|\s+|[\(\[\{])';
      final suffix = hasTrailingSpace ? r'\s+' : r'(?:\s+|[\)\]\}]|(?=$))';
      parts.add('$prefix$escaped$suffix');
    }

    return RegExp(parts.join('|'), caseSensitive: false, unicode: true);
  }

  /// Splits [rawArtist] into deduplicated artist names according to [config].
  ///
  /// Preserves original casing of the first occurrence, trims whitespace,
  /// deduplicates case-insensitively, and falls back to [unknownArtistFallback]
  /// when [rawArtist] is blank or `<unknown>`.
  static List<String> splitArtists(
    String rawArtist,
    AudioTagSplitConfig config,
  ) {
    final collapsed = _collapseSpaces(rawArtist);
    if (_isBlankOrUnknown(
      collapsed,
      const {'<unknown>', 'unknown', 'unknown artist'},
    )) {
      return const [unknownArtistFallback];
    }

    if (!config.splitMultiArtists || config.delimiters.isEmpty) {
      return [collapsed];
    }

    final pattern = _getCachedDelimiterPattern(config.delimiters);
    if (pattern == null) return [collapsed];

    return _splitCollapsedWithPattern(collapsed, pattern);
  }

  static List<String> _splitCollapsedWithPattern(
    String collapsed,
    RegExp pattern,
  ) {
    final rawParts = collapsed.split(pattern);
    final result = <String>[];
    final seenLower = <String>{};

    for (final part in rawParts) {
      final token = _stripUnmatchedBrackets(part);
      if (token.isEmpty) continue;
      final lower = token.toLowerCase();
      if (lower == '<unknown>' || lower == 'unknown') continue;
      if (seenLower.add(lower)) {
        result.add(token);
      }
    }

    if (result.isEmpty) {
      return const [unknownArtistFallback];
    }
    return List<String>.unmodifiable(result);
  }

  /// Produces a lowercase sort key, optionally stripping leading English
  /// (`the `, `a `, `an `) and Arabic (`ال`) definite/indefinite articles.
  static String sortKey(String value, {bool ignoreArticles = true}) {
    final normalized = _collapseSpaces(value).toLowerCase();
    if (!ignoreArticles || normalized.isEmpty) {
      return normalized;
    }

    for (final article in const ['the ', 'an ', 'a ']) {
      if (normalized.startsWith(article)) {
        final stripped = normalized.substring(article.length).trimLeft();
        if (stripped.isNotEmpty) return stripped;
      }
    }

    if (normalized.startsWith('ال') && normalized.length > 2) {
      final stripped = normalized.substring(2).trimLeft();
      if (stripped.isNotEmpty) return stripped;
    }

    return normalized;
  }

  static int _compareNames(String a, String b, {required bool ignoreArticles}) {
    final ka = sortKey(a, ignoreArticles: ignoreArticles);
    final kb = sortKey(b, ignoreArticles: ignoreArticles);
    final cmp = ka.compareTo(kb);
    if (cmp != 0) return cmp;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static int _compareAlbumTracks(
    AudioItem a,
    AudioItem b, {
    required bool ignoreArticles,
  }) {
    final aHasNo = a.trackNumber > 0;
    final bHasNo = b.trackNumber > 0;
    if (aHasNo && bHasNo && a.trackNumber != b.trackNumber) {
      return a.trackNumber.compareTo(b.trackNumber);
    }
    if (aHasNo != bHasNo) {
      return aHasNo ? -1 : 1;
    }
    return _compareNames(a.title, b.title, ignoreArticles: ignoreArticles);
  }

  static AudioItem? _pickCoverTrack(
    List<AudioItem> tracks, {
    Map<String, String> customCoversByUri = const {},
  }) {
    if (tracks.isEmpty) return null;
    if (customCoversByUri.isNotEmpty) {
      for (final t in tracks) {
        final cover = customCoversByUri[t.contentUri];
        if (cover != null && cover.trim().isNotEmpty) return t;
      }
    }
    for (final t in tracks) {
      if (t.albumId > 0) return t;
    }
    return tracks.first;
  }

  static String _normalizedAlbumName(AudioItem track) {
    final raw = _collapseSpaces(track.album);
    if (_isBlankOrUnknown(
      raw,
      const {'<unknown>', 'unknown', 'unknown album'},
    )) {
      return unknownAlbumFallback;
    }
    return raw;
  }

  static String _normalizedGenreName(AudioItem track) {
    final raw = _collapseSpaces(track.genre);
    if (_isBlankOrUnknown(
      raw,
      const {'<unknown>', 'unknown', 'unknown genre'},
    )) {
      return unknownGenreFallback;
    }
    return raw;
  }

  static int _countDistinctAlbums(List<AudioItem> tracks) {
    final albums = <String>{};
    for (final t in tracks) {
      albums.add(_normalizedAlbumName(t).toLowerCase());
    }
    return albums.length;
  }

  static int _sumDurationMs(List<AudioItem> tracks) => tracks.fold<int>(
        0,
        (sum, t) => sum + (t.durationMs > 0 ? t.durationMs : 0),
      );

  static int _sumSizeBytes(List<AudioItem> tracks) => tracks.fold<int>(
        0,
        (sum, t) => sum + (t.sizeBytes > 0 ? t.sizeBytes : 0),
      );

  /// Indexes [tracks] into sorted [AudioArtistGroup], [AudioAlbumGroup], and
  /// [AudioGenreGroup] collections, optionally filtered by [query].
  ///
  /// When [customCoversByUri] is provided, group cover selection prioritizes
  /// tracks that have a non-empty custom cover override/gradient before falling
  /// back to tracks with embedded `albumId > 0`.
  static AudioTagIndex index(
    List<AudioItem> tracks, {
    AudioTagSplitConfig config = const AudioTagSplitConfig(),
    String query = '',
    Map<String, String> customCoversByUri = const {},
  }) {
    if (tracks.isEmpty) {
      return const AudioTagIndex();
    }

    final artistBuckets = <String, _GroupAccumulator>{};
    final albumBuckets = <String, _GroupAccumulator>{};
    final genreBuckets = <String, _GroupAccumulator>{};
    final delimiterPattern =
        (config.splitMultiArtists && config.delimiters.isNotEmpty)
            ? _getCachedDelimiterPattern(config.delimiters)
            : null;

    for (final track in tracks) {
      final rawArtist = _isBlankOrUnknown(
        track.artist,
        const {'<unknown>', 'unknown', 'unknown artist'},
      )
          ? (track.albumArtist.trim().isNotEmpty
              ? track.albumArtist
              : track.artist)
          : track.artist;

      final collapsedArtist = _collapseSpaces(rawArtist);
      final List<String> splitNames;
      if (_isBlankOrUnknown(
        collapsedArtist,
        const {'<unknown>', 'unknown', 'unknown artist'},
      )) {
        splitNames = const [unknownArtistFallback];
      } else if (delimiterPattern == null) {
        splitNames = [collapsedArtist];
      } else {
        splitNames = _splitCollapsedWithPattern(
          collapsedArtist,
          delimiterPattern,
        );
      }
      for (final artistName in splitNames) {
        final key = artistName.toLowerCase();
        artistBuckets
            .putIfAbsent(key, () => _GroupAccumulator(artistName))
            .addTrack(track);
      }

      final albumName = _normalizedAlbumName(track);
      albumBuckets
          .putIfAbsent(albumName.toLowerCase(), () => _GroupAccumulator(albumName))
          .addTrack(track);

      final genreName = _normalizedGenreName(track);
      genreBuckets
          .putIfAbsent(genreName.toLowerCase(), () => _GroupAccumulator(genreName))
          .addTrack(track);
    }

    final q = query.trim().toLowerCase();
    final ignoreArticles = config.ignoreLeadingArticles;

    List<AudioItem> sortTracksByTitle(List<AudioItem> src) {
      if (src.length <= 1) return List<AudioItem>.unmodifiable(src);
      final keyed = [
        for (final t in src)
          (
            track: t,
            key: sortKey(t.title, ignoreArticles: ignoreArticles),
            lower: t.title.toLowerCase(),
          ),
      ]..sort((a, b) {
          final cmp = a.key.compareTo(b.key);
          return cmp != 0 ? cmp : a.lower.compareTo(b.lower);
        });
      return List<AudioItem>.unmodifiable([for (final e in keyed) e.track]);
    }

    final artists = <AudioArtistGroup>[];
    for (final acc in artistBuckets.values) {
      final unmodifiable = sortTracksByTitle(acc.tracks);
      if (q.isNotEmpty) {
        final matches = acc.name.toLowerCase().contains(q) ||
            unmodifiable.any(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.album.toLowerCase().contains(q) ||
                  t.genre.toLowerCase().contains(q),
            );
        if (!matches) continue;
      }
      artists.add(
        AudioArtistGroup(
          name: acc.name,
          tracks: unmodifiable,
          trackCount: unmodifiable.length,
          totalDurationMs: _sumDurationMs(unmodifiable),
          totalSizeBytes: _sumSizeBytes(unmodifiable),
          coverTrack: _pickCoverTrack(
            unmodifiable,
            customCoversByUri: customCoversByUri,
          ),
          albumCount: _countDistinctAlbums(unmodifiable),
        ),
      );
    }
    if (artists.length > 1) {
      final keyedArtists = [
        for (final g in artists)
          (
            group: g,
            key: sortKey(g.name, ignoreArticles: ignoreArticles),
            lower: g.name.toLowerCase(),
          ),
      ]..sort((a, b) {
          final cmp = a.key.compareTo(b.key);
          return cmp != 0 ? cmp : a.lower.compareTo(b.lower);
        });
      artists
        ..clear()
        ..addAll(keyedArtists.map((e) => e.group));
    }

    final albums = <AudioAlbumGroup>[];
    for (final acc in albumBuckets.values) {
      final sortedTracks = List<AudioItem>.of(acc.tracks)
        ..sort(
          (a, b) => _compareAlbumTracks(
            a,
            b,
            ignoreArticles: ignoreArticles,
          ),
        );
      var representativeArtist = '';
      var representativeYear = 0;
      for (final t in sortedTracks) {
        if (representativeArtist.isEmpty) {
          if (t.albumArtist.trim().isNotEmpty) {
            representativeArtist = _collapseSpaces(t.albumArtist);
          } else if (!_isBlankOrUnknown(
            t.artist,
            const {'<unknown>', 'unknown', 'unknown artist'},
          )) {
            representativeArtist = _collapseSpaces(t.artist);
          }
        }
        if (t.year > representativeYear) {
          representativeYear = t.year;
        }
      }
      if (representativeArtist.isEmpty) {
        representativeArtist = unknownArtistFallback;
      }

      if (q.isNotEmpty) {
        final matches = acc.name.toLowerCase().contains(q) ||
            representativeArtist.toLowerCase().contains(q) ||
            sortedTracks.any(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.artist.toLowerCase().contains(q) ||
                  t.albumArtist.toLowerCase().contains(q) ||
                  t.genre.toLowerCase().contains(q),
            );
        if (!matches) continue;
      }
      final unmodifiable = List<AudioItem>.unmodifiable(sortedTracks);
      albums.add(
        AudioAlbumGroup(
          name: acc.name,
          tracks: unmodifiable,
          trackCount: unmodifiable.length,
          totalDurationMs: _sumDurationMs(unmodifiable),
          totalSizeBytes: _sumSizeBytes(unmodifiable),
          coverTrack: _pickCoverTrack(
            unmodifiable,
            customCoversByUri: customCoversByUri,
          ),
          albumCount: 1,
          artist: representativeArtist,
          year: representativeYear,
        ),
      );
    }
    if (albums.length > 1) {
      final keyedAlbums = [
        for (final g in albums)
          (
            group: g,
            key: sortKey(g.name, ignoreArticles: ignoreArticles),
            lower: g.name.toLowerCase(),
          ),
      ]..sort((a, b) {
          final cmp = a.key.compareTo(b.key);
          return cmp != 0 ? cmp : a.lower.compareTo(b.lower);
        });
      albums
        ..clear()
        ..addAll(keyedAlbums.map((e) => e.group));
    }

    final genres = <AudioGenreGroup>[];
    for (final acc in genreBuckets.values) {
      final unmodifiable = sortTracksByTitle(acc.tracks);
      if (q.isNotEmpty) {
        final matches = acc.name.toLowerCase().contains(q) ||
            unmodifiable.any(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.artist.toLowerCase().contains(q) ||
                  t.album.toLowerCase().contains(q),
            );
        if (!matches) continue;
      }
      genres.add(
        AudioGenreGroup(
          name: acc.name,
          tracks: unmodifiable,
          trackCount: unmodifiable.length,
          totalDurationMs: _sumDurationMs(unmodifiable),
          totalSizeBytes: _sumSizeBytes(unmodifiable),
          coverTrack: _pickCoverTrack(
            unmodifiable,
            customCoversByUri: customCoversByUri,
          ),
          albumCount: _countDistinctAlbums(unmodifiable),
        ),
      );
    }
    if (genres.length > 1) {
      final keyedGenres = [
        for (final g in genres)
          (
            group: g,
            key: sortKey(g.name, ignoreArticles: ignoreArticles),
            lower: g.name.toLowerCase(),
          ),
      ]..sort((a, b) {
          final cmp = a.key.compareTo(b.key);
          return cmp != 0 ? cmp : a.lower.compareTo(b.lower);
        });
      genres
        ..clear()
        ..addAll(keyedGenres.map((e) => e.group));
    }

    return AudioTagIndex(
      artists: List<AudioArtistGroup>.unmodifiable(artists),
      albums: List<AudioAlbumGroup>.unmodifiable(albums),
      genres: List<AudioGenreGroup>.unmodifiable(genres),
    );
  }
}

class _GroupAccumulator {
  _GroupAccumulator(this.name);

  final String name;
  final List<AudioItem> tracks = [];
  final Set<String> _seenTrackKeys = {};

  void addTrack(AudioItem track) {
    final key = track.contentUri.isNotEmpty
        ? track.contentUri.toLowerCase()
        : 'id:${track.id}:${track.title.toLowerCase()}';
    if (_seenTrackKeys.add(key)) {
      tracks.add(track);
    }
  }
}
