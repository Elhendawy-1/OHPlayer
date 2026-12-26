import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/folder_tree_builder.dart';
import 'package:oh_player/data/media/storage_cleaner_analyzer.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/playlists/smart_playlists_builder.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Localization ARB Parity & Arabic Fixes', () {
    test('app_en.arb and app_ar.arb have 100% key parity and localized nextPhaseCta', () {
      final enMap = jsonDecode(
        File('lib/l10n/app_en.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final arMap = jsonDecode(
        File('lib/l10n/app_ar.arb').readAsStringSync(),
      ) as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final arKeys = arMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(arKeys.difference(enKeys), isEmpty);
      expect(enKeys.difference(arKeys), isEmpty);
      expect(enKeys.length, greaterThanOrEqualTo(670));
      expect(arMap['nextPhaseCta'], 'مشغّل OH الإصدار {version}');
    });
  });

  group('FolderTreeBuilder Enhancements', () {
    test('normalizes /storage/<UUID>/ external volumes, caches counts/sizes, counts audio, and preserves empty folders', () {
      const videos = [
        VideoItem(
          id: 1,
          contentUri: 'content://ext/1',
          displayName: 'ep1.mkv',
          title: 'Episode 1',
          folderId: 'sd_anime',
          folderName: 'Season 1',
          durationMs: 1200000,
          sizeBytes: 500000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 100,
          filePath: '/storage/1A2B-3C4D/Anime/Season 1/ep1.mkv',
        ),
        // Duplicate contentUri should be deduplicated automatically.
        VideoItem(
          id: 1,
          contentUri: 'content://ext/1',
          displayName: 'ep1.mkv',
          title: 'Episode 1',
          folderId: 'sd_anime',
          folderName: 'Season 1',
          durationMs: 1200000,
          sizeBytes: 500000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 100,
          filePath: '/storage/1A2B-3C4D/Anime/Season 1/ep1.mkv',
        ),
      ];
      const audioTracks = [
        AudioItem(
          id: 10,
          contentUri: 'content://aud/10',
          title: 'OST Track 1',
          artist: 'Composer',
          album: 'OST',
          durationMs: 180000,
          sizeBytes: 8000000,
          formatBadge: 'FLAC',
          filePath: '/storage/1A2B-3C4D/Anime/OST/track1.flac',
          folderId: 'sd_ost',
          folderName: 'OST',
        ),
      ];
      const configuredFolders = [
        FolderSummary(
          folderId: 'empty_custom',
          folderName: 'Watchlist',
          videoCount: 0,
          totalDurationMs: 0,
          totalSizeBytes: 0,
          coverUri: null,
          isExcluded: false,
          dirPath: '/storage/emulated/0/Movies/Watchlist',
        ),
        FolderSummary(
          folderId: 'hidden_empty',
          folderName: 'HiddenEmpty',
          videoCount: 0,
          totalDurationMs: 0,
          totalSizeBytes: 0,
          coverUri: null,
          isExcluded: true,
          dirPath: '/storage/emulated/0/HiddenEmpty',
        ),
      ];

      final root = FolderTreeBuilder.build(
        videos,
        folders: configuredFolders,
        audioTracks: audioTracks,
      );

      // /storage/1A2B-3C4D/ stripped cleanly — Anime is a top-level node.
      expect(
        root.children.map((c) => c.name).toList(),
        ['Anime', 'Movies'],
      );
      final anime = FolderTreeBuilder.findNodeByPath(root, const ['Anime']);
      expect(anime.totalVideoCount, 1);
      expect(anime.totalAudioCount, 1);
      expect(anime.totalSizeBytes, 508000000);
      expect(anime.totalDurationMs, 1380000);

      final ost = FolderTreeBuilder.findNodeByPath(root, const ['Anime', 'OST']);
      expect(ost.audioCount, 1);
      expect(ost.totalAudioCount, 1);
      expect(ost.allAudiosRecursive.single.title, 'OST Track 1');

      // Visible empty configured folder preserved; hidden excluded empty folder omitted.
      final watchlist = FolderTreeBuilder.findNodeByPath(
        root,
        const ['Movies', 'Watchlist'],
      );
      expect(watchlist.name, 'Watchlist');
      expect(watchlist.folderSummary?.folderId, 'empty_custom');
      expect(
        root.children.any((c) => c.name == 'HiddenEmpty'),
        isFalse,
      );
    });

    test('guards against path traversal and recursive self-loop paths', () {
      const loopingVideo = VideoItem(
        id: 99,
        contentUri: 'file:///loop.mp4',
        displayName: 'loop.mp4',
        title: 'Loop',
        folderId: 'loop',
        folderName: 'Loop',
        durationMs: 10000,
        sizeBytes: 1000,
        width: 1280,
        height: 720,
        dateAddedSec: 10,
        filePath: '/storage/emulated/0/a/a/a/a/a/a/a/a/../../loop.mp4',
      );

      final root = FolderTreeBuilder.build(const [loopingVideo]);
      expect(root.totalVideoCount, 1);
      var depth = 0;
      var cursor = root;
      while (cursor.children.isNotEmpty) {
        cursor = cursor.children.first;
        depth++;
      }
      expect(depth, lessThanOrEqualTo(4));
      expect(cursor.directVideos.single.id, 99);
    });
  });

  group('SmartPlaylistsBuilder Unified Unwatched Logic', () {
    test('buildUnified excludes in-progress videos from unwatched while keeping default build backward-compatible', () {
      const videos = [
        VideoItem(
          id: 1,
          contentUri: 'file:///completed.mkv',
          displayName: 'completed.mkv',
          title: 'Completed',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 600000,
          sizeBytes: 1000,
          width: 3840,
          height: 2160,
          dateAddedSec: 100,
          isCompleted: true,
        ),
        VideoItem(
          id: 2,
          contentUri: 'file:///inprogress.mkv',
          displayName: 'inprogress.mkv',
          title: 'In Progress',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 600000,
          sizeBytes: 1000,
          width: 1920,
          height: 1080,
          dateAddedSec: 200,
          lastPositionMs: 120000,
          lastPlayedAt: 5000,
        ),
        VideoItem(
          id: 3,
          contentUri: 'file:///fresh.mkv',
          displayName: 'fresh.mkv',
          title: 'Fresh Unwatched',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 600000,
          sizeBytes: 1000,
          width: 1920,
          height: 1080,
          dateAddedSec: 300,
          lastPositionMs: 2000,
        ),
      ];

      final unified = SmartPlaylistsBuilder.buildUnified(videos);
      final byKind = {for (final p in unified) p.kind: p};
      expect(
        byKind[SmartPlaylistKind.unwatched]!.videos.map((v) => v.id).toList(),
        [3],
      );
      expect(
        byKind[SmartPlaylistKind.continueWatching]!.videos.map((v) => v.id).toList(),
        [2],
      );
      expect(SmartPlaylistsBuilder.isStrictlyUnwatched(videos[1]), isFalse);
      expect(SmartPlaylistsBuilder.isStrictlyUnwatched(videos[2]), isTrue);
    });
  });

  group('ExtendedMetadataStore Debounce, 30-Day Trash & Slice Isolation', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('TrashEntry uses 30-day retention and watch ticks do not dirty extendedLibraryMetadataProvider', () async {
      expect(TrashEntry.retentionDays, 30);
      expect(TrashEntry.retentionMs, 30 * 24 * 60 * 60 * 1000);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      var librarySliceUpdates = 0;
      var watchStatsUpdates = 0;
      container.listen<ExtendedLibraryMetadataSlice>(
        extendedLibraryMetadataProvider,
        (_, _) => librarySliceUpdates++,
      );
      container.listen<WatchStatsMetadataSlice>(
        watchStatsMetadataProvider,
        (_, _) => watchStatsUpdates++,
      );

      final notifier = container.read(extendedMetadataProvider.notifier);
      notifier.recordActualWatchTime(seconds: 5, folderId: 'courses');
      await Future<void>.delayed(Duration.zero);
      notifier.recordActualWatchTime(seconds: 5, folderId: 'courses');
      await Future<void>.delayed(Duration.zero);
      notifier.addTimeSavedSeconds(3);
      await Future<void>.delayed(Duration.zero);

      // Watch-stats ticks MUST NOT notify library slice listeners!
      expect(librarySliceUpdates, 0);
      expect(watchStatsUpdates, 3);
      expect(container.read(watchStatsMetadataProvider).actualWatchedSec, 10);
      expect(container.read(watchStatsMetadataProvider).totalTimeSavedSec, 3);

      // Immediate flush persists debounced watch time cleanly to SharedPreferences.
      await notifier.flushNow();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('oh_extended_metadata_v1');
      expect(raw, isNotNull);
      final decoded = ExtendedMetadataState.fromBackupJson(
        jsonDecode(raw!) as Map<String, dynamic>,
      );
      expect(decoded.actualWatchedSec, 10);
      expect(decoded.totalTimeSavedSec, 3);

      // Library-relevant mutations DO notify librarySlice listeners.
      notifier.setFolderPinned('courses', true);
      await Future<void>.delayed(Duration.zero);
      expect(librarySliceUpdates, 1);
    });
  });

  group('StorageCleanerAnalyzer Isolate Execution', () {
    test('analyzeStorageCleanerInIsolate matches synchronous analysis results', () async {
      const sample = [
        VideoItem(
          id: 1,
          contentUri: 'file:///Movies/a.mkv',
          displayName: 'a.mkv',
          title: 'A',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 120000,
          sizeBytes: 50000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 100,
          filePath: '/storage/emulated/0/Movies/a.mkv',
          isCompleted: true,
        ),
        VideoItem(
          id: 2,
          contentUri: 'file:///Download/a_dup.mkv',
          displayName: 'a_dup.mkv',
          title: 'A Dup',
          folderId: 'downloads',
          folderName: 'Download',
          durationMs: 120000,
          sizeBytes: 50000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 90,
          filePath: '/storage/emulated/0/Download/Sub/a_dup.mkv',
        ),
      ];

      // Force real isolate execution via isolateThreshold: 0.
      final isolateReport = await analyzeStorageCleanerInIsolate(
        sample,
        isolateThreshold: 0,
      );
      final syncReport = StorageCleanerAnalyzer.analyze(sample);

      expect(
        isolateReport.duplicateGroups.length,
        syncReport.duplicateGroups.length,
      );
      expect(
        isolateReport.totalDuplicateReclaimableBytes,
        syncReport.totalDuplicateReclaimableBytes,
      );
      expect(
        isolateReport.totalWatchedReclaimableBytes,
        syncReport.totalWatchedReclaimableBytes,
      );
      expect(isolateReport.totalLibraryBytes, 100000000);
    });
  });
}
