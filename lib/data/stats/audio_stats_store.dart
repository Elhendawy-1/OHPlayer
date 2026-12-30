import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../media/video_models.dart';
import 'audio_stats_models.dart';

export 'audio_stats_models.dart';

class _PendingUriMigration {
  const _PendingUriMigration({
    required this.oldUri,
    required this.newUri,
    this.newTitle,
    this.newFolderId,
    this.newFolderName,
  });

  final String oldUri;
  final String newUri;
  final String? newTitle;
  final String? newFolderId;
  final String? newFolderName;
}

class AudioListeningStatsNotifier extends Notifier<AudioListeningStatsState> {
  static const String storageKey = 'oh_audio_stats_v1';
  // Debounce routine 5s listening-time disk writes to 15s so playback never
  // triggers periodic SharedPreferences JSON serialization spikes while
  // scrolling; track starts, pause, stop, appPaused, and flushNow() persist
  // immediately.
  static const Duration persistDebounceDuration = Duration(seconds: 15);

  Future<void> _persistQueue = Future<void>.value();
  Timer? _persistDebounceTimer;
  bool _hasPendingPersist = false;
  bool _isLoaded = false;
  bool _dirtyBeforeLoad = false;
  bool _clearedBeforeLoad = false;
  final List<_PendingUriMigration> _pendingMigrationsBeforeLoad = [];

  @override
  AudioListeningStatsState build() {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    _hasPendingPersist = false;
    _isLoaded = false;
    _dirtyBeforeLoad = false;
    _clearedBeforeLoad = false;
    _pendingMigrationsBeforeLoad.clear();

    ref.onDispose(() {
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _hasPendingPersist = false;
    });

    Future.microtask(_load);
    return const AudioListeningStatsState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (!ref.mounted) return;
      _isLoaded = true;

      if (_clearedBeforeLoad) {
        if (_hasPendingPersist) {
          _enqueuePersist(state);
        }
        return;
      }

      if (raw == null || raw.trim().isEmpty) {
        if (_dirtyBeforeLoad) {
          _enqueuePersist(state);
        }
        return;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      var diskState = AudioListeningStatsState.fromJson(
        decoded.map((k, v) => MapEntry(k.toString(), v)),
      );

      for (final m in _pendingMigrationsBeforeLoad) {
        diskState = _applyTrackMigration(
              diskState,
              m.oldUri,
              m.newUri,
              newTitle: m.newTitle,
              newFolderId: m.newFolderId,
              newFolderName: m.newFolderName,
            ) ??
            diskState;
      }
      _pendingMigrationsBeforeLoad.clear();

      if (!ref.mounted) return;
      if (_dirtyBeforeLoad) {
        state = _mergeStates(diskState, state).prunedDaily();
        _enqueuePersist(state);
      } else {
        state = diskState.prunedDaily();
      }
    } catch (_) {
      _isLoaded = true;
    }
  }

  void _enqueuePersist(AudioListeningStatsState snapshot) {
    _hasPendingPersist = false;
    final bounded = snapshot.prunedDaily();
    _persistQueue = _persistQueue.then((_) async {
      try {
        final payload = jsonEncode(bounded.toJson());
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(storageKey, payload);
      } catch (_) {}
    });
  }

  void _commit(AudioListeningStatsState next, {required bool immediate}) {
    final bounded = next.prunedDaily();
    if (!_isLoaded) {
      _dirtyBeforeLoad = true;
    }
    state = bounded;
    if (immediate) {
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _enqueuePersist(bounded);
      return;
    }
    _hasPendingPersist = true;
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = Timer(persistDebounceDuration, () {
      _persistDebounceTimer = null;
      if (!ref.mounted || !_hasPendingPersist) return;
      _enqueuePersist(state);
    });
  }

  /// Immediately flushes any pending debounced audio stats writes to disk.
  Future<void> flushNow() async {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    if (_hasPendingPersist && ref.mounted) {
      _enqueuePersist(state);
    }
    await _persistQueue;
  }

  void recordListeningTime({
    required AudioItem track,
    required String folderId,
    required String folderName,
    required int seconds,
    DateTime? now,
  }) {
    if (seconds <= 0 || track.contentUri.isEmpty) return;
    _recordDelta(
      track: track,
      folderId: folderId,
      folderName: folderName,
      listeningDeltaSec: seconds,
      playCountDelta: 0,
      timeSavedDeltaSec: 0,
      now: now,
      immediate: false,
    );
  }

  void recordTrackPlayStart({
    required AudioItem track,
    required String folderId,
    required String folderName,
    DateTime? now,
  }) {
    if (track.contentUri.isEmpty) return;
    _recordDelta(
      track: track,
      folderId: folderId,
      folderName: folderName,
      listeningDeltaSec: 0,
      playCountDelta: 1,
      timeSavedDeltaSec: 0,
      now: now,
      immediate: true,
    );
  }

  void recordTimeSaved({
    required AudioItem track,
    required String folderId,
    required String folderName,
    required int seconds,
    DateTime? now,
  }) {
    if (seconds <= 0 || track.contentUri.isEmpty) return;
    _recordDelta(
      track: track,
      folderId: folderId,
      folderName: folderName,
      listeningDeltaSec: 0,
      playCountDelta: 0,
      timeSavedDeltaSec: seconds,
      now: now,
      immediate: false,
    );
  }

  void _recordDelta({
    required AudioItem track,
    required String folderId,
    required String folderName,
    required int listeningDeltaSec,
    required int playCountDelta,
    required int timeSavedDeltaSec,
    required DateTime? now,
    required bool immediate,
  }) {
    final uri = track.contentUri;
    final dt = now ?? DateTime.now();
    final dateKey = formatDateKey(dt);
    final nowMs = dt.millisecondsSinceEpoch;

    final effectiveFolderId = folderId.isNotEmpty ? folderId : track.folderId;
    final effectiveFolderName = folderName.isNotEmpty
        ? folderName
        : (track.folderName.isNotEmpty ? track.folderName : effectiveFolderId);

    final nextTracks = Map<String, AudioTrackStat>.of(state.tracks);
    final existingTrack = nextTracks[uri];
    final nextTitle = track.title.isNotEmpty
        ? track.title
        : (existingTrack?.title.isNotEmpty == true ? existingTrack!.title : uri);
    final nextArtist = track.artist.isNotEmpty
        ? track.artist
        : (existingTrack?.artist ?? '');
    final nextTrackFolderId = effectiveFolderId.isNotEmpty
        ? effectiveFolderId
        : (existingTrack?.folderId ?? '');
    final nextTrackFolderName = effectiveFolderName.isNotEmpty
        ? effectiveFolderName
        : (existingTrack?.folderName ?? '');

    nextTracks[uri] = AudioTrackStat(
      contentUri: uri,
      title: nextTitle,
      artist: nextArtist,
      folderId: nextTrackFolderId,
      folderName: nextTrackFolderName,
      listeningSec: (existingTrack?.listeningSec ?? 0) + listeningDeltaSec,
      playCount: (existingTrack?.playCount ?? 0) + playCountDelta,
      timeSavedSec: (existingTrack?.timeSavedSec ?? 0) + timeSavedDeltaSec,
      lastPlayedAtMs: math.max(existingTrack?.lastPlayedAtMs ?? 0, nowMs),
    );

    final nextFolders = Map<String, AudioFolderStat>.of(state.folders);
    if (effectiveFolderId.isNotEmpty) {
      final existingFolder = nextFolders[effectiveFolderId];
      nextFolders[effectiveFolderId] = AudioFolderStat(
        folderId: effectiveFolderId,
        folderName: effectiveFolderName.isNotEmpty
            ? effectiveFolderName
            : (existingFolder?.folderName ?? effectiveFolderId),
        listeningSec: (existingFolder?.listeningSec ?? 0) + listeningDeltaSec,
        playCount: (existingFolder?.playCount ?? 0) + playCountDelta,
        timeSavedSec: (existingFolder?.timeSavedSec ?? 0) + timeSavedDeltaSec,
      );
    }

    final nextDaily = Map<String, AudioDailyBucket>.of(state.daily);
    final existingBucket =
        nextDaily[dateKey] ?? AudioDailyBucket(dateKey: dateKey);

    final trackListening =
        Map<String, int>.of(existingBucket.trackListeningSec);
    if (listeningDeltaSec > 0) {
      trackListening[uri] = (trackListening[uri] ?? 0) + listeningDeltaSec;
    }

    final trackPlays = Map<String, int>.of(existingBucket.trackPlayCount);
    if (playCountDelta > 0) {
      trackPlays[uri] = (trackPlays[uri] ?? 0) + playCountDelta;
    }

    final trackSaved = Map<String, int>.of(existingBucket.trackTimeSavedSec);
    if (timeSavedDeltaSec > 0) {
      trackSaved[uri] = (trackSaved[uri] ?? 0) + timeSavedDeltaSec;
    }

    final folderListening =
        Map<String, int>.of(existingBucket.folderListeningSec);
    final folderPlays = Map<String, int>.of(existingBucket.folderPlayCount);
    final folderSaved = Map<String, int>.of(existingBucket.folderTimeSavedSec);
    if (effectiveFolderId.isNotEmpty) {
      if (listeningDeltaSec > 0) {
        folderListening[effectiveFolderId] =
            (folderListening[effectiveFolderId] ?? 0) + listeningDeltaSec;
      }
      if (playCountDelta > 0) {
        folderPlays[effectiveFolderId] =
            (folderPlays[effectiveFolderId] ?? 0) + playCountDelta;
      }
      if (timeSavedDeltaSec > 0) {
        folderSaved[effectiveFolderId] =
            (folderSaved[effectiveFolderId] ?? 0) + timeSavedDeltaSec;
      }
    }

    nextDaily[dateKey] = AudioDailyBucket(
      dateKey: dateKey,
      listeningSec: existingBucket.listeningSec + listeningDeltaSec,
      playCount: existingBucket.playCount + playCountDelta,
      timeSavedSec: existingBucket.timeSavedSec + timeSavedDeltaSec,
      trackListeningSec: trackListening,
      trackPlayCount: trackPlays,
      trackTimeSavedSec: trackSaved,
      folderListeningSec: folderListening,
      folderPlayCount: folderPlays,
      folderTimeSavedSec: folderSaved,
    );

    _commit(
      state.copyWith(
        totalListeningSec: state.totalListeningSec + listeningDeltaSec,
        totalPlayCount: state.totalPlayCount + playCountDelta,
        totalTimeSavedSec: state.totalTimeSavedSec + timeSavedDeltaSec,
        tracks: nextTracks,
        folders: nextFolders,
        daily: nextDaily,
      ),
      immediate: immediate,
    );
  }

  void migrateTrackUri(
    String oldUri,
    String newUri, {
    String? newTitle,
    String? newFolderId,
    String? newFolderName,
  }) {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    if (!_isLoaded) {
      _pendingMigrationsBeforeLoad.add(
        _PendingUriMigration(
          oldUri: oldUri,
          newUri: newUri,
          newTitle: newTitle,
          newFolderId: newFolderId,
          newFolderName: newFolderName,
        ),
      );
    }
    final migrated = _applyTrackMigration(
      state,
      oldUri,
      newUri,
      newTitle: newTitle,
      newFolderId: newFolderId,
      newFolderName: newFolderName,
    );
    if (migrated != null) {
      _commit(migrated, immediate: true);
    }
  }

  AudioListeningStatsState? _applyTrackMigration(
    AudioListeningStatsState source,
    String oldUri,
    String newUri, {
    String? newTitle,
    String? newFolderId,
    String? newFolderName,
  }) {
    var changed = false;
    final nextTracks = Map<String, AudioTrackStat>.of(source.tracks);
    final oldTrack = nextTracks.remove(oldUri);
    if (oldTrack != null) {
      final existingTarget = nextTracks[newUri];
      final resolvedTitle = (newTitle != null && newTitle.isNotEmpty)
          ? newTitle
          : (existingTarget != null && existingTarget.title.isNotEmpty
              ? existingTarget.title
              : oldTrack.title);
      final resolvedFolderId =
          (newFolderId != null && newFolderId.isNotEmpty)
              ? newFolderId
              : (existingTarget != null && existingTarget.folderId.isNotEmpty
                  ? existingTarget.folderId
                  : oldTrack.folderId);
      final resolvedFolderName =
          (newFolderName != null && newFolderName.isNotEmpty)
              ? newFolderName
              : (existingTarget != null && existingTarget.folderName.isNotEmpty
                  ? existingTarget.folderName
                  : oldTrack.folderName);

      nextTracks[newUri] = AudioTrackStat(
        contentUri: newUri,
        title: resolvedTitle,
        artist: oldTrack.artist.isNotEmpty
            ? oldTrack.artist
            : (existingTarget?.artist ?? ''),
        folderId: resolvedFolderId,
        folderName: resolvedFolderName,
        listeningSec:
            oldTrack.listeningSec + (existingTarget?.listeningSec ?? 0),
        playCount: oldTrack.playCount + (existingTarget?.playCount ?? 0),
        timeSavedSec:
            oldTrack.timeSavedSec + (existingTarget?.timeSavedSec ?? 0),
        lastPlayedAtMs: math.max(
          oldTrack.lastPlayedAtMs,
          existingTarget?.lastPlayedAtMs ?? 0,
        ),
      );
      changed = true;
    }

    final nextDaily = Map<String, AudioDailyBucket>.of(source.daily);
    for (final entry in source.daily.entries) {
      final b = entry.value;
      final hasListening = b.trackListeningSec.containsKey(oldUri);
      final hasPlays = b.trackPlayCount.containsKey(oldUri);
      final hasSaved = b.trackTimeSavedSec.containsKey(oldUri);
      if (!hasListening && !hasPlays && !hasSaved) continue;

      final tListen = Map<String, int>.of(b.trackListeningSec);
      if (hasListening) {
        final v = tListen.remove(oldUri) ?? 0;
        if (v > 0) tListen[newUri] = (tListen[newUri] ?? 0) + v;
      }

      final tPlays = Map<String, int>.of(b.trackPlayCount);
      if (hasPlays) {
        final v = tPlays.remove(oldUri) ?? 0;
        if (v > 0) tPlays[newUri] = (tPlays[newUri] ?? 0) + v;
      }

      final tSaved = Map<String, int>.of(b.trackTimeSavedSec);
      if (hasSaved) {
        final v = tSaved.remove(oldUri) ?? 0;
        if (v > 0) tSaved[newUri] = (tSaved[newUri] ?? 0) + v;
      }

      nextDaily[entry.key] = b.copyWith(
        trackListeningSec: tListen,
        trackPlayCount: tPlays,
        trackTimeSavedSec: tSaved,
      );
      changed = true;
    }

    if (!changed) return null;
    return source.copyWith(tracks: nextTracks, daily: nextDaily);
  }

  AudioListeningStatsState _mergeStates(
    AudioListeningStatsState base,
    AudioListeningStatsState delta,
  ) {
    final mergedTracks = Map<String, AudioTrackStat>.of(base.tracks);
    delta.tracks.forEach((uri, d) {
      final b = mergedTracks[uri];
      if (b == null) {
        mergedTracks[uri] = d;
      } else {
        mergedTracks[uri] = AudioTrackStat(
          contentUri: uri,
          title: d.title.isNotEmpty ? d.title : b.title,
          artist: d.artist.isNotEmpty ? d.artist : b.artist,
          folderId: d.folderId.isNotEmpty ? d.folderId : b.folderId,
          folderName: d.folderName.isNotEmpty ? d.folderName : b.folderName,
          listeningSec: b.listeningSec + d.listeningSec,
          playCount: b.playCount + d.playCount,
          timeSavedSec: b.timeSavedSec + d.timeSavedSec,
          lastPlayedAtMs: math.max(b.lastPlayedAtMs, d.lastPlayedAtMs),
        );
      }
    });

    final mergedFolders = Map<String, AudioFolderStat>.of(base.folders);
    delta.folders.forEach((id, d) {
      final b = mergedFolders[id];
      if (b == null) {
        mergedFolders[id] = d;
      } else {
        mergedFolders[id] = AudioFolderStat(
          folderId: id,
          folderName: d.folderName.isNotEmpty ? d.folderName : b.folderName,
          listeningSec: b.listeningSec + d.listeningSec,
          playCount: b.playCount + d.playCount,
          timeSavedSec: b.timeSavedSec + d.timeSavedSec,
        );
      }
    });

    final mergedDaily = Map<String, AudioDailyBucket>.of(base.daily);
    delta.daily.forEach((key, d) {
      final b = mergedDaily[key];
      if (b == null) {
        mergedDaily[key] = d;
      } else {
        mergedDaily[key] = AudioDailyBucket(
          dateKey: key,
          listeningSec: b.listeningSec + d.listeningSec,
          playCount: b.playCount + d.playCount,
          timeSavedSec: b.timeSavedSec + d.timeSavedSec,
          trackListeningSec: _sumIntMaps(b.trackListeningSec, d.trackListeningSec),
          trackPlayCount: _sumIntMaps(b.trackPlayCount, d.trackPlayCount),
          trackTimeSavedSec: _sumIntMaps(b.trackTimeSavedSec, d.trackTimeSavedSec),
          folderListeningSec:
              _sumIntMaps(b.folderListeningSec, d.folderListeningSec),
          folderPlayCount: _sumIntMaps(b.folderPlayCount, d.folderPlayCount),
          folderTimeSavedSec:
              _sumIntMaps(b.folderTimeSavedSec, d.folderTimeSavedSec),
        );
      }
    });

    return AudioListeningStatsState(
      totalListeningSec: base.totalListeningSec + delta.totalListeningSec,
      totalPlayCount: base.totalPlayCount + delta.totalPlayCount,
      totalTimeSavedSec: base.totalTimeSavedSec + delta.totalTimeSavedSec,
      tracks: mergedTracks,
      folders: mergedFolders,
      daily: mergedDaily,
      version: AudioListeningStatsState.currentVersion,
    );
  }

  Map<String, int> _sumIntMaps(Map<String, int> a, Map<String, int> b) {
    final out = Map<String, int>.of(a);
    b.forEach((k, v) {
      if (v > 0) out[k] = (out[k] ?? 0) + v;
    });
    return out;
  }

  Future<void> clearStats() async {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    _hasPendingPersist = false;
    if (!_isLoaded) {
      _clearedBeforeLoad = true;
      _dirtyBeforeLoad = false;
      _pendingMigrationsBeforeLoad.clear();
    }
    const empty = AudioListeningStatsState();
    state = empty;
    _enqueuePersist(empty);
    await _persistQueue;
  }

  /// Serializes current audio listening statistics for offline `.ohbackup` v2.
  String exportJson() => jsonEncode(state.prunedDaily().toJson());

  /// Restores audio listening statistics from an `.ohbackup` v2 JSON string.
  Future<void> importJson(String rawJson) async {
    if (rawJson.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return;
      final restored = AudioListeningStatsState.fromJson(
        decoded.map((k, v) => MapEntry(k.toString(), v)),
      ).prunedDaily();
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _hasPendingPersist = false;
      _isLoaded = true;
      _dirtyBeforeLoad = false;
      _clearedBeforeLoad = false;
      _pendingMigrationsBeforeLoad.clear();
      if (ref.mounted) {
        state = restored;
      }
      _enqueuePersist(restored);
      await _persistQueue;
    } catch (_) {}
  }
}

final audioListeningStatsProvider =
    NotifierProvider<AudioListeningStatsNotifier, AudioListeningStatsState>(
  AudioListeningStatsNotifier.new,
);
