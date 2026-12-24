enum VideoSortOption {
  dateDesc,
  nameAsc,
  durationDesc,
  sizeDesc,
  recentlyPlayed,
}

enum VideoFilterChip {
  all,
  favorites,
  unwatched,
  long20m,
  hd4k,
}

enum MediaCategory {
  all,
  movies,
  series,
  other,
}

class VideoItem {
  const VideoItem({
    required this.id,
    required this.contentUri,
    required this.displayName,
    required this.title,
    required this.folderId,
    required this.folderName,
    required this.durationMs,
    required this.sizeBytes,
    required this.width,
    required this.height,
    required this.mimeType,
    required this.dateAddedSec,
    this.lastPositionMs = 0,
    this.lastPlayedAt = 0,
    this.savedSpeed = 1.0,
    this.isCompleted = false,
    this.filePath = '',
  });

  final int id;
  final String contentUri;
  final String displayName;
  final String title;
  final String folderId;
  final String folderName;
  final int durationMs;
  final int sizeBytes;
  final int width;
  final int height;
  final String mimeType;
  final int dateAddedSec;
  final int lastPositionMs;
  final int lastPlayedAt;
  final double savedSpeed;
  final bool isCompleted;
  final String filePath;

  static const Set<String> knownExtensions = {
    'MKV', 'MP4', 'MOV', 'WEBM', 'AVI', 'FLV', 'TS', 'M2TS',
    'MTS', 'WMV', '3GP', '3G2', 'M4V', 'VOB', 'RMVB', 'RM',
    'MPG', 'MPEG', 'OGV', 'ASF', 'DIVX', 'F4V', 'HEVC',
  };

  int get maxDimension => width > height ? width : height;
  int get minDimension => width < height ? width : height;

  String? get resolutionBadge {
    if (maxDimension >= 7680) return '8K';
    if (maxDimension >= 3800) return '4K';
    if (maxDimension >= 2500) return '2K';
    if (minDimension >= 1080 || maxDimension >= 1900) return '1080p';
    if (minDimension >= 720 || maxDimension >= 1260) return '720p';
    return null;
  }

  String get containerBadge {
    final dot = displayName.lastIndexOf('.');
    if (dot >= 0 && dot < displayName.length - 1) {
      final ext = displayName.substring(dot + 1).toUpperCase();
      if (knownExtensions.contains(ext)) return ext;
    }
    final mime = mimeType.toLowerCase();
    if (mime.contains('matroska')) return 'MKV';
    if (mime.contains('webm')) return 'WEBM';
    if (mime.contains('quicktime')) return 'MOV';
    if (mime.contains('avi')) return 'AVI';
    if (mime.contains('mpeg')) return 'MPG';
    return 'MP4';
  }

  double get progressFraction {
    if (durationMs <= 0) return 0.0;
    return (lastPositionMs / durationMs).clamp(0.0, 1.0);
  }

  bool get isInProgress =>
      !isCompleted && lastPositionMs > 5000 && progressFraction < 0.95;

  VideoItem copyWith({
    int? id,
    String? contentUri,
    String? displayName,
    String? title,
    String? folderId,
    String? folderName,
    int? durationMs,
    int? sizeBytes,
    int? width,
    int? height,
    String? mimeType,
    int? dateAddedSec,
    int? lastPositionMs,
    int? lastPlayedAt,
    double? savedSpeed,
    bool? isCompleted,
    String? filePath,
  }) {
    return VideoItem(
      id: id ?? this.id,
      contentUri: contentUri ?? this.contentUri,
      displayName: displayName ?? this.displayName,
      title: title ?? this.title,
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      durationMs: durationMs ?? this.durationMs,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      width: width ?? this.width,
      height: height ?? this.height,
      mimeType: mimeType ?? this.mimeType,
      dateAddedSec: dateAddedSec ?? this.dateAddedSec,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      savedSpeed: savedSpeed ?? this.savedSpeed,
      isCompleted: isCompleted ?? this.isCompleted,
      filePath: filePath ?? this.filePath,
    );
  }

  factory VideoItem.fromMap(Map<String, dynamic> map) {
    return VideoItem(
      id: (map['id'] as num?)?.toInt() ?? 0,
      contentUri: map['contentUri'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'video.mp4',
      title: map['title'] as String? ?? 'Video',
      folderId: map['folderId'] as String? ?? 'default',
      folderName: map['folderName'] as String? ?? 'Videos',
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      width: (map['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
      mimeType: map['mimeType'] as String? ?? 'video/mp4',
      dateAddedSec: (map['dateAddedSec'] as num?)?.toInt() ?? 0,
      filePath: map['filePath'] as String? ?? '',
    );
  }
}

class AudioItem {
  const AudioItem({
    required this.id,
    required this.contentUri,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.sizeBytes,
    required this.formatBadge,
  });

  final int id;
  final String contentUri;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final int sizeBytes;
  final String formatBadge;

  factory AudioItem.fromMap(Map<String, dynamic> map) {
    return AudioItem(
      id: (map['id'] as num?)?.toInt() ?? 0,
      contentUri: map['contentUri'] as String? ?? '',
      title: map['title'] as String? ?? 'Audio',
      artist: map['artist'] as String? ?? 'Unknown Artist',
      album: map['album'] as String? ?? 'Local Audio',
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      formatBadge: map['formatBadge'] as String? ?? 'MP3',
    );
  }
}

class FolderSummary {
  const FolderSummary({
    required this.folderId,
    required this.folderName,
    required this.videoCount,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.coverUri,
    required this.isExcluded,
    this.customSkipIntroSec = 0,
  });

  final String folderId;
  final String folderName;
  final int videoCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final String? coverUri;
  final bool isExcluded;
  final int customSkipIntroSec;
}

class SeriesGroup {
  const SeriesGroup({
    required this.seriesKey,
    required this.displayTitle,
    required this.episodes,
    required this.coverUri,
    required this.watchedCount,
    required this.nextEpisode,
  });

  final String seriesKey;
  final String displayTitle;
  final List<VideoItem> episodes;
  final String? coverUri;
  final int watchedCount;
  final VideoItem nextEpisode;
}

class PlaylistSummary {
  const PlaylistSummary({
    required this.id,
    required this.name,
    required this.videos,
    required this.coverUri,
    required this.totalDurationMs,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final List<VideoItem> videos;
  final String? coverUri;
  final int totalDurationMs;
  final int updatedAt;

  int get videoCount => videos.length;
}
