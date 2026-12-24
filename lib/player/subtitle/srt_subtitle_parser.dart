import 'arabic_subtitle_normalizer.dart';

class SubtitleCue {
  const SubtitleCue({
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final int startMs;
  final int endMs;
  final String text;
}

class SrtSubtitleParser {
  const SrtSubtitleParser._();

  static final RegExp _timeLineRegex = RegExp(
    r'(?:(\d{1,2}):)?(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(?:(\d{1,2}):)?(\d{2}):(\d{2})[,.](\d{1,3})',
  );
  static final RegExp _htmlTagRegex = RegExp(r'<[^>]+>');
  static final RegExp _assOverrideRegex = RegExp(r'\{[^}]*\}');
  static final RegExp _assTimeRegex = RegExp(r'(\d+):(\d{2}):(\d{2})[.,](\d{2})');
  static final RegExp _blankLineSplit = RegExp(r'\n[ \t]*\n+');
  static final RegExp _assDialogueLineRegex = RegExp(
    r'^dialogue:\s*\d+\s*,\s*\d+:\d{2}:\d{2}[.,]\d{2}\s*,',
    caseSensitive: false,
    multiLine: true,
  );

  static List<SubtitleCue> parse(String rawText) {
    if (rawText.trim().isEmpty) return const [];
    final normalized = (rawText.startsWith('\uFEFF')
            ? rawText.substring(1)
            : rawText)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final lower = normalized.toLowerCase();
    if (lower.contains('[events]') || _assDialogueLineRegex.hasMatch(normalized)) {
      return _parseAss(normalized);
    }
    return _parseSrtOrVtt(normalized);
  }

  static List<SubtitleCue> _parseSrtOrVtt(String normalized) {
    final blocks = normalized.split(_blankLineSplit);
    final cues = <SubtitleCue>[];

    for (final block in blocks) {
      final lines = block
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isEmpty) continue;
      final firstUpper = lines.first.toUpperCase();
      if (firstUpper.startsWith('WEBVTT') ||
          firstUpper.startsWith('NOTE') ||
          firstUpper.startsWith('STYLE') ||
          firstUpper.startsWith('REGION')) {
        continue;
      }

      final timeIdx = lines.indexWhere((l) => _timeLineRegex.hasMatch(l));
      if (timeIdx < 0) continue;

      final match = _timeLineRegex.firstMatch(lines[timeIdx]);
      if (match == null) continue;

      final startH = int.tryParse(match.group(1) ?? '') ?? 0;
      final startM = int.tryParse(match.group(2) ?? '');
      final startS = int.tryParse(match.group(3) ?? '');
      final startMsPart =
          int.tryParse((match.group(4) ?? '').padRight(3, '0'));
      final endH = int.tryParse(match.group(5) ?? '') ?? 0;
      final endM = int.tryParse(match.group(6) ?? '');
      final endS = int.tryParse(match.group(7) ?? '');
      final endMsPart = int.tryParse((match.group(8) ?? '').padRight(3, '0'));
      if (startM == null ||
          startS == null ||
          startMsPart == null ||
          endM == null ||
          endS == null ||
          endMsPart == null) {
        continue;
      }

      final startMs = _toMillis(startH, startM, startS, startMsPart);
      final endMs = _toMillis(endH, endM, endS, endMsPart);

      final textLines = lines
          .skip(timeIdx + 1)
          .map(_cleanText)
          .where((l) => l.isNotEmpty)
          .map(ArabicSubtitleNormalizer.fixRtlLine)
          .toList();

      if (textLines.isNotEmpty && endMs > startMs) {
        cues.add(
          SubtitleCue(
            startMs: startMs,
            endMs: endMs,
            text: textLines.join('\n'),
          ),
        );
      }
    }

    cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    return cues;
  }

  static List<SubtitleCue> _parseAss(String normalized) {
    final cues = <SubtitleCue>[];
    for (final rawLine in normalized.split('\n')) {
      final line = rawLine.trim();
      if (!line.toLowerCase().startsWith('dialogue:')) continue;
      final colonIdx = line.indexOf(':');
      if (colonIdx < 0) continue;
      final payload = line.substring(colonIdx + 1).trim();

      // ASS Dialogue format has 9 commas before Text
      final parts = <String>[];
      var start = 0;
      for (var i = 0; i < 9; i++) {
        final comma = payload.indexOf(',', start);
        if (comma < 0) break;
        parts.add(payload.substring(start, comma));
        start = comma + 1;
      }
      if (parts.length < 9) continue;
      final textField = payload.substring(start);

      final startMs = _parseAssTime(parts[1].trim());
      final endMs = _parseAssTime(parts[2].trim());
      if (startMs == null || endMs == null || endMs <= startMs) continue;

      final rawText = textField
          .replaceAll(r'\N', '\n')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\h', ' ');
      final textLines = rawText
          .split('\n')
          .map(_cleanText)
          .where((l) => l.isNotEmpty)
          .map(ArabicSubtitleNormalizer.fixRtlLine)
          .toList();

      if (textLines.isNotEmpty) {
        cues.add(
          SubtitleCue(
            startMs: startMs,
            endMs: endMs,
            text: textLines.join('\n'),
          ),
        );
      }
    }
    cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    return cues;
  }

  static int? _parseAssTime(String text) {
    final m = _assTimeRegex.firstMatch(text);
    if (m == null) return null;
    final h = int.tryParse(m.group(1) ?? '');
    final min = int.tryParse(m.group(2) ?? '');
    final sec = int.tryParse(m.group(3) ?? '');
    final cs = int.tryParse(m.group(4) ?? '');
    if (h == null || min == null || sec == null || cs == null) return null;
    return (((h * 60) + min) * 60 + sec) * 1000 + (cs * 10);
  }

  static String _cleanText(String line) => line
      .replaceAll(_assOverrideRegex, '')
      .replaceAll(_htmlTagRegex, '')
      .trim();

  static List<SubtitleCue> findActiveCues(
    List<SubtitleCue> cues,
    int positionMs, {
    int delayMs = 0,
  }) {
    if (cues.isEmpty) return const [];
    final effectivePos = positionMs - delayMs;
    var low = 0;
    var high = cues.length - 1;
    var rightIdx = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (cues[mid].startMs <= effectivePos) {
        rightIdx = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    if (rightIdx < 0) return const [];
    final active = <SubtitleCue>[];
    var i = rightIdx;
    while (i >= 0 && (effectivePos - cues[i].startMs) <= 300000) {
      if (effectivePos <= cues[i].endMs) {
        active.add(cues[i]);
      }
      i--;
    }
    return active.reversed.toList();
  }

  static int? computeTapToSyncDelayMs(
    List<SubtitleCue> cues,
    int currentPositionMs,
  ) {
    if (cues.isEmpty) return null;
    SubtitleCue nearest = cues.first;
    var bestDiff = (nearest.startMs - currentPositionMs).abs();
    for (var i = 1; i < cues.length; i++) {
      final diff = (cues[i].startMs - currentPositionMs).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        nearest = cues[i];
      }
    }
    return currentPositionMs - nearest.startMs;
  }

  static int _toMillis(int h, int m, int s, int ms) =>
      (((h * 60) + m) * 60 + s) * 1000 + ms;
}
