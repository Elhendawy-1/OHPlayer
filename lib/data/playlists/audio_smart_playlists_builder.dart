import 'package:flutter/foundation.dart';

import '../db/oh_database.dart';
import '../media/video_models.dart';
import '../stats/audio_stats_models.dart';

enum AudioSmartPlaylistKind {
  mostPlayed('most_played'),
  recentlyPlayed('recently_played'),
  recentlyAdded('recently_added'),
  neverPlayed('never_played');

  const AudioSmartPlaylistKind(this.key);
  final String key;

  static AudioSmartPlaylistKind? tryFromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final value in AudioSmartPlaylistKind.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

@immutable
class AudioSmartPlaylist {
  const AudioSmartPlaylist({
    required this.kind,
    required this.tracks,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.coverTrack,
  });

  factory AudioSmartPlaylist.fromTracks({
    required AudioSmartPlaylistKind kind,
    required List<AudioItem> tracks,
  }) {
    final unmodifiable = List<AudioItem>.unmodifiable(tracks);
    var totalDuration = 0;
    var totalSize = 0;
    AudioItem? cover;
    for (final t in unmodifiable) {
      if (t.durationMs > 0) totalDuration += t.durationMs;
      if (t.sizeBytes > 0) totalSize += t.sizeBytes;
      cover ??= t.albumId > 0 ? t : null;
    }
    cover ??= unmodifiable.isNotEmpty ? unmodifiable.first : null;
    return AudioSmartPlaylist(
      kind: kind,
      tracks: unmodifiable,
      totalDurationMs: totalDuration,
      totalSizeBytes: totalSize,
      coverTrack: cover,
    );
  }

  final AudioSmartPlaylistKind kind;
  final List<AudioItem> tracks;
  final int totalDurationMs;
  final int totalSizeBytes;
  final AudioItem? coverTrack;

  int get trackCount => tracks.length;
  bool get isEmpty => tracks.isEmpty;
  bool get isNotEmpty => tracks.isNotEmpty;
}

/// Automatically computes the 4 dynamic Audio Smart Playlists
/// (Most Played, Recently Played, Recently Added, Never Played)
/// from the local audio library, listening stats, and playback history.
abstract final class AudioSmartPlaylistsBuilder {
  AudioSmartPlaylistsBuilder._();

  static List<AudioItem> _cap(List<AudioItem> input, int maxItems) {
    if (maxItems <= 0 || input.length <= maxItems) return input;
    return input.sublist(0, maxItems);
  }

  static List<AudioItem> _deduplicate(List<AudioItem> tracks) {
    final seen = <String>{};
    final result = <AudioItem>[];
    for (final t in tracks) {
      final key = t.contentUri.isNotEmpty
          ? t.contentUri
          : 'id:${t.id}:${t.title.toLowerCase()}';
      if (seen.add(key)) {
        result.add(t);
      }
    }
    return result;
  }

  static int _totalListenMs(AudioTrackStat? stat) {
    if (stat == null || stat.listeningSec <= 0) return 0;
    return stat.listeningSec * 1000;
  }

  static int _lastPlayedTimestampMs(
    AudioTrackStat? stat,
    VideoHistory? history,
  ) {
    final statTs = stat?.lastPlayedAtMs ?? 0;
    final histTs = history?.lastPlayedAt ?? 0;
    return statTs >= histTs ? statTs : histTs;
  }

  /// Builds all 4 smart playlists in canonical order:
  /// `mostPlayed`, `recentlyPlayed`, `recentlyAdded`, `neverPlayed`.
  static List<AudioSmartPlaylist> build({
    required List<AudioItem> tracks,
    required AudioListeningStatsState stats,
    Map<String, VideoHistory> historyByUri = const {},
    int maxItems = 50,
    int recentDaysWindow = 30,
    int? nowMs,
  }) {
    final uniqueTracks = _deduplicate(tracks);
    final effectiveNowMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cutoffMs = recentDaysWindow > 0
        ? effectiveNowMs - (recentDaysWindow * Duration.millisecondsPerDay)
        : 0;

    // 1. Most Played: playCount > 0 or totalListenMs > 0, sorted by playCount desc then totalListenMs desc.
    final mostPlayedEntries = <({
      AudioItem track,
      int playCount,
      int listenMs,
      int lastPlayedAtMs,
      String titleLower,
    })>[];
    final recentEntries =
        <({AudioItem track, int ts, String titleLower})>[];
    final neverPlayed = <AudioItem>[];
    final recentlyAddedEntries =
        <({AudioItem track, String titleLower})>[];

    for (final track in uniqueTracks) {
      final stat = stats.tracks[track.contentUri];
      final history = historyByUri[track.contentUri];
      final listenMs = _totalListenMs(stat);
      final playCount = stat?.playCount ?? 0;
      final statLastPlayed = stat?.lastPlayedAtMs ?? 0;
      final titleLower = track.title.toLowerCase();

      recentlyAddedEntries.add((track: track, titleLower: titleLower));

      if (stat != null && (playCount > 0 || listenMs > 0)) {
        mostPlayedEntries.add((
          track: track,
          playCount: playCount,
          listenMs: listenMs,
          lastPlayedAtMs: statLastPlayed,
          titleLower: titleLower,
        ));
      }

      final ts = _lastPlayedTimestampMs(stat, history);
      if (ts > 0 && (recentDaysWindow <= 0 || ts >= cutoffMs)) {
        recentEntries.add((track: track, ts: ts, titleLower: titleLower));
      }

      final hasStatPlay = stat != null &&
          (playCount > 0 || stat.listeningSec > 0 || statLastPlayed > 0);
      if (!hasStatPlay && history == null) {
        neverPlayed.add(track);
      }
    }

    mostPlayedEntries.sort((a, b) {
      final playCmp = b.playCount.compareTo(a.playCount);
      if (playCmp != 0) return playCmp;
      final listenCmp = b.listenMs.compareTo(a.listenMs);
      if (listenCmp != 0) return listenCmp;
      final lastCmp = b.lastPlayedAtMs.compareTo(a.lastPlayedAtMs);
      if (lastCmp != 0) return lastCmp;
      return a.titleLower.compareTo(b.titleLower);
    });
    final mostPlayed = <AudioItem>[
      for (final e in mostPlayedEntries) e.track,
    ];

    recentEntries.sort((a, b) {
      final cmp = b.ts.compareTo(a.ts);
      if (cmp != 0) return cmp;
      return a.titleLower.compareTo(b.titleLower);
    });
    final recentlyPlayed = <AudioItem>[
      for (final e in recentEntries) e.track,
    ];

    recentlyAddedEntries.sort((a, b) {
      final addedCmp = b.track.dateAddedSec.compareTo(a.track.dateAddedSec);
      if (addedCmp != 0) return addedCmp;
      final modCmp = b.track.dateModifiedSec.compareTo(a.track.dateModifiedSec);
      if (modCmp != 0) return modCmp;
      final idCmp = b.track.id.compareTo(a.track.id);
      if (idCmp != 0) return idCmp;
      return a.titleLower.compareTo(b.titleLower);
    });
    final recentlyAdded = <AudioItem>[
      for (final e in recentlyAddedEntries) e.track,
    ];

    return List<AudioSmartPlaylist>.unmodifiable([
      AudioSmartPlaylist.fromTracks(
        kind: AudioSmartPlaylistKind.mostPlayed,
        tracks: _cap(mostPlayed, maxItems),
      ),
      AudioSmartPlaylist.fromTracks(
        kind: AudioSmartPlaylistKind.recentlyPlayed,
        tracks: _cap(recentlyPlayed, maxItems),
      ),
      AudioSmartPlaylist.fromTracks(
        kind: AudioSmartPlaylistKind.recentlyAdded,
        tracks: _cap(recentlyAdded, maxItems),
      ),
      AudioSmartPlaylist.fromTracks(
        kind: AudioSmartPlaylistKind.neverPlayed,
        tracks: _cap(neverPlayed, maxItems),
      ),
    ]);
  }

  static AudioSmartPlaylist? findByKind(
    List<AudioSmartPlaylist> playlists,
    AudioSmartPlaylistKind kind,
  ) {
    for (final pl in playlists) {
      if (pl.kind == kind) return pl;
    }
    return null;
  }
}
