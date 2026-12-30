import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/stats/audio_stats_analyzer.dart';
import 'package:oh_player/data/stats/audio_stats_store.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

AudioItem _makeTrack({
  required String uri,
  required String title,
  String artist = 'Artist',
  String folderId = 'folder_1',
  String folderName = 'Podcasts',
}) {
  return AudioItem(
    id: uri.hashCode,
    contentUri: uri,
    title: title,
    artist: artist,
    album: 'Album',
    durationMs: 180000,
    sizeBytes: 1024000,
    formatBadge: 'MP3',
    folderId: folderId,
    folderName: folderName,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Audio stats models JSON round-trip & 400-day pruning', () {
    test('round-trips all model types accurately and clamps negatives', () {
      const track = AudioTrackStat(
        contentUri: 'content://audio/1',
        title: 'Episode 1',
        artist: 'Host',
        folderId: 'f1',
        folderName: 'Lectures',
        listeningSec: 120,
        playCount: 3,
        timeSavedSec: 15,
        lastPlayedAtMs: 1700000000000,
      );
      final trackRoundTrip = AudioTrackStat.fromJson(track.toJson());
      expect(trackRoundTrip, track);

      const folder = AudioFolderStat(
        folderId: 'f1',
        folderName: 'Lectures',
        listeningSec: 120,
        playCount: 3,
        timeSavedSec: 15,
      );
      expect(AudioFolderStat.fromJson(folder.toJson()), folder);

      const bucket = AudioDailyBucket(
        dateKey: '2026-05-01',
        listeningSec: 120,
        playCount: 3,
        timeSavedSec: 15,
        trackListeningSec: {'content://audio/1': 120},
        trackPlayCount: {'content://audio/1': 3},
        trackTimeSavedSec: {'content://audio/1': 15},
        folderListeningSec: {'f1': 120},
        folderPlayCount: {'f1': 3},
        folderTimeSavedSec: {'f1': 15},
      );
      expect(AudioDailyBucket.fromJson(bucket.toJson()), bucket);

      const state = AudioListeningStatsState(
        totalListeningSec: 120,
        totalPlayCount: 3,
        totalTimeSavedSec: 15,
        tracks: {'content://audio/1': track},
        folders: {'f1': folder},
        daily: {'2026-05-01': bucket},
      );
      final decoded = AudioListeningStatsState.fromJson(
        jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.totalListeningSec, 120);
      expect(decoded.totalPlayCount, 3);
      expect(decoded.totalTimeSavedSec, 15);
      expect(decoded.tracks['content://audio/1'], track);
      expect(decoded.folders['f1'], folder);
      expect(decoded.daily['2026-05-01'], bucket);

      final negativeDecoded = AudioTrackStat.fromJson({
        'contentUri': 'u',
        'title': 't',
        'listeningSec': -5,
        'playCount': -2,
        'timeSavedSec': -10,
        'lastPlayedAtMs': -1,
      });
      expect(negativeDecoded.listeningSec, 0);
      expect(negativeDecoded.playCount, 0);
      expect(negativeDecoded.timeSavedSec, 0);
      expect(negativeDecoded.lastPlayedAtMs, 0);
    });

    test('prunes daily buckets to most recent 400 days while preserving lifetime',
        () {
      final start = DateTime(2025, 1, 1);
      final daily = <String, AudioDailyBucket>{};
      for (var i = 0; i < 420; i++) {
        final dt = start.add(Duration(days: i));
        final key = formatDateKey(dt);
        daily[key] = AudioDailyBucket(
          dateKey: key,
          listeningSec: 10,
          playCount: 1,
        );
      }

      final rawState = AudioListeningStatsState(
        totalListeningSec: 4200,
        totalPlayCount: 420,
        daily: daily,
      );

      final pruned = rawState.prunedDaily();
      expect(pruned.daily.length, 400);
      // Oldest 20 days (Jan 1 .. Jan 20, 2025) are pruned.
      expect(pruned.daily.containsKey('2025-01-01'), isFalse);
      expect(pruned.daily.containsKey('2025-01-20'), isFalse);
      expect(pruned.daily.containsKey('2025-01-21'), isTrue);
      // Most recent day is retained.
      expect(
        pruned.daily.containsKey(formatDateKey(start.add(const Duration(days: 419)))),
        isTrue,
      );
      expect(pruned.totalListeningSec, 4200);
      expect(pruned.totalPlayCount, 420);

      final serialized = rawState.toJson();
      expect((serialized['daily'] as Map).length, 400);
    });
  });

  group('AudioListeningStatsNotifier persistence & URI migration', () {
    test('records listening time, play count, time saved, persists, and clears',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(audioListeningStatsProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      final track = _makeTrack(
        uri: 'content://audio/track1',
        title: 'Track One',
        artist: 'Artist A',
        folderId: 'f_music',
        folderName: 'Music',
      );
      final day = DateTime(2026, 6, 15, 14, 30);

      notifier.recordTrackPlayStart(
        track: track,
        folderId: 'f_music',
        folderName: 'Music',
        now: day,
      );
      notifier.recordListeningTime(
        track: track,
        folderId: 'f_music',
        folderName: 'Music',
        seconds: 45,
        now: day,
      );
      notifier.recordTimeSaved(
        track: track,
        folderId: 'f_music',
        folderName: 'Music',
        seconds: 12,
        now: day,
      );
      await notifier.flushNow();

      final state = container.read(audioListeningStatsProvider);
      expect(state.totalListeningSec, 45);
      expect(state.totalPlayCount, 1);
      expect(state.totalTimeSavedSec, 12);
      expect(state.tracks[track.contentUri]?.listeningSec, 45);
      expect(state.tracks[track.contentUri]?.playCount, 1);
      expect(state.tracks[track.contentUri]?.timeSavedSec, 12);
      expect(state.folders['f_music']?.timeSavedSec, 12);

      // Verify persisted JSON reloads cleanly into a new container.
      final container2 = ProviderContainer();
      addTearDown(container2.dispose);
      container2.read(audioListeningStatsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final reloaded = container2.read(audioListeningStatsProvider);
      expect(reloaded.totalListeningSec, 45);
      expect(reloaded.totalPlayCount, 1);
      expect(reloaded.totalTimeSavedSec, 12);

      // Clear stats removes persisted data.
      await container2.read(audioListeningStatsProvider.notifier).clearStats();
      expect(container2.read(audioListeningStatsProvider).totalListeningSec, 0);
      expect(container2.read(audioListeningStatsProvider).tracks, isEmpty);
    });

    test('merges early cold-start mutations with async SharedPreferences load',
        () async {
      final track = _makeTrack(
        uri: 'content://audio/existing',
        title: 'Existing',
        folderId: 'f1',
        folderName: 'Folder 1',
      );
      final seeded = AudioListeningStatsState(
        totalListeningSec: 100,
        totalPlayCount: 2,
        totalTimeSavedSec: 5,
        tracks: {
          track.contentUri: AudioTrackStat(
            contentUri: track.contentUri,
            title: track.title,
            artist: track.artist,
            folderId: 'f1',
            folderName: 'Folder 1',
            listeningSec: 100,
            playCount: 2,
            timeSavedSec: 5,
          ),
        },
        folders: {
          'f1': const AudioFolderStat(
            folderId: 'f1',
            folderName: 'Folder 1',
            listeningSec: 100,
            playCount: 2,
            timeSavedSec: 5,
          ),
        },
        daily: {
          '2026-06-14': const AudioDailyBucket(
            dateKey: '2026-06-14',
            listeningSec: 100,
            playCount: 2,
            timeSavedSec: 5,
            trackListeningSec: {'content://audio/existing': 100},
            trackPlayCount: {'content://audio/existing': 2},
            trackTimeSavedSec: {'content://audio/existing': 5},
            folderListeningSec: {'f1': 100},
            folderPlayCount: {'f1': 2},
            folderTimeSavedSec: {'f1': 5},
          ),
        },
      );
      SharedPreferences.setMockInitialValues({
        AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Mutate synchronously BEFORE microtask _load finishes!
      final notifier = container.read(audioListeningStatsProvider.notifier);
      notifier.recordTrackPlayStart(
        track: track,
        folderId: 'f1',
        folderName: 'Folder 1',
        now: DateTime(2026, 6, 14, 18),
      );
      notifier.recordListeningTime(
        track: track,
        folderId: 'f1',
        folderName: 'Folder 1',
        seconds: 25,
        now: DateTime(2026, 6, 14, 18),
      );

      await Future<void>.delayed(const Duration(milliseconds: 30));
      await notifier.flushNow();

      final merged = container.read(audioListeningStatsProvider);
      expect(merged.totalListeningSec, 125);
      expect(merged.totalPlayCount, 3);
      expect(merged.totalTimeSavedSec, 5);
      expect(merged.tracks[track.contentUri]?.listeningSec, 125);
      expect(merged.daily['2026-06-14']?.trackListeningSec[track.contentUri], 125);
    });

    test('migrateTrackUri preserves lifetime and daily bucket stats', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(audioListeningStatsProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      final track = _makeTrack(
        uri: 'content://audio/old',
        title: 'Old Name',
        folderId: 'f_old',
        folderName: 'Old Folder',
      );
      final day = DateTime(2026, 6, 10);
      notifier.recordTrackPlayStart(
        track: track,
        folderId: 'f_old',
        folderName: 'Old Folder',
        now: day,
      );
      notifier.recordListeningTime(
        track: track,
        folderId: 'f_old',
        folderName: 'Old Folder',
        seconds: 90,
        now: day,
      );
      notifier.recordTimeSaved(
        track: track,
        folderId: 'f_old',
        folderName: 'Old Folder',
        seconds: 8,
        now: day,
      );

      notifier.migrateTrackUri(
        'content://audio/old',
        'content://audio/new',
        newTitle: 'New Name',
        newFolderId: 'f_new',
        newFolderName: 'New Folder',
      );

      final s = container.read(audioListeningStatsProvider);
      expect(s.tracks.containsKey('content://audio/old'), isFalse);
      final migrated = s.tracks['content://audio/new'];
      expect(migrated, isNotNull);
      expect(migrated!.title, 'New Name');
      expect(migrated.folderId, 'f_new');
      expect(migrated.folderName, 'New Folder');
      expect(migrated.listeningSec, 90);
      expect(migrated.playCount, 1);
      expect(migrated.timeSavedSec, 8);

      final bucket = s.daily['2026-06-10']!;
      expect(bucket.trackListeningSec.containsKey('content://audio/old'), isFalse);
      expect(bucket.trackListeningSec['content://audio/new'], 90);
      expect(bucket.trackPlayCount['content://audio/new'], 1);
      expect(bucket.trackTimeSavedSec['content://audio/new'], 8);
    });
  });

  group('ExtendedMetadataNotifier audioMeta migration & deletion', () {
    test('migrateVideoUri and migrateAudioUri preserve audioMeta; delete cleans up',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(extendedMetadataProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      const oldAudioUri = 'content://audio/1';
      const newAudioUri = 'content://audio/1_moved';
      const oldVideoUri = 'content://video/2';
      const newVideoUri = 'content://video/2_moved';

      final cat = notifier.createAudioFavoriteCategory('Chill');
      expect(cat, isNotNull);
      notifier.setAudioFavoriteCategories(oldAudioUri, [cat!.id]);
      notifier.setAudioCustomCover(oldAudioUri, gradientId: 'emerald');

      notifier.setVideoAlias(oldVideoUri, 'My Movie');
      notifier.toggleAudioFavorite(oldVideoUri);

      notifier.migrateAudioUri(oldAudioUri, newAudioUri);
      var state = container.read(extendedMetadataProvider);
      expect(state.audioMeta.containsKey(oldAudioUri), isFalse);
      expect(state.audioFor(newAudioUri).isFavorite, isTrue);
      expect(state.audioFor(newAudioUri).favoriteCategoryIds, [cat.id]);
      expect(state.audioFor(newAudioUri).customGradientId, 'emerald');

      // migrateVideoUri migrates both video and audioMeta cleanly.
      notifier.migrateVideoUri(oldVideoUri, newVideoUri);
      state = container.read(extendedMetadataProvider);
      expect(state.videoFor(oldVideoUri), isNull);
      expect(state.videoFor(newVideoUri)?.customTitle, 'My Movie');
      expect(state.audioMeta.containsKey(oldVideoUri), isFalse);
      expect(state.audioFor(newVideoUri).isFavorite, isTrue);

      // deleteAudioExtra and deleteVideoExtra remove audioMeta cleanly.
      notifier.deleteAudioExtra(newAudioUri);
      notifier.deleteVideoExtra(newVideoUri);
      state = container.read(extendedMetadataProvider);
      expect(state.audioMeta.containsKey(newAudioUri), isFalse);
      expect(state.audioMeta.containsKey(newVideoUri), isFalse);
      expect(state.videoFor(newVideoUri), isNull);
    });
  });

  group('AudioStatsAnalyzer windowed filtering', () {
    test('accurately computes week, month, year, and all windows with timeSavedSec',
        () {
      final now = DateTime(2026, 6, 30, 12);
      final todayKey = formatDateKey(now); // within week
      final tenDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 10))); // month, not week
      final sixtyDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 60))); // year, not month
      final fourHundredDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 400))); // only all

      final state = AudioListeningStatsState(
        totalListeningSec: 1000,
        totalPlayCount: 10,
        totalTimeSavedSec: 100,
        tracks: const {
          't1': AudioTrackStat(
            contentUri: 't1',
            title: 'Track 1',
            artist: 'Artist 1',
            folderId: 'f1',
            folderName: 'Folder 1',
            listeningSec: 700,
            playCount: 7,
            timeSavedSec: 70,
          ),
          't2': AudioTrackStat(
            contentUri: 't2',
            title: 'Track 2',
            artist: 'Artist 2',
            folderId: 'f2',
            folderName: 'Folder 2',
            listeningSec: 300,
            playCount: 3,
            timeSavedSec: 30,
          ),
        },
        folders: const {
          'f1': AudioFolderStat(
            folderId: 'f1',
            folderName: 'Folder 1',
            listeningSec: 700,
            playCount: 7,
            timeSavedSec: 70,
          ),
          'f2': AudioFolderStat(
            folderId: 'f2',
            folderName: 'Folder 2',
            listeningSec: 300,
            playCount: 3,
            timeSavedSec: 30,
          ),
        },
        daily: {
          todayKey: AudioDailyBucket(
            dateKey: todayKey,
            listeningSec: 100,
            playCount: 1,
            timeSavedSec: 10,
            trackListeningSec: const {'t1': 100},
            trackPlayCount: const {'t1': 1},
            trackTimeSavedSec: const {'t1': 10},
            folderListeningSec: const {'f1': 100},
            folderPlayCount: const {'f1': 1},
            folderTimeSavedSec: const {'f1': 10},
          ),
          tenDaysAgoKey: AudioDailyBucket(
            dateKey: tenDaysAgoKey,
            listeningSec: 200,
            playCount: 2,
            timeSavedSec: 20,
            trackListeningSec: const {'t2': 200},
            trackPlayCount: const {'t2': 2},
            trackTimeSavedSec: const {'t2': 20},
            folderListeningSec: const {'f2': 200},
            folderPlayCount: const {'f2': 2},
            folderTimeSavedSec: const {'f2': 20},
          ),
          sixtyDaysAgoKey: AudioDailyBucket(
            dateKey: sixtyDaysAgoKey,
            listeningSec: 300,
            playCount: 3,
            timeSavedSec: 30,
            trackListeningSec: const {'t1': 300},
            trackPlayCount: const {'t1': 3},
            trackTimeSavedSec: const {'t1': 30},
            folderListeningSec: const {'f1': 300},
            folderPlayCount: const {'f1': 3},
            folderTimeSavedSec: const {'f1': 30},
          ),
          fourHundredDaysAgoKey: AudioDailyBucket(
            dateKey: fourHundredDaysAgoKey,
            listeningSec: 400,
            playCount: 4,
            timeSavedSec: 40,
            trackListeningSec: const {'t1': 300, 't2': 100},
            trackPlayCount: const {'t1': 3, 't2': 1},
            trackTimeSavedSec: const {'t1': 30, 't2': 10},
            folderListeningSec: const {'f1': 300, 'f2': 100},
            folderPlayCount: const {'f1': 3, 'f2': 1},
            folderTimeSavedSec: const {'f1': 30, 'f2': 10},
          ),
        },
      );

      final week = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.week,
        now: now,
      );
      expect(week.totalListeningSec, 100);
      expect(week.totalPlayCount, 1);
      expect(week.totalTimeSavedSec, 10);
      expect(week.uniqueTracksPlayed, 1);
      expect(week.topTracks.single.timeSavedSec, 10);
      expect(week.topFolders.single.timeSavedSec, 10);

      final month = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.month,
        now: now,
      );
      expect(month.totalListeningSec, 300);
      expect(month.totalPlayCount, 3);
      expect(month.totalTimeSavedSec, 30);
      expect(month.uniqueTracksPlayed, 2);
      expect(month.topTracks.first.contentUri, 't2');
      expect(month.topTracks.first.timeSavedSec, 20);
      expect(month.topFolders.first.folderId, 'f2');
      expect(month.topFolders.first.timeSavedSec, 20);

      final year = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.year,
        now: now,
      );
      expect(year.totalListeningSec, 600);
      expect(year.totalPlayCount, 6);
      expect(year.totalTimeSavedSec, 60);
      expect(year.topTracks.first.contentUri, 't1');
      expect(year.topTracks.first.listeningSec, 400);
      expect(year.topTracks.first.timeSavedSec, 40);

      final all = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.all,
        now: now,
        topLimit: null,
      );
      expect(all.totalListeningSec, 1000);
      expect(all.totalPlayCount, 10);
      expect(all.totalTimeSavedSec, 100);
      expect(all.listeningHours, closeTo(1000 / 3600.0, 1e-9));
      expect(all.topTracks.length, 2);
      expect(all.topFolders.length, 2);
    });

    test('topLimit: null returns all rows while default topLimit caps at 10', () {
      final tracks = <String, AudioTrackStat>{};
      for (var i = 0; i < 15; i++) {
        final uri = 't_$i';
        tracks[uri] = AudioTrackStat(
          contentUri: uri,
          title: 'Track $i',
          listeningSec: 100 + i,
          playCount: 1,
        );
      }
      final state = AudioListeningStatsState(
        totalListeningSec: 1605,
        totalPlayCount: 15,
        tracks: tracks,
      );

      final capped = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.all,
      );
      expect(capped.topTracks.length, 10);

      final full = AudioStatsAnalyzer.analyze(
        state,
        filter: AudioStatsTimeFilter.all,
        topLimit: null,
      );
      expect(full.topTracks.length, 15);
      expect(full.topTracks.first.contentUri, 't_14');
    });
  });

  group('AudioStatsCsvExporter escaping & export seam', () {
    test('escapes spreadsheet formula injection and quotes RFC-4180 cells', () {
      expect(AudioStatsCsvExporter.escapeCsvCell('=CMD()'), "'=CMD()");
      expect(AudioStatsCsvExporter.escapeCsvCell('+1+1'), "'+1+1");
      expect(AudioStatsCsvExporter.escapeCsvCell('-10'), "'-10");
      expect(AudioStatsCsvExporter.escapeCsvCell('@SUM(A1)'), "'@SUM(A1)");
      expect(AudioStatsCsvExporter.escapeCsvCell('\t=1'), "'\t=1");
      expect(
        AudioStatsCsvExporter.escapeCsvCell('\r=1'),
        '"\'\r=1"',
      );
      expect(AudioStatsCsvExporter.escapeCsvCell('   =1+1'), "'   =1+1");
      expect(
        AudioStatsCsvExporter.escapeCsvCell('Rock, "Live"\n2026'),
        '"Rock, ""Live""\n2026"',
      );
      expect(
        AudioStatsCsvExporter.escapeCsvCell('=SUM(A1,B1)'),
        '"\'=SUM(A1,B1)"',
      );
      expect(AudioStatsCsvExporter.escapeCsvCell('محاضرة صوتية'), 'محاضرة صوتية');
    });

    test('buildCsv outputs Summary, Track, and Folder rows and invokes overrideExporter',
        () async {
      const summary = AudioStatsSummary(
        filter: AudioStatsTimeFilter.month,
        totalListeningSec: 3665,
        totalPlayCount: 4,
        totalTimeSavedSec: 30,
        uniqueTracksPlayed: 1,
        uniqueFoldersPlayed: 1,
        topTracks: [
          AudioTopTrackStat(
            contentUri: 'u1',
            title: '=Evil, "Track"',
            artist: 'Artist',
            folderName: 'Podcasts',
            listeningSec: 3665,
            playCount: 4,
            timeSavedSec: 30,
          ),
        ],
        topFolders: [
          AudioTopFolderStat(
            folderId: 'f1',
            folderName: 'Podcasts',
            listeningSec: 3665,
            playCount: 4,
            timeSavedSec: 30,
          ),
        ],
      );

      String? capturedCsv;
      String? capturedName;
      final ok = await AudioStatsCsvExporter.exportCsv(
        summary: summary,
        bridge: OHPlatformBridge(),
        now: DateTime(2026, 7, 5),
        overrideExporter: (csv, fileName) async {
          capturedCsv = csv;
          capturedName = fileName;
          return true;
        },
      );

      expect(ok, isTrue);
      expect(capturedName, 'oh_audio_stats_month_20260705.csv');
      final lines = capturedCsv!.split('\n');
      expect(lines.length, 4);
      expect(
        lines[0],
        'Section,Rank,Name,Secondary,Folder,ListeningSeconds,ListeningFormatted,PlayCount,TimeSavedSeconds',
      );
      expect(lines[1], 'Summary,Total,month,,,3665,1:01:05,4,30');
      expect(
        lines[2],
        'Track,1,"\'=Evil, ""Track""",Artist,Podcasts,3665,1:01:05,4,30',
      );
      expect(lines[3], 'Folder,1,Podcasts,,Podcasts,3665,1:01:05,4,30');
    });
  });
}
