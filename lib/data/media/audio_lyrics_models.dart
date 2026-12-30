import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Origin of a resolved lyrics document for an audio track.
enum AudioLyricsSource {
  none('none'),
  embedded('embedded'),
  sidecarLrc('sidecar_lrc'),
  sidecarTxt('sidecar_txt'),
  userSaved('user_saved'),
  webSample('web_sample');

  const AudioLyricsSource(this.key);
  final String key;

  static AudioLyricsSource fromKey(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'embedded' => AudioLyricsSource.embedded,
      'sidecar_lrc' || 'sidecarlrc' => AudioLyricsSource.sidecarLrc,
      'sidecar_txt' || 'sidecartxt' => AudioLyricsSource.sidecarTxt,
      'user_saved' || 'usersaved' => AudioLyricsSource.userSaved,
      'web_sample' || 'websample' => AudioLyricsSource.webSample,
      _ => AudioLyricsSource.none,
    };
  }
}

/// A single word-level timestamped segment inside an Enhanced LRC line
/// (e.g. `<00:12.40>word`).
@immutable
class LyricWord {
  const LyricWord({
    required this.timestampMs,
    required this.text,
  });

  final int timestampMs;
  final String text;

  LyricWord copyWith({
    int? timestampMs,
    String? text,
  }) {
    return LyricWord(
      timestampMs: timestampMs ?? this.timestampMs,
      text: text ?? this.text,
    );
  }

  Map<String, dynamic> toJson() => {
        'timestampMs': timestampMs,
        'text': text,
      };

  factory LyricWord.fromJson(Map<String, dynamic> json) {
    return LyricWord(
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      text: json['text']?.toString() ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LyricWord &&
            other.timestampMs == timestampMs &&
            other.text == text);
  }

  @override
  int get hashCode => Object.hash(timestampMs, text);

  @override
  String toString() => 'LyricWord(timestampMs: $timestampMs, text: $text)';
}

/// A single timestamped lyric entry inside a synced `.lrc` document.
@immutable
class LyricLine {
  const LyricLine({
    required this.timestampMs,
    required this.text,
    this.words = const [],
  });

  final int timestampMs;
  final String text;
  final List<LyricWord> words;

  bool get hasWordTimings => words.isNotEmpty;

  LyricLine copyWith({
    int? timestampMs,
    String? text,
    List<LyricWord>? words,
  }) {
    return LyricLine(
      timestampMs: timestampMs ?? this.timestampMs,
      text: text ?? this.text,
      words: words ?? this.words,
    );
  }

  Map<String, dynamic> toJson() => {
        'timestampMs': timestampMs,
        'text': text,
        if (words.isNotEmpty)
          'words': words.map((w) => w.toJson()).toList(growable: false),
      };

  factory LyricLine.fromJson(Map<String, dynamic> json) {
    final rawWords = json['words'];
    final parsedWords = rawWords is List
        ? rawWords
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (m) => LyricWord.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <LyricWord>[];
    return LyricLine(
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      text: json['text']?.toString() ?? '',
      words: parsedWords,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LyricLine &&
            other.timestampMs == timestampMs &&
            other.text == text &&
            listEquals(other.words, words));
  }

  @override
  int get hashCode => Object.hash(timestampMs, text, Object.hashAll(words));

  @override
  String toString() =>
      'LyricLine(timestampMs: $timestampMs, text: $text, words: ${words.length})';
}

/// Parsed lyrics representation supporting both synced `.lrc` timelines and
/// plain unsynced text.
@immutable
class AudioLyricsDocument {
  const AudioLyricsDocument({
    this.lines = const [],
    this.plainText = '',
    this.isSynced = false,
    this.offsetMs = 0,
    this.title,
    this.artist,
    this.album,
    this.source = AudioLyricsSource.none,
    this.sidecarPath,
  });

  static const AudioLyricsDocument empty = AudioLyricsDocument();

  final List<LyricLine> lines;
  final String plainText;
  final bool isSynced;
  final int offsetMs;
  final String? title;
  final String? artist;
  final String? album;
  final AudioLyricsSource source;
  final String? sidecarPath;

  bool get isEmpty => lines.isEmpty && plainText.trim().isEmpty;
  bool get isNotEmpty => !isEmpty;

  /// Non-empty text lines suitable for plain viewing or tap-to-sync stamping.
  List<String> get editableTextLines {
    if (isSynced && lines.isNotEmpty) {
      return lines.map((l) => l.text).toList(growable: false);
    }
    if (plainText.trim().isEmpty) return const [];
    return plainText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  AudioLyricsDocument copyWith({
    List<LyricLine>? lines,
    String? plainText,
    bool? isSynced,
    int? offsetMs,
    String? title,
    bool clearTitle = false,
    String? artist,
    bool clearArtist = false,
    String? album,
    bool clearAlbum = false,
    AudioLyricsSource? source,
    String? sidecarPath,
    bool clearSidecarPath = false,
  }) {
    return AudioLyricsDocument(
      lines: lines ?? this.lines,
      plainText: plainText ?? this.plainText,
      isSynced: isSynced ?? this.isSynced,
      offsetMs: offsetMs ?? this.offsetMs,
      title: clearTitle ? null : (title ?? this.title),
      artist: clearArtist ? null : (artist ?? this.artist),
      album: clearAlbum ? null : (album ?? this.album),
      source: source ?? this.source,
      sidecarPath: clearSidecarPath ? null : (sidecarPath ?? this.sidecarPath),
    );
  }

  Map<String, dynamic> toJson() => {
        'lines': lines.map((l) => l.toJson()).toList(growable: false),
        'plainText': plainText,
        'isSynced': isSynced,
        'offsetMs': offsetMs,
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        'source': source.key,
        if (sidecarPath != null) 'sidecarPath': sidecarPath,
      };

  factory AudioLyricsDocument.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'];
    final parsedLines = rawLines is List
        ? rawLines
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (m) => LyricLine.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <LyricLine>[];
    return AudioLyricsDocument(
      lines: parsedLines,
      plainText: json['plainText']?.toString() ?? '',
      isSynced: json['isSynced'] == true && parsedLines.isNotEmpty,
      offsetMs: (json['offsetMs'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString(),
      artist: json['artist']?.toString(),
      album: json['album']?.toString(),
      source: AudioLyricsSource.fromKey(json['source']?.toString()),
      sidecarPath: json['sidecarPath']?.toString(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioLyricsDocument &&
            listEquals(other.lines, lines) &&
            other.plainText == plainText &&
            other.isSynced == isSynced &&
            other.offsetMs == offsetMs &&
            other.title == title &&
            other.artist == artist &&
            other.album == album &&
            other.source == source &&
            other.sidecarPath == sidecarPath);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(lines),
        plainText,
        isSynced,
        offsetMs,
        title,
        artist,
        album,
        source,
        sidecarPath,
      );
}

/// Deep module for `.lrc` (standard & Enhanced word-synced `<mm:ss.xx>`)
/// parsing, serialization, active-line/word lookup, proportional plain-lyrics
/// live estimation, and line-based A-B repeat range calculation.
abstract final class LrcParser {
  static final RegExp _timestampPattern =
      RegExp(r'\[(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?\]');
  static final RegExp _wordTimestampPattern =
      RegExp(r'<(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?>');
  static final RegExp _metaTagPattern =
      RegExp(r'^\[([a-zA-Z]{2,10})\s*:\s*(.*?)\s*\]$');

  /// Parses raw `.lrc` (including Enhanced LRC `<mm:ss.xx>` word tags) or plain
  /// lyrics text into a normalized [AudioLyricsDocument].
  static AudioLyricsDocument parse(
    String raw, {
    AudioLyricsSource source = AudioLyricsSource.userSaved,
    String? sidecarPath,
  }) {
    final cleanedRaw = raw.replaceFirst('\uFEFF', '');
    final normalized =
        cleanedRaw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.trim().isEmpty) {
      return AudioLyricsDocument(
        source: AudioLyricsSource.none,
        sidecarPath: sidecarPath,
      );
    }

    String? title;
    String? artist;
    String? album;
    var offsetMs = 0;

    final indexedTimedLines = <({
      int timestampMs,
      int order,
      String text,
      List<LyricWord> words,
    })>[];
    final plainFallbackLines = <String>[];
    var orderCounter = 0;

    for (final rawLine in normalized.split('\n')) {
      final trimmedLine = rawLine.trim();
      if (trimmedLine.isEmpty) {
        plainFallbackLines.add('');
        continue;
      }

      final timestampMatches = _timestampPattern.allMatches(trimmedLine).toList();
      if (timestampMatches.isNotEmpty) {
        final rawBody = trimmedLine.replaceAll(_timestampPattern, '').trim();
        final lineTimestamps = timestampMatches
            .map(_parseTimestampMatch)
            .toList(growable: false);
        final primaryTsMs = lineTimestamps.first;
        final parsedEnhanced = _parseWordTimings(rawBody, primaryTsMs);
        var anchorTsMs = primaryTsMs;
        if (lineTimestamps.length > 1 && parsedEnhanced.words.isNotEmpty) {
          final firstWordTs = parsedEnhanced.words.first.timestampMs;
          var bestDist = (anchorTsMs - firstWordTs).abs();
          for (var i = 1; i < lineTimestamps.length; i++) {
            final dist = (lineTimestamps[i] - firstWordTs).abs();
            if (dist < bestDist) {
              bestDist = dist;
              anchorTsMs = lineTimestamps[i];
            }
          }
        }
        for (final tsMs in lineTimestamps) {
          final deltaMs = tsMs - anchorTsMs;
          final shiftedWords = parsedEnhanced.words.isEmpty
              ? const <LyricWord>[]
              : (deltaMs == 0
                  ? parsedEnhanced.words
                  : parsedEnhanced.words
                      .map(
                        (w) => w.copyWith(
                          timestampMs: math.max(0, w.timestampMs + deltaMs),
                        ),
                      )
                      .toList(growable: false));
          indexedTimedLines.add((
            timestampMs: tsMs,
            order: orderCounter++,
            text: parsedEnhanced.cleanText,
            words: shiftedWords,
          ));
        }
        continue;
      }

      final metaMatch = _metaTagPattern.firstMatch(trimmedLine);
      if (metaMatch != null) {
        final key = metaMatch.group(1)!.toLowerCase();
        final value = metaMatch.group(2)!.trim();
        switch (key) {
          case 'ti':
            if (value.isNotEmpty) title = value;
          case 'ar':
            if (value.isNotEmpty) artist = value;
          case 'al':
            if (value.isNotEmpty) album = value;
          case 'offset':
            final parsedOffset = int.tryParse(value);
            if (parsedOffset != null) offsetMs = parsedOffset;
          default:
            // Known LRC metadata tags (by, re, ve, length, au, la) are ignored
            // as display lines when parsing synced files.
            break;
        }
        continue;
      }

      plainFallbackLines.add(trimmedLine);
    }

    if (indexedTimedLines.isNotEmpty) {
      indexedTimedLines.sort((a, b) {
        final cmp = a.timestampMs.compareTo(b.timestampMs);
        if (cmp != 0) return cmp;
        return a.order.compareTo(b.order);
      });
      final sortedLines = indexedTimedLines
          .map(
            (e) => LyricLine(
              timestampMs: e.timestampMs,
              text: e.text,
              words: e.words,
            ),
          )
          .toList(growable: false);
      final derivedPlain = sortedLines
          .map((l) => l.text)
          .where((t) => t.isNotEmpty)
          .join('\n');
      return AudioLyricsDocument(
        lines: sortedLines,
        plainText: derivedPlain,
        isSynced: true,
        offsetMs: offsetMs,
        title: title,
        artist: artist,
        album: album,
        source: source,
        sidecarPath: sidecarPath,
      );
    }

    final plainJoined = plainFallbackLines.join('\n').trim();
    if (plainJoined.isEmpty) {
      return AudioLyricsDocument(
        offsetMs: offsetMs,
        title: title,
        artist: artist,
        album: album,
        source: AudioLyricsSource.none,
        sidecarPath: sidecarPath,
      );
    }

    return AudioLyricsDocument(
      lines: const [],
      plainText: plainJoined,
      isSynced: false,
      offsetMs: offsetMs,
      title: title,
      artist: artist,
      album: album,
      source: source,
      sidecarPath: sidecarPath,
    );
  }

  /// Parses optional Enhanced LRC `<mm:ss.xx>` inline word timestamps out of a
  /// line body and returns clean display text alongside ordered [LyricWord]s.
  static ({String cleanText, List<LyricWord> words}) _parseWordTimings(
    String rawBody,
    int lineTimestampMs,
  ) {
    final matches = _wordTimestampPattern.allMatches(rawBody).toList();
    if (matches.isEmpty) {
      return (cleanText: rawBody, words: const []);
    }

    final words = <LyricWord>[];
    final textBuf = StringBuffer();

    final leading = rawBody.substring(0, matches.first.start).trim();
    if (leading.isNotEmpty) {
      words.add(LyricWord(timestampMs: lineTimestampMs, text: leading));
      textBuf.write(leading);
    }

    for (var i = 0; i < matches.length; i++) {
      final match = matches[i];
      final wordTsMs = _parseTimestampMatch(match);
      final segStart = match.end;
      final segEnd =
          i + 1 < matches.length ? matches[i + 1].start : rawBody.length;
      final segText = rawBody.substring(segStart, segEnd).trim();
      if (segText.isEmpty) continue;
      words.add(LyricWord(timestampMs: wordTsMs, text: segText));
      if (textBuf.isNotEmpty) textBuf.write(' ');
      textBuf.write(segText);
    }

    final cleanText = textBuf.toString().trim();
    return (
      cleanText: cleanText,
      words: List<LyricWord>.unmodifiable(words),
    );
  }

  /// Formats a millisecond timestamp as `[mm:ss.xx]` (or `[mm:ss.xxx]` when
  /// sub-10ms precision is present so serialization round-trips losslessly).
  static String formatTimestamp(int timestampMs) =>
      '[${_formatTimestampInner(timestampMs)}]';

  /// Formats a millisecond Enhanced LRC word timestamp as `<mm:ss.xx>`.
  static String formatWordTimestamp(int timestampMs) =>
      '<${_formatTimestampInner(timestampMs)}>';

  static String _formatTimestampInner(int timestampMs) {
    final safeMs = timestampMs < 0 ? 0 : timestampMs;
    final minutes = safeMs ~/ 60000;
    final seconds = (safeMs % 60000) ~/ 1000;
    final millis = safeMs % 1000;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (millis % 10 != 0) {
      final xxx = millis.toString().padLeft(3, '0');
      return '$mm:$ss.$xxx';
    }
    final xx = (millis ~/ 10).toString().padLeft(2, '0');
    return '$mm:$ss.$xx';
  }

  /// Serializes [doc] to clean `.lrc` format (preserving Enhanced LRC word
  /// timestamps when present, or plain text if unsynced) that round-trips
  /// accurately through [parse].
  static String serialize(AudioLyricsDocument doc) {
    if (!doc.isSynced || doc.lines.isEmpty) {
      return doc.plainText.trim();
    }

    final buffer = StringBuffer();
    if (doc.title != null && doc.title!.trim().isNotEmpty) {
      buffer.writeln('[ti:${doc.title!.trim()}]');
    }
    if (doc.artist != null && doc.artist!.trim().isNotEmpty) {
      buffer.writeln('[ar:${doc.artist!.trim()}]');
    }
    if (doc.album != null && doc.album!.trim().isNotEmpty) {
      buffer.writeln('[al:${doc.album!.trim()}]');
    }
    if (doc.offsetMs != 0) {
      final sign = doc.offsetMs > 0 ? '+' : '';
      buffer.writeln('[offset:$sign${doc.offsetMs}]');
    }

    final sorted = List<LyricLine>.of(doc.lines)
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    for (var i = 0; i < sorted.length; i++) {
      final line = sorted[i];
      buffer.write(formatTimestamp(line.timestampMs));
      if (line.words.isNotEmpty) {
        for (var w = 0; w < line.words.length; w++) {
          final word = line.words[w];
          if (w > 0) buffer.write(' ');
          buffer.write(formatWordTimestamp(word.timestampMs));
          buffer.write(word.text);
        }
      } else {
        buffer.write(line.text);
      }
      if (i < sorted.length - 1) {
        buffer.writeln();
      }
    }
    return buffer.toString();
  }

  /// Binary-searches the active lyric index for [positionMs], honoring
  /// [AudioLyricsDocument.offsetMs] (positive offset advances lyrics earlier,
  /// negative offset delays lyrics).
  ///
  /// Returns `-1` when unsynced, empty, or before the first lyric timestamp.
  static int activeLineIndex(AudioLyricsDocument doc, int positionMs) {
    if (!doc.isSynced || doc.lines.isEmpty) return -1;
    final effectiveMs = positionMs + doc.offsetMs;
    if (effectiveMs < doc.lines.first.timestampMs) return -1;

    var low = 0;
    var high = doc.lines.length - 1;
    var best = -1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      if (doc.lines[mid].timestampMs <= effectiveMs) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return best;
  }

  /// Returns the active word index within [line] when Enhanced LRC word
  /// timestamps are present, or `-1` otherwise.
  static int activeWordIndex(
    LyricLine line,
    int positionMs, {
    int offsetMs = 0,
  }) {
    if (line.words.isEmpty) return -1;
    final effectiveMs = positionMs + offsetMs;
    if (effectiveMs < line.words.first.timestampMs) return -1;
    var best = -1;
    for (var i = 0; i < line.words.length; i++) {
      if (line.words[i].timestampMs <= effectiveMs) {
        best = i;
      } else {
        break;
      }
    }
    return best;
  }

  /// Estimates proportional line start timestamps across [trackDurationMs] for
  /// plain (unsynced) lyrics so both compact preview boxes and full-screen
  /// lyrics scroll and highlight live with playback and support tap-to-seek.
  static List<int> estimatePlainLineTimestamps(
    List<String> lines,
    int trackDurationMs,
  ) {
    if (lines.isEmpty || trackDurationMs <= 0) return const [];
    final spanMs = (trackDurationMs * 0.94).round();
    final weights = <int>[
      for (final l in lines)
        l.trim().isEmpty ? 6 : math.max(10, l.trim().length),
    ];
    final totalWeight = weights.fold<int>(0, (sum, w) => sum + w);
    var acc = 0;
    return List<int>.generate(
      lines.length,
      (i) {
        final ts = totalWeight > 0 ? (spanMs * acc) ~/ totalWeight : 0;
        acc += weights[i];
        return ts;
      },
      growable: false,
    );
  }

  /// Binary-searches the active line index for plain lyrics given timestamps
  /// returned by [estimatePlainLineTimestamps].
  static int activePlainLineIndex(List<int> estimatedTimestamps, int positionMs) {
    if (estimatedTimestamps.isEmpty) return -1;
    if (positionMs <= estimatedTimestamps.first) return 0;

    var low = 0;
    var high = estimatedTimestamps.length - 1;
    var best = 0;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      if (estimatedTimestamps[mid] <= positionMs) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return best;
  }

  /// Computes normalized `[0.0, 1.0]` progress within the active synced line.
  static double computeLineProgress(
    AudioLyricsDocument doc,
    int activeIndex,
    int positionMs, {
    required int trackDurationMs,
  }) {
    if (!doc.isSynced || activeIndex < 0 || activeIndex >= doc.lines.length) {
      return 0.0;
    }
    final effectiveMs = positionMs + doc.offsetMs;
    final startMs = doc.lines[activeIndex].timestampMs;
    int endMs;
    if (activeIndex + 1 < doc.lines.length) {
      endMs = doc.lines[activeIndex + 1].timestampMs;
    } else if (trackDurationMs > startMs) {
      endMs = trackDurationMs;
    } else {
      endMs = startMs + 4000;
    }
    final span = endMs - startMs;
    if (span <= 0) return 1.0;
    return ((effectiveMs - startMs) / span).clamp(0.0, 1.0);
  }

  /// Computes normalized `[0.0, 1.0]` progress within the active plain lyric
  /// line using [estimatedTimestamps] from [estimatePlainLineTimestamps].
  static double computePlainLineProgress(
    List<int> estimatedTimestamps,
    int activeIndex,
    int positionMs, {
    required int trackDurationMs,
  }) {
    if (estimatedTimestamps.isEmpty ||
        activeIndex < 0 ||
        activeIndex >= estimatedTimestamps.length) {
      return 0.0;
    }
    final startMs = estimatedTimestamps[activeIndex];
    int endMs;
    if (activeIndex + 1 < estimatedTimestamps.length) {
      endMs = estimatedTimestamps[activeIndex + 1];
    } else if (trackDurationMs > startMs) {
      endMs = trackDurationMs;
    } else {
      endMs = startMs + 4000;
    }
    final span = endMs - startMs;
    if (span <= 0) return 1.0;
    return ((positionMs - startMs) / span).clamp(0.0, 1.0);
  }

  /// Computes a safe playback `[startMs, endMs]` range for Line-Based A-B
  /// Repeat across `[startIndex..endIndex]` (inclusive).
  ///
  /// Normalizes reversed indices (`startIndex > endIndex`), accounts for
  /// `doc.offsetMs`, advances past duplicate timestamps when resolving the
  /// end timestamp, and guarantees `0 <= startMs < endMs`.
  static ({int startMs, int endMs})? computeLineRangeMs(
    AudioLyricsDocument doc,
    int startIndex,
    int endIndex, {
    required int trackDurationMs,
  }) {
    if (!doc.isSynced || doc.lines.isEmpty) return null;

    final maxIdx = doc.lines.length - 1;
    final lo = math.min(startIndex, endIndex).clamp(0, maxIdx);
    final hi = math.max(startIndex, endIndex).clamp(0, maxIdx);

    final lastLinePlaybackMs = math.max(0, doc.lines.last.timestampMs - doc.offsetMs);
    final hasKnownDuration = trackDurationMs > 0;
    final upperBoundMs = hasKnownDuration
        ? trackDurationMs
        : math.max(lastLinePlaybackMs + 4000, 4000);

    var startMs = (doc.lines[lo].timestampMs - doc.offsetMs).clamp(0, upperBoundMs);

    int? nextTimestampMs;
    final hiTs = doc.lines[hi].timestampMs;
    for (var i = hi + 1; i < doc.lines.length; i++) {
      if (doc.lines[i].timestampMs > hiTs) {
        nextTimestampMs = doc.lines[i].timestampMs;
        break;
      }
    }

    var endMs = nextTimestampMs != null
        ? (nextTimestampMs - doc.offsetMs).clamp(0, upperBoundMs)
        : upperBoundMs;

    if (endMs <= startMs) {
      if (hasKnownDuration) {
        if (startMs + 1000 <= upperBoundMs) {
          endMs = startMs + 1000;
        } else if (upperBoundMs > startMs) {
          endMs = upperBoundMs;
        } else if (upperBoundMs > 0) {
          startMs = math.max(0, upperBoundMs - 1000);
          endMs = upperBoundMs;
        } else {
          endMs = startMs + 1000;
        }
      } else {
        endMs = startMs + 3000;
      }
    }

    if (endMs <= startMs) return null;
    return (startMs: startMs, endMs: endMs);
  }

  static int _parseTimestampMatch(RegExpMatch match) {
    final minutes = int.tryParse(match.group(1) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(2) ?? '0') ?? 0;
    final fracRaw = match.group(3);
    var millis = 0;
    if (fracRaw != null && fracRaw.isNotEmpty) {
      if (fracRaw.length == 1) {
        millis = (int.tryParse(fracRaw) ?? 0) * 100;
      } else if (fracRaw.length == 2) {
        millis = (int.tryParse(fracRaw) ?? 0) * 10;
      } else {
        millis = int.tryParse(fracRaw.substring(0, 3)) ?? 0;
      }
    }
    return minutes * 60000 + seconds * 1000 + millis;
  }
}
