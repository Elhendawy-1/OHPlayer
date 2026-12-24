import '../db/oh_database.dart';
import '../media/video_models.dart';
import '../store/extended_metadata_models.dart';

enum SearchResultType { video, folder, playlist, bookmark, subtitleCue }

class UniversalSearchHit {
  const UniversalSearchHit({
    required this.type,
    required this.title,
    required this.subtitle,
    this.video,
    this.folder,
    this.playlist,
    this.contentUri,
    this.timestampMs,
  });

  final SearchResultType type;
  final String title;
  final String subtitle;
  final VideoItem? video;
  final FolderSummary? folder;
  final PlaylistSummary? playlist;
  final String? contentUri;
  final int? timestampMs;
}

/// 100% offline universal search across videos, folders, playlists,
/// bookmark labels, and indexed subtitle cues.
abstract final class UniversalSearchEngine {
  UniversalSearchEngine._();

  static List<UniversalSearchHit> search({
    required String query,
    required List<VideoItem> videos,
    required List<FolderSummary> folders,
    required List<PlaylistSummary> playlists,
    List<VideoBookmark> bookmarks = const [],
    Map<String, SubtitleSearchDoc> subtitleIndex = const {},
    int maxHits = 60,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final hits = <UniversalSearchHit>[];

    // Videos
    for (final v in videos) {
      if (v.title.toLowerCase().contains(q) ||
          v.displayName.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.video,
            title: v.title,
            subtitle: v.folderName,
            video: v,
            contentUri: v.contentUri,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Folders
    for (final f in folders) {
      if (f.folderName.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.folder,
            title: f.folderName,
            subtitle: '${f.videoCount} videos',
            folder: f,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Playlists
    for (final p in playlists) {
      if (p.name.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.playlist,
            title: p.name,
            subtitle: '${p.videos.length} videos',
            playlist: p,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Bookmarks
    for (final b in bookmarks) {
      if (b.label.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.bookmark,
            title: b.label,
            subtitle: _formatMs(b.positionMs),
            contentUri: b.contentUri,
            timestampMs: b.positionMs,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Indexed Subtitle Cues
    for (final doc in subtitleIndex.values) {
      for (final cue in doc.cues) {
        if (cue.text.toLowerCase().contains(q)) {
          hits.add(
            UniversalSearchHit(
              type: SearchResultType.subtitleCue,
              title: cue.text,
              subtitle: '${doc.title} · ${_formatMs(cue.startMs)}',
              contentUri: doc.contentUri,
              timestampMs: cue.startMs,
            ),
          );
          if (hits.length >= maxHits) return hits;
        }
      }
    }

    return hits;
  }

  static String _formatMs(int ms) {
    final safeSec = (ms < 0 ? 0 : ms) ~/ 1000;
    final h = safeSec ~/ 3600;
    final m = (safeSec % 3600) ~/ 60;
    final s = safeSec % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }
}
