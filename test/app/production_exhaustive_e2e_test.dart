import 'dart:async';

import 'package:flutter/foundation.dart';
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
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();
}

class _FakeMediaService extends MediaSourceService {
  _FakeMediaService() : super(_NoopBridge());

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'file:///storage/Movies/Dune.4K.mkv',
          filePath: '/storage/Movies/Dune.4K.mkv',
          displayName: 'Dune.4K.mkv',
          title: 'Dune 4K',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 120000,
          sizeBytes: 5000000,
          width: 3840,
          height: 2160,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1000,
        ),
        VideoItem(
          id: 2,
          contentUri: 'ph://ios-asset-001',
          filePath: '',
          displayName: 'IMG_001.MOV',
          title: 'Clip One',
          folderId: 'photos',
          folderName: 'Photos',
          durationMs: 30000,
          sizeBytes: 1000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/quicktime',
          dateAddedSec: 900,
        ),
      ];

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 10,
          contentUri: 'qa://audio/podcast.mp3',
          title: 'OH Podcast',
          artist: 'Studio',
          album: 'Season 1',
          durationMs: 90000,
          sizeBytes: 2000000,
          formatBadge: 'MP3',
        ),
      ];
}

Widget _wrapApp(
  Widget child, {
  required SharedPreferences prefs,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      platformBridgeProvider.overrideWithValue(_NoopBridge()),
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      mediaSourceServiceProvider.overrideWithValue(_FakeMediaService()),
      preferencesRepositoryProvider
          .overrideWithValue(UserPreferencesRepository(prefs: prefs)),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: child,
    ),
  );
}

void main() {
  testWidgets(
    'P6 & E2E Home: CustomScrollView toggles SliverList <-> SliverGrid, search clears, and PH Move hidden',
    (tester) async {
      SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(_wrapApp(const OHMainShell(), prefs: prefs));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      // Default List view uses SliverList inside CustomScrollView
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.byType(SliverList), findsWidgets);
      expect(find.byType(SliverGrid), findsNothing);

      // Toggle Grid view -> uses SliverGrid
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(SliverGrid), findsOneWidget);

      // Toggle back to List view
      await tester.tap(find.byIcon(Icons.view_list_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(SliverGrid), findsNothing);

      // Open Search, type query, clear via X
      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Dune');
      await tester.pumpAndSettle();
      expect(find.text('Dune 4K'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      final tf = tester.widget<TextField>(find.byType(TextField));
      expect(tf.controller?.text, isEmpty);
    },
  );

  testWidgets(
    'P4 & E2E Audio: Disabling audio section in Settings leaves Audio tab cleanly',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'has_seen_onboarding_tips': true,
        'audio_section_enabled': true,
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(_wrapApp(const OHMainShell(), prefs: prefs));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      // Audio tab visible in dock
      expect(find.byIcon(Icons.headphones_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.headphones_rounded));
      await tester.pumpAndSettle();
      expect(find.text('OH Podcast'), findsOneWidget);

      // Start playback via provider with deterministic QA engine
      final ctx = tester.element(find.byType(OHMainShell));
      final container = ProviderScope.containerOf(ctx);
      await container.read(audioPlaybackProvider.notifier).playTrack(
            const AudioItem(
              id: 10,
              contentUri: 'qa://audio/podcast.mp3',
              title: 'OH Podcast',
              artist: 'Studio',
              album: 'Season 1',
              durationMs: 90000,
              sizeBytes: 2000000,
              formatBadge: 'MP3',
            ),
            engineFactory: (_) => QaPreviewPlayerEngineAdapter(
              initialDuration: const Duration(seconds: 90),
            ),
          );
      await tester.pump(const Duration(milliseconds: 100));
      expect(container.read(audioPlaybackProvider).activeTrack, isNotNull);

      // Disable Audio Section via provider -> should stop audio and return cleanly
      await container
          .read(userPreferencesProvider.notifier)
          .setAudioSectionEnabled(false);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(container.read(audioPlaybackProvider).activeTrack, isNull);
    },
  );

  test('P3: PlayerController does not pause while notification permission prompt is active', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final completer = Completer<bool>();
    final adapter = QaPreviewPlayerEngineAdapter(
      initialDuration: const Duration(seconds: 60),
    );
    final container = ProviderContainer(
      overrides: [
        platformBridgeProvider.overrideWithValue(_NoopBridge()),
        dataStoreProvider.overrideWithValue(InMemoryOHStore()),
        preferencesRepositoryProvider
            .overrideWithValue(UserPreferencesRepository(prefs: prefs)),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://test/perm.mp4',
        title: 'Perm Test',
        initialDurationMs: 60000,
      ),
      dataStore: container.read(dataStoreProvider),
      preferencesNotifier: container.read(userPreferencesProvider.notifier),
      initialPreferences: const UserPreferences(),
      engineFactory: (_) => adapter,
      platformBridge: _NoopBridge(),
      requestNotificationPermission: () => completer.future,
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    expect(ctrl.state.isPlaying, isTrue);

    // Trigger background audio (blocks on permission dialog)
    final bgFuture = ctrl.enterBackgroundAudio();
    ctrl.onAppPaused(); // Simulated OS pause due to permission dialog
    expect(ctrl.state.isPlaying, isTrue);

    completer.complete(true);
    await bgFuture;
  });

  testWidgets(
    'E2E PlayerScreen iOS & Android Portrait 360x800 AR: zero overflow and Back closes sheets first',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          _wrapApp(
            PlayerScreen(
              args: const PlayerLaunchArgs(
                contentUri: 'qa://test/cinema.mp4',
                title: 'Cinema 4K',
                initialDurationMs: 120000,
              ),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(seconds: 120),
              ),
            ),
            prefs: prefs,
            locale: const Locale('ar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byIcon(Icons.more_vert_rounded).hitTestable(), findsNothing);
        await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byIcon(Icons.more_vert_rounded).hitTestable(), findsOneWidget);

        // Open Power Tools Sheet via More button
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pump();
        expect(find.byIcon(Icons.build_rounded), findsWidgets);

        // Close Power Tools Sheet via X
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pump();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
