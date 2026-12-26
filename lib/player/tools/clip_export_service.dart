import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

enum ClipExportFormat { mp4, gif }

enum ClipExportStatus {
  exporting,
  saved,
  cancelled,
  permissionDenied,
  unsupported,
  failed,
}

enum ClipExportMode {
  fastRemux('fast_remux'),
  transcode('transcode');

  const ClipExportMode(this.nativeKey);
  final String nativeKey;
}

enum ClipExportQuality {
  low('low'),
  medium('medium'),
  high('high');

  const ClipExportQuality(this.nativeKey);
  final String nativeKey;
}

@immutable
class ClipExportOptions {
  const ClipExportOptions({
    required this.format,
    this.durationSec = 5,
    this.customStartMs,
    this.customEndMs,
    this.mode = ClipExportMode.fastRemux,
    this.maxHeight = 0,
    this.videoBitrateMbps = 0.0,
    this.fps = 0,
    this.gifMaxWidth = 480,
    this.gifFps = 10,
    this.gifQuality = ClipExportQuality.medium,
  });

  final ClipExportFormat format;
  final int durationSec;
  final int? customStartMs;
  final int? customEndMs;

  // MP4 options
  final ClipExportMode mode;
  /// `0` = Original resolution, or `1080`, `720`, `480`.
  final int maxHeight;
  /// `0.0` = Auto bitrate, or `2.0`, `5.0`, `8.0`, `12.0` Mbps.
  final double videoBitrateMbps;
  /// `0` = Source FPS, or `24`, `30`, `60`.
  final int fps;

  // GIF options
  final int gifMaxWidth;
  final int gifFps;
  final ClipExportQuality gifQuality;

  bool get hasCustomRange =>
      customStartMs != null &&
      customEndMs != null &&
      customEndMs! > customStartMs!;

  ClipExportMode get effectiveMp4Mode =>
      (mode == ClipExportMode.transcode ||
              maxHeight > 0 ||
              videoBitrateMbps > 0.0 ||
              fps > 0)
          ? ClipExportMode.transcode
          : ClipExportMode.fastRemux;

  ClipExportOptions copyWith({
    ClipExportFormat? format,
    int? durationSec,
    int? customStartMs,
    int? customEndMs,
    bool clearCustomRange = false,
    ClipExportMode? mode,
    int? maxHeight,
    double? videoBitrateMbps,
    int? fps,
    int? gifMaxWidth,
    int? gifFps,
    ClipExportQuality? gifQuality,
  }) {
    return ClipExportOptions(
      format: format ?? this.format,
      durationSec: durationSec ?? this.durationSec,
      customStartMs:
          clearCustomRange ? null : (customStartMs ?? this.customStartMs),
      customEndMs:
          clearCustomRange ? null : (customEndMs ?? this.customEndMs),
      mode: mode ?? this.mode,
      maxHeight: maxHeight ?? this.maxHeight,
      videoBitrateMbps: videoBitrateMbps ?? this.videoBitrateMbps,
      fps: fps ?? this.fps,
      gifMaxWidth: gifMaxWidth ?? this.gifMaxWidth,
      gifFps: gifFps ?? this.gifFps,
      gifQuality: gifQuality ?? this.gifQuality,
    );
  }
}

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
  static const int maxCustomMp4DurationMs = 120000;
  static const int maxCustomGifDurationMs = 15000;

  static const List<int> mp4HeightPresets = [0, 1080, 720, 480];
  static const List<double> mp4BitratePresets = [0.0, 2.0, 5.0, 8.0, 12.0];
  static const List<int> mp4FpsPresets = [0, 24, 30, 60];
  static const List<int> gifWidthPresets = [320, 480, 640];
  static const List<int> gifFpsPresets = [8, 12, 15, 20];

  /// Computes a safe, bounded export range. Uses custom range or A–B repeat
  /// points when valid (`B > A`), otherwise uses `[positionMs, positionMs + fallback]`.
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

  /// Resolves the export range from [ClipExportOptions], prioritizing explicit
  /// custom start/end bounds, then A–B repeat markers, then fallback duration.
  static ClipExportRange computeRangeForOptions({
    required ClipExportOptions options,
    required int positionMs,
    required int durationMs,
    int? abPointAMs,
    int? abPointBMs,
  }) {
    final startOverride = options.hasCustomRange ? options.customStartMs : abPointAMs;
    final endOverride = options.hasCustomRange ? options.customEndMs : abPointBMs;
    final maxMs = options.hasCustomRange
        ? (options.format == ClipExportFormat.gif
            ? maxCustomGifDurationMs
            : maxCustomMp4DurationMs)
        : (options.format == ClipExportFormat.gif
            ? maxGifDurationMs
            : maxMp4DurationMs);
    return computeRange(
      positionMs: positionMs,
      durationMs: durationMs,
      abPointAMs: startOverride,
      abPointBMs: endOverride,
      fallbackDurationMs: options.durationSec.clamp(1, 60) * 1000,
      maxDurationMs: maxMs,
    );
  }

  /// Formats an estimated remaining time in ms into a compact human string.
  static String formatEta(int etaMs) {
    if (etaMs <= 0) return '';
    final totalSec = (etaMs / 1000).ceil().clamp(1, 3600);
    if (totalSec < 60) return '${totalSec}s';
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return secs > 0 ? '${mins}m ${secs}s' : '${mins}m';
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
