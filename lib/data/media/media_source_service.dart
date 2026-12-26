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
import 'web_qa_media_catalog.dart';

class MediaSourceService {
  MediaSourceService(this._bridge, {this.iosPhotosLoader});

  final OHPlatformBridge _bridge;
  final Future<List<VideoItem>> Function()? iosPhotosLoader;

  static const int iosPhotosPageSize = 200;
  static const int iosPhotosMaxPerAlbum = 5000;

  static const List<String> videoDocumentMimeTypes = [
    'video/*',
    'application/x-matroska',
    'application/mp4',
    'application/ogg',
  ];

  bool _iosPhotosPermissionDenied = false;
  bool get iosPhotosPermissionDenied => _iosPhotosPermissionDenied;

  final List<AudioItem> _webExtractedAudio = [];

  void registerWebExtractedAudio(AudioItem item) {
    if (_webExtractedAudio.any((a) => a.contentUri == item.contentUri)) return;
    _webExtractedAudio.insert(0, item);
  }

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
            final createdSec = asset.createDateSecond ?? 0;
            final modifiedSec = asset.modifiedDateSecond ?? createdSec;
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
                dateAddedSec: createdSec,
                dateModifiedSec: modifiedSec,
                dateCreatedSec: createdSec,
                storageVolumeId: 'ios_photos',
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
      return [..._webExtractedAudio, ...WebQaMediaCatalog.sampleAudio()];
    }
    final raw = await _bridge.scanLocalAudio();
    return raw.map(AudioItem.fromMap).toList();
  }

  /// Picks one or more media documents on Android via `ACTION_OPEN_DOCUMENT`
  /// with zero cache copying, returning streamable `content://` URI metadata.
  Future<List<StreamableUriInfo>> pickMediaZeroCopy({
    bool allowMultiple = true,
    List<String>? mimeTypes,
  }) async {
    if (kIsWeb) return const [];
    return _bridge.pickDocumentZeroCopy(
      allowMultiple: allowMultiple,
      mimeTypes: mimeTypes,
    );
  }

  Future<VideoItem?> pickSingleVideoFile() async {
    if (kIsWeb) return null;
    if (isAndroid) {
      // Zero-copy SAF ACTION_OPEN_DOCUMENT: streams directly from content:// URI
      // without copying multi-GB videos into app cache.
      final picked = await _bridge.pickDocumentZeroCopy(
        allowMultiple: false,
        mimeTypes: videoDocumentMimeTypes,
      );
      if (picked.isEmpty) return null;
      return videoItemFromStreamable(picked.first);
    }
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );
      final file = result?.files.singleOrNull;
      if (file == null || file.path == null) return null;
      final displayName = file.name;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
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
        dateAddedSec: nowSec,
        dateModifiedSec: nowSec,
        dateCreatedSec: nowSec,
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
  List<VideoItem> _webQaSampleVideos() => WebQaMediaCatalog.sampleVideos();
}

final mediaSourceServiceProvider = Provider<MediaSourceService>((ref) {
  return MediaSourceService(ref.read(platformBridgeProvider));
});
