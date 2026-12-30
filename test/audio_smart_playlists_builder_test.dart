import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/playlists/audio_smart_playlists_builder.dart';
import 'package:oh_player/data/stats/audio_stats_models.dart';

AudioItem _audio({
  required int id,
  required String title,
  int durationMs = 180000,
  int sizeBytes = 4000000,
  int dateAddedSec = 1000,
  int albumId = 0,
}) {
  return AudioItem(
    id: id,
    contentUri: 'content://audio/$id',
    title: title,
    artist: 'Artist $id',
    album: 'Album $id',
    durationMs: durationMs,
    sizeBytes: sizeBytes,
    formatBadge: 'MP3',
    dateAddedSec: dateAddedSec,
    albumId: albumId,
  );
}

VideoHistory _history({
  required String uri,
  required int lastPlayedAt,
}) {
  return VideoHistory(
    contentUri: uri,
    title: uri,
    lastPositionMs: 45000,
    durationMs: 180000,
    savedSpeed: 1.0,
    subtitleDelayMs: 0,
    lastPlayedAt: lastPlayedAt,
    isCompleted: false,
    mediaType: 'audio',
    folderName: 'Music',
  );
}

void main() {
  const dayMs = Duration.millisecondsPerDay;
  const nowMs = 1750000000000;

  group('AudioSmartPlaylistsBuilder', () {
    test('builds all 4 playlists with accurate sorting, totals, and neverPlayed filtering', () {
      final t1 = _audio(id: 1, title: 'Track 1', dateAddedSec: 100, durationMs: 120000, sizeBytes: 2000);
      final t2 = _audio(id: 2, title: 'Track 2', dateAddedSec: 500, durationMs: 240000, sizeBytes: 4000, albumId: 77);
      final t3 = _audio(id: 3, title: 'Track 3', dateAddedSec: 300, durationMs: 300000, sizeBytes: 6000);
      final t4 = _audio(id: 4, title: 'Track 4', dateAddedSec: 700, durationMs: 180000, sizeBytes: 3000);
      final t5 = _audio(id: 5, title: 'Track 5', dateAddedSec: 200, durationMs: 150000, sizeBytes: 2500);

      final stats = AudioListeningStatsState(
        tracks: {
          // Highest playCount
          t1.contentUri: AudioTrackStat(
            contentUri: t1.contentUri,
            title: t1.title,
            playCount: 10,
            listeningSec: 300,
            lastPlayedAtMs: nowMs - 2 * dayMs,
          ),
          // Same playCount as t3, higher listeningSec -> beats t3
          t2.contentUri: AudioTrackStat(
            contentUri: t2.contentUri,
            title: t2.title,
            playCount: 5,
            listeningSec: 900,
            lastPlayedAtMs: nowMs - 1 * dayMs,
          ),
          // Same playCount as t2, lower listeningSec; played 45 days ago (outside 30d window)
          t3.contentUri: AudioTrackStat(
            contentUri: t3.contentUri,
            title: t3.title,
            playCount: 5,
            listeningSec: 400,
            lastPlayedAtMs: nowMs - 45 * dayMs,
          ),
        },
      );

      final historyByUri = {
        // Track 4 only exists in historyByUri (most recent of all!)
        t4.contentUri: _history(
          uri: t4.contentUri,
          lastPlayedAt: nowMs - 1000,
        ),
      };

      final playlists = AudioSmartPlaylistsBuilder.build(
        tracks: [t1, t2, t3, t4, t5],
        stats: stats,
        historyByUri: historyByUri,
        nowMs: nowMs,
        recentDaysWindow: 30,
      );

      expect(
        playlists.map((p) => p.kind).toList(),
        [
          AudioSmartPlaylistKind.mostPlayed,
          AudioSmartPlaylistKind.recentlyPlayed,
          AudioSmartPlaylistKind.recentlyAdded,
          AudioSmartPlaylistKind.neverPlayed,
        ],
      );

      final byKind = {for (final p in playlists) p.kind: p};

      // Most Played: t1 (10 plays), t2 (5 plays, 900s), t3 (5 plays, 400s)
      final mostPlayed = byKind[AudioSmartPlaylistKind.mostPlayed]!;
      expect(mostPlayed.tracks.map((t) => t.id).toList(), [1, 2, 3]);
      expect(mostPlayed.totalDurationMs, 120000 + 240000 + 300000);
      expect(mostPlayed.totalSizeBytes, 2000 + 4000 + 6000);
      expect(mostPlayed.coverTrack?.id, 2); // prefers track with albumId > 0

      // Recently Played: t4 (1s ago via history), t2 (1d ago), t1 (2d ago); t3 excluded (> 30d)
      final recentlyPlayed = byKind[AudioSmartPlaylistKind.recentlyPlayed]!;
      expect(recentlyPlayed.tracks.map((t) => t.id).toList(), [4, 2, 1]);

      // Recently Added: sorted by dateAddedSec desc -> t4(700), t2(500), t3(300), t5(200), t1(100)
      final recentlyAdded = byKind[AudioSmartPlaylistKind.recentlyAdded]!;
      expect(recentlyAdded.tracks.map((t) => t.id).toList(), [4, 2, 3, 5, 1]);

      // Never Played: only t5 has 0 stats plays and is not in historyByUri
      final neverPlayed = byKind[AudioSmartPlaylistKind.neverPlayed]!;
      expect(neverPlayed.tracks.map((t) => t.id).toList(), [5]);
    });

    test('includes listen-only tracks in mostPlayed and respects maxItems and recentDaysWindow=0', () {
      final tracks = List.generate(
        6,
        (i) => _audio(id: i + 1, title: 'Track ${i + 1}', dateAddedSec: (i + 1) * 10),
      );
      final stats = AudioListeningStatsState(
        tracks: {
          tracks[0].contentUri: AudioTrackStat(
            contentUri: tracks[0].contentUri,
            title: tracks[0].title,
            playCount: 0,
            listeningSec: 120,
            lastPlayedAtMs: nowMs - 100 * dayMs,
          ),
        },
      );

      final playlists = AudioSmartPlaylistsBuilder.build(
        tracks: tracks,
        stats: stats,
        maxItems: 3,
        recentDaysWindow: 0,
        nowMs: nowMs,
      );
      final byKind = {for (final p in playlists) p.kind: p};

      expect(
        byKind[AudioSmartPlaylistKind.mostPlayed]!.tracks.map((t) => t.id).toList(),
        [1],
      );
      expect(
        byKind[AudioSmartPlaylistKind.recentlyPlayed]!.tracks.map((t) => t.id).toList(),
        [1],
      );
      expect(
        byKind[AudioSmartPlaylistKind.recentlyAdded]!.tracks.map((t) => t.id).toList(),
        [6, 5, 4],
      );
      expect(byKind[AudioSmartPlaylistKind.neverPlayed]!.tracks.length, 3);
    });

    test('handles empty track list and deduplicates duplicate contentUris', () {
      final empty = AudioSmartPlaylistsBuilder.build(
        tracks: const [],
        stats: const AudioListeningStatsState(),
        nowMs: nowMs,
      );
      expect(empty.length, 4);
      for (final pl in empty) {
        expect(pl.isEmpty, isTrue);
        expect(pl.coverTrack, isNull);
        expect(pl.totalDurationMs, 0);
      }

      final dup = _audio(id: 1, title: 'Dup', dateAddedSec: 100);
      final deduped = AudioSmartPlaylistsBuilder.build(
        tracks: [dup, dup],
        stats: const AudioListeningStatsState(),
        nowMs: nowMs,
      );
      expect(
        AudioSmartPlaylistsBuilder.findByKind(
          deduped,
          AudioSmartPlaylistKind.recentlyAdded,
        )!
            .trackCount,
        1,
      );
    });
  });
}
