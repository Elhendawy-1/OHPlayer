import '../store/extended_metadata_models.dart';
import 'storage_cleaner_analyzer.dart';
import 'video_models.dart';

enum SmartLibraryHintType { duplicates, watchedCleanup, folderPreset }

class SmartLibraryHint {
  const SmartLibraryHint({
    required this.id,
    required this.type,
    this.reclaimableBytes = 0,
    this.count = 0,
    this.folder,
  });

  final String id;
  final SmartLibraryHintType type;
  final int reclaimableBytes;
  final int count;
  final FolderSummary? folder;
}

class SmartLibraryHintsEngine {
  const SmartLibraryHintsEngine._();

  static SmartLibraryHint? pickTopHint({
    required List<VideoItem> videos,
    required List<FolderSummary> folders,
    required ExtendedMetadataState extMeta,
    Set<String> dismissedIds = const {},
  }) {
    final analysis = StorageCleanerAnalyzer.analyze(videos);

    // 1. Duplicate files cleanup
    if (analysis.duplicateGroups.isNotEmpty &&
        !dismissedIds.contains('hint_duplicates')) {
      final dupBytes = analysis.duplicateGroups.fold<int>(
        0,
        (sum, g) => sum + g.reclaimableBytes,
      );
      if (dupBytes > 0) {
        return SmartLibraryHint(
          id: 'hint_duplicates',
          type: SmartLibraryHintType.duplicates,
          reclaimableBytes: dupBytes,
          count: analysis.duplicateGroups.length,
        );
      }
    }

    // 2. Watched videos cleanup
    if (analysis.watchedVideos.isNotEmpty &&
        !dismissedIds.contains('hint_watched')) {
      final watchedBytes = analysis.watchedVideos.fold<int>(
        0,
        (sum, v) => sum + v.sizeBytes,
      );
      return SmartLibraryHint(
        id: 'hint_watched',
        type: SmartLibraryHintType.watchedCleanup,
        reclaimableBytes: watchedBytes,
        count: analysis.watchedVideos.length,
      );
    }

    // 3. Suggest playback preset for a multi-video folder without presets
    for (final f in folders) {
      final id = 'hint_preset_${f.folderId}';
      if (dismissedIds.contains(id)) continue;
      final cfg = extMeta.folderFor(f.folderId);
      if (f.videoCount >= 3 && !cfg.hasPlaybackPresets) {
        return SmartLibraryHint(
          id: id,
          type: SmartLibraryHintType.folderPreset,
          folder: f,
        );
      }
    }

    return null;
  }
}
