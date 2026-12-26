import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/search/speech_index.dart';
import 'package:oh_player/data/transcription/transcription_service.dart';

void main() {
  const audio = AudioItem(
    id: 1,
    contentUri: 'a',
    title: 'Physics',
    artist: '',
    album: '',
    durationMs: 60000,
    sizeBytes: 4000,
    formatBadge: 'AAC',
  );
  const video = VideoItem(
    id: 1,
    contentUri: 'v',
    title: 'Lecture',
    displayName: 'lecture.mp4',
    folderId: 'd',
    folderName: 'D',
    durationMs: 60000,
    sizeBytes: 4000,
    width: 1,
    height: 1,
    dateAddedSec: 0,
  );
  const cue = TranscriptSegment(
    startMs: 2000,
    endMs: 8000,
    text: 'إزّيــك، Gravity gravity',
    wordStartsMs: [2000, 4300, 6100],
  );
  MediaTranscript row(String uri) => MediaTranscript(
    id: uri,
    contentUri: uri,
    mediaTitle: uri,
    languageMode: 'en',
    modelId: 'base-q5_1',
    fullText: cue.text,
    segmentsJson: TranscriptSegment.encodeList([cue]),
    durationMs: 60000,
    createdAt: 1,
    updatedAt: 1,
  );
  final lines = buildSpeechIndex([
    row('a'),
    row('v'),
    row('a'),
    row('private'),
  ]);
  List<int?> find(String q, SpeechScope scope) => searchSpeech(
    lines,
    q,
    {'v': video},
    {'a': audio},
    scope,
  ).map((h) => h.timestampMs).toList();
  test(
    'Arabic vowels, elongation and hamza normalize, private and repeated rows stay out',
    () {
      expect(find('ازيك', SpeechScope.all), [2000, 2000]);
      expect(find('إزيك gravity', SpeechScope.audio), [2000]);
      expect(find('،!', SpeechScope.all), isEmpty);
    },
  );
  test('Every spoken occurrence keeps its timestamp for each media type', () {
    expect(find('GRAVITY', SpeechScope.video), [4300, 6100]);
    expect(find('Gravity', SpeechScope.audio), [4300, 6100]);
    expect(find('Gravity', SpeechScope.all), [4300, 6100, 4300, 6100]);
  });
  test('Old segments without token offsets retain cue timing', () {
    final old = SpeechLine(
      'a',
      const TranscriptSegment(startMs: 321, endMs: 600, text: 'two words'),
    );
    expect(
      searchSpeech(
        [old],
        'words',
        {},
        {'a': audio},
        SpeechScope.all,
      ).single.timestampMs,
      321,
    );
  });
  test('Non-overlapping repetitions are preserved across pauses', () {
    final out = TranscriptionService.postProcessSegments([
      cue,
      const TranscriptSegment(startMs: 8500, endMs: 10000, text: cueText),
    ], TranscriptionLanguageMode.english);
    expect(out, hasLength(2));
    expect(out.first.wordStartsMs, [2000, 4300, 6100]);
  });
  test('Speech preceding a typical closing phrase survives processing', () {
    expect(
      TranscriptionService.cleanTranscriptText(
        'Study gravity. Thank you for watching.',
        TranscriptionLanguageMode.english,
      ),
      contains('gravity'),
    );
    expect(
      TranscriptionService.cleanTranscriptText(
        'hello hello hello',
        TranscriptionLanguageMode.english,
      ),
      contains('hello'),
    );
  });
}

const cueText = 'إزّيــك، Gravity gravity';
