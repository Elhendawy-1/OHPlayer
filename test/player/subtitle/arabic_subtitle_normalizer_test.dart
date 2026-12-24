import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/subtitle/arabic_subtitle_normalizer.dart';

void main() {
  group('ArabicSubtitleNormalizer', () {
    test('decodes UTF-8 and UTF-8 BOM cleanly', () {
      final raw = Uint8List.fromList([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('مرحباً بالعالم\r\nسطر ثاني'),
      ]);
      final res = ArabicSubtitleNormalizer.decodeToUtf8(raw);
      expect(res.detectedCharset, 'UTF-8');
      expect(res.text, 'مرحباً بالعالم\nسطر ثاني');
    });

    test('decodes Windows-1256 Arabic bytes accurately', () {
      // "مرحبا" in Windows-1256: م=0xE3, ر=0xD1, ح=0xCD, ب=0xC8, ا=0xC7
      final win1256 = Uint8List.fromList([0xE3, 0xD1, 0xCD, 0xC8, 0xC7]);
      final res = ArabicSubtitleNormalizer.decodeToUtf8(win1256);
      expect(res.detectedCharset, 'WINDOWS-1256');
      expect(res.text, 'مرحبا');
    });

    test('decodes UTF-16LE BOM accurately', () {
      const sample = 'سلام';
      final bytes = <int>[0xFF, 0xFE];
      for (final unit in sample.codeUnits) {
        bytes.add(unit & 0xFF);
        bytes.add((unit >> 8) & 0xFF);
      }
      final res = ArabicSubtitleNormalizer.decodeToUtf8(
        Uint8List.fromList(bytes),
      );
      expect(res.detectedCharset, 'UTF-16LE');
      expect(res.text, sample);
    });

    test('containsArabic and fixRtlLine wrap Arabic lines in RTL isolate', () {
      expect(ArabicSubtitleNormalizer.containsArabic('Hello'), isFalse);
      expect(ArabicSubtitleNormalizer.containsArabic('مرحباً'), isTrue);

      expect(ArabicSubtitleNormalizer.fixRtlLine('Hello'), 'Hello');
      final wrapped = ArabicSubtitleNormalizer.fixRtlLine('مرحباً بك');
      expect(wrapped.startsWith('\u2067'), isTrue);
      expect(wrapped.endsWith('\u2069'), isTrue);
      // Idempotent
      expect(ArabicSubtitleNormalizer.fixRtlLine(wrapped), wrapped);
      // Skips ASS
      expect(
        ArabicSubtitleNormalizer.fixRtlLine('مرحباً بك', isAssFormat: true),
        'مرحباً بك',
      );
    });
  });
}
