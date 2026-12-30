import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/stats/audio_stats_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/stats/audio_stats_tab.dart';
import 'package:oh_player/ui/stats/watch_stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStatsBridge extends OHPlatformBridge {
  _FakeStatsBridge({this.shareSuccess = true});

  final bool shareSuccess;
  int shareCalls = 0;
  List<Map<String, String>> lastSharedItems = const [];

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, String>> items,
    String chooserTitle = 'Share',
  }) async {
    shareCalls++;
    lastSharedItems = items;
    return NativeShareResult(
      success: shareSuccess,
      sharedCount: shareSuccess ? items.length : 0,
      errorMessage: shareSuccess ? null : 'Share failed',
    );
  }
}

Widget _wrapScreen(
  Widget child, {
  OHPlatformBridge? bridge,
  ThemeData? theme,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      if (bridge != null) platformBridgeProvider.overrideWithValue(bridge),
    ],
    child: MaterialApp(
      locale: locale,
      theme: theme ?? OHTheme.amoled(AccentPreset.galaxyBlue),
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

AudioListeningStatsState _buildSampleStats(DateTime now) {
  final todayKey = formatDateKey(now);
  final tenDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 10)));
  final sixtyDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 60)));
  final oldKey = formatDateKey(now.subtract(const Duration(days: 390)));

  return AudioListeningStatsState(
    totalListeningSec: 5400, // 1h 30m -> 1.5 hrs
    totalPlayCount: 10,
    totalTimeSavedSec: 125, // 2m 5s
    tracks: const {
      'content://audio/t1': AudioTrackStat(
        contentUri: 'content://audio/t1',
        title: 'Deep Focus Episode',
        artist: 'MindCast',
        folderId: 'f_pod',
        folderName: 'Podcasts',
        listeningSec: 3600, // 1h 0m
        playCount: 4,
        timeSavedSec: 75, // 1m 15s
      ),
      'content://audio/t2': AudioTrackStat(
        contentUri: 'content://audio/t2',
        title: 'Flutter Architecture Talk',
        artist: 'DevRadio',
        folderId: 'f_tech',
        folderName: 'Tech Talks',
        listeningSec: 1200, // 20m
        playCount: 3,
        timeSavedSec: 50,
      ),
      'content://audio/t3': AudioTrackStat(
        contentUri: 'content://audio/t3',
        title: 'Ambient Rain Loop',
        artist: 'Nature Sounds',
        folderId: 'f_pod',
        folderName: 'Podcasts',
        listeningSec: 600, // 10m
        playCount: 3,
        timeSavedSec: 0,
      ),
    },
    folders: const {
      'f_pod': AudioFolderStat(
        folderId: 'f_pod',
        folderName: 'Podcasts',
        listeningSec: 4200, // 1h 10m
        playCount: 7,
        timeSavedSec: 75,
      ),
      'f_tech': AudioFolderStat(
        folderId: 'f_tech',
        folderName: 'Tech Talks',
        listeningSec: 1200, // 20m
        playCount: 3,
        timeSavedSec: 50,
      ),
    },
    daily: {
      todayKey: AudioDailyBucket(
        dateKey: todayKey,
        listeningSec: 300, // 5m
        playCount: 1,
        timeSavedSec: 15,
        trackListeningSec: const {'content://audio/t1': 300},
        trackPlayCount: const {'content://audio/t1': 1},
        trackTimeSavedSec: const {'content://audio/t1': 15},
        folderListeningSec: const {'f_pod': 300},
        folderPlayCount: const {'f_pod': 1},
        folderTimeSavedSec: const {'f_pod': 15},
      ),
      tenDaysAgoKey: AudioDailyBucket(
        dateKey: tenDaysAgoKey,
        listeningSec: 1200, // 20m
        playCount: 3,
        timeSavedSec: 50,
        trackListeningSec: const {'content://audio/t2': 1200},
        trackPlayCount: const {'content://audio/t2': 3},
        trackTimeSavedSec: const {'content://audio/t2': 50},
        folderListeningSec: const {'f_tech': 1200},
        folderPlayCount: const {'f_tech': 3},
        folderTimeSavedSec: const {'f_tech': 50},
      ),
      sixtyDaysAgoKey: AudioDailyBucket(
        dateKey: sixtyDaysAgoKey,
        listeningSec: 3300, // 55m
        playCount: 3,
        timeSavedSec: 60,
        trackListeningSec: const {'content://audio/t1': 3300},
        trackPlayCount: const {'content://audio/t1': 3},
        trackTimeSavedSec: const {'content://audio/t1': 60},
        folderListeningSec: const {'f_pod': 3300},
        folderPlayCount: const {'f_pod': 3},
        folderTimeSavedSec: const {'f_pod': 60},
      ),
      oldKey: AudioDailyBucket(
        dateKey: oldKey,
        listeningSec: 600, // 10m
        playCount: 3,
        timeSavedSec: 0,
        trackListeningSec: const {'content://audio/t3': 600},
        trackPlayCount: const {'content://audio/t3': 3},
        trackTimeSavedSec: const {},
        folderListeningSec: const {'f_pod': 600},
        folderPlayCount: const {'f_pod': 3},
        folderTimeSavedSec: const {},
      ),
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WatchStatsScreen tabs & Video Stats preservation', () {
    testWidgets(
      'defaults to Video Stats tab, preserves breakdown bar, and switches to Audio Stats tab',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrapScreen(const WatchStatsScreen()));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('watch_stats_tab_video')), findsOneWidget);
        expect(find.byKey(const ValueKey('watch_stats_tab_audio')), findsOneWidget);
        expect(find.text('Actual Watch Time'), findsOneWidget);

        // Existing breakdown Row assertion preserved identically.
        final barRow = find.byWidgetPredicate(
          (w) =>
              w is Row && w.crossAxisAlignment == CrossAxisAlignment.stretch,
        );
        expect(barRow, findsOneWidget);
        expect(tester.getSize(barRow).height, greaterThanOrEqualTo(10.0));

        // Switch to Audio Stats tab.
        await tester.tap(find.byKey(const ValueKey('watch_stats_tab_audio')));
        await tester.pumpAndSettle();

        expect(find.byType(AudioStatsTab), findsOneWidget);
        expect(find.text('Actual Listening Time'), findsOneWidget);
        expect(find.byKey(const ValueKey('audio_stats_empty_state')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WatchStatsScreen(initialTabIndex: 1) opens directly on Audio Stats tab',
      (tester) async {
        final now = DateTime.now();
        final seeded = _buildSampleStats(now);
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });

        await tester.pumpWidget(
          _wrapScreen(const WatchStatsScreen(initialTabIndex: 1)),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Actual Listening Time'), findsOneWidget);
        expect(find.text('\u20661h 30m\u2069'), findsOneWidget);
        expect(find.text('\u20661.5 hrs\u2069'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AudioStatsTab metrics, filters, empty state & CSV export', () {
    testWidgets(
      'renders hero duration, KPIs, top tracks, top folders, and filters Week/Month/Year/All',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fixedNow = DateTime(2026, 6, 30, 12);
        final seeded = _buildSampleStats(fixedNow);
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });

        await tester.pumpWidget(
          _wrapScreen(
            Scaffold(body: AudioStatsTab(nowOverride: fixedNow)),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        // All-time default view:
        expect(find.text('\u20661h 30m\u2069'), findsOneWidget);
        expect(find.text('\u20661.5 hrs\u2069'), findsOneWidget);
        expect(find.text('\u206610\u2069'), findsOneWidget); // Plays
        expect(find.text('\u20662m 5s\u2069'), findsOneWidget); // Time Saved
        expect(find.text('\u20663\u2069'), findsOneWidget); // Tracks Played
        expect(find.text('Deep Focus Episode'), findsOneWidget);
        expect(find.text('Flutter Architecture Talk'), findsOneWidget);
        expect(find.text('Ambient Rain Loop'), findsOneWidget);
        expect(find.text('Podcasts'), findsOneWidget);
        expect(find.text('Tech Talks'), findsOneWidget);
        expect(find.text('\u20661m 15s\u2069'), findsNWidgets(2)); // Track 1 + Podcasts folder silence saved badge

        // Week filter: only today's 5m / 1 play / 15s saved
        await tester.tap(find.byKey(const ValueKey('audio_stats_filter_week')));
        await tester.pumpAndSettle();
        expect(find.text('\u20665m\u2069'), findsWidgets);
        expect(find.text('\u206615s\u2069'), findsWidgets);
        expect(find.text('Flutter Architecture Talk'), findsNothing);

        // Month filter: today + 10 days ago = 25m / 4 plays / 1m 5s saved
        await tester.tap(find.byKey(const ValueKey('audio_stats_filter_month')));
        await tester.pumpAndSettle();
        expect(find.text('\u206625m\u2069'), findsOneWidget);
        expect(find.text('\u20664\u2069'), findsOneWidget);
        expect(find.text('\u20661m 5s\u2069'), findsOneWidget);
        expect(find.text('Flutter Architecture Talk'), findsOneWidget);
        expect(find.text('Ambient Rain Loop'), findsNothing);

        // Year filter: 25m + 55m = 1h 20m / 7 plays / 2m 5s saved
        await tester.tap(find.byKey(const ValueKey('audio_stats_filter_year')));
        await tester.pumpAndSettle();
        expect(find.text('\u20661h 20m\u2069'), findsOneWidget);
        expect(find.text('\u20661.3 hrs\u2069'), findsOneWidget);
        expect(find.text('\u20667\u2069'), findsOneWidget);
        expect(find.text('Ambient Rain Loop'), findsNothing);

        // Back to All filter
        await tester.tap(find.byKey(const ValueKey('audio_stats_filter_all')));
        await tester.pumpAndSettle();
        expect(find.text('\u20661h 30m\u2069'), findsOneWidget);
        expect(find.text('Ambient Rain Loop'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows empty state when selected filter window has zero activity',
      (tester) async {
        final fixedNow = DateTime(2026, 6, 30, 12);
        final oldOnlyKey = formatDateKey(
          fixedNow.subtract(const Duration(days: 390)),
        );
        final seeded = AudioListeningStatsState(
          totalListeningSec: 600,
          totalPlayCount: 2,
          tracks: const {
            'content://audio/old': AudioTrackStat(
              contentUri: 'content://audio/old',
              title: 'Old Track',
              listeningSec: 600,
              playCount: 2,
            ),
          },
          daily: {
            oldOnlyKey: AudioDailyBucket(
              dateKey: oldOnlyKey,
              listeningSec: 600,
              playCount: 2,
              trackListeningSec: const {'content://audio/old': 600},
              trackPlayCount: const {'content://audio/old': 2},
            ),
          },
        );
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });

        await tester.pumpWidget(
          _wrapScreen(
            Scaffold(body: AudioStatsTab(nowOverride: fixedNow)),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Old Track'), findsOneWidget);

        // Week window has zero activity -> empty state renders cleanly.
        await tester.tap(find.byKey(const ValueKey('audio_stats_filter_week')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('audio_stats_empty_state')), findsOneWidget);
        expect(
          find.text('Listen to audio tracks to build your local stats'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exports full-list CSV and shows success & failure snackbars',
      (tester) async {
        final fixedNow = DateTime(2026, 7, 1, 10);
        final tracks = <String, AudioTrackStat>{};
        for (var i = 1; i <= 12; i++) {
          final uri = 'content://audio/t_$i';
          tracks[uri] = AudioTrackStat(
            contentUri: uri,
            title: 'Track $i',
            artist: 'Artist $i',
            folderId: 'f1',
            folderName: 'Music',
            listeningSec: 60 * i,
            playCount: i,
          );
        }
        final seeded = AudioListeningStatsState(
          totalListeningSec: 4680,
          totalPlayCount: 78,
          tracks: tracks,
          folders: const {
            'f1': AudioFolderStat(
              folderId: 'f1',
              folderName: 'Music',
              listeningSec: 4680,
              playCount: 78,
            ),
          },
        );
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });

        String? exportedCsv;
        String? exportedFileName;
        var shouldSucceed = true;

        await tester.pumpWidget(
          _wrapScreen(
            Scaffold(
              body: AudioStatsTab(
                nowOverride: fixedNow,
                csvExporterOverride: (csv, fileName) async {
                  exportedCsv = csv;
                  exportedFileName = fileName;
                  return shouldSucceed;
                },
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        // Tap Export CSV -> success snackbar & full 12-track export (topLimit: null)
        await tester.tap(find.byKey(const ValueKey('audio_stats_export_csv_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(exportedFileName, 'oh_audio_stats_all_20260701.csv');
        expect(exportedCsv, isNotNull);
        expect(exportedCsv!.contains('Track 1'), isTrue);
        expect(exportedCsv!.contains('Track 12'), isTrue);
        expect(find.text('Audio stats CSV exported'), findsOneWidget);

        // Drain toast timer
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Simulate failure -> failure snackbar
        shouldSucceed = false;
        await tester.tap(find.byKey(const ValueKey('audio_stats_export_csv_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Could not export audio stats CSV'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exports via OHPlatformBridge shareMedia when csvExporterOverride is omitted',
      (tester) async {
        final seeded = _buildSampleStats(DateTime.now());
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });
        final bridge = _FakeStatsBridge(shareSuccess: true);

        await tester.pumpWidget(
          _wrapScreen(
            const WatchStatsScreen(initialTabIndex: 1),
            bridge: bridge,
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('audio_stats_export_csv_btn')));
        await tester.pump();
        for (var i = 0; i < 20 && bridge.shareCalls == 0; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));

        expect(bridge.shareCalls, 1);
        expect(bridge.lastSharedItems.single['mimeType'], 'text/csv');
        expect(find.text('Audio stats CSV exported'), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Compact 320x640 EN LTR & AR RTL + Themes zero-overflow checks', () {
    testWidgets(
      'renders cleanly at 320x640 in EN Light & AR RTL Dark/AMOLED with long titles',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final seeded = AudioListeningStatsState(
          totalListeningSec: 36615, // 10h 10m -> 10.2 hrs
          totalPlayCount: 124,
          totalTimeSavedSec: 1845, // 30m 45s
          tracks: const {
            'u1': AudioTrackStat(
              contentUri: 'u1',
              title:
                  'An Extraordinarily Long Audio Lecture Title That Must Ellipsize Cleanly At 320px',
              artist: 'Very Long Lecturer And Podcast Host Name',
              folderId: 'f1',
              folderName: 'Very Long Audio Folder Name For Engineering Courses',
              listeningSec: 36615,
              playCount: 124,
              timeSavedSec: 1845,
            ),
          },
          folders: const {
            'f1': AudioFolderStat(
              folderId: 'f1',
              folderName: 'Very Long Audio Folder Name For Engineering Courses',
              listeningSec: 36615,
              playCount: 124,
              timeSavedSec: 1845,
            ),
          },
        );
        SharedPreferences.setMockInitialValues({
          AudioListeningStatsNotifier.storageKey: jsonEncode(seeded.toJson()),
        });

        // 1. Light Theme EN LTR at 320x640
        await tester.pumpWidget(
          _wrapScreen(
            const WatchStatsScreen(initialTabIndex: 1),
            theme: OHTheme.light(AccentPreset.galaxyBlue),
            locale: const Locale('en'),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();
        expect(find.text('\u206610h 10m\u2069'), findsNWidgets(2));
        expect(find.text('\u206610.2 hrs\u2069'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Dark Theme AR RTL at 320x640
        await tester.pumpWidget(
          _wrapScreen(
            const WatchStatsScreen(initialTabIndex: 1),
            theme: OHTheme.dark(AccentPreset.emeraldMint),
            locale: const Locale('ar'),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();
        expect(find.text('إحصائيات الفيديو'), findsOneWidget);
        expect(find.text('إحصائيات الصوت'), findsOneWidget);
        expect(find.text('وقت الاستماع الفعلي'), findsOneWidget);
        expect(find.text('تصدير CSV'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. AMOLED Theme AR RTL at 320x640
        await tester.pumpWidget(
          _wrapScreen(
            const WatchStatsScreen(initialTabIndex: 1),
            theme: OHTheme.amoled(AccentPreset.cinemaRed),
            locale: const Locale('ar'),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();
        expect(find.text('أسبوع'), findsOneWidget);
        expect(find.text('الأكثر استماعاً'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
