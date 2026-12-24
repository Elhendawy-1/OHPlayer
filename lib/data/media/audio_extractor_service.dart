import 'package:flutter/foundation.dart';

import '../../core/platform/oh_platform_bridge.dart';
import 'media_source_service.dart';
import 'video_models.dart';

class AudioExtractorService {
  const AudioExtractorService._();

  static String buildOutputFileName(String rawTitle) {
    final clean = rawTitle
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .replaceAll('..', '')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
    final stem = clean.isEmpty ? 'extracted' : clean;
    final trimmed = stem.length > 60 ? stem.substring(0, 60) : stem;
    return '${trimmed}_audio.m4a';
  }

  static Future<String?> extractFromVideo({
    required VideoItem video,
    required OHPlatformBridge bridge,
    required MediaSourceService mediaService,
  }) async {
    final outputFileName = buildOutputFileName(video.title);
    final result = await bridge.extractAudioTrack(
      uri: video.contentUri,
      outputFileName: outputFileName,
    );
    if (result == null || result.trim().isEmpty) return null;

    if (kIsWeb) {
      mediaService.registerWebExtractedAudio(
        AudioItem(
          id: result.hashCode,
          contentUri: result,
          title: '${video.title} (Audio)',
          artist: video.folderName,
          album: 'Extracted Audio',
          durationMs: video.durationMs,
          sizeBytes: video.sizeBytes > 0 ? (video.sizeBytes ~/ 8) : 0,
          formatBadge: 'M4A',
        ),
      );
    }
    return result;
  }
}
