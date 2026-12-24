import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/smart_library_hints.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/stats/watch_stats_analyzer.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/smart_library_hint_banner.dart';
import 'package:oh_player/ui/components/visual_gesture_map_sheet.dart';
import 'package:oh_player/ui/components/whats_new_sheet.dart';
import 'package:oh_player/ui/folders/external_storage_browser_screen.dart';
import 'package:oh_player/ui/library/media_info_sheet.dart';
import 'package:oh_player/ui/stats/watch_stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCat9Bridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<Map<String, dynamic>>> getExternalStorageVolumes() async => const [
        {
          'name': 'Samsung USB',
          'path': '/storage/USB1',
          'isRemovable': true,
          'isPrimary': false,
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> browseDirectory(String path) async => const [
        {
          'name': 'Trip.mkv',
          'path': '/storage/USB1/Trip.mkv',
          'contentUri': 'file:///storage/USB1/Trip.mkv',
          'isDirectory': false,
          'sizeBytes': 123456789,
          'modifiedAtSec': 1700000000,
        },
      ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Category 9: System & Hardware Integration', () {
    test('AndroidManifest.xml enforces strict device isolation & HTTPS-only updates and includes Cat 9 entries', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);
      expect(manifest.contains('android:fullBackupContent="false"'), isTrue);
      expect(manifest.contains('android:usesCleartextTraffic="false"'), isTrue);
      expect(manifest.contains('android.intent.action.SEND_MULTIPLE'), isTrue);
      expect(manifest.contains('ContinueWatchingWidgetProvider'), isTrue);
      expect(manifest.contains('android.app.shortcuts'), isTrue);

      expect(File('android/app/src/main/res/xml/shortcuts.xml').existsSync(), isTrue);
      expect(File('android/app/src/main/res/values/strings.xml').existsSync(), isTrue);
      expect(File('android/app/src/main/res/values-ar/strings.xml').existsSync(), isTrue);

      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist.contains('UIApplicationShortcutItems'), isTrue);
    });

    testWidgets(
      'ExternalStorageBrowserScreen lists USB volume and browses entries (AR RTL)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              platformBridgeProvider.overrideWithValue(_FakeCat9Bridge()),
            ],
            child: const MaterialApp(
              locale: Locale('ar'),
              supportedLocales: [Locale('en'), Locale('ar')],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: ExternalStorageBrowserScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Samsung USB'), findsOneWidget);
        await tester.tap(find.text('Samsung USB'));
        await tester.pumpAndSettle();
        expect(find.text('Trip.mkv'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Category 10: Onboarding, Discoverability & Delight', () {
    test('WatchStatsAnalyzer computes totals, time saved, and top folders', () {
      const v1 = VideoItem(
        id: 1,
        contentUri: 'file:///a.mp4',
        displayName: 'a.mp4',
        title: 'Lecture 1',
        folderId: 'courses',
        folderName: 'Flutter Course',
        durationMs: 3600000,
        sizeBytes: 200000000,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1000,
        lastPositionMs: 3600000,
        savedSpeed: 2.0,
        isCompleted: true,
      );
      final stats = WatchStatsAnalyzer.analyze(
        [v1],
        actualWatchedSec: 120,
        folderActualWatchedSec: const {'courses': 120},
        extraTimeSavedSec: 60,
      );
      expect(stats.totalWatchedMs, 120000);
      expect(stats.completedCount, 1);
      expect(stats.timeSavedSec, 60);
      expect(stats.topFolders.first.folderName, 'Flutter Course');
      expect(stats.topFolders.first.watchedMs, 120000);
    });

    test('MediaInfoSheet computes aspect ratio and bitrate cleanly', () {
      expect(MediaInfoSheet.computeAspectRatioLabel(1920, 1080), '16:9');
      expect(MediaInfoSheet.computeBitrateLabel(1000000, 1000), '8.0 Mbps');
    });

    test('SmartLibraryHintsEngine picks watched hint and respects dismissal', () {
      const v = VideoItem(
        id: 1,
        contentUri: 'file:///done.mp4',
        displayName: 'done.mp4',
        title: 'Done Movie',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 5400000,
        sizeBytes: 900000000,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1000,
        isCompleted: true,
      );
      final hint = SmartLibraryHintsEngine.pickTopHint(
        videos: [v],
        folders: const [],
        extMeta: const ExtendedMetadataState(),
      );
      expect(hint?.type, SmartLibraryHintType.watchedCleanup);

      final dismissed = SmartLibraryHintsEngine.pickTopHint(
        videos: [v],
        folders: const [],
        extMeta: const ExtendedMetadataState(),
        dismissedIds: {hint!.id},
      );
      expect(dismissed, isNull);
    });

    testWidgets(
      'WatchStatsScreen, VisualGestureMapSheet, MediaInfoSheet, SmartLibraryHintBanner & WhatsNewSheet render cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Widget wrap(Widget child, {Locale locale = const Locale('en')}) =>
            ProviderScope(
              overrides: [
                dataStoreProvider.overrideWithValue(InMemoryOHStore()),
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

        // 10.1 WatchStatsScreen
        await tester.pumpWidget(wrap(const WatchStatsScreen()));
        await tester.pump();
        expect(find.text('Actual Watch Time'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 10.2 VisualGestureMapSheet
        await tester.pumpWidget(wrap(const VisualGestureMapSheet(), locale: const Locale('ar')));
        await tester.pump();
        expect(find.text('دليل الإيماءات التفاعلي'), findsOneWidget);
        await tester.tap(find.text('السطوع').first);
        await tester.pump();
        expect(find.textContaining('الجانب الأيسر'), findsWidgets);
        expect(tester.takeException(), isNull);

        // 10.3 MediaInfoSheet
        const sample = VideoItem(
          id: 1,
          contentUri: 'file:///demo.mp4',
          displayName: 'demo.mp4',
          title: 'Demo',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 60000,
          sizeBytes: 15000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1000,
        );
        await tester.pumpWidget(wrap(const MediaInfoSheet(video: sample)));
        await tester.pump();
        expect(find.text('Media Info'), findsOneWidget);
        expect(find.textContaining('16:9'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 10.4 SmartLibraryHintBanner
        var dismissed = false;
        await tester.pumpWidget(
          wrap(
            SmartLibraryHintBanner(
              hint: const SmartLibraryHint(
                id: 'hint_watched',
                type: SmartLibraryHintType.watchedCleanup,
                count: 3,
                reclaimableBytes: 500000000,
              ),
              onAction: () {},
              onDismiss: () => dismissed = true,
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.close_rounded));
        expect(dismissed, isTrue);

        // 10.5 WhatsNewSheet
        await tester.pumpWidget(wrap(const WhatsNewSheet(), locale: const Locale('ar')));
        await tester.pump();
        expect(find.text('الإصدار 2.5.2'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
