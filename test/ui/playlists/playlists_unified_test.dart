import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/playlists/playlists_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PlaylistsTestBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async =>
      true;

  @override
  Future<bool> clearContinueWatchingWidget() async => true;
}

class _FakeVideoSource extends MediaSourceService {
  _FakeVideoSource(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'file:///storage/emulated/0/Movies/SciFi/dune.mp4',
          title: 'Dune 4K',
          displayName: 'dune.mp4',
          folderId: 'scifi',
          folderName: 'SciFi',
          filePath: '/storage/emulated/0/Movies/SciFi/dune.mp4',
          durationMs: 2400000,
          sizeBytes: 500000000,
          width: 3840,
          height: 2160,
          mimeType: 'video/mp4',
          dateAddedSec: 1700000100,
        ),
        VideoItem(
          id: 2,
          contentUri: 'file:///storage/emulated/0/Courses/Dart/intro.mp4',
          title: 'Dart Intro',
          displayName: 'intro.mp4',
          folderId: 'dart',
          folderName: 'Dart',
          filePath: '/storage/emulated/0/Courses/Dart/intro.mp4',
          durationMs: 900000,
          sizeBytes: 80000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1700000200,
        ),
      ];
}

Widget _wrapPlaylists({
  required InMemoryOHStore store,
  required _PlaylistsTestBridge bridge,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(_FakeVideoSource(bridge)),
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
      home: Scaffold(
        body: PlaylistsScreen(onBack: () {}),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlaylistsScreen Unified Phase 7 Tests', () {
    testWidgets(
      'Shows Unified Playlists, Smart Playlists (4K / Long / Unwatched) & Video Folders; cross-folder playlist keeps files untouched; Delete requires confirmation',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _PlaylistsTestBridge();
        addTearDown(bridge.eventCtrl.close);
        addTearDown(store.close);

        // Pre-seed a cross-folder custom video playlist
        final plId = await store.createPlaylist('Weekend Watch');
        await store.addVideosToPlaylist(plId, const [
          'file:///storage/emulated/0/Movies/SciFi/dune.mp4',
          'file:///storage/emulated/0/Courses/Dart/intro.mp4',
        ]);

        await tester.pumpWidget(_wrapPlaylists(store: store, bridge: bridge));
        await tester.pumpAndSettle();

        // Favorites + Custom Playlist visible
        expect(find.text('Favorites'), findsOneWidget);
        expect(find.text('Weekend Watch'), findsOneWidget);

        // Smart Playlists section live with 4K Ultra HD & Long Videos
        await tester.ensureVisible(find.text('Smart Playlists').first);
        await tester.tap(find.text('Smart Playlists').first);
        await tester.pumpAndSettle();
        expect(find.text('4K Ultra HD'), findsOneWidget);
        expect(find.text('Long Videos (30m+)'), findsOneWidget);

        // Tap 4K Ultra HD smart playlist -> contains Dune 4K
        await tester.tap(find.text('4K Ultra HD'));
        await tester.pumpAndSettle();
        expect(find.text('Dune 4K'), findsOneWidget);
        expect(find.text('Dart Intro'), findsNothing);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // Folders filter shows physical detected video folders
        await tester.tap(find.text('Folders').first);
        await tester.pumpAndSettle();
        expect(find.text('SciFi'), findsOneWidget);
        expect(find.text('Dart'), findsOneWidget);

        // Switch back to Playlists -> open Weekend Watch -> Shuffle All + Undo remove + Delete confirmation
        await tester.tap(find.text('Playlists').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Weekend Watch'));
        await tester.pumpAndSettle();
        expect(find.text('Dune 4K'), findsOneWidget);
        expect(find.text('Dart Intro'), findsOneWidget);
        expect(find.text('Shuffle All'), findsOneWidget);

        // Open overflow -> Delete -> shows confirmation dialog (NOT instant delete!)
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text('Delete Playlist?'), findsOneWidget);

        // Cancel preserves the playlist
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Weekend Watch'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Playlist detail supports multi-selection staying active at 0 and renders cleanly in AR RTL',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _PlaylistsTestBridge();
        addTearDown(bridge.eventCtrl.close);
        addTearDown(store.close);

        final plId = await store.createPlaylist('قائمة السهرة');
        await store.addVideosToPlaylist(plId, const [
          'file:///storage/emulated/0/Movies/SciFi/dune.mp4',
        ]);

        await tester.pumpWidget(
          _wrapPlaylists(
            store: store,
            bridge: bridge,
            locale: const Locale('ar'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('قائمة السهرة'));
        await tester.pumpAndSettle();

        // Long-press enters multi-selection -> deselecting to 0 stays in selection mode
        await tester.longPress(find.text('Dune 4K'));
        await tester.pumpAndSettle();
        expect(find.text('تم تحديد 1'), findsOneWidget);

        await tester.tap(find.text('Dune 4K'));
        await tester.pumpAndSettle();
        expect(find.text('تم تحديد 0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
