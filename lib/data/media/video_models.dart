import 'dart:convert';

import 'package:flutter/foundation.dart';

enum VideoSortOption {
  dateDesc,
  nameAsc,
  durationDesc,
  sizeDesc,
  recentlyPlayed,
}

enum MediaSortField {
  name('name'),
  dateCreated('dateCreated'),
  dateModified('dateModified'),
  dateAdded('dateAdded'),
  size('size'),
  mediaType('mediaType'),
  duration('duration'),
  recentlyPlayed('recentlyPlayed');

  const MediaSortField(this.key);
  final String key;

  static MediaSortField fromKey(
    String? key, {
    MediaSortField fallback = MediaSortField.dateAdded,
  }) {
    if (key == null || key.isEmpty) return fallback;
    return MediaSortField.values.firstWhere(
      (f) => f.key == key,
      orElse: () => fallback,
    );
  }
}

enum SortDirection {
  asc('asc'),
  desc('desc');

  const SortDirection(this.key);
  final String key;

  SortDirection get toggled =>
      this == SortDirection.asc ? SortDirection.desc : SortDirection.asc;

  static SortDirection fromKey(
    String? key, {
    SortDirection fallback = SortDirection.desc,
  }) {
    if (key == null || key.isEmpty) return fallback;
    return SortDirection.values.firstWhere(
      (d) => d.key == key,
      orElse: () => fallback,
    );
  }
}

@immutable
class MediaSortConfig {
  const MediaSortConfig({
    this.field = MediaSortField.dateAdded,
    this.direction = SortDirection.desc,
  });

  static const MediaSortConfig defaultVideo = MediaSortConfig(
    field: MediaSortField.dateAdded,
    direction: SortDirection.desc,
  );

  static const MediaSortConfig defaultFolder = MediaSortConfig(
    field: MediaSortField.name,
    direction: SortDirection.asc,
  );

  static const MediaSortConfig defaultAudio = MediaSortConfig(
    field: MediaSortField.dateAdded,
    direction: SortDirection.desc,
  );

  final MediaSortField field;
  final SortDirection direction;

  MediaSortConfig copyWith({
    MediaSortField? field,
    SortDirection? direction,
  }) {
    return MediaSortConfig(
      field: field ?? this.field,
      direction: direction ?? this.direction,
    );
  }

  MediaSortConfig toggleDirection() => copyWith(direction: direction.toggled);

  Map<String, dynamic> toJson() => {
        'field': field.key,
        'direction': direction.key,
      };

  String serialize() => jsonEncode(toJson());

  factory MediaSortConfig.fromJson(
    Map<String, dynamic> json, {
    MediaSortConfig fallback = defaultVideo,
  }) {
    return MediaSortConfig(
      field: MediaSortField.fromKey(
        json['field']?.toString(),
        fallback: fallback.field,
      ),
      direction: SortDirection.fromKey(
        json['direction']?.toString(),
        fallback: fallback.direction,
      ),
    );
  }

  static MediaSortConfig deserialize(
    String? raw, {
    MediaSortConfig fallback = defaultVideo,
  }) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return MediaSortConfig.fromJson(decoded, fallback: fallback);
      }
    } catch (_) {
      final parts = raw.split(':');
      if (parts.length == 2) {
        return MediaSortConfig(
          field: MediaSortField.fromKey(parts[0], fallback: fallback.field),
          direction: SortDirection.fromKey(
            parts[1],
            fallback: fallback.direction,
          ),
        );
      }
    }
    return fallback;
  }

  factory MediaSortConfig.fromLegacy(VideoSortOption option) {
    return switch (option) {
      VideoSortOption.dateDesc => const MediaSortConfig(
          field: MediaSortField.dateAdded,
          direction: SortDirection.desc,
        ),
      VideoSortOption.nameAsc => const MediaSortConfig(
          field: MediaSortField.name,
          direction: SortDirection.asc,
        ),
      VideoSortOption.durationDesc => const MediaSortConfig(
          field: MediaSortField.duration,
          direction: SortDirection.desc,
        ),
      VideoSortOption.sizeDesc => const MediaSortConfig(
          field: MediaSortField.size,
          direction: SortDirection.desc,
        ),
      VideoSortOption.recentlyPlayed => const MediaSortConfig(
          field: MediaSortField.recentlyPlayed,
          direction: SortDirection.desc,
        ),
    };
  }

  VideoSortOption toLegacy() {
    return switch (field) {
      MediaSortField.name => VideoSortOption.nameAsc,
      MediaSortField.duration => VideoSortOption.durationDesc,
      MediaSortField.size => VideoSortOption.sizeDesc,
      MediaSortField.recentlyPlayed => VideoSortOption.recentlyPlayed,
      MediaSortField.dateAdded ||
      MediaSortField.dateCreated ||
      MediaSortField.dateModified ||
      MediaSortField.mediaType =>
        VideoSortOption.dateDesc,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MediaSortConfig &&
            other.field == field &&
            other.direction == direction);
  }

  @override
  int get hashCode => Object.hash(field, direction);

  @override
  String toString() => 'MediaSortConfig(${field.key}, ${direction.key})';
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
    this.mimeType = '',
    required this.dateAddedSec,
    this.dateModifiedSec = 0,
    this.dateCreatedSec = 0,
    this.storageVolumeId = '',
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
  final int dateModifiedSec;
  final int dateCreatedSec;
  final String storageVolumeId;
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
      !isCompleted && lastPositionMs >= 1000 && progressFraction < 0.95;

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
    int? dateModifiedSec,
    int? dateCreatedSec,
    String? storageVolumeId,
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
      dateModifiedSec: dateModifiedSec ?? this.dateModifiedSec,
      dateCreatedSec: dateCreatedSec ?? this.dateCreatedSec,
      storageVolumeId: storageVolumeId ?? this.storageVolumeId,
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
      mimeType: map['mimeType'] as String? ?? '',
      dateAddedSec: (map['dateAddedSec'] as num?)?.toInt() ?? 0,
      dateModifiedSec: (map['dateModifiedSec'] as num?)?.toInt() ?? 0,
      dateCreatedSec: (map['dateCreatedSec'] as num?)?.toInt() ?? 0,
      storageVolumeId: map['storageVolumeId'] as String? ?? '',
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
    this.filePath = '',
    this.folderId = '',
    this.folderName = '',
    this.dateAddedSec = 0,
    this.dateModifiedSec = 0,
    this.albumId = 0,
    this.mimeType = '',
    this.albumArtist = '',
    this.genre = '',
    this.year = 0,
    this.trackNumber = 0,
    this.comment = '',
  });

  final int id;
  final String contentUri;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final int sizeBytes;
  final String formatBadge;
  final String filePath;
  final String folderId;
  final String folderName;
  final int dateAddedSec;
  final int dateModifiedSec;
  final int albumId;
  final String mimeType;
  final String albumArtist;
  final String genre;
  final int year;
  final int trackNumber;
  final String comment;

  AudioItem copyWith({
    int? id,
    String? contentUri,
    String? title,
    String? artist,
    String? album,
    int? durationMs,
    int? sizeBytes,
    String? formatBadge,
    String? filePath,
    String? folderId,
    String? folderName,
    int? dateAddedSec,
    int? dateModifiedSec,
    int? albumId,
    String? mimeType,
    String? albumArtist,
    String? genre,
    int? year,
    int? trackNumber,
    String? comment,
  }) {
    return AudioItem(
      id: id ?? this.id,
      contentUri: contentUri ?? this.contentUri,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      durationMs: durationMs ?? this.durationMs,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      formatBadge: formatBadge ?? this.formatBadge,
      filePath: filePath ?? this.filePath,
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      dateAddedSec: dateAddedSec ?? this.dateAddedSec,
      dateModifiedSec: dateModifiedSec ?? this.dateModifiedSec,
      albumId: albumId ?? this.albumId,
      mimeType: mimeType ?? this.mimeType,
      albumArtist: albumArtist ?? this.albumArtist,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      comment: comment ?? this.comment,
    );
  }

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
      filePath: map['filePath'] as String? ?? '',
      folderId: map['folderId'] as String? ?? '',
      folderName: map['folderName'] as String? ?? '',
      dateAddedSec: (map['dateAddedSec'] as num?)?.toInt() ?? 0,
      dateModifiedSec: (map['dateModifiedSec'] as num?)?.toInt() ?? 0,
      albumId: (map['albumId'] as num?)?.toInt() ?? 0,
      mimeType: map['mimeType'] as String? ?? '',
      albumArtist: map['albumArtist'] as String? ?? '',
      genre: map['genre'] as String? ?? '',
      year: (map['year'] as num?)?.toInt() ??
          int.tryParse(map['year']?.toString() ?? '') ??
          0,
      trackNumber: (map['trackNumber'] as num?)?.toInt() ??
          int.tryParse(map['trackNumber']?.toString() ?? '') ??
          0,
      comment: map['comment'] as String? ?? '',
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
    this.dirPath = '',
    this.dateModifiedSec = 0,
    this.audioCount = 0,
    this.subfolderCount = 0,
  });

  final String folderId;
  final String folderName;
  final int videoCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final String? coverUri;
  final bool isExcluded;
  final int customSkipIntroSec;
  final String dirPath;
  final int dateModifiedSec;
  final int audioCount;
  final int subfolderCount;

  FolderSummary copyWith({
    String? folderId,
    String? folderName,
    int? videoCount,
    int? totalDurationMs,
    int? totalSizeBytes,
    String? coverUri,
    bool? isExcluded,
    int? customSkipIntroSec,
    String? dirPath,
    int? dateModifiedSec,
    int? audioCount,
    int? subfolderCount,
  }) {
    return FolderSummary(
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      videoCount: videoCount ?? this.videoCount,
      totalDurationMs: totalDurationMs ?? this.totalDurationMs,
      totalSizeBytes: totalSizeBytes ?? this.totalSizeBytes,
      coverUri: coverUri ?? this.coverUri,
      isExcluded: isExcluded ?? this.isExcluded,
      customSkipIntroSec: customSkipIntroSec ?? this.customSkipIntroSec,
      dirPath: dirPath ?? this.dirPath,
      dateModifiedSec: dateModifiedSec ?? this.dateModifiedSec,
      audioCount: audioCount ?? this.audioCount,
      subfolderCount: subfolderCount ?? this.subfolderCount,
    );
  }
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
    this.mediaType = 'video',
  });

  final int id;
  final String name;
  final List<VideoItem> videos;
  final String? coverUri;
  final int totalDurationMs;
  final int updatedAt;
  final String mediaType;

  int get videoCount => videos.length;
}
