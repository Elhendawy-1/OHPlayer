import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/player/audio/audio_loudness_models.dart';
import 'package:oh_player/ui/audio/audio_queue_models.dart';

AudioItem _track(int idx, {int durationMs = 180000}) {
  return AudioItem(
    id: idx,
    contentUri: 'content://media/external/audio/media/$idx',
    title: 'Track $idx',
    artist: 'Artist $idx',
    album: 'Album',
    durationMs: durationMs,
    sizeBytes: 1024 * idx,
    formatBadge: 'MP3',
    filePath: '/storage/emulated/0/Music/track_$idx.mp3',
    folderId: 'music',
    folderName: 'Music',
  );
}

void main() {
  group('AudioQueueManager', () {
    test('enforces maxQueues = 20 limit without mutating existing queues', () {
      var queues = <AudioQueueEntry>[];
      var activeId = AudioQueueManager.defaultQueueId;
      final norm = AudioQueueManager.ensureNonEmpty(queues, activeId, nowMs: 100);
      queues = norm.queues;
      activeId = norm.activeQueueId;

      for (var i = 2; i <= AudioQueueManager.maxQueues; i++) {
        final res = AudioQueueManager.createQueue(
          queues: queues,
          activeQueueId: activeId,
          name: 'Queue $i',
          nowMs: 100 + i,
        );
        expect(res.isOk, isTrue);
        queues = res.queues;
        activeId = res.activeQueueId;
      }

      expect(queues.length, 20);

      final overLimit = AudioQueueManager.createQueue(
        queues: queues,
        activeQueueId: activeId,
        name: 'Queue 21',
        nowMs: 999,
      );
      expect(overLimit.status, QueueOpStatus.limitReached);
      expect(overLimit.isLimitReached, isTrue);
      expect(overLimit.queues.length, 20);
      expect(overLimit.activeQueueId, activeId);
    });

    test('createQueue deduplicates tracks by contentUri', () {
      final initial = AudioQueueManager.ensureNonEmpty(const [], null, nowMs: 1);
      final res = AudioQueueManager.createQueue(
        queues: initial.queues,
        activeQueueId: initial.activeQueueId,
        name: '  Podcasts  ',
        initialTracks: [_track(1), _track(2), _track(1), _track(3), _track(2)],
        nowMs: 50,
      );

      expect(res.isOk, isTrue);
      expect(res.affectedQueue!.name, 'Podcasts');
      expect(res.affectedQueue!.tracks.map((t) => t.id).toList(), [1, 2, 3]);
      expect(res.affectedQueue!.currentIndex, 0);
      expect(
        res.affectedQueue!.lastPlayedTrackUri,
        'content://media/external/audio/media/1',
      );
    });

    test('mergeQueues enforces unique contentUri and preserves target state', () {
      final q1 = AudioQueueEntry(
        id: 'q1',
        name: 'Q1',
        tracks: [_track(1), _track(2)],
        currentIndex: 1,
        lastPlayedTrackUri: _track(2).contentUri,
        lastPositionMs: 42500,
      );
      final q2 = AudioQueueEntry(
        id: 'q2',
        name: 'Q2',
        tracks: [_track(2), _track(3), _track(4), _track(3)],
        currentIndex: 0,
        lastPlayedTrackUri: _track(2).contentUri,
        lastPositionMs: 12000,
      );

      final res = AudioQueueManager.mergeQueues(
        queues: [q1, q2],
        activeQueueId: 'q1',
        sourceQueueId: 'q2',
        targetQueueId: 'q1',
        nowMs: 500,
      );

      expect(res.isOk, isTrue);
      final merged = res.queues.firstWhere((q) => q.id == 'q1');
      expect(merged.tracks.map((t) => t.id).toList(), [1, 2, 3, 4]);
      expect(merged.currentIndex, 1);
      expect(merged.lastPlayedTrackUri, _track(2).contentUri);
      expect(merged.lastPositionMs, 42500);
    });

    test('replaceQueue deduplicates and sets startIndex & startPositionMs', () {
      final q1 = AudioQueueEntry(
        id: 'q1',
        name: 'Q1',
        tracks: [_track(1)],
        currentIndex: 0,
        lastPlayedTrackUri: _track(1).contentUri,
        lastPositionMs: 5000,
      );

      final res = AudioQueueManager.replaceQueue(
        queues: [q1],
        activeQueueId: 'q1',
        targetQueueId: 'q1',
        tracks: [_track(5), _track(6), _track(5), _track(7)],
        startIndex: 1,
        startPositionMs: 31000,
        nowMs: 700,
      );

      expect(res.isOk, isTrue);
      final replaced = res.affectedQueue!;
      expect(replaced.tracks.map((t) => t.id).toList(), [5, 6, 7]);
      expect(replaced.currentIndex, 1);
      expect(replaced.lastPlayedTrackUri, _track(6).contentUri);
      expect(replaced.lastPositionMs, 31000);
    });

    test('switchQueue snapshots outgoing queue and preserves target position', () {
      final q1 = AudioQueueEntry(
        id: 'q1',
        name: 'Q1',
        tracks: [_track(1), _track(2)],
        currentIndex: 0,
        lastPlayedTrackUri: _track(1).contentUri,
        lastPositionMs: 1000,
      );
      final q2 = AudioQueueEntry(
        id: 'q2',
        name: 'Q2',
        tracks: [_track(10), _track(11)],
        currentIndex: 1,
        lastPlayedTrackUri: _track(11).contentUri,
        lastPositionMs: 88000,
      );

      final res = AudioQueueManager.switchQueue(
        queues: [q1, q2],
        activeQueueId: 'q1',
        targetQueueId: 'q2',
        snapshotOutgoing: (outgoing) => outgoing.copyWith(
          currentIndex: 1,
          lastPlayedTrackUri: _track(2).contentUri,
          lastPositionMs: 64000,
        ),
      );

      expect(res.isOk, isTrue);
      expect(res.activeQueueId, 'q2');
      final outQ1 = res.queues.firstWhere((q) => q.id == 'q1');
      expect(outQ1.currentIndex, 1);
      expect(outQ1.lastPlayedTrackUri, _track(2).contentUri);
      expect(outQ1.lastPositionMs, 64000);

      final inQ2 = res.affectedQueue!;
      expect(inQ2.lastPlayedTrackUri, _track(11).contentUri);
      expect(inQ2.lastPositionMs, 88000);
    });

    test('deleteQueue handles active fallback and last-queue reset', () {
      final q1 = AudioQueueEntry(id: 'q1', name: 'Q1');
      final q2 = AudioQueueEntry(
        id: 'q2',
        name: 'Q2',
        tracks: [_track(9)],
        currentIndex: 0,
        lastPlayedTrackUri: _track(9).contentUri,
        lastPositionMs: 15000,
      );

      final del1 = AudioQueueManager.deleteQueue(
        queues: [q1, q2],
        activeQueueId: 'q1',
        queueId: 'q1',
        nowMs: 100,
      );
      expect(del1.isOk, isTrue);
      expect(del1.queues.length, 1);
      expect(del1.activeQueueId, 'q2');

      final delLast = AudioQueueManager.deleteQueue(
        queues: del1.queues,
        activeQueueId: del1.activeQueueId,
        queueId: 'q2',
        nowMs: 200,
      );
      expect(delLast.isOk, isTrue);
      expect(delLast.queues.length, 1);
      expect(delLast.activeQueueId, AudioQueueManager.defaultQueueId);
      expect(delLast.queues.single.tracks, isEmpty);
    });

    test('150-track windowed serialization centers around currentIndex and preserves resume metadata',
        () {
      final tracks = [for (var i = 0; i < 240; i++) _track(i)];
      final centered = AudioQueueEntry(
        id: 'big',
        name: 'Big Queue',
        tracks: tracks,
        currentIndex: 120,
        lastPlayedTrackUri: tracks[120].contentUri,
        lastPositionMs: 93210,
        repeatModeName: 'all',
        shuffleEnabled: true,
      );

      final raw = AudioQueueManager.encodeStorage(
        queues: [centered],
        activeQueueId: 'big',
      );
      final decoded = AudioQueueManager.decodeStorage(raw);
      expect(decoded, isNotNull);
      final restored = decoded!.queues.single;
      expect(restored.tracks.length, 150);
      expect(restored.tracks.first.id, 45);
      expect(restored.tracks.last.id, 194);
      expect(restored.currentIndex, 75);
      expect(restored.resolvedActiveTrack?.contentUri, tracks[120].contentUri);
      expect(restored.lastPlayedTrackUri, tracks[120].contentUri);
      expect(restored.lastPositionMs, 93210);
      expect(restored.repeatModeName, 'all');
      expect(restored.shuffleEnabled, isTrue);

      // Tail-clamped window when currentIndex is near the end (180 of 240)
      final tail = centered.copyWith(
        currentIndex: 180,
        lastPlayedTrackUri: tracks[180].contentUri,
      );
      final decodedTail = AudioQueueManager.decodeStorage(
        AudioQueueManager.encodeStorage(queues: [tail], activeQueueId: 'big'),
      )!
          .queues
          .single;
      expect(decodedTail.tracks.length, 150);
      expect(decodedTail.tracks.first.id, 90);
      expect(decodedTail.tracks.last.id, 239);
      expect(decodedTail.currentIndex, 90);
      expect(decodedTail.lastPlayedTrackUri, tracks[180].contentUri);
      expect(decodedTail.lastPositionMs, 93210);
    });

    test('migrateFromLegacySession converts oh_audio_session_v2 payload cleanly',
        () {
      final legacyJson = jsonEncode({
        'version': 1,
        'currentIndex': 1,
        'positionMs': 47000,
        'speed': 1.25,
        'repeatMode': 'one',
        'shuffleEnabled': true,
        'activeTrack': AudioQueueEntry.audioItemToJson(_track(2)),
        'queue': [
          AudioQueueEntry.audioItemToJson(_track(1)),
          AudioQueueEntry.audioItemToJson(_track(2)),
          AudioQueueEntry.audioItemToJson(_track(3)),
        ],
      });

      final migrated = AudioQueueManager.migrateFromLegacySession(
        legacyJson,
        nowMs: 12345,
      );
      expect(migrated, isNotNull);
      expect(migrated!.activeQueueId, AudioQueueManager.defaultQueueId);
      expect(migrated.queues.length, 1);
      final q = migrated.queues.single;
      expect(q.tracks.map((t) => t.id).toList(), [1, 2, 3]);
      expect(q.currentIndex, 1);
      expect(q.lastPlayedTrackUri, _track(2).contentUri);
      expect(q.lastPositionMs, 47000);
      expect(q.repeatModeName, 'one');
      expect(q.shuffleEnabled, isTrue);
    });

    test('renameQueue trims, validates non-empty, and reports notFound', () {
      final q1 = AudioQueueEntry(id: 'q1', name: 'Original');
      final bad = AudioQueueManager.renameQueue(
        queues: [q1],
        activeQueueId: 'q1',
        queueId: 'q1',
        newName: '   ',
      );
      expect(bad.status, QueueOpStatus.invalidName);

      final missing = AudioQueueManager.renameQueue(
        queues: [q1],
        activeQueueId: 'q1',
        queueId: 'nope',
        newName: 'Valid',
      );
      expect(missing.status, QueueOpStatus.notFound);

      final ok = AudioQueueManager.renameQueue(
        queues: [q1],
        activeQueueId: 'q1',
        queueId: 'q1',
        newName: '  Road Trip Mix  ',
        nowMs: 777,
      );
      expect(ok.isOk, isTrue);
      expect(ok.affectedQueue!.name, 'Road Trip Mix');
      expect(ok.affectedQueue!.updatedAtMs, 777);
    });
  });

  group('AudioLoudnessInfo', () {
    test('round-trips JSON and computes deterministic cacheKey', () {
      const info = AudioLoudnessInfo(
        contentUri: 'content://media/external/audio/media/77',
        sizeBytes: 4096000,
        dateModifiedSec: 1700000000,
        hasReplayGainTag: true,
        tagTrackGainDb: -3.25,
        tagAlbumGainDb: -4.1,
        measuredRmsDbfs: -14.75,
        peakDbfs: -0.8,
        recommendedGainDb: -3.25,
      );

      expect(
        info.cacheKey,
        'content://media/external/audio/media/77|4096000|1700000000',
      );
      final roundTripped = AudioLoudnessInfo.fromJson(info.toJson());
      expect(roundTripped, info);
    });
  });
}
