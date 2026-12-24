import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/subtitle/srt_subtitle_parser.dart';

void main() {
  group('SrtSubtitleParser', () {
    test('parses SRT with HTML tags and Arabic RTL isolate', () {
      const srt = '''
1
00:00:01,000 --> 00:00:03,500
<i>مرحباً بك</i>

2
00:00:04,000 --> 00:00:06,000
Hello World
''';
      final cues = SrtSubtitleParser.parse(srt);
      expect(cues.length, 2);
      expect(cues[0].startMs, 1000);
      expect(cues[0].endMs, 3500);
      expect(cues[0].text, '\u2067مرحباً بك\u2069');
      expect(cues[1].text, 'Hello World');
    });

    test('parses WebVTT ignoring header and NOTE blocks', () {
      const vtt = '''
WEBVTT

NOTE This is a comment

00:01.000 --> 00:03.000
First line
''';
      final cues = SrtSubtitleParser.parse(vtt);
      expect(cues.length, 1);
      expect(cues[0].startMs, 1000);
      expect(cues[0].endMs, 3000);
      expect(cues[0].text, 'First line');
    });

    test('parses ASS Dialogue stripping override tags and converting \\N', () {
      const ass = '''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:02.50,0:00:05.00,Default,,0,0,0,,{\\an8}Line 1\\NLine 2
''';
      final cues = SrtSubtitleParser.parse(ass);
      expect(cues.length, 1);
      expect(cues[0].startMs, 2500);
      expect(cues[0].endMs, 5000);
      expect(cues[0].text, 'Line 1\nLine 2');
    });

    test('findActiveCues binary search respects delayMs and tapToSync', () {
      const cues = [
        SubtitleCue(startMs: 1000, endMs: 3000, text: 'A'),
        SubtitleCue(startMs: 5000, endMs: 7000, text: 'B'),
      ];
      expect(SrtSubtitleParser.findActiveCues(cues, 2000).single.text, 'A');
      expect(SrtSubtitleParser.findActiveCues(cues, 4000), isEmpty);
      expect(
        SrtSubtitleParser.findActiveCues(cues, 4000, delayMs: -1500)
            .single
            .text,
        'B',
      );
      expect(SrtSubtitleParser.computeTapToSyncDelayMs(cues, 5800), 800);
    });
  });
}
