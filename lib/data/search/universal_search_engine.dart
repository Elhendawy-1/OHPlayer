import '../db/oh_database.dart';
import '../media/video_models.dart';
import '../store/extended_metadata_models.dart';

enum SearchResultType { video, folder, playlist, bookmark, subtitleCue }

enum SearchHitKind { video, audio, folder, playlist, bookmark, subtitleCue }

class UniversalSearchHit {
  const UniversalSearchHit({
    required this.type,
    required this.title,
    required this.subtitle,
    SearchHitKind? kind,
    this.video,
    this.audio,
    this.folder,
    this.playlist,
    this.contentUri,
    this.timestampMs,
    this.itemCount,
  }) : _kind = kind;

  final SearchResultType type;
  final SearchHitKind? _kind;
  final String title;
  final String subtitle;
  final VideoItem? video;
  final AudioItem? audio;
  final FolderSummary? folder;
  final PlaylistSummary? playlist;
  final String? contentUri;
  final int? timestampMs;
  final int? itemCount;

  SearchHitKind get kind =>
      _kind ??
      switch (type) {
        SearchResultType.video => SearchHitKind.video,
        SearchResultType.folder => SearchHitKind.folder,
        SearchResultType.playlist => SearchHitKind.playlist,
        SearchResultType.bookmark => SearchHitKind.bookmark,
        SearchResultType.subtitleCue => SearchHitKind.subtitleCue,
      };
}

/// 100% offline universal search across videos, audio tracks, folders,
/// playlists, bookmark labels, and indexed subtitle cues.
abstract final class UniversalSearchEngine {
  UniversalSearchEngine._();

  static List<UniversalSearchHit> search({
    required String query,
    required List<VideoItem> videos,
    required List<FolderSummary> folders,
    required List<PlaylistSummary> playlists,
    List<AudioItem> audioTracks = const [],
    List<VideoBookmark> bookmarks = const [],
    Map<String, SubtitleSearchDoc> subtitleIndex = const {},
    Set<String> excludedFolderIds = const {},
    Set<String> excludedUris = const {},
    Set<String> excludedAudioFolderIds = const {},
    int maxHits = 60,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final hits = <UniversalSearchHit>[];
    final excludedVideoUris = <String>{...excludedUris};

    // Videos
    for (final v in videos) {
      if (excludedFolderIds.contains(v.folderId) ||
          excludedVideoUris.contains(v.contentUri)) {
        excludedVideoUris.add(v.contentUri);
        continue;
      }
      if (v.title.toLowerCase().contains(q) ||
          v.displayName.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.video,
            kind: SearchHitKind.video,
            title: v.title,
            subtitle: v.folderName,
            video: v,
            contentUri: v.contentUri,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Audio Tracks
    for (final a in audioTracks) {
      if (excludedVideoUris.contains(a.contentUri) ||
          (a.folderId.isNotEmpty &&
              (excludedFolderIds.contains(a.folderId) ||
                  excludedAudioFolderIds.contains(a.folderId)))) {
        excludedVideoUris.add(a.contentUri);
        continue;
      }
      final match = a.title.toLowerCase().contains(q) ||
          a.artist.toLowerCase().contains(q) ||
          a.album.toLowerCase().contains(q) ||
          a.folderName.toLowerCase().contains(q);
      if (match) {
        final sub = a.artist.trim().isNotEmpty
            ? a.artist
            : (a.folderName.trim().isNotEmpty ? a.folderName : a.album);
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.video,
            kind: SearchHitKind.audio,
            title: a.title,
            subtitle: sub,
            audio: a,
            contentUri: a.contentUri,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Folders
    for (final f in folders) {
      if (f.isExcluded || excludedFolderIds.contains(f.folderId)) continue;
      if (f.folderName.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.folder,
            kind: SearchHitKind.folder,
            title: f.folderName,
            subtitle: '${f.videoCount} videos',
            folder: f,
            itemCount: f.videoCount + f.audioCount,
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
            kind: SearchHitKind.playlist,
            title: p.name,
            subtitle: '${p.videos.length} videos',
            playlist: p,
            itemCount: p.videos.length,
          ),
        );
      }
      if (hits.length >= maxHits) return hits;
    }

    // Bookmarks
    for (final b in bookmarks) {
      if (excludedVideoUris.contains(b.contentUri)) continue;
      if (b.label.toLowerCase().contains(q)) {
        hits.add(
          UniversalSearchHit(
            type: SearchResultType.bookmark,
            kind: SearchHitKind.bookmark,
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
      if (excludedVideoUris.contains(doc.contentUri)) continue;
      for (final cue in doc.cues) {
        if (cue.text.toLowerCase().contains(q)) {
          hits.add(
            UniversalSearchHit(
              type: SearchResultType.subtitleCue,
              kind: SearchHitKind.subtitleCue,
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
