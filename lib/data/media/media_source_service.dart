import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/util/formatters.dart';
import 'video_file_operation_math.dart';
import 'video_models.dart';

class MediaSourceService {
  MediaSourceService(this._bridge, {this.iosPhotosLoader});

  final OHPlatformBridge _bridge;
  final Future<List<VideoItem>> Function()? iosPhotosLoader;

  static const int iosPhotosPageSize = 200;
  static const int iosPhotosMaxPerAlbum = 5000;

  bool _iosPhotosPermissionDenied = false;
  bool get iosPhotosPermissionDenied => _iosPhotosPermissionDenied;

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

  bool get isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> hasVideoAccess() async {
    if (kIsWeb) return true;
    if (isAndroid) {
      final videosStatus = await Permission.videos.status;
      if (videosStatus.isGranted || videosStatus.isLimited) return true;
      if (await Permission.storage.isGranted) return true;
      return false;
    }
    if (isIos) {
      // Documents folder ("On My iPhone -> OH Player") is always accessible
      // without Photos permission; we still check Photos access when scanning.
      return true;
    }
    return true;
  }

  Future<bool> requestVideoAccess() async {
    if (kIsWeb) return true;
    if (isAndroid) {
      final videos = await Permission.videos.request();
      if (videos.isGranted || videos.isLimited) return true;
      final storage = await Permission.storage.request();
      return storage.isGranted;
    }
    if (isIos) {
      await PhotoManager.requestPermissionExtend();
      return true;
    }
    return true;
  }

  Future<List<VideoItem>> scanLocalVideos() async {
    if (kIsWeb) return _webQaSampleVideos();

    if (isAndroid) {
      final raw = await _bridge.scanLocalVideos();
      return raw.map(VideoItem.fromMap).toList();
    }

    if (isIos) {
      // 1. On My iPhone -> OH Player (Documents folder, all 24 formats)
      final docsRaw = await _bridge.scanLocalVideos();
      final docsItems = docsRaw.map(VideoItem.fromMap).toList();

      // 2. Photos Library videos via photo_manager (all albums, full pagination)
      final photosItems = iosPhotosLoader != null
          ? await iosPhotosLoader!()
          : await _scanAllIosPhotosVideos();

      return mergeAndDeduplicateVideos(docsItems, photosItems);
    }

    return const [];
  }

  Future<List<VideoItem>> _scanAllIosPhotosVideos() async {
    final items = <VideoItem>[];
    final seenIds = <String>{};
    final collectedIds = <String>[];
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      _iosPhotosPermissionDenied = !perm.hasAccess;
      if (!perm.hasAccess) return const [];

      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
      );
      // Put user albums before "Recents" (isAll) so videos keep specific album names.
      final orderedPaths = List<AssetPathEntity>.of(paths)
        ..sort((a, b) {
          if (a.isAll == b.isAll) return 0;
          return a.isAll ? 1 : -1;
        });

      for (final path in orderedPaths) {
        final totalCount = await path.assetCountAsync;
        final cappedTotal =
            totalCount > iosPhotosMaxPerAlbum ? iosPhotosMaxPerAlbum : totalCount;
        for (var page = 0; page * iosPhotosPageSize < cappedTotal; page++) {
          final assets = await path.getAssetListPaged(
            page: page,
            size: iosPhotosPageSize,
          );
          if (assets.isEmpty) break;
          for (final asset in assets) {
            final uri = 'ph://${asset.id}';
            if (!seenIds.add(uri)) continue;
            collectedIds.add(asset.id);
            final titleRaw = asset.title ?? 'video_${asset.id}.mp4';
            items.add(
              VideoItem(
                id: asset.id.hashCode,
                contentUri: uri,
                displayName: titleRaw,
                title: Formatters.cleanDisplayTitle(titleRaw),
                folderId: path.id,
                folderName: path.name.isNotEmpty ? path.name : 'Photos',
                durationMs: asset.duration * 1000,
                sizeBytes: 0,
                width: asset.width,
                height: asset.height,
                mimeType: asset.mimeType ?? 'video/mp4',
                dateAddedSec: asset.createDateSecond ?? 0,
              ),
            );
          }
        }
      }

      if (collectedIds.isNotEmpty) {
        final sizes = await _bridge.getIosPhotosSizes(collectedIds);
        if (sizes.isNotEmpty) {
          for (var i = 0; i < items.length; i++) {
            final id = collectedIds[i];
            final sz = sizes[id];
            if (sz != null && sz > 0) {
              items[i] = items[i].copyWith(sizeBytes: sz);
            }
          }
        }
      }
    } catch (_) {}
    return items;
  }

  Future<bool> hasAudioAccess() async {
    if (kIsWeb || isIos) return true;
    if (isAndroid) {
      if (await Permission.audio.isGranted) return true;
      if (await Permission.storage.isGranted) return true;
      return false;
    }
    return true;
  }

  Future<bool> requestAudioAccess() async {
    if (kIsWeb || isIos) return true;
    if (isAndroid) {
      final audio = await Permission.audio.request();
      if (audio.isGranted) return true;
      final storage = await Permission.storage.request();
      return storage.isGranted;
    }
    return true;
  }

  Future<List<AudioItem>> scanLocalAudio() async {
    if (kIsWeb) {
      return const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/midnight_jazz.mp3',
          title: 'Midnight Jazz Podcast',
          artist: 'Studio Sessions',
          album: 'Late Night',
          durationMs: 185000,
          sizeBytes: 4200000,
          formatBadge: 'MP3',
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/flutter_deep_dive.m4a',
          title: 'Flutter Architecture Deep Dive',
          artist: 'OH Engineering',
          album: 'Tech Talks',
          durationMs: 420000,
          sizeBytes: 9800000,
          formatBadge: 'M4A',
        ),
        AudioItem(
          id: 3,
          contentUri: 'qa://audio/symphony_9.flac',
          title: 'Beethoven Symphony No. 9',
          artist: 'Vienna Orchestra',
          album: 'Classical Masterpieces',
          durationMs: 540000,
          sizeBytes: 38400000,
          formatBadge: 'FLAC',
        ),
      ];
    }
    final raw = await _bridge.scanLocalAudio();
    return raw.map(AudioItem.fromMap).toList();
  }

  Future<VideoItem?> pickSingleVideoFile() async {
    if (kIsWeb) return null;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );
      final file = result?.files.singleOrNull;
      if (file == null || file.path == null) return null;
      final displayName = file.name;
      return VideoItem(
        id: file.path.hashCode,
        contentUri: Uri.file(file.path!).toString(),
        filePath: file.path!,
        displayName: displayName,
        title: Formatters.cleanDisplayTitle(displayName),
        folderId: 'picked',
        folderName: 'Files',
        durationMs: 0,
        sizeBytes: file.size,
        width: 0,
        height: 0,
        mimeType: 'video/*',
        dateAddedSec: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    } catch (_) {
      return null;
    }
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

  Future<int> importFilesToIosDocuments() async {
    if (!isIos) return 0;
    try {
      final docsPath = await _bridge.getIosDocumentsDirectory();
      if (docsPath == null || docsPath.isEmpty) return 0;
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );
      if (result == null) return 0;
      final validFiles = <({String path, String name})>[
        for (final f in result.files)
          if (f.path != null && f.path!.isNotEmpty)
            (path: f.path!, name: f.name),
      ];
      return await copyFilesSafelyIntoDirectory(validFiles, docsPath);
    } catch (_) {
      return 0;
    }
  }

  /// Realistic catalog strictly for `kIsWeb` visual QA via agent-browser.
  List<VideoItem> _webQaSampleVideos() {
    return const [
      VideoItem(
        id: 1,
        contentUri: 'qa://movies/dual_audio.mkv',
        displayName: 'DualAudio.EmbeddedSubs.Test.mkv',
        title: 'DualAudio EmbeddedSubs Test',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 10000,
        sizeBytes: 299008,
        width: 1280,
        height: 720,
        mimeType: 'video/x-matroska',
        dateAddedSec: 1735000700,
      ),
      VideoItem(
        id: 2,
        contentUri: 'qa://movies/cinema_hevc.mkv',
        title: 'Cinema Test HEVC AC3',
        displayName: 'Cinema.Test.HEVC.AC3.mkv',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 25000,
        sizeBytes: 15309209,
        width: 1280,
        height: 720,
        mimeType: 'video/x-matroska',
        dateAddedSec: 1735000600,
      ),
      VideoItem(
        id: 3,
        contentUri: 'qa://movies/dune_4k.mkv',
        displayName: 'Dune.Part.Two.2024.4K.mkv',
        title: 'Dune Part Two 2024 4K',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 6000,
        sizeBytes: 416768,
        width: 3840,
        height: 2160,
        mimeType: 'video/x-matroska',
        dateAddedSec: 1735000500,
      ),
      VideoItem(
        id: 4,
        contentUri: 'qa://movies/interstellar.mp4',
        displayName: 'Interstellar.1080p.mp4',
        title: 'Interstellar 1080p',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 12000,
        sizeBytes: 141312,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1735000400,
      ),
      VideoItem(
        id: 5,
        contentUri: 'qa://series/breaking_bad_s01e01.mkv',
        displayName: 'Breaking.Bad.S01E01.1080p.mkv',
        title: 'Breaking Bad S01E01',
        folderId: 'series',
        folderName: 'Series',
        durationMs: 3480000,
        sizeBytes: 1258291200,
        width: 1920,
        height: 1080,
        mimeType: 'video/x-matroska',
        dateAddedSec: 1735000300,
      ),
      VideoItem(
        id: 6,
        contentUri: 'qa://series/arabic_demo_ep01.mp4',
        displayName: 'الحلقة 01 - مسلسل تجريبي.mp4',
        title: 'الحلقة 01 - مسلسل تجريبي',
        folderId: 'series',
        folderName: 'Series',
        durationMs: 1500000,
        sizeBytes: 262144000,
        width: 1280,
        height: 720,
        mimeType: 'video/mp4',
        dateAddedSec: 1735000200,
      ),
      VideoItem(
        id: 7,
        contentUri: 'qa://courses/flutter_lecture_01.mp4',
        displayName: 'Flutter.Architecture.Lecture.01.mp4',
        title: 'Flutter Architecture Lecture 01',
        folderId: 'courses',
        folderName: 'Courses',
        durationMs: 1200000,
        sizeBytes: 132096,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1735000100,
      ),
    ];
  }
}

final mediaSourceServiceProvider = Provider<MediaSourceService>((ref) {
  return MediaSourceService(ref.read(platformBridgeProvider));
});
