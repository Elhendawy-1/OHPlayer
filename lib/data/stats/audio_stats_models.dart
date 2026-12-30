import 'package:flutter/foundation.dart';

enum AudioStatsTimeFilter {
  week,
  month,
  year,
  all,
}

String formatDateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

int _clampNonNeg(int value) => value < 0 ? 0 : value;

int _nonNegInt(dynamic raw) {
  if (raw is num) {
    final v = raw.toInt();
    return v < 0 ? 0 : v;
  }
  if (raw is String) {
    final v = int.tryParse(raw) ?? 0;
    return v < 0 ? 0 : v;
  }
  return 0;
}

Map<String, int> _parseIntMap(dynamic raw) {
  if (raw is! Map) return const {};
  final out = <String, int>{};
  raw.forEach((k, v) {
    final key = k.toString();
    final val = _nonNegInt(v);
    if (key.isNotEmpty && val > 0) {
      out[key] = val;
    }
  });
  return out;
}

@immutable
class AudioTrackStat {
  const AudioTrackStat({
    required this.contentUri,
    required this.title,
    this.artist = '',
    this.folderId = '',
    this.folderName = '',
    this.listeningSec = 0,
    this.playCount = 0,
    this.timeSavedSec = 0,
    this.lastPlayedAtMs = 0,
  });

  final String contentUri;
  final String title;
  final String artist;
  final String folderId;
  final String folderName;
  final int listeningSec;
  final int playCount;
  final int timeSavedSec;
  final int lastPlayedAtMs;

  AudioTrackStat copyWith({
    String? contentUri,
    String? title,
    String? artist,
    String? folderId,
    String? folderName,
    int? listeningSec,
    int? playCount,
    int? timeSavedSec,
    int? lastPlayedAtMs,
  }) {
    return AudioTrackStat(
      contentUri: contentUri ?? this.contentUri,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      listeningSec: _clampNonNeg(listeningSec ?? this.listeningSec),
      playCount: _clampNonNeg(playCount ?? this.playCount),
      timeSavedSec: _clampNonNeg(timeSavedSec ?? this.timeSavedSec),
      lastPlayedAtMs: _clampNonNeg(lastPlayedAtMs ?? this.lastPlayedAtMs),
    );
  }

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        'title': title,
        'artist': artist,
        'folderId': folderId,
        'folderName': folderName,
        'listeningSec': listeningSec,
        'playCount': playCount,
        'timeSavedSec': timeSavedSec,
        'lastPlayedAtMs': lastPlayedAtMs,
      };

  factory AudioTrackStat.fromJson(Map<String, dynamic> json) {
    return AudioTrackStat(
      contentUri: json['contentUri']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      artist: json['artist']?.toString() ?? '',
      folderId: json['folderId']?.toString() ?? '',
      folderName: json['folderName']?.toString() ?? '',
      listeningSec: _nonNegInt(json['listeningSec']),
      playCount: _nonNegInt(json['playCount']),
      timeSavedSec: _nonNegInt(json['timeSavedSec']),
      lastPlayedAtMs: _nonNegInt(json['lastPlayedAtMs']),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioTrackStat &&
            other.contentUri == contentUri &&
            other.title == title &&
            other.artist == artist &&
            other.folderId == folderId &&
            other.folderName == folderName &&
            other.listeningSec == listeningSec &&
            other.playCount == playCount &&
            other.timeSavedSec == timeSavedSec &&
            other.lastPlayedAtMs == lastPlayedAtMs);
  }

  @override
  int get hashCode => Object.hash(
        contentUri,
        title,
        artist,
        folderId,
        folderName,
        listeningSec,
        playCount,
        timeSavedSec,
        lastPlayedAtMs,
      );
}

@immutable
class AudioFolderStat {
  const AudioFolderStat({
    required this.folderId,
    required this.folderName,
    this.listeningSec = 0,
    this.playCount = 0,
    this.timeSavedSec = 0,
  });

  final String folderId;
  final String folderName;
  final int listeningSec;
  final int playCount;
  final int timeSavedSec;

  AudioFolderStat copyWith({
    String? folderId,
    String? folderName,
    int? listeningSec,
    int? playCount,
    int? timeSavedSec,
  }) {
    return AudioFolderStat(
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      listeningSec: _clampNonNeg(listeningSec ?? this.listeningSec),
      playCount: _clampNonNeg(playCount ?? this.playCount),
      timeSavedSec: _clampNonNeg(timeSavedSec ?? this.timeSavedSec),
    );
  }

  Map<String, dynamic> toJson() => {
        'folderId': folderId,
        'folderName': folderName,
        'listeningSec': listeningSec,
        'playCount': playCount,
        'timeSavedSec': timeSavedSec,
      };

  factory AudioFolderStat.fromJson(Map<String, dynamic> json) {
    return AudioFolderStat(
      folderId: json['folderId']?.toString() ?? '',
      folderName: json['folderName']?.toString() ?? '',
      listeningSec: _nonNegInt(json['listeningSec']),
      playCount: _nonNegInt(json['playCount']),
      timeSavedSec: _nonNegInt(json['timeSavedSec']),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioFolderStat &&
            other.folderId == folderId &&
            other.folderName == folderName &&
            other.listeningSec == listeningSec &&
            other.playCount == playCount &&
            other.timeSavedSec == timeSavedSec);
  }

  @override
  int get hashCode => Object.hash(
        folderId,
        folderName,
        listeningSec,
        playCount,
        timeSavedSec,
      );
}

@immutable
class AudioDailyBucket {
  const AudioDailyBucket({
    required this.dateKey,
    this.listeningSec = 0,
    this.playCount = 0,
    this.timeSavedSec = 0,
    this.trackListeningSec = const {},
    this.trackPlayCount = const {},
    this.trackTimeSavedSec = const {},
    this.folderListeningSec = const {},
    this.folderPlayCount = const {},
    this.folderTimeSavedSec = const {},
  });

  final String dateKey;
  final int listeningSec;
  final int playCount;
  final int timeSavedSec;
  final Map<String, int> trackListeningSec;
  final Map<String, int> trackPlayCount;
  final Map<String, int> trackTimeSavedSec;
  final Map<String, int> folderListeningSec;
  final Map<String, int> folderPlayCount;
  final Map<String, int> folderTimeSavedSec;

  AudioDailyBucket copyWith({
    String? dateKey,
    int? listeningSec,
    int? playCount,
    int? timeSavedSec,
    Map<String, int>? trackListeningSec,
    Map<String, int>? trackPlayCount,
    Map<String, int>? trackTimeSavedSec,
    Map<String, int>? folderListeningSec,
    Map<String, int>? folderPlayCount,
    Map<String, int>? folderTimeSavedSec,
  }) {
    return AudioDailyBucket(
      dateKey: dateKey ?? this.dateKey,
      listeningSec: _clampNonNeg(listeningSec ?? this.listeningSec),
      playCount: _clampNonNeg(playCount ?? this.playCount),
      timeSavedSec: _clampNonNeg(timeSavedSec ?? this.timeSavedSec),
      trackListeningSec: trackListeningSec ?? this.trackListeningSec,
      trackPlayCount: trackPlayCount ?? this.trackPlayCount,
      trackTimeSavedSec: trackTimeSavedSec ?? this.trackTimeSavedSec,
      folderListeningSec: folderListeningSec ?? this.folderListeningSec,
      folderPlayCount: folderPlayCount ?? this.folderPlayCount,
      folderTimeSavedSec: folderTimeSavedSec ?? this.folderTimeSavedSec,
    );
  }

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'listeningSec': listeningSec,
        'playCount': playCount,
        'timeSavedSec': timeSavedSec,
        'trackListeningSec': trackListeningSec,
        'trackPlayCount': trackPlayCount,
        'trackTimeSavedSec': trackTimeSavedSec,
        'folderListeningSec': folderListeningSec,
        'folderPlayCount': folderPlayCount,
        'folderTimeSavedSec': folderTimeSavedSec,
      };

  factory AudioDailyBucket.fromJson(Map<String, dynamic> json) {
    return AudioDailyBucket(
      dateKey: json['dateKey']?.toString() ?? '',
      listeningSec: _nonNegInt(json['listeningSec']),
      playCount: _nonNegInt(json['playCount']),
      timeSavedSec: _nonNegInt(json['timeSavedSec']),
      trackListeningSec: _parseIntMap(json['trackListeningSec']),
      trackPlayCount: _parseIntMap(json['trackPlayCount']),
      trackTimeSavedSec: _parseIntMap(json['trackTimeSavedSec']),
      folderListeningSec: _parseIntMap(json['folderListeningSec']),
      folderPlayCount: _parseIntMap(json['folderPlayCount']),
      folderTimeSavedSec: _parseIntMap(json['folderTimeSavedSec']),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioDailyBucket &&
            other.dateKey == dateKey &&
            other.listeningSec == listeningSec &&
            other.playCount == playCount &&
            other.timeSavedSec == timeSavedSec &&
            mapEquals(other.trackListeningSec, trackListeningSec) &&
            mapEquals(other.trackPlayCount, trackPlayCount) &&
            mapEquals(other.trackTimeSavedSec, trackTimeSavedSec) &&
            mapEquals(other.folderListeningSec, folderListeningSec) &&
            mapEquals(other.folderPlayCount, folderPlayCount) &&
            mapEquals(other.folderTimeSavedSec, folderTimeSavedSec));
  }

  @override
  int get hashCode => Object.hash(
        dateKey,
        listeningSec,
        playCount,
        timeSavedSec,
        Object.hashAllUnordered(
          trackListeningSec.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          trackPlayCount.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          trackTimeSavedSec.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          folderListeningSec.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          folderPlayCount.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          folderTimeSavedSec.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

@immutable
class AudioListeningStatsState {
  const AudioListeningStatsState({
    this.totalListeningSec = 0,
    this.totalPlayCount = 0,
    this.totalTimeSavedSec = 0,
    this.tracks = const {},
    this.folders = const {},
    this.daily = const {},
    this.version = currentVersion,
  });

  static const int currentVersion = 1;
  static const int maxDailyBuckets = 400;

  final int totalListeningSec;
  final int totalPlayCount;
  final int totalTimeSavedSec;
  final Map<String, AudioTrackStat> tracks;
  final Map<String, AudioFolderStat> folders;
  final Map<String, AudioDailyBucket> daily;
  final int version;

  AudioListeningStatsState prunedDaily({int maxDays = maxDailyBuckets}) {
    if (maxDays <= 0) {
      if (daily.isEmpty) return this;
      return copyWith(daily: const {});
    }
    if (daily.length <= maxDays) return this;
    final sortedKeys = daily.keys.toList()..sort((a, b) => b.compareTo(a));
    final keptKeys = sortedKeys.take(maxDays).toList()..sort();
    final nextDaily = <String, AudioDailyBucket>{
      for (final key in keptKeys) key: daily[key]!,
    };
    return copyWith(daily: nextDaily);
  }

  AudioListeningStatsState copyWith({
    int? totalListeningSec,
    int? totalPlayCount,
    int? totalTimeSavedSec,
    Map<String, AudioTrackStat>? tracks,
    Map<String, AudioFolderStat>? folders,
    Map<String, AudioDailyBucket>? daily,
    int? version,
  }) {
    return AudioListeningStatsState(
      totalListeningSec:
          _clampNonNeg(totalListeningSec ?? this.totalListeningSec),
      totalPlayCount: _clampNonNeg(totalPlayCount ?? this.totalPlayCount),
      totalTimeSavedSec:
          _clampNonNeg(totalTimeSavedSec ?? this.totalTimeSavedSec),
      tracks: tracks ?? this.tracks,
      folders: folders ?? this.folders,
      daily: daily ?? this.daily,
      version: version ?? this.version,
    );
  }

  Map<String, dynamic> toJson() {
    final bounded = prunedDaily();
    return {
      'version': bounded.version,
      'totalListeningSec': bounded.totalListeningSec,
      'totalPlayCount': bounded.totalPlayCount,
      'totalTimeSavedSec': bounded.totalTimeSavedSec,
      'tracks': bounded.tracks.map((k, v) => MapEntry(k, v.toJson())),
      'folders': bounded.folders.map((k, v) => MapEntry(k, v.toJson())),
      'daily': bounded.daily.map((k, v) => MapEntry(k, v.toJson())),
    };
  }

  factory AudioListeningStatsState.fromJson(Map<String, dynamic> json) {
    final tracks = <String, AudioTrackStat>{};
    final rawTracks = json['tracks'];
    if (rawTracks is Map) {
      rawTracks.forEach((k, v) {
        if (v is Map) {
          final parsed = AudioTrackStat.fromJson(
            v.map((mk, mv) => MapEntry(mk.toString(), mv)),
          );
          final key = parsed.contentUri.isNotEmpty
              ? parsed.contentUri
              : k.toString();
          if (key.isNotEmpty) {
            tracks[key] = parsed.contentUri.isEmpty
                ? parsed.copyWith(contentUri: key)
                : parsed;
          }
        }
      });
    }

    final folders = <String, AudioFolderStat>{};
    final rawFolders = json['folders'];
    if (rawFolders is Map) {
      rawFolders.forEach((k, v) {
        if (v is Map) {
          final parsed = AudioFolderStat.fromJson(
            v.map((mk, mv) => MapEntry(mk.toString(), mv)),
          );
          final key =
              parsed.folderId.isNotEmpty ? parsed.folderId : k.toString();
          if (key.isNotEmpty) {
            folders[key] = parsed.folderId.isEmpty
                ? parsed.copyWith(folderId: key)
                : parsed;
          }
        }
      });
    }

    final daily = <String, AudioDailyBucket>{};
    final rawDaily = json['daily'];
    if (rawDaily is Map) {
      rawDaily.forEach((k, v) {
        if (v is Map) {
          final parsed = AudioDailyBucket.fromJson(
            v.map((mk, mv) => MapEntry(mk.toString(), mv)),
          );
          final key = parsed.dateKey.isNotEmpty ? parsed.dateKey : k.toString();
          if (key.isNotEmpty) {
            daily[key] =
                parsed.dateKey.isEmpty ? parsed.copyWith(dateKey: key) : parsed;
          }
        }
      });
    }

    return AudioListeningStatsState(
      totalListeningSec: _nonNegInt(json['totalListeningSec']),
      totalPlayCount: _nonNegInt(json['totalPlayCount']),
      totalTimeSavedSec: _nonNegInt(json['totalTimeSavedSec']),
      tracks: tracks,
      folders: folders,
      daily: daily,
      version: _nonNegInt(json['version']) == 0
          ? currentVersion
          : _nonNegInt(json['version']),
    ).prunedDaily();
  }
}
