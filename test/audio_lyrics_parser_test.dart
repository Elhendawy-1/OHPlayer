import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/audio_lyrics_models.dart';

void main() {
  group('LrcParser.parse', () {
    test('parses standard [mm:ss.xx], [mm:ss.xxx], [mm:ss] and metadata tags',
        () {
      const raw = '''
[ti:Midnight Jazz]
[ar:Studio Sessions]
[al:Late Night]
[offset:+250]
[00:05.50]First verse line
[00:12.125]Second verse line
[01:02]Third verse line
''';

      final doc = LrcParser.parse(
        raw,
        source: AudioLyricsSource.sidecarLrc,
        sidecarPath: '/music/midnight.lrc',
      );

      expect(doc.isSynced, isTrue);
      expect(doc.source, AudioLyricsSource.sidecarLrc);
      expect(doc.sidecarPath, '/music/midnight.lrc');
      expect(doc.title, 'Midnight Jazz');
      expect(doc.artist, 'Studio Sessions');
      expect(doc.album, 'Late Night');
      expect(doc.offsetMs, 250);
      expect(doc.lines.length, 3);
      expect(doc.lines[0], const LyricLine(timestampMs: 5500, text: 'First verse line'));
      expect(doc.lines[1], const LyricLine(timestampMs: 12125, text: 'Second verse line'));
      expect(doc.lines[2], const LyricLine(timestampMs: 62000, text: 'Third verse line'));
      expect(
        doc.plainText,
        'First verse line\nSecond verse line\nThird verse line',
      );
    });

    test('expands multi-timestamp lines and sorts chronologically', () {
      const raw = '''
[00:30.00]Bridge line
[00:10.00][01:02.50]Chorus repeated
[00:05.00]Intro line
''';

      final doc = LrcParser.parse(raw);

      expect(doc.isSynced, isTrue);
      expect(doc.lines.length, 4);
      expect(doc.lines[0], const LyricLine(timestampMs: 5000, text: 'Intro line'));
      expect(doc.lines[1], const LyricLine(timestampMs: 10000, text: 'Chorus repeated'));
      expect(doc.lines[2], const LyricLine(timestampMs: 30000, text: 'Bridge line'));
      expect(doc.lines[3], const LyricLine(timestampMs: 62500, text: 'Chorus repeated'));
    });

    test('parses negative offset and UTF-8 BOM cleanly', () {
      const raw = '\uFEFF[offset:-400]\r\n[00:02.00]Line one\r\n';
      final doc = LrcParser.parse(raw);
      expect(doc.isSynced, isTrue);
      expect(doc.offsetMs, -400);
      expect(doc.lines.single.timestampMs, 2000);
      expect(doc.lines.single.text, 'Line one');
    });

    test('treats untimed lyrics as unsynced plain text', () {
      const raw = '''
First line without timestamp
Second line without timestamp

Third paragraph line
''';

      final doc = LrcParser.parse(raw, source: AudioLyricsSource.sidecarTxt);

      expect(doc.isSynced, isFalse);
      expect(doc.lines, isEmpty);
      expect(doc.source, AudioLyricsSource.sidecarTxt);
      expect(doc.plainText, contains('First line without timestamp'));
      expect(doc.editableTextLines.length, 3);
    });

    test('returns empty document for blank input', () {
      final doc = LrcParser.parse('   \n\t  ');
      expect(doc.isEmpty, isTrue);
      expect(doc.isSynced, isFalse);
      expect(doc.source, AudioLyricsSource.none);
    });
  });

  group('LrcParser.serialize', () {
    test('round-trips synced document cleanly with metadata and offset', () {
      const original = AudioLyricsDocument(
        title: 'Symphony',
        artist: 'Vienna Orchestra',
        album: 'Masterpieces',
        offsetMs: -300,
        isSynced: true,
        source: AudioLyricsSource.userSaved,
        lines: [
          LyricLine(timestampMs: 0, text: 'Opening'),
          LyricLine(timestampMs: 12340, text: 'Centisecond precision'),
          LyricLine(timestampMs: 25678, text: 'Millisecond precision'),
        ],
        plainText: 'Opening\nCentisecond precision\nMillisecond precision',
      );

      final serialized = LrcParser.serialize(original);
      expect(serialized, contains('[ti:Symphony]'));
      expect(serialized, contains('[ar:Vienna Orchestra]'));
      expect(serialized, contains('[al:Masterpieces]'));
      expect(serialized, contains('[offset:-300]'));
      expect(serialized, contains('[00:00.00]Opening'));
      expect(serialized, contains('[00:12.34]Centisecond precision'));
      expect(serialized, contains('[00:25.678]Millisecond precision'));

      final reparsed = LrcParser.parse(serialized);
      expect(reparsed, original);
    });

    test('serializes unsynced document as trimmed plain text', () {
      const doc = AudioLyricsDocument(
        plainText: '  Line A\nLine B  ',
        isSynced: false,
        source: AudioLyricsSource.userSaved,
      );
      expect(LrcParser.serialize(doc), 'Line A\nLine B');
    });
  });

  group('LrcParser.activeLineIndex', () {
    final doc = LrcParser.parse('''
[00:05.00]Line 0
[00:10.00]Line 1
[00:20.00]Line 2
[00:35.00]Line 3
''');

    test('returns -1 before first line or when unsynced/empty', () {
      expect(LrcParser.activeLineIndex(doc, 0), -1);
      expect(LrcParser.activeLineIndex(doc, 4999), -1);
      expect(LrcParser.activeLineIndex(AudioLyricsDocument.empty, 15000), -1);
      expect(
        LrcParser.activeLineIndex(LrcParser.parse('Plain text'), 15000),
        -1,
      );
    });

    test('finds exact and intermediate timestamps via binary search', () {
      expect(LrcParser.activeLineIndex(doc, 5000), 0);
      expect(LrcParser.activeLineIndex(doc, 9999), 0);
      expect(LrcParser.activeLineIndex(doc, 10000), 1);
      expect(LrcParser.activeLineIndex(doc, 19999), 1);
      expect(LrcParser.activeLineIndex(doc, 20000), 2);
      expect(LrcParser.activeLineIndex(doc, 35000), 3);
      expect(LrcParser.activeLineIndex(doc, 999999), 3);
    });

    test('honors positive and negative timing offsetMs', () {
      final earlierDoc = doc.copyWith(offsetMs: 1000);
      expect(LrcParser.activeLineIndex(earlierDoc, 4000), 0);
      expect(LrcParser.activeLineIndex(earlierDoc, 9000), 1);

      final laterDoc = doc.copyWith(offsetMs: -1000);
      expect(LrcParser.activeLineIndex(laterDoc, 5500), -1);
      expect(LrcParser.activeLineIndex(laterDoc, 6000), 0);
    });
  });

  group('LrcParser.computeLineRangeMs', () {
    final doc = LrcParser.parse('''
[00:05.00]Line 0
[00:10.00]Line 1
[00:20.00]Line 2
[00:35.00]Line 3
''');

    test('computes [startMs, endMs] using next line timestamp', () {
      final range = LrcParser.computeLineRangeMs(
        doc,
        0,
        1,
        trackDurationMs: 60000,
      );
      expect(range, isNotNull);
      expect(range!.startMs, 5000);
      expect(range.endMs, 20000);
    });

    test('normalizes reversed startIndex > endIndex', () {
      final range = LrcParser.computeLineRangeMs(
        doc,
        2,
        1,
        trackDurationMs: 60000,
      );
      expect(range, isNotNull);
      expect(range!.startMs, 10000);
      expect(range.endMs, 35000);
    });

    test('uses trackDurationMs when endIndex is last line', () {
      final range = LrcParser.computeLineRangeMs(
        doc,
        2,
        3,
        trackDurationMs: 50000,
      );
      expect(range, isNotNull);
      expect(range!.startMs, 20000);
      expect(range.endMs, 50000);
    });

    test('clamps safely so endMs > startMs even near/past track end', () {
      final range = LrcParser.computeLineRangeMs(
        doc,
        3,
        3,
        trackDurationMs: 35000,
      );
      expect(range, isNotNull);
      expect(range!.endMs, greaterThan(range.startMs));
      expect(range.endMs, lessThanOrEqualTo(35000));
    });

    test('returns null for unsynced or empty document', () {
      expect(
        LrcParser.computeLineRangeMs(
          AudioLyricsDocument.empty,
          0,
          0,
          trackDurationMs: 60000,
        ),
        isNull,
      );
    });
  });

  group('Enhanced LRC word timestamps (<mm:ss.xx>)', () {
    test('parses word timings cleanly, strips brackets, and preserves order', () {
      const raw = '''
[00:05.00]<00:05.00>يمكن <00:05.60>كنا <00:06.25>تايهين <00:07.00>
[00:10.00]Leading <00:10.80>word <00:11.500>here
''';
      final doc = LrcParser.parse(raw);

      expect(doc.isSynced, isTrue);
      expect(doc.lines.length, 2);

      final line0 = doc.lines[0];
      expect(line0.text, 'يمكن كنا تايهين');
      expect(line0.text.contains('<'), isFalse);
      expect(line0.hasWordTimings, isTrue);
      expect(line0.words.length, 3);
      expect(line0.words[0], const LyricWord(timestampMs: 5000, text: 'يمكن'));
      expect(line0.words[1], const LyricWord(timestampMs: 5600, text: 'كنا'));
      expect(line0.words[2], const LyricWord(timestampMs: 6250, text: 'تايهين'));

      final line1 = doc.lines[1];
      expect(line1.text, 'Leading word here');
      expect(line1.words.length, 3);
      expect(line1.words[0], const LyricWord(timestampMs: 10000, text: 'Leading'));
      expect(line1.words[1], const LyricWord(timestampMs: 10800, text: 'word'));
      expect(line1.words[2], const LyricWord(timestampMs: 11500, text: 'here'));
    });

    test('shifts word timings on repeated multi-timestamp chorus lines', () {
      const raw = '[00:10.00][00:40.00]<00:10.00>Hello <00:10.75>world';
      final doc = LrcParser.parse(raw);

      expect(doc.lines.length, 2);
      expect(doc.lines[0].words[0].timestampMs, 10000);
      expect(doc.lines[0].words[1].timestampMs, 10750);
      expect(doc.lines[1].words[0].timestampMs, 40000);
      expect(doc.lines[1].words[1].timestampMs, 40750);
    });

    test(
        'shifts word timings accurately even when repeated multi-timestamps are unordered',
        () {
      const raw = '[00:40.00][00:10.00]<00:10.00>Hello <00:10.75>world';
      final doc = LrcParser.parse(raw);

      expect(doc.lines.length, 2);
      expect(doc.lines[0].timestampMs, 10000);
      expect(doc.lines[0].words[0].timestampMs, 10000);
      expect(doc.lines[0].words[1].timestampMs, 10750);
      expect(doc.lines[1].timestampMs, 40000);
      expect(doc.lines[1].words[0].timestampMs, 40000);
      expect(doc.lines[1].words[1].timestampMs, 40750);
    });

    test('round-trips Enhanced LRC through serialize and JSON', () {
      const raw =
          '[00:05.00]<00:05.00>يمكن <00:05.60>كنا <00:06.25>تايهين\n[00:10.00]Plain synced line';
      final doc = LrcParser.parse(raw);
      final serialized = LrcParser.serialize(doc);
      expect(serialized, contains('<00:05.00>يمكن <00:05.60>كنا <00:06.25>تايهين'));
      expect(LrcParser.parse(serialized), doc);

      final jsonRoundTrip = AudioLyricsDocument.fromJson(doc.toJson());
      expect(jsonRoundTrip, doc);
      expect(doc.lines[1].toJson().containsKey('words'), isFalse);
    });

    test('activeWordIndex finds current word and honors offsetMs', () {
      final line = LrcParser.parse(
        '[00:05.00]<00:05.00>One <00:06.00>Two <00:07.50>Three',
      ).lines.single;

      expect(LrcParser.activeWordIndex(line, 4900), -1);
      expect(LrcParser.activeWordIndex(line, 5000), 0);
      expect(LrcParser.activeWordIndex(line, 6200), 1);
      expect(LrcParser.activeWordIndex(line, 9000), 2);
      expect(LrcParser.activeWordIndex(line, 5500, offsetMs: 600), 1);
      expect(
        LrcParser.activeWordIndex(const LyricLine(timestampMs: 0, text: 'No words'), 5000),
        -1,
      );
    });
  });

  group('Plain lyrics proportional timeline & line progress', () {
    test('estimates proportional timestamps and tracks active plain line', () {
      final lines = ['Short line', 'A noticeably longer lyric line here', 'Ending'];
      final ts = LrcParser.estimatePlainLineTimestamps(lines, 100000);

      expect(ts.length, 3);
      expect(ts[0], 0);
      expect(ts[1], greaterThan(0));
      expect(ts[2], greaterThan(ts[1]));
      expect(ts[2], lessThan(100000));

      expect(LrcParser.activePlainLineIndex(ts, 0), 0);
      expect(LrcParser.activePlainLineIndex(ts, ts[1]), 1);
      expect(LrcParser.activePlainLineIndex(ts, ts[2] + 5000), 2);
      expect(LrcParser.estimatePlainLineTimestamps(const [], 100000), isEmpty);
      expect(LrcParser.estimatePlainLineTimestamps(lines, 0), isEmpty);
      expect(LrcParser.activePlainLineIndex(const [], 5000), -1);
    });

    test('computeLineProgress returns bounded 0..1 progress', () {
      final doc = LrcParser.parse('[00:10.00]First\n[00:20.00]Second');
      expect(
        LrcParser.computeLineProgress(doc, 0, 10000, trackDurationMs: 40000),
        closeTo(0.0, 1e-6),
      );
      expect(
        LrcParser.computeLineProgress(doc, 0, 15000, trackDurationMs: 40000),
        closeTo(0.5, 1e-6),
      );
      expect(
        LrcParser.computeLineProgress(doc, 1, 30000, trackDurationMs: 40000),
        closeTo(0.5, 1e-6),
      );
      expect(
        LrcParser.computeLineProgress(doc, -1, 5000, trackDurationMs: 40000),
        0.0,
      );
    });

    test('computePlainLineProgress returns bounded 0..1 progress safely', () {
      final ts = [0, 10000, 25000];
      expect(
        LrcParser.computePlainLineProgress(ts, 0, 5000, trackDurationMs: 45000),
        closeTo(0.5, 1e-6),
      );
      expect(
        LrcParser.computePlainLineProgress(ts, 2, 35000, trackDurationMs: 45000),
        closeTo(0.5, 1e-6),
      );
      expect(
        LrcParser.computePlainLineProgress(ts, -1, 5000, trackDurationMs: 45000),
        0.0,
      );
      expect(
        LrcParser.computePlainLineProgress(const [], 0, 5000, trackDurationMs: 45000),
        0.0,
      );
    });
  });
}
