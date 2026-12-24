import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum ClipExportFormat { mp4, gif }

enum ClipExportStatus { exporting, saved, permissionDenied, unsupported, failed }

class ClipExportRange {
  const ClipExportRange({
    required this.startMs,
    required this.endMs,
  });

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;
}

class ClipExportService {
  const ClipExportService._();

  static const int maxMp4DurationMs = 30000;
  static const int maxGifDurationMs = 8000;

  /// Computes a safe, bounded export range. Uses A–B repeat points when both
  /// are set and valid (`B > A`), otherwise uses `[positionMs, positionMs + fallback]`.
  static ClipExportRange computeRange({
    required int positionMs,
    required int durationMs,
    int? abPointAMs,
    int? abPointBMs,
    required int fallbackDurationMs,
    required int maxDurationMs,
  }) {
    final safeDur = durationMs > 0 ? durationMs : 0;
    final safeFallback = fallbackDurationMs > 0 ? fallbackDurationMs : 500;
    final safeMax = maxDurationMs > 0 ? maxDurationMs : safeFallback;
    final hasAb =
        abPointAMs != null && abPointBMs != null && abPointBMs > abPointAMs;
    var start = hasAb ? abPointAMs : positionMs;
    var end = hasAb ? abPointBMs : (positionMs + safeFallback);
    if (start < 0) start = 0;
    // Preserve explicit A–B start points near EOF; only shift fallback ranges.
    if (!hasAb && safeDur > 0 && start > safeDur - 500) {
      start = (safeDur - safeFallback).clamp(0, safeDur);
    } else if (safeDur > 0 && start >= safeDur) {
      start = (safeDur - 500).clamp(0, safeDur);
    }
    if (end <= start) end = start + safeFallback;
    if (end - start > safeMax) {
      end = start + safeMax;
    }
    if (safeDur > 0 && end > safeDur) {
      end = safeDur;
    }
    if (end <= start && safeDur == 0) {
      end = start + 500;
    }
    return ClipExportRange(startMs: start, endMs: end);
  }

  /// Encodes JPEG frame bytes into an animated looping GIF inside a background
  /// isolate so the UI stays locked at 120fps on Android and iOS.
  static Future<Uint8List?> encodeGifInIsolate(
    List<Uint8List> jpegFrames, {
    int fps = 8,
  }) {
    if (jpegFrames.isEmpty) return Future.value(null);
    final frameDurationCs = (100 / fps.clamp(1, 24)).round().clamp(4, 100);
    return Isolate.run(() {
      final encoder = img.GifEncoder(repeat: 0);
      var added = 0;
      for (final bytes in jpegFrames) {
        final decoded = img.decodeImage(bytes);
        if (decoded == null) continue;
        encoder.addFrame(decoded, duration: frameDurationCs);
        added++;
      }
      if (added == 0) return null;
      return encoder.finish();
    });
  }
}
