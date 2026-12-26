import '../media/video_models.dart';

enum SmartPlaylistKind {
  recentlyAdded,
  unwatched,
  continueWatching,
  ultraHd4k,
  longVideos,
}

class SmartPlaylist {
  const SmartPlaylist({
    required this.kind,
    required this.videos,
  });

  final SmartPlaylistKind kind;
  final List<VideoItem> videos;

  int get totalDurationMs => videos.fold<int>(
        0,
        (sum, v) => sum + (v.durationMs > 0 ? v.durationMs : 0),
      );

  int get totalSizeBytes => videos.fold<int>(
        0,
        (sum, v) => sum + (v.sizeBytes > 0 ? v.sizeBytes : 0),
      );

  String? get coverUri => videos.isNotEmpty ? videos.first.contentUri : null;
}

/// Automatically computes dynamic playlists from the local video library.
abstract final class SmartPlaylistsBuilder {
  SmartPlaylistsBuilder._();

  /// Unified unwatched threshold matching `LibraryQueryProcessor`
  /// (`VideoFilterChip.unwatched`).
  static const int unwatchedMaxPositionMs = 5000;

  static bool isStrictlyUnwatched(VideoItem video) =>
      !video.isCompleted && video.lastPositionMs <= unwatchedMaxPositionMs;

  /// Builds all 5 smart playlists.
  ///
  /// Set [strictUnwatched] to `true` to exclude in-progress videos
  /// (`lastPositionMs > 5000`) from `SmartPlaylistKind.unwatched` so it stays
  /// consistent with `LibraryQueryProcessor`'s `VideoFilterChip.unwatched`.
  static List<SmartPlaylist> build(
    List<VideoItem> videos, {
    bool strictUnwatched = false,
  }) {
    final recentlyAdded = List<VideoItem>.of(videos)
      ..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    final recentTop =
        recentlyAdded.length > 20 ? recentlyAdded.sublist(0, 20) : recentlyAdded;

    final unwatched = videos
        .where(
          (v) => strictUnwatched ? isStrictlyUnwatched(v) : !v.isCompleted,
        )
        .toList();
    final continueWatching = videos.where((v) => v.isInProgress).toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    final ultraHd = videos
        .where((v) => v.width >= 3840 || v.height >= 2160)
        .toList()
      ..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    final longVideos = videos
        .where((v) => v.durationMs >= 30 * 60 * 1000)
        .toList()
      ..sort((a, b) => b.durationMs.compareTo(a.durationMs));

    return [
      SmartPlaylist(kind: SmartPlaylistKind.recentlyAdded, videos: recentTop),
      SmartPlaylist(kind: SmartPlaylistKind.unwatched, videos: unwatched),
      SmartPlaylist(
        kind: SmartPlaylistKind.continueWatching,
        videos: continueWatching,
      ),
      SmartPlaylist(kind: SmartPlaylistKind.ultraHd4k, videos: ultraHd),
      SmartPlaylist(kind: SmartPlaylistKind.longVideos, videos: longVideos),
    ];
  }

  /// Convenience entrypoint using the unified strict unwatched rule
  /// (`!v.isCompleted && v.lastPositionMs <= 5000`).
  static List<SmartPlaylist> buildUnified(List<VideoItem> videos) =>
      build(videos, strictUnwatched: true);
}
