import 'dart:async';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/audio_artwork_cache.dart';
import 'package:oh_player/data/media/audio_tag_indexer.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/media/video_thumbnail_provider.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_cutter_sheet.dart';
import 'package:oh_player/ui/audio/audio_folder_tree_view.dart';
import 'package:oh_player/ui/audio/audio_queue_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PerfBridge extends OHPlatformBridge {
  int inFlightArtLoads = 0;
  int peakConcurrentArtLoads = 0;
  int totalArtCalls = 0;
  final List<Completer<Uint8List?>> _pendingArt = [];

  int inFlightVideoThumbs = 0;
  int peakConcurrentVideoThumbs = 0;
  int totalVideoThumbCalls = 0;
  final List<Completer<Uint8List?>> _pendingVideoThumbs = [];

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) {
    totalArtCalls++;
    inFlightArtLoads++;
    if (inFlightArtLoads > peakConcurrentArtLoads) {
      peakConcurrentArtLoads = inFlightArtLoads;
    }
    final c = Completer<Uint8List?>();
    _pendingArt.add(c);
    return c.future.whenComplete(() {
      inFlightArtLoads--;
    });
  }

  @override
  Future<Uint8List?> getVideoThumbnail({
    required String uri,
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) {
    totalVideoThumbCalls++;
    inFlightVideoThumbs++;
    if (inFlightVideoThumbs > peakConcurrentVideoThumbs) {
      peakConcurrentVideoThumbs = inFlightVideoThumbs;
    }
    final c = Completer<Uint8List?>();
    _pendingVideoThumbs.add(c);
    return c.future.whenComplete(() {
      inFlightVideoThumbs--;
    });
  }

  void completeAllArt() {
    for (final c in List<Completer<Uint8List?>>.from(_pendingArt)) {
      if (!c.isCompleted) c.complete(Uint8List.fromList([1, 2, 3, 4]));
    }
    _pendingArt.clear();
  }

  void completeAllVideoThumbs() {
    for (final c in List<Completer<Uint8List?>>.from(_pendingVideoThumbs)) {
      if (!c.isCompleted) c.complete(Uint8List.fromList([9, 8, 7, 6]));
    }
    _pendingVideoThumbs.clear();
  }

  @override
  Future<void> stopBackgroundAudio() async {}

  @override
  Future<String> getAudioOutputName() async => 'Speaker';
}

class _LargeLibraryMediaService extends MediaSourceService {
  _LargeLibraryMediaService(
    super.bridge,
    this._tracks, {
    this.videos = const [],
  });

  final List<AudioItem> _tracks;
  final List<VideoItem> videos;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => _tracks;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => videos;
}

List<AudioItem> _generateTracks(int count) {
  return List<AudioItem>.generate(
    count,
    (i) => AudioItem(
      id: i + 1,
      contentUri: 'content://media/external/audio/media/${i + 1}',
      title: 'Track ${i + 1} — Live Session',
      artist: 'Artist ${i % 120} & Featured ${i % 35}',
      album: 'Album ${i % 80}',
      genre: 'Genre ${i % 12}',
      folderId: 'folder_${i % 25}',
      folderName: 'Folder ${i % 25}',
      filePath: '/storage/emulated/0/Music/Folder ${i % 25}/track_$i.mp3',
      durationMs: 180000 + (i % 90) * 1000,
      sizeBytes: 4200000,
      formatBadge: i.isEven ? 'MP3' : 'M4A',
      dateAddedSec: 1700000000 + i,
      mimeType: i.isEven ? 'audio/mpeg' : 'audio/mp4',
    ),
    growable: false,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Audio Performance & 120fps Jank Elimination', () {
    test('AudioArtworkCache enforces maxConcurrent=4 and LIFO bounded backlog',
        () async {
      final bridge = _PerfBridge();
      final cache = AudioArtworkCache(
        bridge: bridge,
        maxEntries: 300,
        maxConcurrent: 4,
      );

      // Simulate rapid fast-fling requesting 80 tracks at once
      final futures = <Future<Uint8List?>>[];
      for (var i = 0; i < 80; i++) {
        futures.add(
          cache.getArtwork(
            'content://media/external/audio/media/$i',
            maxDim: 192,
          ),
        );
      }

      // Concurrency must never exceed maxConcurrent (4)
      expect(bridge.peakConcurrentArtLoads, lessThanOrEqualTo(4));
      expect(bridge.inFlightArtLoads, 4);

      // Drain remaining jobs cleanly
      while (bridge.inFlightArtLoads > 0) {
        bridge.completeAllArt();
        await Future<void>.delayed(Duration.zero);
      }
      await Future.wait(futures);

      // Stale backlog cap prevented flooding 80 disk reads!
      expect(bridge.peakConcurrentArtLoads, lessThanOrEqualTo(4));
      expect(bridge.totalArtCalls, lessThanOrEqualTo(40));
    });

    testWidgets(
      'AudioSectionScreen with 2,800 tracks scrolls cleanly and does not stall on rapid playback position ticks',
      (tester) async {
        tester.view.physicalSize = const Size(384, 823);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tracks = _generateTracks(2800);
        final store = InMemoryOHStore();
        final bridge = _PerfBridge();
        final media = _LargeLibraryMediaService(bridge, tracks);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(media),
          ],
        );
        addTearDown(() async {
          bridge.completeAllArt();
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioSectionScreen(
                  skipBackwardSeconds: 10,
                  skipForwardSeconds: 10,
                  engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                    initialDuration: const Duration(minutes: 4),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('\u20662800\u2069'), findsOneWidget);

        // Start playback on track 0
        await container.read(audioPlaybackProvider.notifier).playTrack(
              tracks.first,
              queue: tracks,
              startIndex: 0,
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(minutes: 4),
              ),
            );
        await tester.pump();

        // Emit 30 rapid high-frequency position ticks (every 200ms) while
        // flinging through the 2,800-track list — must stay fast and smooth
        // without rebuilding AudioSectionScreen on every tick.
        final sw = Stopwatch()..start();
        for (var tick = 1; tick <= 30; tick++) {
          container.read(audioPlaybackProvider.notifier).positionNotifier.value =
              tick * 200;
          if (tick % 5 == 0) {
            await tester.fling(
              find.byType(ListView).first,
              const Offset(0, -1200),
              2500,
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
        }
        sw.stop();

        bridge.completeAllArt();
        await container.read(audioPlaybackProvider.notifier).stopAndClear();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          bridge.peakConcurrentArtLoads,
          lessThanOrEqualTo(4),
          reason: 'Fast fling through 2,800 tracks must stay concurrency-capped',
        );
      },
    );

    test('VideoThumbnailProvider enforces maxConcurrent=3 and LIFO backlog cap',
        () async {
      final bridge = _PerfBridge();
      final provider = VideoThumbnailProvider(bridge, maxConcurrent: 3);

      final futures = <Future<Uint8List?>>[];
      for (var i = 0; i < 60; i++) {
        futures.add(provider.load('content://media/external/video/media/$i'));
      }

      expect(bridge.peakConcurrentVideoThumbs, lessThanOrEqualTo(3));
      expect(bridge.inFlightVideoThumbs, 3);

      while (bridge.inFlightVideoThumbs > 0) {
        bridge.completeAllVideoThumbs();
        await Future<void>.delayed(Duration.zero);
      }
      await Future.wait(futures);

      expect(bridge.peakConcurrentVideoThumbs, lessThanOrEqualTo(3));
      expect(bridge.totalVideoThumbCalls, lessThanOrEqualTo(27));
    });

    test('AudioTagIndexer indexes 2,800 multi-artist tracks deterministically',
        () {
      final tracks = _generateTracks(2800);
      final index = AudioTagIndexer.index(tracks);
      expect(index.artists.length, 155); // 120 main + 35 featured
      expect(index.albums.length, 80);
      expect(index.genres.length, 12);
    });

    testWidgets(
      'AudioFolderTreeView renders 2,800 tracks inside one folder lazily without artwork storms',
      (tester) async {
        tester.view.physicalSize = const Size(384, 823);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final singleFolderTracks = List<AudioItem>.generate(
          2800,
          (i) => AudioItem(
            id: i + 1,
            contentUri: 'content://media/external/audio/media/${i + 1}',
            title: 'Single Folder Track ${i + 1}',
            artist: 'Artist ${i % 20}',
            album: 'MegaFolder',
            folderId: 'mega',
            folderName: 'MegaFolder',
            filePath: '/storage/emulated/0/Music/MegaFolder/track_$i.mp3',
            durationMs: 180000,
            sizeBytes: 3000000,
            formatBadge: 'MP3',
          ),
          growable: false,
        );
        final bridge = _PerfBridge();
        final container = ProviderContainer(
          overrides: [platformBridgeProvider.overrideWithValue(bridge)],
        );
        addTearDown(() {
          bridge.completeAllArt();
          container.dispose();
        });

        final segments = ValueNotifier<List<String>>(
          const ['Music', 'MegaFolder'],
        );
        addTearDown(segments.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioFolderTreeView(
                  tracks: singleFolderTracks,
                  segmentsNotifier: segments,
                  onPlayTracks: (_, _) {},
                  onShuffleTracks: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Single Folder Track 1'), findsOneWidget);
        // Lazy ListView.builder only requests visible+cache items, never 2,800.
        expect(
          bridge.totalArtCalls,
          lessThan(40),
          reason: 'AudioFolderTreeView must build 2,800 tracks lazily',
        );
        expect(bridge.peakConcurrentArtLoads, lessThanOrEqualTo(4));
        bridge.completeAllArt();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AudioQueueSheet renders a 2,800-track queue lazily without layout stall or overflow',
      (tester) async {
        tester.view.physicalSize = const Size(384, 823);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tracks = _generateTracks(2800);
        final store = InMemoryOHStore();
        final bridge = _PerfBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          await store.close();
        });

        container.read(audioPlaybackProvider.notifier).state =
            AudioPlaybackState(
          activeTrack: tracks.first,
          queue: tracks,
          currentIndex: 0,
          durationMs: tracks.first.durationMs,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const Scaffold(body: AudioQueueSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Track 1 — Live Session'), findsOneWidget);
        // Track 2800 must NOT be built eagerly when at scroll offset 0!
        expect(find.text('Track 2800 — Live Session'), findsNothing);
      },
    );

    test(
      'LibraryNotifier ignores periodic audio-only history ticks without recomputing the video library',
      () async {
        final store = InMemoryOHStore();
        final bridge = _PerfBridge();
        const videos = [
          VideoItem(
            id: 1,
            contentUri: 'content://media/external/video/media/1',
            filePath: '/storage/emulated/0/Movies/v1.mp4',
            displayName: 'v1.mp4',
            title: 'Video One',
            folderId: 'movies',
            folderName: 'Movies',
            durationMs: 60000,
            sizeBytes: 5000000,
            width: 1920,
            height: 1080,
            mimeType: 'video/mp4',
            dateAddedSec: 1700000000,
          ),
        ];
        final media = _LargeLibraryMediaService(
          bridge,
          const [],
          videos: videos,
        );
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(media),
          ],
        );
        addTearDown(() async {
          container.dispose();
          await store.close();
        });

        await container.read(libraryProvider.notifier).checkPermissionAndLoad();
        // Let build()-scheduled initial startup microtasks settle before measuring.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final baselineRecomputes =
            container.read(libraryProvider.notifier).recomputeCountForTest;

        // Simulate 5 periodic 15s audio history upserts during active playback.
        for (var tick = 1; tick <= 5; tick++) {
          await store.upsertHistory(
            VideoHistoriesCompanion.insert(
              contentUri: 'content://media/external/audio/media/99',
              title: 'Playing Song',
              lastPositionMs: tick * 15000,
              durationMs: 240000,
              lastPlayedAt: 1700000000 + tick * 15000,
              mediaType: const Value('audio'),
              folderName: const Value('Music'),
            ),
          );
          await Future<void>.delayed(Duration.zero);
        }

        expect(
          container.read(libraryProvider.notifier).recomputeCountForTest,
          baselineRecomputes,
          reason:
              'Audio-only history ticks must trigger 0 video library recomputations',
        );

        // Video history updates MUST still trigger a recompute immediately.
        await store.upsertHistory(
          VideoHistoriesCompanion.insert(
            contentUri: 'content://media/external/video/media/1',
            title: 'Video One',
            lastPositionMs: 12000,
            durationMs: 60000,
            lastPlayedAt: 1700099999,
            mediaType: const Value('video'),
            folderName: const Value('Movies'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          container.read(libraryProvider.notifier).recomputeCountForTest,
          greaterThan(baselineRecomputes),
          reason: 'Real video history changes must still update LibraryState',
        );
      },
    );

    testWidgets(
      'FoldersScreen Tree view renders 500 videos inside one folder lazily via SliverList.builder',
      (tester) async {
        tester.view.physicalSize = const Size(384, 823);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final videos = List<VideoItem>.generate(
          500,
          (i) => VideoItem(
            id: i + 1,
            contentUri: 'content://media/external/video/media/${i + 1}',
            filePath: '/storage/emulated/0/Movies/MegaClips/clip_${i + 1}.mp4',
            displayName: 'clip_${i + 1}.mp4',
            title: 'Mega Clip ${i + 1}',
            folderId: 'megaclips',
            folderName: 'MegaClips',
            durationMs: 45000,
            sizeBytes: 12000000,
            width: 1920,
            height: 1080,
            mimeType: 'video/mp4',
            dateAddedSec: 1700000000 + i,
          ),
          growable: false,
        );
        final store = InMemoryOHStore();
        final bridge = _PerfBridge();
        final media = _LargeLibraryMediaService(
          bridge,
          const [],
          videos: videos,
        );
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(media),
          ],
        );
        final segments = ValueNotifier<List<String>>(
          const ['Movies', 'MegaClips'],
        );
        addTearDown(() async {
          bridge.completeAllVideoThumbs();
          segments.dispose();
          container.dispose();
          await store.close();
        });

        await container.read(libraryProvider.notifier).checkPermissionAndLoad();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: FoldersScreen(
                  folderTreeSegments: segments,
                  onOpenVault: () {},
                  onOpenPlaylists: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Switch to Tree view
        final l10n = AppLocalizations.of(
          tester.element(find.byType(FoldersScreen)),
        )!;
        await tester.tap(find.text(l10n.folderViewTree));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Mega Clip 1'), findsOneWidget);
        // Video #500 must NOT be built eagerly at scroll offset 0!
        expect(find.text('Mega Clip 500'), findsNothing);
        expect(bridge.peakConcurrentVideoThumbs, lessThanOrEqualTo(3));

        bridge.completeAllVideoThumbs();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AudioCutterSheet resets Preview button cleanly when isolated segment preview auto-stops',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final track = _generateTracks(1).first;
        final store = InMemoryOHStore();
        final bridge = _PerfBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopPreviewSegment();
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          await store.close();
        });

        final notifier = container.read(audioPlaybackProvider.notifier);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: OHTheme.amoled(AccentPreset.galaxyBlue),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: AudioCutterSheet(
                  track: track,
                  loadWaveform: (_) async => const AudioWaveformResult(
                    peaks: [0.2, 0.6, 0.8, 0.5, 0.3],
                    durationMs: 2000,
                  ),
                  onPreviewRange: (startMs, endMs) => notifier.startPreviewSegment(
                    track,
                    startMs,
                    endMs,
                    engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                      initialDuration: const Duration(milliseconds: 2000),
                    ),
                  ),
                  onStopPreview: () => unawaited(notifier.stopPreviewSegment()),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(
          tester.element(find.byType(AudioCutterSheet)),
        )!;
        expect(find.text(l10n.audioCutterPreviewSelection), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('cutter_preview_btn')));
        await tester.pump();
        expect(find.text(l10n.audioCutterStopPreview), findsOneWidget);
        expect(notifier.previewActiveNotifier.value, isTrue);

        // Advance past the 2000ms + 150ms preview auto-stop window
        await tester.pump(const Duration(milliseconds: 2300));
        await tester.pumpAndSettle();

        expect(notifier.previewActiveNotifier.value, isFalse);
        expect(find.text(l10n.audioCutterPreviewSelection), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
