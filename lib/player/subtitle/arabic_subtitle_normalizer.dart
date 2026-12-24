import 'dart:convert';
import 'dart:typed_data';

class NormalizedSubtitle {
  const NormalizedSubtitle({
    required this.detectedCharset,
    required this.text,
  });

  final String detectedCharset;
  final String text;
}

class ArabicSubtitleNormalizer {
  const ArabicSubtitleNormalizer._();

  // Official Unicode mapping for Windows-1256 bytes 0x80..0xFF
  static const List<int> _windows1256High = [
    // 0x80..0x8F
    0x20AC, 0x067E, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
    0x02C6, 0x2030, 0x0679, 0x2039, 0x0152, 0x0686, 0x0698, 0x0688,
    // 0x90..0x9F
    0x06AF, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x06A9, 0x2122, 0x0691, 0x203A, 0x0153, 0x200C, 0x200D, 0x06BA,
    // 0xA0..0xAF
    0x00A0, 0x060C, 0x00A2, 0x00A3, 0x00A4, 0x00A5, 0x00A6, 0x00A7,
    0x00A8, 0x00A9, 0x06BE, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x00AF,
    // 0xB0..0xBF
    0x00B0, 0x00B1, 0x00B2, 0x00B3, 0x00B4, 0x00B5, 0x00B6, 0x00B7,
    0x00B8, 0x00B9, 0x061B, 0x00BB, 0x00BC, 0x00BD, 0x00BE, 0x061F,
    // 0xC0..0xCF
    0x06C1, 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627,
    0x0628, 0x0629, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, 0x062F,
    // 0xD0..0xDF
    0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636, 0x00D7,
    0x0637, 0x0638, 0x0639, 0x063A, 0x0640, 0x0641, 0x0642, 0x0643,
    // 0xE0..0xEF
    0x00E0, 0x0644, 0x00E2, 0x0645, 0x0646, 0x0647, 0x0648, 0x00E7,
    0x00E8, 0x00E9, 0x00EA, 0x00EB, 0x0649, 0x064A, 0x00EE, 0x00EF,
    // 0xF0..0xFF
    0x064B, 0x064C, 0x064D, 0x064E, 0x00F4, 0x064F, 0x0650, 0x00F7,
    0x0651, 0x00F9, 0x0652, 0x00FB, 0x00FC, 0x200E, 0x200F, 0x06D2,
  ];

  static String decodeWindows1256(Uint8List bytes) {
    final codes = List<int>.filled(bytes.length, 0);
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i];
      codes[i] = b < 0x80 ? b : _windows1256High[b - 0x80];
    }
    return String.fromCharCodes(codes);
  }

  static String decodeIso88596(Uint8List bytes) {
    final codes = List<int>.filled(bytes.length, 0);
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i];
      if (b >= 0xC1 && b <= 0xDA) {
        codes[i] = 0x0621 + (b - 0xC1);
      } else if (b >= 0xE0 && b <= 0xF2) {
        codes[i] = 0x0640 + (b - 0xE0);
      } else if (b == 0xAC) {
        codes[i] = 0x060C;
      } else if (b == 0xBB) {
        codes[i] = 0x061B;
      } else if (b == 0xBF) {
        codes[i] = 0x061F;
      } else {
        codes[i] = b;
      }
    }
    return String.fromCharCodes(codes);
  }

  static NormalizedSubtitle decodeToUtf8(Uint8List bytes) {
    if (bytes.isEmpty) {
      return const NormalizedSubtitle(detectedCharset: 'UTF-8', text: '');
    }

    // UTF-8 BOM (EF BB BF)
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      final text = utf8.decode(bytes.sublist(3), allowMalformed: true);
      return NormalizedSubtitle(
        detectedCharset: 'UTF-8',
        text: _normalizeLineEndings(text),
      );
    }

    // UTF-16 LE BOM (FF FE)
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      final units = <int>[];
      for (var i = 2; i + 1 < bytes.length; i += 2) {
        units.add(bytes[i] | (bytes[i + 1] << 8));
      }
      return NormalizedSubtitle(
        detectedCharset: 'UTF-16LE',
        text: _normalizeLineEndings(String.fromCharCodes(units)),
      );
    }

    // UTF-16 BE BOM (FE FF)
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final units = <int>[];
      for (var i = 2; i + 1 < bytes.length; i += 2) {
        units.add((bytes[i] << 8) | bytes[i + 1]);
      }
      return NormalizedSubtitle(
        detectedCharset: 'UTF-16BE',
        text: _normalizeLineEndings(String.fromCharCodes(units)),
      );
    }

    // Strict UTF-8 check first
    try {
      final validUtf8 = utf8.decode(bytes, allowMalformed: false);
      return NormalizedSubtitle(
        detectedCharset: 'UTF-8',
        text: _normalizeLineEndings(_stripBom(validUtf8)),
      );
    } on FormatException {
      // Fall through to legacy Arabic charset detection
    }

    final useIso = _looksLikeIso88596(bytes);
    if (useIso) {
      return NormalizedSubtitle(
        detectedCharset: 'ISO-8859-6',
        text: _normalizeLineEndings(_stripBom(decodeIso88596(bytes))),
      );
    }
    return NormalizedSubtitle(
      detectedCharset: 'WINDOWS-1256',
      text: _normalizeLineEndings(_stripBom(decodeWindows1256(bytes))),
    );
  }

  static bool _looksLikeIso88596(Uint8List bytes) {
    var hasArabicBase = false;
    var hasIsoDistinct = false;
    for (final b in bytes) {
      if ((b >= 0x80 && b <= 0x9F) ||
          b == 0xA1 ||
          b == 0xBA ||
          b == 0xC0 ||
          (b >= 0xDB && b <= 0xDF) ||
          (b >= 0xF3 && b <= 0xFF)) {
        return false;
      }
      if ((b >= 0xC1 && b <= 0xDA) || (b >= 0xE1 && b <= 0xE6)) {
        hasArabicBase = true;
      }
      if (b == 0xAC || b == 0xBB || (b >= 0xE7 && b <= 0xEA)) {
        hasIsoDistinct = true;
      }
    }
    return hasArabicBase && hasIsoDistinct;
  }

  static bool containsArabic(String text) {
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if ((code >= 0x0600 && code <= 0x06FF) ||
          (code >= 0x0750 && code <= 0x077F) ||
          (code >= 0x08A0 && code <= 0x08FF) ||
          (code >= 0xFB50 && code <= 0xFDFF) ||
          (code >= 0xFE70 && code <= 0xFEFF)) {
        return true;
      }
    }
    return false;
  }

  static String fixRtlLine(String line, {bool isAssFormat = false}) {
    if (isAssFormat || line.trim().isEmpty || !containsArabic(line)) {
      return line;
    }
    final cleaned = line.trim();
    if (cleaned.startsWith('\u2067') && cleaned.endsWith('\u2069')) {
      return cleaned;
    }
    return '\u2067$cleaned\u2069';
  }

  static String _stripBom(String s) =>
      s.startsWith('\uFEFF') ? s.substring(1) : s;

  static String _normalizeLineEndings(String s) =>
      s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}
