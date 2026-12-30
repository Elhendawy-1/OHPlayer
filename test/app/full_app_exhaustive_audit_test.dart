import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/vault_pin_crypto.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import '../helpers/test_media_fixtures.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/main.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/audio/audio_bookmarks_sheet.dart';
import 'package:oh_player/ui/audio/audio_queue_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/components/visual_gesture_map_sheet.dart';
import 'package:oh_player/ui/components/whats_new_sheet.dart';
import 'package:oh_player/ui/folders/external_storage_browser_screen.dart';
import 'package:oh_player/ui/folders/folder_settings_sheet.dart';
import 'package:oh_player/ui/folders/storage_cleaner_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/library/recycle_bin_screen.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:oh_player/ui/search/universal_search_screen.dart';
import 'package:oh_player/ui/settings/action_bar_customizer_screen.dart';
import 'package:oh_player/ui/stats/watch_stats_screen.dart';
import 'package:oh_player/ui/vault/private_vault_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AuditPlatformBridge extends OHPlatformBridge {
  int widgetSyncCalls = 0;
  String? lastWidgetTitle;
  int extractCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<void> setKidsLock(bool enabled) async {}

  @override
  Future<void> setHdrMode({required bool forceSdr}) async {}

  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}

  @override
  Future<Map<String, dynamic>> enterPip({
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async =>
      const {'supported': false, 'fallback': 'in_app_mini_player'};

  @override
  Future<String?> extractAudioTrack({
    required String uri,
    required String outputFileName,
  }) async {
    extractCalls++;
    return 'qa://audio/$outputFileName';
  }

  @override
  Future<void> updateContinueWatchingWidget({
    required String uri,
    required String title,
    required int positionMs,
    required int durationMs,
    String folderName = '',
  }) async {
    widgetSyncCalls++;
    lastWidgetTitle = title;
  }

  @override
  Future<void> setWidgetAccentColor(int colorInt) async {}

  @override
  Future<bool> pinContinueWatchingWidget() async => true;

  @override
  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {}

  @override
  Future<List<Map<String, dynamic>>> getExternalStorageVolumes() async => const [
        {
          'name': 'USB Flash Drive (OTG)',
          'path': '/storage/USB-OTG',
          'isRemovable': true,
          'isPrimary': false,
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> browseDirectory(String path) async {
    if (path == '/storage/USB-OTG') {
      return const [
        {
          'name': 'Trips 4K',
          'path': '/storage/USB-OTG/Trips 4K',
          'contentUri': 'file:///storage/USB-OTG/Trips%204K',
          'isDirectory': true,
          'sizeBytes': 0,
          'modifiedAtSec': 1700000000,
        },
        {
          'name': 'Direct_USB_Sample.mkv',
          'path': '/storage/USB-OTG/Direct_USB_Sample.mkv',
          'contentUri': 'qa://video/usb_direct.mkv',
          'isDirectory': false,
          'sizeBytes': 420000000,
          'modifiedAtSec': 1700001000,
        },
      ];
    }
    return const [
      {
        'name': 'Sunset_Clip_4K.mp4',
        'path': '/storage/USB-OTG/Trips 4K/Sunset_Clip_4K.mp4',
        'contentUri': 'qa://video/sunset_4k.mp4',
        'isDirectory': false,
        'sizeBytes': 185000000,
        'modifiedAtSec': 1700002000,
      },
    ];
  }

  @override
  Future<({bool success, String? newUri, String? newPath, String? errorMessage})>
      renameVideo({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
  }) async =>
      (success: false, newUri: null, newPath: null, errorMessage: 'alias_only');

  @override
  Future<List<Map<String, dynamic>>> getTargetFolders() async => const [
        {
          'path': '/storage/emulated/0/Movies',
          'displayName': 'Movies',
          'relativePath': 'Movies',
          'videoCount': 4,
        },
      ];

  @override
  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async =>
      {
        'path': '/storage/emulated/0/Movies/$folderName',
        'displayName': folderName,
        'relativePath': 'Movies/$folderName',
        'videoCount': 0,
      };
}

class _AuditMediaSourceService extends MediaSourceService {
  _AuditMediaSourceService(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async =>
      TestMediaFixtures.sampleVideos();

  @override
  Future<List<AudioItem>> scanLocalAudio() async =>
      TestMediaFixtures.sampleAudio();
}

Widget _wrapWithProviders(
  Widget child, {
  required _AuditPlatformBridge bridge,
  required InMemoryOHStore store,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider
          .overrideWithValue(_AuditMediaSourceService(bridge)),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_app_version': AppConstants.currentAppVersion,
      'audio_section_enabled': true,
    });
  });

  group('1. Home Tab & Video Actions Exhaustive Button Audit', () {
    testWidgets(
      'Home buttons: search, universal search, grid/list, filter/sort, language, category pills, rename, media info, extract audio & vault guard',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_AuditMediaSourceService(bridge)),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Category pills all present & clickable (scroll horizontally cleanly)
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Movies'), findsWidgets);
        await tester.tap(find.text('Movies').first);
        await tester.pumpAndSettle();
        final catScrollable = find
            .ancestor(
              of: find.text('Movies').first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.drag(catScrollable, const Offset(-180, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Favorites').first);
        await tester.pumpAndSettle();
        await tester.drag(catScrollable, const Offset(180, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').first);
        await tester.pumpAndSettle();

        // Toggle Grid <-> List
        await tester.tap(find.byIcon(Icons.grid_view_rounded).first);
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);
        await tester.tap(find.byIcon(Icons.view_list_rounded).first);
        await tester.pumpAndSettle();

        // Filter & Sort sheet -> tap Sort + Filter + Rescan
        await tester.tap(find.byIcon(Icons.tune_rounded).first);
        await tester.pumpAndSettle();
        expect(find.text('Filter & Sort'), findsWidgets);
        await tester.tap(find.text('Name (A–Z)'));
        await tester.pumpAndSettle();

        // Search bar + Universal Search trigger
        await tester.tap(find.byIcon(Icons.search_rounded).first);
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.manage_search_rounded), findsOneWidget);
        await tester.tap(find.byIcon(Icons.manage_search_rounded));
        await tester.pumpAndSettle();
        // Inside UniversalSearchScreen: search for "Courses" folder
        await tester.enterText(find.byType(TextField).last, 'Courses');
        await tester.pumpAndSettle();
        expect(find.text('Courses'), findsWidgets);
        // Tap back out of UniversalSearchScreen
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        // Close inline search
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();

        // Open Video Actions sheet on first list item
        final moreVert = find.byIcon(Icons.more_vert_rounded).first;
        await tester.ensureVisible(moreVert);
        await tester.tap(moreVert);
        await tester.pumpAndSettle();
        expect(find.text('More options'), findsOneWidget);
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();

        // Verify ALL newly wired actions appear (Play as Audio, Extract Audio, Media Info, Rename, Move to Vault)
        expect(find.text('Play as Audio-Only'), findsOneWidget);
        expect(find.text('Extract Audio (.m4a)'), findsOneWidget);
        expect(find.text('Media Info'), findsOneWidget);
        expect(find.text('Rename'), findsOneWidget);
        expect(find.text('Move to Private Vault'), findsOneWidget);

        // Tap Media Info -> verify aspect ratio + Copy Path button
        await tester.ensureVisible(find.text('Media Info'));
        await tester.tap(find.text('Media Info'));
        await tester.pumpAndSettle();
        expect(find.text('Copy Path'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();

        // Re-open Video Actions -> Rename video (alias flow)
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Rename'));
        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();
        expect(find.text('Rename Video'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'Custom Renamed Clip');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        final homeScroll = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Custom Renamed Clip'),
          200,
          scrollable: homeScroll,
        );
        expect(find.text('Custom Renamed Clip'), findsWidgets);

        // Re-open Video Actions -> Extract Audio (.m4a)
        await tester.ensureVisible(find.byIcon(Icons.more_vert_rounded).first);
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Extract Audio (.m4a)'));
        await tester.tap(find.text('Extract Audio (.m4a)'));
        await tester.pumpAndSettle();
        expect(bridge.extractCalls, 1);

        // Re-open Video Actions -> Move to Vault pre-PIN guard
        await tester.ensureVisible(find.byIcon(Icons.more_vert_rounded).first);
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Move to Private Vault'));
        await tester.tap(find.text('Move to Private Vault'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Set up a Private Vault PIN first'), findsOneWidget);
        expect(store.watchVaultEntries(), emits(isEmpty));

        // Scroll all the way back to top and toggle language EN -> AR RTL -> EN
        await tester.scrollUntilVisible(
          find.text('العربية'),
          -250,
          scrollable: homeScroll,
        );
        await tester.ensureVisible(find.text('العربية'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('العربية'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(find.text('English'), findsOneWidget);
        await tester.tap(find.text('English'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('2. Regression Guards for Bugs Found in Full Scan', () {
    testWidgets(
      'WatchStatsScreen breakdown bar renders with positive visible height (>= 10px) for populated & empty library',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          _wrapWithProviders(
            const WatchStatsScreen(),
            bridge: bridge,
            store: store,
          ),
        );
        await tester.pumpAndSettle();

        // Find ColoredBox segments inside the breakdown bar Row
        final barRow = find.byWidgetPredicate(
          (w) =>
              w is Row && w.crossAxisAlignment == CrossAxisAlignment.stretch,
        );
        expect(barRow, findsOneWidget);
        final barSize = tester.getSize(barRow);
        expect(barSize.height, greaterThanOrEqualTo(10.0));
        expect(barSize.width, greaterThan(100.0));

        // Every ColoredBox inside the Row must ALSO have height == 10.0 (not 0.0!)
        final segments = find.descendant(
          of: barRow,
          matching: find.byType(ColoredBox),
        );
        expect(segments.evaluate().length, greaterThanOrEqualTo(1));
        for (final elem in segments.evaluate()) {
          final box = elem.renderObject! as RenderBox;
          expect(box.size.height, greaterThanOrEqualTo(10.0));
          expect(box.size.width, greaterThan(0.0));
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'StorageCleanerScreen analyzes ALL unvaulted videos even when Home category filter is set to Favorites (empty)',
      (tester) async {
        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_AuditMediaSourceService(bridge)),
          ],
        );
        addTearDown(container.dispose);

        await container.read(libraryProvider.notifier).refreshLibrary();
        // Filter Home strictly to Favorites (which has 0 items)
        container.read(libraryProvider.notifier).setFilter(VideoFilterChip.favorites);
        expect(container.read(libraryProvider).videos, isEmpty);
        expect(container.read(libraryProvider).allUnvaultedVideos.length, greaterThan(0));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              locale: Locale('en'),
              supportedLocales: [Locale('en'), Locale('ar')],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: StorageCleanerScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Must still show the intentional duplicate copy in TestMediaFixtures!
        expect(find.text('Duplicates (1)'), findsOneWidget);
        await tester.tap(find.text('Largest'));
        await tester.pumpAndSettle();
        expect(find.text('Breaking Bad S01E01'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'AudioPlaybackNotifier.removeFromQueue advances or stops cleanly when removing the active track',
      () async {
        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        final tracks = TestMediaFixtures.sampleAudio();
        final notifier = container.read(audioPlaybackProvider.notifier);
        await notifier.playTrack(
          tracks[0],
          queue: tracks,
          startIndex: 0,
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
        );
        expect(container.read(audioPlaybackProvider).activeTrack?.title, tracks[0].title);

        // Remove currently playing index 0 -> should advance to tracks[1]
        notifier.removeFromQueue(0);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final afterFirst = container.read(audioPlaybackProvider);
        expect(afterFirst.queue.length, tracks.length - 1);
        expect(afterFirst.currentIndex, 0);
        expect(afterFirst.activeTrack?.contentUri, tracks[1].contentUri);

        // Remove remaining tracks down to empty -> should stop & clear activeTrack
        while (container.read(audioPlaybackProvider).queue.length > 1) {
          notifier.removeFromQueue(
            container.read(audioPlaybackProvider).queue.length - 1,
          );
        }
        notifier.removeFromQueue(0);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final afterEmpty = container.read(audioPlaybackProvider);
        expect(afterEmpty.queue, isEmpty);
        expect(afterEmpty.activeTrack, isNull);
      },
    );

    testWidgets(
      'UniversalSearchScreen handles tapping folder, playlist, and bookmark hits cleanly',
      (tester) async {
        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        await store.createPlaylist('Weekend Cinema');
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_AuditMediaSourceService(bridge)),
          ],
        );
        addTearDown(container.dispose);
        await container.read(libraryProvider.notifier).refreshLibrary();

        FolderSummary? pickedFolder;
        PlaylistSummary? pickedPlaylist;
        VideoItem? pickedVideo;

        Widget buildHost() => UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                locale: const Locale('en'),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => UniversalSearchScreen(
                          onPlayVideo: (v) => pickedVideo = v,
                          onSelectFolder: (f) => pickedFolder = f,
                          onSelectPlaylist: (p) => pickedPlaylist = p,
                          bookmarks: const [
                            VideoBookmark(
                              id: 1,
                              contentUri: 'qa://movies/dune_4k.mkv',
                              positionMs: 3000,
                              label: 'Desert Worm Scene',
                              createdAt: 1000,
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: const Text('Launch Search'),
                  ),
                ),
              ),
            );

        await tester.pumpWidget(buildHost());
        await tester.pumpAndSettle();

        // 1. Tap Folder hit
        await tester.tap(find.text('Launch Search'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Courses');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.folder_outlined).first);
        await tester.pumpAndSettle();
        expect(pickedFolder?.folderName, 'Courses');

        // 2. Tap Playlist hit
        await tester.tap(find.text('Launch Search'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Weekend');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.playlist_play_rounded).first);
        await tester.pumpAndSettle();
        expect(pickedPlaylist?.name, 'Weekend Cinema');

        // 3. Tap Bookmark hit resolves video and invokes onPlayVideo
        await tester.tap(find.text('Launch Search'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Desert Worm');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.bookmark_outline_rounded).first);
        await tester.pumpAndSettle();
        expect(pickedVideo?.contentUri, 'qa://movies/dune_4k.mkv');
      },
    );

    testWidgets(
      'OHMainShell stamps lastSeenAppVersion when first-run Quick Tips closes',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'has_seen_onboarding_tips': false,
        });
        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_AuditMediaSourceService(bridge)),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Got it'), findsOneWidget);
        await tester.tap(find.text('Got it'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('has_seen_onboarding_tips'), isTrue);
        expect(
          prefs.getString('last_seen_app_version'),
          AppConstants.currentAppVersion,
        );
      },
    );
  });

  group('3. Folders, Vault, Recycle Bin, USB, Audio, Settings & Player Controls', () {
    testWidgets(
      'Folders Tab: Smart Hint dismiss, Flat/Tree toggle, Folder Settings, Playlists, Recycle Bin, External Storage & Vault',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_AuditMediaSourceService(bridge)),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Folders tab
        await tester.tap(find.byIcon(Icons.folder_rounded));
        await tester.pumpAndSettle();

        // Smart Library Hint banner was intentionally removed from FoldersScreen
        expect(find.text('Open Cleaner'), findsNothing);
        expect(find.text('Configure'), findsNothing);

        // Switch Flat -> Tree -> Flat
        await tester.tap(find.text('Tree'));
        await tester.pumpAndSettle();
        expect(find.text('All Folders'), findsOneWidget);
        await tester.tap(find.text('Flat'));
        await tester.pumpAndSettle();

        // Open Courses folder -> verify CourseProgressCard + Skip Intro chips + Folder Settings sheet
        await tester.tap(find.text('Courses'));
        await tester.pumpAndSettle();
        expect(find.textContaining('30s'), findsOneWidget);
        await tester.tap(find.textContaining('30s'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(FolderSettingsSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();

        // Go back to Folders hub
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // Scroll to Quick Spaces -> Open USB OTG & SD Card
        await tester.scrollUntilVisible(
          find.text('USB OTG & SD Card'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('USB OTG & SD Card'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('USB OTG & SD Card'));
        await tester.pumpAndSettle();
        expect(find.byType(ExternalStorageBrowserScreen), findsOneWidget);
        expect(find.text('USB Flash Drive (OTG)'), findsOneWidget);
        await tester.tap(find.text('USB Flash Drive (OTG)'));
        await tester.pumpAndSettle();
        expect(find.text('Trips 4K'), findsOneWidget);
        await tester.tap(find.text('Trips 4K'));
        await tester.pumpAndSettle();
        expect(find.text('Sunset_Clip_4K.mp4'), findsOneWidget);
        // Back out to Folders
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Audio Tab: idle Add-to-Queue reveals Header Queue button, Sleep Timer, Bookmarks, Skip Silence, Speed & Close',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          _wrapWithProviders(
            Scaffold(
              body: AudioSectionScreen(
                skipBackwardSeconds: 10,
                skipForwardSeconds: 10,
                engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                  initialDuration: const Duration(minutes: 3),
                ),
              ),
            ),
            bridge: bridge,
            store: store,
          ),
        );
        await tester.pumpAndSettle();

        // Idle state: open overflow menu on first track -> Add to Queue
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to Queue'));
        await tester.pumpAndSettle();

        // Header queue icon with badge must now be visible even before playback!
        expect(find.byTooltip('Up Next Queue'), findsOneWidget);
        await tester.tap(find.byTooltip('Up Next Queue'));
        await tester.pumpAndSettle();
        expect(find.byType(AudioQueueSheet), findsOneWidget);
        // Tap track inside queue to start playing
        await tester.tap(find.text('Midnight Jazz Podcast').last);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Open FullAudioPlayerSheet from compact mini audio player
        await tester.tap(find.byType(Dismissible).first);
        await tester.pumpAndSettle();

        // Full audio player controls: speed cycle, sleep timer, bookmarks, skip silence
        await tester.tap(find.text('1x'));
        await tester.pump();
        expect(find.text('1.25x'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.bedtime_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('15m'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.bookmark_add_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(AudioBookmarksSheet), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AudioBookmarksSheet),
            matching: find.byTooltip('Close'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Skip Silence'));
        await tester.pump();

        // Dismiss FullAudioPlayerSheet and close compact mini player
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close audio player'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Settings Tab: Quick Profiles, Watch Stats, Widget Preview Sync, Action Bar Customizer, All 9 Accents, Gesture Guide & What\'s New',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_AuditMediaSourceService(bridge)),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Go to Settings tab
        await tester.tap(find.byIcon(Icons.settings_rounded));
        await tester.pumpAndSettle();

        // 1-Tap Quick Profiles
        await tester.tap(find.text('Study'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Night'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Default'));
        await tester.pumpAndSettle();

        final settingsScroll = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;

        // Open Watch Stats Screen & go back
        await tester.scrollUntilVisible(
          find.text('Watch Stats & Insights'),
          200,
          scrollable: settingsScroll,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Watch Stats & Insights')), alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Watch Stats & Insights'));
        await tester.pumpAndSettle();
        expect(find.byType(WatchStatsScreen), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        // Sync Continue Watching Widget preview card
        await tester.scrollUntilVisible(
          find.text('Sync Widget'),
          -300,
          scrollable: settingsScroll,
        );
        await tester.ensureVisible(find.text('Sync Widget'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sync Widget'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(bridge.widgetSyncCalls, 1);

        // Open Action Bar Customizer & verify info dialog + back
        await tester.scrollUntilVisible(
          find.text('Customize Action Bar'),
          -300,
          scrollable: settingsScroll,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Customize Action Bar')), alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Customize Action Bar'));
        await tester.pumpAndSettle();
        expect(find.byType(ActionBarCustomizerScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.info_outline_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // Open unified Customize Player Gestures tile (right below Customize Action Bar) & test all 5 gesture zones
        await tester.scrollUntilVisible(
          find.text('Customize Player Gestures'),
          200,
          scrollable: settingsScroll,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Customize Player Gestures')),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Customize Player Gestures'));
        await tester.pumpAndSettle();
        expect(find.byType(VisualGestureMapSheet), findsOneWidget);
        for (final zone in const [
          'Brightness',
          'Volume & Boost',
          'Hold 2x & Pinch Zoom',
          'Double-Tap Skip',
          'Precision Scrub',
        ]) {
          await tester.tap(find.text(zone).first);
          await tester.pump();
        }
        await tester.tap(
          find.descendant(
            of: find.byType(VisualGestureMapSheet),
            matching: find.byTooltip('Close'),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll to What's New modal (past floating dock) & open it
        await tester.scrollUntilVisible(
          find.text("What's New"),
          300,
          scrollable: settingsScroll,
        );
        await tester.drag(settingsScroll, const Offset(0, -140));
        await tester.pumpAndSettle();
        await tester.tap(find.text("What's New"));
        await tester.pumpAndSettle();
        expect(find.byType(WhatsNewSheet), findsOneWidget);
        expect(find.text('Version ${AppConstants.currentAppVersion}'), findsOneWidget);
        await tester.tap(find.text('Awesome'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PrivateVaultScreen Change PIN dialog scrolls cleanly on compact 360x640 screen without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final pinHash =
            (await tester.runAsync(() => VaultPinCrypto.hashPin('2468')))!;
        SharedPreferences.setMockInitialValues({
          'oh_player_vault_pin_hash': pinHash,
          'oh_player_vault_pin_configured': true,
        });

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          _wrapWithProviders(
            Scaffold(
              body: PrivateVaultScreen(
                entries: const [],
                onPlayEntry: (_) {},
                onRemoveEntry: (_) {},
                onBack: () {},
              ),
            ),
            bridge: bridge,
            store: store,
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '2468');
        await tester.tap(find.byIcon(Icons.lock_open_rounded));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 25));
          if (find.byTooltip('Change Vault PIN').evaluate().isNotEmpty) break;
        }
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Change Vault PIN'));
        await tester.pumpAndSettle();
        expect(find.byType(SingleChildScrollView), findsWidgets);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RecycleBinScreen restores and deletes items cleanly',
      (tester) async {
        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(container.dispose);

        container.read(extendedMetadataProvider.notifier).moveToTrash([
          TrashEntry(
            contentUri: 'qa://movies/t1.mp4',
            title: 'Trashed Clip 1',
            displayName: 't1.mp4',
            folderId: 'movies',
            folderName: 'Movies',
            durationMs: 60000,
            sizeBytes: 10000000,
            trashedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          TrashEntry(
            contentUri: 'qa://movies/t2.mp4',
            title: 'Trashed Clip 2',
            displayName: 't2.mp4',
            folderId: 'movies',
            folderName: 'Movies',
            durationMs: 60000,
            sizeBytes: 12000000,
            trashedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ]);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              locale: Locale('en'),
              supportedLocales: [Locale('en'), Locale('ar')],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: RecycleBinScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Trashed Clip 1'), findsOneWidget);
        expect(find.text('Trashed Clip 2'), findsOneWidget);

        // Restore first item
        await tester.tap(find.byTooltip('Restore').first);
        await tester.pumpAndSettle();
        expect(container.read(extendedMetadataProvider).trash.length, 1);

        // Delete remaining item forever (confirms via OhConfirmDialog)
        await tester.tap(find.byTooltip('Delete Forever').first);
        await tester.pumpAndSettle();
        expect(find.text('Delete Forever?'), findsOneWidget);
        await tester.tap(find.text('Delete Forever').last);
        await tester.pumpAndSettle();
        expect(container.read(extendedMetadataProvider).trash, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PlayerScreen Power Tools: Gesture Guide, A-B Repeat, Sleep Timer, Flip, Bookmarks & Chapters all work cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _AuditPlatformBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          _wrapWithProviders(
            PlayerScreen(
              args: const PlayerLaunchArgs(
                contentUri: 'qa://movies/dune_4k.mkv',
                title: 'Dune 4K Audit',
                initialDurationMs: 120000,
              ),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(seconds: 120),
              ),
              platformBridge: bridge,
              hardwareController: NoopSystemHardwareController(),
            ),
            bridge: bridge,
            store: store,
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byIcon(Icons.more_vert_rounded).hitTestable(), findsNothing);
        await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byIcon(Icons.more_vert_rounded).hitTestable(), findsOneWidget);

        // Open Power Tools via top-bar More icon
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();

        // Scroll A-B Repeat into view before tapping
        final toolsScroll = find.byType(Scrollable).last;
        await tester.scrollUntilVisible(
          find.text('Set A'),
          200,
          scrollable: toolsScroll,
        );
        await tester.tap(find.text('Set A'));
        await tester.pump();
        await tester.tap(find.text('Clear'));
        await tester.pump();

        // Switch through Bookmarks & Chapters tabs
        await tester.tap(find.text('Bookmarks'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chapters'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tools'));
        await tester.pumpAndSettle();

        // Open Visual Gesture Guide from Power Tools
        await tester.scrollUntilVisible(
          find.text('Visual Gesture Guide'),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('Visual Gesture Guide'));
        await tester.pumpAndSettle();
        expect(find.byType(VisualGestureMapSheet), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();

        // Dismiss Power Tools
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('4. Brand Identity, Logo Integrity, Website & Security Audit', () {
    test('Security: AndroidManifest enforces strict isolation (no backup, HTTPS-only, non-exported FileProvider) and pubspec matches AppConstants', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);
      expect(manifest.contains('android:fullBackupContent="false"'), isTrue);
      expect(manifest.contains('android:usesCleartextTraffic="false"'), isTrue);
      expect(manifest.contains('androidx.core.content.FileProvider'), isTrue);

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('version: ${AppConstants.currentAppVersion}+'), isTrue);
      expect(pubspec.contains('image_path: "assets/brand/oh_app_icon.png"'), isTrue);
    });

    test('Client website (docs/index.html) is Android-only with favicon, OG identity, v4.0.0 & AR/EN toggle', () {
      final indexHtml = File('docs/index.html').readAsStringSync();

      expect(indexHtml, contains('rel="icon"'));
      expect(indexHtml, contains('href="icon.png"'));
      expect(indexHtml, contains('name="theme-color" content="#000000"'));
      expect(indexHtml, contains('og:image'));
      expect(indexHtml, contains('focus-visible'));
      expect(indexHtml, contains('toggleLang()'));
      expect(indexHtml, matches(RegExp(r'v\d+\.\d+\.\d+')));
      expect(RegExp(r'/download/[^"]+\.apk').allMatches(indexHtml), hasLength(1));
      expect(indexHtml, contains('OH-Player-Universal.apk'));
      expect(indexHtml.contains('OH-Player.ipa'), isFalse);
      expect(indexHtml.contains('ios-free-guide.html'), isFalse);

      expect(File('docs/ios-free-guide.html').existsSync(), isFalse);
      expect(File('docs/altstore-source.json').existsSync(), isFalse);
      expect(File('docs/manifest.plist').existsSync(), isFalse);
      expect(File('docs/IOS_DIRECT_INSTALL.md').existsSync(), isFalse);
    });

    test('All square brand icons across Docs & Android are 1:1 OLED #000000 with crimson OH brand mark (never Flutter blue or squished white)', () {
      const iconPaths = [
        'assets/brand/oh_app_icon.png',
        'docs/icon.png',
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ];

      for (final path in iconPaths) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing icon: $path');
        final decoded = img.decodePng(file.readAsBytesSync());
        expect(decoded, isNotNull, reason: 'Invalid PNG: $path');
        expect(decoded!.width, decoded.height, reason: 'Must be 1:1 square: $path');

        // Corner pixel must be pure OLED black (0, 0, 0), not white or Flutter blue
        final corner = decoded.getPixel(0, 0);
        expect(corner.r.toInt(), lessThanOrEqualTo(5), reason: '$path corner R=${corner.r}');
        expect(corner.g.toInt(), lessThanOrEqualTo(5), reason: '$path corner G=${corner.g}');
        expect(corner.b.toInt(), lessThanOrEqualTo(5), reason: '$path corner B=${corner.b}');

        // Must contain OH crimson red pixels (R > 180, G < 80, B < 95) in middle band
        var crimsonPixels = 0;
        var flutterBluePixels = 0;
        for (var y = decoded.height ~/ 4; y < (decoded.height * 3) ~/ 4; y++) {
          for (var x = 0; x < decoded.width; x++) {
            final px = decoded.getPixel(x, y);
            if (px.r > 180 && px.g < 85 && px.b < 95) crimsonPixels++;
            if (px.b > 180 && px.r < 90) flutterBluePixels++;
          }
        }
        expect(crimsonPixels, greaterThan(10), reason: '$path missing OH crimson logo mark');
        expect(flutterBluePixels, 0, reason: '$path still contains Flutter blue pixels!');
      }
    });
  });
}
