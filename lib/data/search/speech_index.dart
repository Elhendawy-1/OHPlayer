import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/oh_data_store.dart';
import '../db/oh_database.dart';
import '../media/video_models.dart';
import '../transcription/transcription_models.dart';
import 'universal_search_engine.dart';

final speechIndexProvider = StreamProvider.autoDispose<List<SpeechLine>>((ref) {
  return ref
      .watch(dataStoreProvider)
      .watchAllTranscripts()
      .asyncMap(
        (rows) async =>
            rows.length <= 3 && rows.every((r) => r.segmentsJson.length < 16000)
            ? buildSpeechIndex(rows)
            : await compute(buildSpeechIndex, rows),
      );
});

class SpeechLine {
  SpeechLine(this.uri, this.segment)
    : normalized = normalizeSpeech(segment.text);
  final String uri;
  final TranscriptSegment segment;
  final String normalized;
}

String normalizeSpeech(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

List<SpeechLine> buildSpeechIndex(List<MediaTranscript> rows) {
  final seen = <(String, int, String)>{};
  final lines = <SpeechLine>[];
  for (final row in rows) {
    for (final segment in TranscriptSegment.decodeList(row.segmentsJson)) {
      if (segment.startMs < 0 || segment.endMs < segment.startMs) continue;
      final line = SpeechLine(row.contentUri, segment);
      if (line.normalized.isNotEmpty &&
          seen.add((line.uri, segment.startMs, line.normalized))) {
        lines.add(line);
      }
    }
  }
  return lines;
}

enum SpeechScope { all, video, audio }

/// Only resolve current, visible media. Orphaned transcripts must not leak titles.
List<UniversalSearchHit> searchSpeech(
  List<SpeechLine> lines,
  String query,
  Map<String, VideoItem> videos,
  Map<String, AudioItem> audio,
  SpeechScope scope,
) {
  final q = normalizeSpeech(query);
  if (q.isEmpty) return const [];
  final hits = <UniversalSearchHit>[];
  for (final line in lines) {
    final v = scope == SpeechScope.audio ? null : videos[line.uri];
    final a = scope == SpeechScope.video ? null : audio[line.uri];
    if ((v == null && a == null) || !line.normalized.contains(q)) continue;
    final times = line.segment.wordStartsMs;
    final words = line.normalized.split(' ');
    final offsets = <int>{};
    for (
      var pos = line.normalized.indexOf(q);
      pos >= 0;
      pos = line.normalized.indexOf(q, pos + q.length)
    ) {
      final word = ' '.allMatches(line.normalized.substring(0, pos)).length;
      final time = times.length == words.length
          ? times[word]
          : line.segment.startMs;
      offsets.add(time.clamp(line.segment.startMs, line.segment.endMs));
    }
    for (final time in offsets) {
      hits.add(
        UniversalSearchHit(
          type: SearchResultType.subtitleCue,
          kind: v == null ? SearchHitKind.audio : SearchHitKind.subtitleCue,
          title: v?.title ?? a!.title,
          subtitle: line.segment.text,
          contentUri: line.uri,
          timestampMs: time,
          video: v,
          audio: v == null ? a : null,
        ),
      );
    }
  }
  return hits;
}
