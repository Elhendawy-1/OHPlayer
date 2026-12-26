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
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/transcription/transcription_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/search/universal_search_screen.dart';
import 'package:oh_player/ui/settings/action_bar_customizer_screen.dart';
import 'package:oh_player/ui/settings/settings_screen.dart';
import 'package:oh_player/ui/settings/widget_preview_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TrackingWidgetBridge extends OHPlatformBridge {
  final List<int> maxItemsCalls = [];
  final List<List<ContinueWatchingWidgetItem>> multiUpdates = [];

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> setWidgetMaxItems(int maxItems) async {
    maxItemsCalls.add(maxItems);
    return true;
  }

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    multiUpdates.add(List<ContinueWatchingWidgetItem>.of(items));
    return true;
  }
}

class _StaticAudioMediaService extends MediaSourceService {
  _StaticAudioMediaService(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'content://video/1',
          displayName: 'Space.mp4',
          title: 'Space Odyssey',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 600000,
          sizeBytes: 50000000,
          width: 1920,
          height: 1080,
          dateAddedSec: 100,
        ),
      ];

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 9,
          contentUri: 'content://audio/9',
          title: 'Ambient Symphony',
          artist: 'Hans Zimmer',
          album: 'Soundtracks',
          durationMs: 240000,
          sizeBytes: 6000000,
          formatBadge: 'FLAC',
        ),
      ];
}

class _InMemoryPrefsNotifier extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() async => const UserPreferences();

  @override
  Future<void> setWidgetMaxItems(int maxItems) async {
    final safe = maxItems.clamp(1, 10);
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(cur.copyWith(widgetMaxItems: safe));
  }
}

Widget _wrap(
  Widget child, {
  required InMemoryOHStore store,
  required OHPlatformBridge bridge,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider
          .overrideWithValue(_StaticAudioMediaService(bridge)),
      userPreferencesProvider.overrideWith(_InMemoryPrefsNotifier.new),
    ],
    child: MaterialApp(
      theme: OHTheme.dark(AccentPreset.galaxyBlue),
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
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('Widget Preview V2, Settings, Action Bar & Universal Search', () {
    testWidgets('ContinueWatchingWidgetPreviewCard shows multi-item Video+Audio switcher and persists widgetMaxItems', (tester) async {
      final store = InMemoryOHStore();
      final bridge = _TrackingWidgetBridge();
      addTearDown(() async {
        bridge.dispose();
        await store.close();
      });

      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'content://audio/9',
          title: 'Ambient Symphony',
          lastPositionMs: 60000,
          durationMs: 240000,
          lastPlayedAt: 2000,
          mediaType: const Value('audio'),
          folderName: const Value('Soundtracks'),
        ),
      );
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'content://video/1',
          title: 'Space Odyssey',
          lastPositionMs: 120000,
          durationMs: 600000,
          lastPlayedAt: 1000,
          mediaType: const Value('video'),
          folderName: const Value('Movies'),
        ),
      );

      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: ContinueWatchingWidgetPreviewCard(),
            ),
          ),
          store: store,
          bridge: bridge,
        ),
      );
      await tester.pumpAndSettle();

      // Head item is the most recent audio track with 1 / 2 counter and Audio badge
      expect(find.text('Ambient Symphony'), findsOneWidget);
      expect(find.text('Audio'), findsOneWidget);
      expect(find.textContaining('1 / 2'), findsOneWidget);

      // Tap Next -> switches preview to video item (2 / 2)
      await tester.tap(find.byTooltip('Next item'));
      await tester.pumpAndSettle();
      expect(find.text('Space Odyssey'), findsOneWidget);
      expect(find.text('Video'), findsOneWidget);
      expect(find.textContaining('2 / 2'), findsOneWidget);

      // Increment Widget Max Items (default 5 -> 6)
      await tester.tap(find.byKey(const ValueKey('widget_max_items_inc')));
      await tester.pumpAndSettle();
      expect(bridge.maxItemsCalls, contains(6));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ContinueWatchingWidgetPreviewCard)),
      );
      expect(container.read(userPreferencesProvider).value?.widgetMaxItems, 6);
      expect(find.textContaining('6'), findsWidgets);
    });

    testWidgets('SettingsScreen exposes Auto-Check Updates toggle and Audio Min Duration filter without overflow in AR RTL', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = InMemoryOHStore();
      final bridge = _TrackingWidgetBridge();
      addTearDown(() async {
        bridge.dispose();
        await store.close();
      });

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SettingsScreen(
              onOpenActionBarCustomizer: () {},
              onShowQuickTips: () {},
            ),
          ),
          store: store,
          bridge: bridge,
          locale: const Locale('ar'),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll down to Library Preferences card
      final arAutoUpdate =
          AppLocalizations.of(tester.element(find.byType(SettingsScreen)))!
              .autoCheckUpdatesTitle;
      final arAudioMin =
          AppLocalizations.of(tester.element(find.byType(SettingsScreen)))!
              .audioMinDurationTitle;
      await tester.scrollUntilVisible(
        find.text(arAutoUpdate),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(arAutoUpdate), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(arAudioMin),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(arAudioMin), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ActionBarCustomizerScreen icon buttons satisfy >= 44dp touch targets', (tester) async {
      final store = InMemoryOHStore();
      final bridge = _TrackingWidgetBridge();
      addTearDown(() async {
        bridge.dispose();
        await store.close();
      });

      await tester.pumpWidget(
        _wrap(
          Scaffold(body: ActionBarCustomizerScreen(onBack: () {})),
          store: store,
          bridge: bridge,
        ),
      );
      await tester.pumpAndSettle();

      final infoBtns = find.byIcon(Icons.info_outline_rounded);
      expect(infoBtns, findsWidgets);
      final iconButton = tester.widget<IconButton>(
        find.ancestor(of: infoBtns.first, matching: find.byType(IconButton)),
      );
      expect(iconButton.constraints?.minWidth, greaterThanOrEqualTo(44));
      expect(iconButton.constraints?.minHeight, greaterThanOrEqualTo(44));
    });

    testWidgets('Arabic speech search jumps to a word and opens the folder picker on a narrow phone', (tester) async {
      tester.view.physicalSize=const Size(320,660);
      tester.view.devicePixelRatio=1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store=InMemoryOHStore();
      final bridge=_TrackingWidgetBridge();
      addTearDown(() async {bridge.dispose();await store.close();});
      await store.upsertMediaTranscript(MediaTranscriptsCompanion.insert(
        id:'clip',contentUri:'content://video/1',mediaTitle:'Space Odyssey',languageMode:'ar-EG',
        modelId:'base-q5_1',fullText:'سلام إزيك',createdAt:1,updatedAt:1,
        segmentsJson:Value(TranscriptSegment.encodeList(const [
          TranscriptSegment(startMs:5000,endMs:9000,text:'سلام إزيك',wordStartsMs:[5000,7100]),
        ])),
      ));
      int? played;
      await tester.pumpWidget(_wrap(UniversalSearchScreen(onPlayVideo:(_){},onPlayAt:(_,ms)=>played=ms),store:store,bridge:bridge,locale:const Locale('ar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.playlist_add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Movies'),findsOneWidget);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'),findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField),'ازيك');
      await tester.pumpAndSettle();
      await tester.tap(find.text('سلام إزيك'));
      await tester.pumpAndSettle();
      expect(played,7100);
      expect(tester.takeException(),isNull);
    });

    testWidgets('UniversalSearchScreen searches real SQLite bookmarks (jumping to timestampMs) and local audio tracks', (tester) async {
      final store = InMemoryOHStore();
      final bridge = _TrackingWidgetBridge();
      addTearDown(() async {
        bridge.dispose();
        await store.close();
      });

      await store.addBookmark(
        contentUri: 'content://video/1',
        positionMs: 88000,
        label: 'Docking Sequence',
      );

      VideoItem? playedVideo;
      AudioItem? playedAudio;

      await tester.pumpWidget(
        _wrap(
          UniversalSearchScreen(
            onPlayVideo: (v) => playedVideo = v,
            onPlayAudio: (a) => playedAudio = a,
          ),
          store: store,
          bridge: bridge,
        ),
      );
      await tester.pumpAndSettle();

      // Search for SQLite bookmark -> tapping jumps to 88000ms
      await tester.enterText(find.byType(TextField), 'Docking');
      await tester.pumpAndSettle();
      expect(find.text('Docking Sequence'), findsOneWidget);
      await tester.tap(find.text('Docking Sequence'));
      await tester.pumpAndSettle();
      expect(playedVideo?.contentUri, 'content://video/1');
      expect(playedVideo?.lastPositionMs, 88000);

      // Re-mount and search for local Audio track -> plays audio
      await tester.pumpWidget(
        _wrap(
          UniversalSearchScreen(
            onPlayVideo: (v) => playedVideo = v,
            onPlayAudio: (a) => playedAudio = a,
          ),
          store: store,
          bridge: bridge,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Zimmer');
      await tester.pumpAndSettle();
      expect(find.text('Ambient Symphony'), findsOneWidget);
      expect(find.text('Audio'), findsOneWidget);
      await tester.tap(find.text('Ambient Symphony'));
      await tester.pumpAndSettle();
      expect(playedAudio?.contentUri, 'content://audio/9');
    });
  });
}
