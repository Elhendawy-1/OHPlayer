import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/util/formatters.dart';
import 'video_file_operation_math.dart';
import 'video_models.dart';

class MediaSourceService {
  MediaSourceService(this._bridge);

  final OHPlatformBridge _bridge;

  static const List<String> videoDocumentMimeTypes = [
    'video/*',
    'application/x-matroska',
    'application/mp4',
    'application/ogg',
  ];

  static String canonicalVideoKey(VideoItem item) {
    return 'uri:${item.contentUri.toLowerCase()}';
  }

  static List<VideoItem> mergeAndDeduplicateVideos(
    Iterable<VideoItem> primary,
    Iterable<VideoItem> secondary,
  ) {
    final results = <VideoItem>[];
    final seenKeys = <String>{};
    for (final item in primary) {
      if (seenKeys.add(canonicalVideoKey(item))) {
        results.add(item);
      }
    }
    for (final item in secondary) {
      if (seenKeys.add(canonicalVideoKey(item))) {
        results.add(item);
      }
    }
    results.sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    return results;
  }

  static VideoItem videoItemFromStreamable(
    StreamableUriInfo info, {
    String folderId = 'picked',
    String folderName = 'Files',
    String storageVolumeId = 'external',
  }) {
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final cleanDisplay =
        info.displayName.trim().isEmpty ? 'video.mp4' : info.displayName.trim();
    return VideoItem(
      id: info.uri.hashCode,
      contentUri: info.uri,
      filePath: '',
      displayName: cleanDisplay,
      title: Formatters.cleanDisplayTitle(cleanDisplay),
      folderId: folderId,
      folderName: folderName,
      durationMs: 0,
      sizeBytes: info.sizeBytes,
      width: 0,
      height: 0,
      mimeType: info.mimeType.isNotEmpty ? info.mimeType : 'video/*',
      dateAddedSec: nowSec,
      dateModifiedSec: nowSec,
      dateCreatedSec: nowSec,
      storageVolumeId: storageVolumeId,
    );
  }

  bool get isAndroid => defaultTargetPlatform == TargetPlatform.android;

  Future<bool> hasVideoAccess() async {
    try {
      final videosStatus = await Permission.videos.status;
      if (videosStatus.isGranted || videosStatus.isLimited) return true;
      if (await Permission.storage.isGranted) return true;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestVideoAccess() async {
    try {
      final videos = await Permission.videos.request();
      if (videos.isGranted || videos.isLimited) return true;
      final storage = await Permission.storage.request();
      return storage.isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<List<VideoItem>> scanLocalVideos() async {
    final raw = await _bridge.scanLocalVideos();
    return raw.map(VideoItem.fromMap).toList();
  }

  Future<bool> hasAudioAccess() async {
    try {
      if (await Permission.audio.isGranted) return true;
      if (await Permission.storage.isGranted) return true;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestAudioAccess() async {
    try {
      final audio = await Permission.audio.request();
      if (audio.isGranted) return true;
      final storage = await Permission.storage.request();
      return storage.isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<List<AudioItem>> scanLocalAudio() async {
    final raw = await _bridge.scanLocalAudio();
    return raw.map(AudioItem.fromMap).toList();
  }

  /// Picks one or more media documents on Android via `ACTION_OPEN_DOCUMENT`
  /// with zero cache copying, returning streamable `content://` URI metadata.
  Future<List<StreamableUriInfo>> pickMediaZeroCopy({
    bool allowMultiple = true,
    List<String>? mimeTypes,
  }) async {
    return _bridge.pickDocumentZeroCopy(
      allowMultiple: allowMultiple,
      mimeTypes: mimeTypes,
    );
  }

  Future<VideoItem?> pickSingleVideoFile() async {
    // Zero-copy SAF ACTION_OPEN_DOCUMENT: streams directly from content:// URI
    // without copying multi-GB videos into app cache.
    final picked = await _bridge.pickDocumentZeroCopy(
      allowMultiple: false,
      mimeTypes: videoDocumentMimeTypes,
    );
    if (picked.isEmpty) return null;
    return videoItemFromStreamable(picked.first);
  }

  @visibleForTesting
  static Future<int> copyFilesSafelyIntoDirectory(
    List<({String path, String name})> files,
    String targetDirPath,
  ) async {
    final targetDir = Directory(targetDirPath);
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    String canonicalRoot;
    try {
      canonicalRoot = await targetDir.resolveSymbolicLinks();
    } catch (_) {
      canonicalRoot = p.normalize(p.absolute(targetDirPath));
    }

    final existingLower = <String>{};
    try {
      await for (final entity in targetDir.list(followLinks: false)) {
        existingLower.add(p.basename(entity.path).toLowerCase());
      }
    } catch (_) {}

    var imported = 0;
    for (final f in files) {
      try {
        final safeBase = p.basename(f.name.replaceAll('\\', '/')).trim();
        if (safeBase.isEmpty ||
            safeBase == '.' ||
            safeBase == '..' ||
            safeBase.contains('\u0000')) {
          continue;
        }
        final src = File(f.path);
        if (!await src.exists()) continue;

        String srcCanonical;
        try {
          srcCanonical = await src.resolveSymbolicLinks();
        } catch (_) {
          srcCanonical = p.normalize(p.absolute(src.path));
        }
        // Prevent self-copy truncation when re-selecting a file already in targetDir.
        if (p.dirname(srcCanonical).toLowerCase() ==
            canonicalRoot.toLowerCase()) {
          continue;
        }

        final uniqueName = VideoFileOperationMath.resolveUniqueFileName(
          safeBase,
          existingLower,
        );
        final destPath = p.normalize(p.join(canonicalRoot, uniqueName));
        if (!p.isWithin(canonicalRoot, destPath)) continue;

        await src.copy(destPath);
        existingLower.add(uniqueName.toLowerCase());
        imported++;
      } catch (_) {}
    }
    return imported;
  }
}

final mediaSourceServiceProvider = Provider<MediaSourceService>((ref) {
  return MediaSourceService(ref.read(platformBridgeProvider));
});
