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

  int get totalDurationMs =>
      videos.fold<int>(0, (sum, v) => sum + (v.durationMs > 0 ? v.durationMs : 0));
}

/// Automatically computes dynamic playlists from the local video library.
abstract final class SmartPlaylistsBuilder {
  SmartPlaylistsBuilder._();

  static List<SmartPlaylist> build(List<VideoItem> videos) {
    final recentlyAdded = List<VideoItem>.of(videos)
      ..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    final recentTop =
        recentlyAdded.length > 20 ? recentlyAdded.sublist(0, 20) : recentlyAdded;

    final unwatched = videos.where((v) => !v.isCompleted).toList();
    final continueWatching = videos.where((v) => v.isInProgress).toList();
    final ultraHd =
        videos.where((v) => v.width >= 3840 || v.height >= 2160).toList();
    final longVideos =
        videos.where((v) => v.durationMs >= 30 * 60 * 1000).toList();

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
}
