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
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AudioUnifiedBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  int recycleBinCalls = 0;
  int shareCalls = 0;
  List<Map<String, dynamic>> lastRecycleBinItems = const [];

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, dynamic>> items,
    String? chooserTitle,
  }) async {
    shareCalls++;
    return NativeShareResult(success: true, sharedCount: items.length);
  }

  @override
  Future<NativeRecycleMoveResult> moveToRecycleBin({
    required List<Map<String, dynamic>> items,
    String? opId,
  }) async {
    recycleBinCalls++;
    lastRecycleBinItems = items;
    final now = DateTime.now().millisecondsSinceEpoch;
    return NativeRecycleMoveResult(
      success: true,
      succeededCount: items.length,
      stagedEntries: [
        for (final m in items)
          NativeRecycleStagedEntry(
            id: 'rb_${m['contentUri']}',
            originalUri: m['contentUri']?.toString() ?? '',
            originalPath: m['filePath']?.toString() ?? '',
            originalParentPath: '/storage/emulated/0/Music',
            originalFolderName: m['folderName']?.toString() ?? 'Music',
            displayName: m['displayName']?.toString() ?? 'Track',
            itemType: 'audio',
            stagedPath: '/cache/.recycle_bin/rb_audio',
            deletedAt: now,
            expiresAt: now + 30 * 86400000,
          ),
      ],
    );
  }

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

class _FakeAudioMediaService extends MediaSourceService {
  _FakeAudioMediaService(super.bridge);

  List<AudioItem> tracks = const [
    AudioItem(
      id: 1,
      contentUri: 'file:///storage/emulated/0/Music/Podcasts/ep1.mp3',
      title: 'Deep Focus Ep 1',
      artist: 'Unknown Artist',
      album: 'Local Audio',
      durationMs: 185000,
      sizeBytes: 4200000,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/Podcasts/ep1.mp3',
      folderId: 'podcasts',
      folderName: 'Podcasts',
      mimeType: 'audio/mpeg',
    ),
    AudioItem(
      id: 2,
      contentUri: 'file:///storage/emulated/0/Music/Classical/symphony.flac',
      title: 'Symphony No. 9',
      artist: 'Vienna Orchestra',
      album: 'Masterpieces',
      durationMs: 540000,
      sizeBytes: 38400000,
      formatBadge: 'FLAC',
      filePath: '/storage/emulated/0/Music/Classical/symphony.flac',
      folderId: 'classical',
      folderName: 'Classical',
      mimeType: 'audio/flac',
    ),
  ];

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => tracks;
}

Widget _wrapAudioScreen({
  required InMemoryOHStore store,
  required _AudioUnifiedBridge bridge,
  required _FakeAudioMediaService mediaService,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(mediaService),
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
        body: AudioSectionScreen(
          skipBackwardSeconds: 10,
          skipForwardSeconds: 10,
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(minutes: 3),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AudioSectionScreen Unified Phase 5 Tests', () {
    testWidgets(
      'Unified Audio Tabs (Tracks / Folders / Playlists), Folder Include/Exclude persistence & Audio Playlist CRUD',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _AudioUnifiedBridge();
        final mediaService = _FakeAudioMediaService(bridge);
        addTearDown(bridge.eventCtrl.close);
        addTearDown(store.close);

        await tester.pumpWidget(
          _wrapAudioScreen(
            store: store,
            bridge: bridge,
            mediaService: mediaService,
          ),
        );
        await tester.pumpAndSettle();

        // Both tracks visible in All Tracks tab
        expect(find.text('Deep Focus Ep 1'), findsOneWidget);
        expect(find.text('Symphony No. 9'), findsOneWidget);

        // Switch to Audio Folders tab -> both physical folders listed
        await tester.tap(find.text('Audio Folders'));
        await tester.pumpAndSettle();
        expect(find.text('Podcasts'), findsOneWidget);
        expect(find.text('Classical'), findsOneWidget);

        // Open Manage Audio Folders via compact header More menu -> exclude Podcasts folder
        await tester.tap(find.byKey(const ValueKey('audio_header_more_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Manage Audio Folders'));
        await tester.pumpAndSettle();
        final podcastTile = find.ancestor(
          of: find.text('Podcasts'),
          matching: find.byType(ListTile),
        );
        final podcastSwitch = find.descendant(
          of: podcastTile,
          matching: find.byType(Switch),
        );
        await tester.tap(podcastSwitch);
        await tester.pumpAndSettle();
        // Close Manage Audio Folders sheet
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Podcasts folder & track are now filtered out!
        await tester.tap(find.text('Tracks'));
        await tester.pumpAndSettle();
        expect(find.text('Deep Focus Ep 1'), findsNothing);
        expect(find.text('Symphony No. 9'), findsOneWidget);

        // Switch to Audio Playlists tab -> Create a new Audio Playlist
        final playlistsTab = find.text('Audio Playlists');
        await tester.ensureVisible(playlistsTab);
        await tester.pumpAndSettle();
        await tester.tap(playlistsTab);
        await tester.pumpAndSettle();
        await tester.tap(find.text('New Audio Playlist'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Study Mix');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(find.text('Study Mix'), findsOneWidget);

        // Persisted in SQLite with mediaType == 'audio'
        final persisted = await store.getPlaylistsByMediaType('audio');
        expect(persisted.length, 1);
        expect(persisted.first.name, 'Study Mix');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Audio multi-selection stays active at 0, context menu routes Delete to Recycle Bin & renders cleanly in AR RTL',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _AudioUnifiedBridge();
        final mediaService = _FakeAudioMediaService(bridge);
        addTearDown(bridge.eventCtrl.close);
        addTearDown(store.close);

        await tester.pumpWidget(
          _wrapAudioScreen(
            store: store,
            bridge: bridge,
            mediaService: mediaService,
            locale: const Locale('ar'),
          ),
        );
        await tester.pumpAndSettle();

        // Long-press enters multi-selection mode
        await tester.longPress(find.text('Deep Focus Ep 1'));
        await tester.pumpAndSettle();
        expect(find.text('تم تحديد 1'), findsOneWidget);

        // Tap again to deselect to 0 -> MUST stay in selection mode!
        await tester.tap(find.text('Deep Focus Ep 1'));
        await tester.pumpAndSettle();
        expect(find.text('تم تحديد 0'), findsOneWidget);

        // Explicit close exits selection mode
        await tester.tap(find.byIcon(Icons.close_rounded).first);
        await tester.pumpAndSettle();
        expect(find.text('تم تحديد 0'), findsNothing);

        // Three-dot menu opens unified MediaActionSystemSheet -> Delete moves to Recycle Bin
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        final deleteFinder = find.text('حذف');
        await tester.ensureVisible(deleteFinder);
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();

        expect(bridge.recycleBinCalls, 1);
        expect(bridge.lastRecycleBinItems, hasLength(1));
        expect(
          bridge.lastRecycleBinItems.first['contentUri'],
          'file:///storage/emulated/0/Music/Podcasts/ep1.mp3',
        );
        expect(bridge.lastRecycleBinItems.first.containsKey('uri'), isFalse);
        expect(bridge.lastRecycleBinItems.first['displayName'], 'ep1.mp3');
        final binItems = await store.getAllRecycleBinItems();
        expect(binItems.length, 1);
        expect(binItems.first.itemType, 'audio');
        expect(binItems.first.displayName, 'ep1.mp3');
        expect(tester.takeException(), isNull);
      },
    );
  });
}
