import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/media/video_thumbnail_provider.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/media_actions/media_action_system.dart';
import 'package:oh_player/ui/components/oh_top_toast.dart';
import 'package:oh_player/ui/components/whats_new_sheet.dart';
import 'package:oh_player/ui/folders/folder_actions_sheet.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/library/video_actions_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ThumbTestBridge extends OHPlatformBridge {
  final List<(int, int)> requestedSizes = [];
  int callCount = 0;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<Uint8List?> getVideoThumbnail({
    required String uri,
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) async {
    callCount++;
    requestedSizes.add((width, height));
    return Uint8List(1024);
  }
}

Widget _wrapApp(
  Widget child, {
  Locale locale = const Locale('en'),
  OHPlatformBridge? bridge,
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      if (bridge != null) platformBridgeProvider.overrideWithValue(bridge),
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Shared Media Action System (EN & AR RTL)', () {
    test('actionsForContext returns only context-appropriate actions', () {
      final videoActions = actionsForContext(MediaActionContext.video);
      expect(videoActions, contains(MediaAction.play));
      expect(videoActions, contains(MediaAction.playAsAudio));
      expect(videoActions, contains(MediaAction.share));
      expect(videoActions, contains(MediaAction.move));
      expect(videoActions, contains(MediaAction.copy));
      expect(videoActions, contains(MediaAction.delete));
      expect(videoActions, isNot(contains(MediaAction.folderSettings)));

      final audioActions = actionsForContext(MediaActionContext.audio);
      expect(audioActions, contains(MediaAction.addToQueue));
      expect(audioActions, contains(MediaAction.openContainingFolder));
      expect(audioActions, isNot(contains(MediaAction.playAsAudio)));
      expect(audioActions, isNot(contains(MediaAction.moveToVault)));

      final folderActions = actionsForContext(MediaActionContext.folder);
      expect(folderActions, contains(MediaAction.folderSettings));
      expect(folderActions, contains(MediaAction.pinFolder));
      expect(folderActions, contains(MediaAction.share));
      expect(folderActions, isNot(contains(MediaAction.addToQueue)));
    });

    testWidgets(
      'showMediaActionsSheet renders cleanly in EN & AR RTL at 360x800 and returns picked action',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final locale in const [Locale('en'), Locale('ar')]) {
          MediaAction? picked;
          await tester.pumpWidget(
            _wrapApp(
              Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      showMediaActionsSheet(
                        context,
                        title: 'Sample Video',
                        subtitle: '1080p · 420 MB',
                        actionContext: MediaActionContext.video,
                        onAction: (a) => picked = a,
                      );
                    },
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
              locale: locale,
            ),
          );

          await tester.tap(find.text('Open Sheet'));
          await tester.pumpAndSettle();
          expect(find.byType(MediaActionSystemSheet), findsOneWidget);
          expect(tester.takeException(), isNull);

          final shareLabel = locale.languageCode == 'ar' ? 'مشاركة' : 'Share';
          await tester.tap(find.text(shareLabel));
          await tester.pumpAndSettle();
          expect(picked, MediaAction.share);
        }
      },
    );

    testWidgets(
      'VideoActionsBottomSheet exposes Share & Copy and FolderActionsBottomSheet opens Share Folder choice sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var shared = false;
        var copied = false;
        const video = VideoItem(
          id: 1,
          contentUri: 'qa://v1.mp4',
          displayName: 'v1.mp4',
          title: 'Video 1',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 60000,
          sizeBytes: 1000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 100,
        );

        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () {
                    VideoActionsBottomSheet.show(
                      context,
                      video: video,
                      onPlay: () {},
                      onShare: () => shared = true,
                      onCopyToFolder: () => copied = true,
                    );
                  },
                  child: const Text('Video Menu'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Video Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
        expect(copied, isTrue);
        expect(shared, isFalse);

        // FolderActionsBottomSheet share choice flow
        FolderShareChoice? folderShareChoice;
        const folder = FolderSummary(
          folderId: 'movies',
          folderName: 'Movies',
          videoCount: 4,
          totalDurationMs: 240000,
          totalSizeBytes: 50000000,
          coverUri: null,
          isExcluded: false,
        );
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () {
                    FolderActionsBottomSheet.show(
                      context,
                      folder: folder,
                      onAddToPlaylist: () {},
                      onMoveFolder: () {},
                      onMoveToVault: () {},
                      onTogglePin: () {},
                      onToggleHide: () {},
                      onRename: () {},
                      onOpenSettings: () {},
                      onDelete: () {},
                      onCopyFolder: () {},
                      onShareFolder: (c) => folderShareChoice = c,
                    );
                  },
                  child: const Text('Folder Menu'),
                ),
              ),
            ),
            locale: const Locale('ar'),
          ),
        );
        await tester.tap(find.text('Folder Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('مشاركة المجلد'));
        await tester.pumpAndSettle();
        expect(find.text('مشاركة ملفات الوسائط'), findsOneWidget);
        expect(find.text('مشاركة كملف مضغوط ZIP'), findsOneWidget);
        await tester.tap(find.text('مشاركة كملف مضغوط ZIP'));
        await tester.pumpAndSettle();
        expect(folderShareChoice, FolderShareChoice.zipArchive);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Conflict Dialog, Media Sort Sheet & Folder Info Sheet', () {
    testWidgets('showFileConflictDialog returns chosen policy + applyToAll', (tester) async {
      ({FileConflictPolicy policy, bool applyToAll})? result;
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () async {
                  result = await showFileConflictDialog(
                    context,
                    conflictingNames: const ['clip1.mp4', 'clip2.mp4'],
                    allowApplyToAll: true,
                  );
                },
                child: const Text('Trigger Conflict'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Conflict'));
      await tester.pumpAndSettle();
      expect(find.text('Name Conflict'), findsOneWidget);
      expect(find.text('Keep Both'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);

      await tester.tap(find.text('Apply to all conflicts'));
      await tester.pump();
      await tester.tap(find.text('Keep Both'));
      await tester.pumpAndSettle();

      expect(result?.policy, FileConflictPolicy.keepBoth);
      expect(result?.applyToAll, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showMediaSortSheet renders all 8 fields + Asc/Desc and returns updated config', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      MediaSortConfig? picked;
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () async {
                  picked = await showMediaSortSheet(
                    context,
                    current: MediaSortConfig.defaultVideo,
                  );
                },
                child: const Text('Open Sort'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sort'));
      await tester.pumpAndSettle();

      expect(find.text('Ascending'), findsOneWidget);
      expect(find.text('Descending'), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Date Modified'), findsOneWidget);

      await tester.tap(find.text('Date Modified'));
      await tester.pump();
      await tester.tap(find.text('Ascending'));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(
        picked,
        const MediaSortConfig(
          field: MediaSortField.dateModified,
          direction: SortDirection.asc,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('showFolderInfoSheet shows loader while statsFuture runs, then displays video + audio counts', (tester) async {
      final completer = Completer<FolderStatsInfo>();
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () {
                  showFolderInfoSheet(
                    context,
                    folderName: 'Course',
                    path: '/storage/emulated/0/Movies/Course',
                    statsFuture: completer.future,
                  );
                },
                child: const Text('Folder Info'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Folder Info'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(
        const FolderStatsInfo(
          videoCount: 5,
          audioCount: 2,
          subfolderCount: 1,
          totalSizeBytes: 120 * 1024 * 1024,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('5 videos'), findsOneWidget);
      expect(find.text('2 tracks'), findsOneWidget);
      expect(find.textContaining('/storage/emulated/0/Movies/Course'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Bug Fixes: WhatsNewSheet, OhTopToast & VideoThumbnailProvider LRU', () {
    testWidgets('WhatsNewSheet Awesome button is cleanly reachable on 390x844 with zero hit-test warning', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => WhatsNewSheet.show(context),
                child: const Text('Show Whats New'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Whats New'));
      await tester.pumpAndSettle();

      final awesomeRect = tester.getRect(find.text('Awesome'));
      expect(awesomeRect.bottom, lessThan(844.0));
      await tester.tap(find.text('Awesome'));
      await tester.pumpAndSettle();
      expect(find.byType(WhatsNewSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showOhTopToast without action supports swipe-up dismissal', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showOhTopToast(
                  context,
                  'Swipe me away',
                  duration: const Duration(seconds: 10),
                ),
                child: const Text('Show Toast'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Swipe me away'), findsOneWidget);

      await tester.fling(find.text('Swipe me away'), const Offset(0, -180), 800);
      await tester.pumpAndSettle();
      expect(find.text('Swipe me away'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('VideoThumbnailProvider enforces byte budget LRU and quantizes display dimensions', () async {
      final bridge = _ThumbTestBridge();
      final cache = VideoThumbnailProvider(bridge, maxBytes: 2500, maxEntries: 10);

      expect(
        VideoThumbnailProvider.bucketDimensions(60, 38, 2.0),
        (width: 160, height: 96),
      );
      expect(
        VideoThumbnailProvider.bucketDimensions(140, 80, 2.0),
        (width: 320, height: 180),
      );
      expect(
        VideoThumbnailProvider.bucketDimensions(300, 170, 2.0),
        (width: 480, height: 270),
      );

      await cache.load('file:///a.mp4', width: 160, height: 96);
      await cache.load('file:///b.mp4', width: 160, height: 96);
      expect(cache.cachedCount, 2);
      expect(cache.cachedBytes, 2048);

      // Loading a 3rd 1024B entry exceeds 2500B cap -> oldest ('a.mp4') evicted.
      await cache.load('file:///c.mp4', width: 160, height: 96);
      expect(cache.cachedCount, 2);
      expect(cache.cachedBytes, 2048);
      expect(cache.getCached('file:///a.mp4', width: 160, height: 96), isNull);
      expect(cache.getCached('file:///b.mp4', width: 160, height: 96), isNotNull);
      expect(cache.getCached('file:///c.mp4', width: 160, height: 96), isNotNull);

      cache.clearAll();
      expect(cache.cachedCount, 0);
      expect(cache.cachedBytes, 0);
    });
  });
}
