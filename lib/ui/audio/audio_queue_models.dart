import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/media/video_models.dart';

enum QueueOpStatus {
  ok,
  limitReached,
  invalidName,
  notFound,
}

@immutable
class QueueOpResult {
  const QueueOpResult({
    required this.status,
    required this.queues,
    required this.activeQueueId,
    this.affectedQueue,
  });

  final QueueOpStatus status;
  final List<AudioQueueEntry> queues;
  final String activeQueueId;
  final AudioQueueEntry? affectedQueue;

  bool get isOk => status == QueueOpStatus.ok;
  bool get isLimitReached => status == QueueOpStatus.limitReached;
}

@immutable
class AudioQueueEntry {
  const AudioQueueEntry({
    required this.id,
    required this.name,
    this.tracks = const [],
    this.currentIndex = -1,
    this.lastPlayedTrackUri,
    this.lastPositionMs = 0,
    this.repeatModeName = 'off',
    this.shuffleEnabled = false,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  final String id;
  final String name;
  final List<AudioItem> tracks;
  final int currentIndex;
  final String? lastPlayedTrackUri;
  final int lastPositionMs;
  final String repeatModeName;
  final bool shuffleEnabled;
  final int createdAtMs;
  final int updatedAtMs;

  static const _sentinel = Object();

  /// Resolves the track to resume in this queue, preferring [lastPlayedTrackUri]
  /// when present in [tracks], then falling back to [currentIndex].
  AudioItem? get resolvedActiveTrack {
    if (tracks.isEmpty) return null;
    final uri = lastPlayedTrackUri;
    if (uri != null && uri.isNotEmpty) {
      for (final item in tracks) {
        if (item.contentUri == uri) return item;
      }
    }
    if (currentIndex >= 0 && currentIndex < tracks.length) {
      return tracks[currentIndex];
    }
    return null;
  }

  /// Resolves the index of [resolvedActiveTrack] inside [tracks], or `-1`.
  int get resolvedCurrentIndex {
    if (tracks.isEmpty) return -1;
    final uri = lastPlayedTrackUri;
    if (uri != null && uri.isNotEmpty) {
      final byUri = tracks.indexWhere((t) => t.contentUri == uri);
      if (byUri >= 0) return byUri;
    }
    if (currentIndex >= 0 && currentIndex < tracks.length) {
      return currentIndex;
    }
    return -1;
  }

  AudioQueueEntry copyWith({
    String? id,
    String? name,
    List<AudioItem>? tracks,
    int? currentIndex,
    Object? lastPlayedTrackUri = _sentinel,
    int? lastPositionMs,
    String? repeatModeName,
    bool? shuffleEnabled,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return AudioQueueEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
      currentIndex: currentIndex ?? this.currentIndex,
      lastPlayedTrackUri: identical(lastPlayedTrackUri, _sentinel)
          ? this.lastPlayedTrackUri
          : lastPlayedTrackUri as String?,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
      repeatModeName: repeatModeName ?? this.repeatModeName,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson({
    int maxPersistedTracks = AudioQueueManager.maxPersistedTracks,
  }) {
    final safeMax = maxPersistedTracks < 1 ? 1 : maxPersistedTracks;
    final List<AudioItem> windowedTracks;
    final int persistedIndex;
    if (tracks.isEmpty) {
      windowedTracks = const [];
      persistedIndex = -1;
    } else if (tracks.length <= safeMax) {
      windowedTracks = tracks;
      persistedIndex = currentIndex < 0
          ? -1
          : currentIndex.clamp(0, windowedTracks.length - 1);
    } else {
      final safeIdx =
          currentIndex < 0 ? 0 : currentIndex.clamp(0, tracks.length - 1);
      final maxOffset = tracks.length - safeMax;
      final offset = (safeIdx - safeMax ~/ 2).clamp(0, maxOffset);
      windowedTracks = tracks.skip(offset).take(safeMax).toList();
      persistedIndex = currentIndex < 0
          ? -1
          : (safeIdx - offset).clamp(0, windowedTracks.length - 1);
    }

    return {
      'id': id,
      'name': name,
      'tracks': [for (final item in windowedTracks) audioItemToJson(item)],
      'currentIndex': persistedIndex,
      'lastPlayedTrackUri': lastPlayedTrackUri,
      'lastPositionMs': lastPositionMs < 0 ? 0 : lastPositionMs,
      'repeatModeName': repeatModeName,
      'shuffleEnabled': shuffleEnabled,
      'createdAtMs': createdAtMs,
      'updatedAtMs': updatedAtMs,
    };
  }

  factory AudioQueueEntry.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'];
    final parsedTracks = <AudioItem>[];
    if (rawTracks is List) {
      for (final entry in rawTracks) {
        if (entry is Map) {
          final parsed = audioItemFromJson(
            entry.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (parsed.contentUri.isNotEmpty) {
            parsedTracks.add(parsed);
          }
        }
      }
    }
    final deduped = AudioQueueManager.deduplicateTracks(parsedTracks);
    final rawIdx = (json['currentIndex'] as num?)?.toInt() ?? -1;
    final safeIdx = deduped.isEmpty
        ? -1
        : (rawIdx < 0 ? -1 : rawIdx.clamp(0, deduped.length - 1));
    final rawUri = json['lastPlayedTrackUri']?.toString();
    final lastUri = (rawUri != null && rawUri.isNotEmpty)
        ? rawUri
        : (safeIdx >= 0 ? deduped[safeIdx].contentUri : null);
    final rawPos = (json['lastPositionMs'] as num?)?.toInt() ?? 0;
    final repeatName = json['repeatModeName']?.toString() ?? 'off';
    final nameRaw = json['name']?.toString() ?? '';
    final idRaw = json['id']?.toString() ?? '';

    return AudioQueueEntry(
      id: idRaw.isEmpty ? AudioQueueManager.defaultQueueId : idRaw,
      name: AudioQueueManager.sanitizeQueueName(nameRaw),
      tracks: deduped,
      currentIndex: safeIdx,
      lastPlayedTrackUri: lastUri,
      lastPositionMs: rawPos < 0 ? 0 : rawPos,
      repeatModeName: repeatName.isEmpty ? 'off' : repeatName,
      shuffleEnabled: json['shuffleEnabled'] == true,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> audioItemToJson(AudioItem a) => {
        'id': a.id,
        'contentUri': a.contentUri,
        'title': a.title,
        'artist': a.artist,
        'album': a.album,
        'durationMs': a.durationMs,
        'sizeBytes': a.sizeBytes,
        'formatBadge': a.formatBadge,
        'filePath': a.filePath,
        'folderId': a.folderId,
        'folderName': a.folderName,
        'dateAddedSec': a.dateAddedSec,
        'dateModifiedSec': a.dateModifiedSec,
        'albumId': a.albumId,
        'mimeType': a.mimeType,
      };

  static AudioItem audioItemFromJson(Map<String, dynamic> m) => AudioItem(
        id: (m['id'] as num?)?.toInt() ?? 0,
        contentUri: m['contentUri']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        artist: m['artist']?.toString() ?? '',
        album: m['album']?.toString() ?? '',
        durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
        sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
        formatBadge: m['formatBadge']?.toString() ?? 'AUDIO',
        filePath: m['filePath']?.toString() ?? '',
        folderId: m['folderId']?.toString() ?? '',
        folderName: m['folderName']?.toString() ?? '',
        dateAddedSec: (m['dateAddedSec'] as num?)?.toInt() ?? 0,
        dateModifiedSec: (m['dateModifiedSec'] as num?)?.toInt() ?? 0,
        albumId: (m['albumId'] as num?)?.toInt() ?? 0,
        mimeType: m['mimeType']?.toString() ?? '',
      );
}

class AudioQueueManager {
  const AudioQueueManager._();

  static const int maxQueues = 20;
  static const int maxQueueNameLength = 60;
  static const int maxPersistedTracks = 150;
  static const String storageKey = 'oh_audio_queues_v1';
  static const String legacySessionKey = 'oh_audio_session_v2';
  static const String defaultQueueId = 'default';
  static const String defaultQueueName = 'Default Queue';

  static String sanitizeQueueName(
    String name, {
    String fallback = defaultQueueName,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return fallback;
    if (trimmed.length <= maxQueueNameLength) return trimmed;
    return trimmed.substring(0, maxQueueNameLength).trimRight();
  }

  static List<AudioItem> deduplicateTracks(List<AudioItem> tracks) {
    if (tracks.isEmpty) return const [];
    final seen = <String>{};
    final result = <AudioItem>[];
    for (final item in tracks) {
      if (item.contentUri.isEmpty) continue;
      if (seen.add(item.contentUri)) {
        result.add(item);
      }
    }
    return List<AudioItem>.unmodifiable(result);
  }

  static String _generateUniqueId(
    List<AudioQueueEntry> existing,
    int nowMs,
  ) {
    final existingIds = {for (final q in existing) q.id};
    var candidate = 'queue_$nowMs';
    if (!existingIds.contains(candidate)) return candidate;
    var suffix = 1;
    while (existingIds.contains('${candidate}_$suffix')) {
      suffix++;
    }
    return '${candidate}_$suffix';
  }

  static ({List<AudioQueueEntry> queues, String activeQueueId}) ensureNonEmpty(
    List<AudioQueueEntry> queues,
    String? activeQueueId, {
    int? nowMs,
  }) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (queues.isEmpty) {
      final def = AudioQueueEntry(
        id: defaultQueueId,
        name: defaultQueueName,
        createdAtMs: now,
        updatedAtMs: now,
      );
      return (queues: [def], activeQueueId: def.id);
    }
    final capped = queues.take(maxQueues).toList();
    final hasActive = activeQueueId != null &&
        capped.any((q) => q.id == activeQueueId);
    return (
      queues: capped,
      activeQueueId: hasActive ? activeQueueId : capped.first.id,
    );
  }

  static QueueOpResult createQueue({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String name,
    List<AudioItem> initialTracks = const [],
    bool switchTo = true,
    String? idOverride,
    int? nowMs,
  }) {
    final normalized = ensureNonEmpty(queues, activeQueueId, nowMs: nowMs);
    if (normalized.queues.length >= maxQueues) {
      return QueueOpResult(
        status: QueueOpStatus.limitReached,
        queues: normalized.queues,
        activeQueueId: normalized.activeQueueId,
      );
    }
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cleanName = sanitizeQueueName(
      name,
      fallback: 'Queue ${normalized.queues.length + 1}',
    );
    final dedupedTracks = deduplicateTracks(initialTracks);
    final id = (idOverride != null &&
            idOverride.trim().isNotEmpty &&
            !normalized.queues.any((q) => q.id == idOverride.trim()))
        ? idOverride.trim()
        : _generateUniqueId(normalized.queues, now);

    final created = AudioQueueEntry(
      id: id,
      name: cleanName,
      tracks: dedupedTracks,
      currentIndex: dedupedTracks.isEmpty ? -1 : 0,
      lastPlayedTrackUri:
          dedupedTracks.isEmpty ? null : dedupedTracks.first.contentUri,
      lastPositionMs: 0,
      createdAtMs: now,
      updatedAtMs: now,
    );

    final nextQueues = [...normalized.queues, created];
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: nextQueues,
      activeQueueId: switchTo ? created.id : normalized.activeQueueId,
      affectedQueue: created,
    );
  }

  static QueueOpResult renameQueue({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String queueId,
    required String newName,
    int? nowMs,
  }) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      return QueueOpResult(
        status: QueueOpStatus.invalidName,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    final idx = queues.indexWhere((q) => q.id == queueId);
    if (idx < 0) {
      return QueueOpResult(
        status: QueueOpStatus.notFound,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cleanName = sanitizeQueueName(trimmed);
    final updated = queues[idx].copyWith(name: cleanName, updatedAtMs: now);
    final nextQueues = List<AudioQueueEntry>.of(queues)..[idx] = updated;
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: nextQueues,
      activeQueueId: activeQueueId,
      affectedQueue: updated,
    );
  }

  static QueueOpResult deleteQueue({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String queueId,
    int? nowMs,
  }) {
    final idx = queues.indexWhere((q) => q.id == queueId);
    if (idx < 0) {
      return QueueOpResult(
        status: QueueOpStatus.notFound,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    final removed = queues[idx];
    final remaining = List<AudioQueueEntry>.of(queues)..removeAt(idx);
    if (remaining.isEmpty) {
      final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
      final fresh = AudioQueueEntry(
        id: defaultQueueId,
        name: defaultQueueName,
        createdAtMs: now,
        updatedAtMs: now,
      );
      return QueueOpResult(
        status: QueueOpStatus.ok,
        queues: [fresh],
        activeQueueId: fresh.id,
        affectedQueue: removed,
      );
    }
    final nextActiveId = activeQueueId == queueId
        ? remaining[idx.clamp(0, remaining.length - 1)].id
        : activeQueueId;
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: remaining,
      activeQueueId: nextActiveId,
      affectedQueue: removed,
    );
  }

  static QueueOpResult switchQueue({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String targetQueueId,
    AudioQueueEntry Function(AudioQueueEntry outgoing)? snapshotOutgoing,
  }) {
    final targetIdx = queues.indexWhere((q) => q.id == targetQueueId);
    if (targetIdx < 0) {
      return QueueOpResult(
        status: QueueOpStatus.notFound,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    final nextQueues = List<AudioQueueEntry>.of(queues);
    if (snapshotOutgoing != null && activeQueueId != targetQueueId) {
      final outIdx = nextQueues.indexWhere((q) => q.id == activeQueueId);
      if (outIdx >= 0) {
        nextQueues[outIdx] = snapshotOutgoing(nextQueues[outIdx]);
      }
    }
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: nextQueues,
      activeQueueId: targetQueueId,
      affectedQueue: nextQueues[targetIdx],
    );
  }

  static QueueOpResult mergeQueues({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String sourceQueueId,
    required String targetQueueId,
    int? nowMs,
  }) {
    final srcIdx = queues.indexWhere((q) => q.id == sourceQueueId);
    final tgtIdx = queues.indexWhere((q) => q.id == targetQueueId);
    if (srcIdx < 0 || tgtIdx < 0) {
      return QueueOpResult(
        status: QueueOpStatus.notFound,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    if (sourceQueueId == targetQueueId) {
      return QueueOpResult(
        status: QueueOpStatus.ok,
        queues: queues,
        activeQueueId: activeQueueId,
        affectedQueue: queues[tgtIdx],
      );
    }

    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final target = queues[tgtIdx];
    final source = queues[srcIdx];
    final mergedTracks = deduplicateTracks([...target.tracks, ...source.tracks]);
    final safeIdx = mergedTracks.isEmpty
        ? -1
        : (target.currentIndex < 0
            ? -1
            : target.currentIndex.clamp(0, mergedTracks.length - 1));

    final updated = target.copyWith(
      tracks: mergedTracks,
      currentIndex: safeIdx,
      updatedAtMs: now,
    );
    final nextQueues = List<AudioQueueEntry>.of(queues)..[tgtIdx] = updated;
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: nextQueues,
      activeQueueId: activeQueueId,
      affectedQueue: updated,
    );
  }

  static QueueOpResult replaceQueue({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required String targetQueueId,
    List<AudioItem> tracks = const [],
    String? sourceQueueId,
    int startIndex = 0,
    int startPositionMs = 0,
    int? nowMs,
  }) {
    final tgtIdx = queues.indexWhere((q) => q.id == targetQueueId);
    if (tgtIdx < 0) {
      return QueueOpResult(
        status: QueueOpStatus.notFound,
        queues: queues,
        activeQueueId: activeQueueId,
      );
    }
    List<AudioItem> sourceTracks = tracks;
    if (sourceQueueId != null) {
      final srcIdx = queues.indexWhere((q) => q.id == sourceQueueId);
      if (srcIdx < 0) {
        return QueueOpResult(
          status: QueueOpStatus.notFound,
          queues: queues,
          activeQueueId: activeQueueId,
        );
      }
      sourceTracks = queues[srcIdx].tracks;
    }

    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final deduped = deduplicateTracks(sourceTracks);
    final nextIdx =
        deduped.isEmpty ? -1 : startIndex.clamp(0, deduped.length - 1);
    final nextUri = nextIdx >= 0 ? deduped[nextIdx].contentUri : null;
    final nextPos = deduped.isEmpty ? 0 : (startPositionMs < 0 ? 0 : startPositionMs);

    final updated = queues[tgtIdx].copyWith(
      tracks: deduped,
      currentIndex: nextIdx,
      lastPlayedTrackUri: nextUri,
      lastPositionMs: nextPos,
      updatedAtMs: now,
    );
    final nextQueues = List<AudioQueueEntry>.of(queues)..[tgtIdx] = updated;
    return QueueOpResult(
      status: QueueOpStatus.ok,
      queues: nextQueues,
      activeQueueId: activeQueueId,
      affectedQueue: updated,
    );
  }

  static List<AudioQueueEntry> updateActiveQueueSnapshot({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    required List<AudioItem> tracks,
    required int currentIndex,
    String? lastPlayedTrackUri,
    required int lastPositionMs,
    required String repeatModeName,
    required bool shuffleEnabled,
    int? nowMs,
  }) {
    final normalized = ensureNonEmpty(queues, activeQueueId, nowMs: nowMs);
    final idx = normalized.queues
        .indexWhere((q) => q.id == normalized.activeQueueId);
    if (idx < 0) return normalized.queues;
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final deduped = deduplicateTracks(tracks);
    final existing = normalized.queues[idx];

    int nextIdx;
    if (deduped.isEmpty) {
      nextIdx = -1;
    } else if (lastPlayedTrackUri != null && lastPlayedTrackUri.isNotEmpty) {
      final byUri =
          deduped.indexWhere((t) => t.contentUri == lastPlayedTrackUri);
      nextIdx = byUri >= 0
          ? byUri
          : (currentIndex < 0 ? 0 : currentIndex.clamp(0, deduped.length - 1));
    } else {
      nextIdx = currentIndex < 0 ? -1 : currentIndex.clamp(0, deduped.length - 1);
    }

    final effectiveUri = (lastPlayedTrackUri != null &&
            lastPlayedTrackUri.isNotEmpty)
        ? lastPlayedTrackUri
        : (nextIdx >= 0 ? deduped[nextIdx].contentUri : existing.lastPlayedTrackUri);

    final updated = existing.copyWith(
      tracks: deduped,
      currentIndex: nextIdx,
      lastPlayedTrackUri: effectiveUri,
      lastPositionMs: lastPositionMs < 0 ? 0 : lastPositionMs,
      repeatModeName: repeatModeName,
      shuffleEnabled: shuffleEnabled,
      updatedAtMs: now,
    );
    return List<AudioQueueEntry>.of(normalized.queues)..[idx] = updated;
  }

  static String encodeStorage({
    required List<AudioQueueEntry> queues,
    required String activeQueueId,
    int maxPersistedTracksPerQueue = maxPersistedTracks,
  }) {
    final normalized = ensureNonEmpty(queues, activeQueueId);
    return jsonEncode({
      'version': 1,
      'activeQueueId': normalized.activeQueueId,
      'queues': [
        for (final q in normalized.queues.take(maxQueues))
          q.toJson(maxPersistedTracks: maxPersistedTracksPerQueue),
      ],
    });
  }

  static ({List<AudioQueueEntry> queues, String activeQueueId})? decodeStorage(
    String? raw,
  ) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final rawQueues = decoded['queues'];
      if (rawQueues is! List) return null;
      final parsed = <AudioQueueEntry>[];
      final seenIds = <String>{};
      for (final item in rawQueues) {
        if (item is Map) {
          final entry = AudioQueueEntry.fromJson(
            item.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (seenIds.add(entry.id)) {
            parsed.add(entry);
          }
          if (parsed.length >= maxQueues) break;
        }
      }
      if (parsed.isEmpty) return null;
      final activeId = decoded['activeQueueId']?.toString();
      return ensureNonEmpty(parsed, activeId);
    } catch (_) {
      return null;
    }
  }

  static ({List<AudioQueueEntry> queues, String activeQueueId})?
      migrateFromLegacySession(
    String? legacyRaw, {
    int? nowMs,
  }) {
    if (legacyRaw == null || legacyRaw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(legacyRaw);
      if (decoded is! Map<String, dynamic>) return null;
      final rawQueue = decoded['queue'];
      final parsedTracks = <AudioItem>[];
      if (rawQueue is List) {
        for (final entry in rawQueue) {
          if (entry is Map) {
            final item = AudioQueueEntry.audioItemFromJson(
              entry.map((k, v) => MapEntry(k.toString(), v)),
            );
            if (item.contentUri.isNotEmpty) {
              parsedTracks.add(item);
            }
          }
        }
      }
      AudioItem? active;
      final rawActive = decoded['activeTrack'];
      final hasExplicitNullActive =
          decoded.containsKey('activeTrack') && rawActive == null;
      if (rawActive is Map) {
        final item = AudioQueueEntry.audioItemFromJson(
          rawActive.map((k, v) => MapEntry(k.toString(), v)),
        );
        if (item.contentUri.isNotEmpty) active = item;
      }

      if (parsedTracks.isEmpty && active != null) {
        parsedTracks.add(active);
      }
      final deduped = deduplicateTracks(parsedTracks);
      var idx = (decoded['currentIndex'] as num?)?.toInt() ?? -1;
      if (deduped.isNotEmpty) {
        if (active != null) {
          final byUri =
              deduped.indexWhere((t) => t.contentUri == active!.contentUri);
          if (byUri >= 0) {
            idx = byUri;
          } else {
            idx = idx.clamp(0, deduped.length - 1);
          }
        } else if (hasExplicitNullActive) {
          idx = -1;
        } else if (idx < 0 || idx >= deduped.length) {
          idx = 0;
        }
      } else {
        idx = -1;
      }

      final activeUri = active?.contentUri ??
          (idx >= 0 && idx < deduped.length ? deduped[idx].contentUri : null);
      final posMs = ((decoded['positionMs'] as num?)?.toInt() ?? 0).clamp(
        0,
        (active?.durationMs ?? 0) > 0 ? active!.durationMs : 1 << 31,
      );
      final repeatName = decoded['repeatMode']?.toString() ?? 'off';
      final shuffle = decoded['shuffleEnabled'] == true;
      final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;

      final entry = AudioQueueEntry(
        id: defaultQueueId,
        name: defaultQueueName,
        tracks: deduped,
        currentIndex: idx,
        lastPlayedTrackUri: activeUri,
        lastPositionMs: posMs,
        repeatModeName: repeatName.isEmpty ? 'off' : repeatName,
        shuffleEnabled: shuffle,
        createdAtMs: now,
        updatedAtMs: now,
      );
      return (queues: [entry], activeQueueId: defaultQueueId);
    } catch (_) {
      return null;
    }
  }
}
