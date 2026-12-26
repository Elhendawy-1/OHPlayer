import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestMediaSourceService extends MediaSourceService {
  _TestMediaSourceService() : super(OHPlatformBridge());

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'qa://movies/dune_4k.mkv',
          displayName: 'Dune.Part.Two.2024.4K.mkv',
          title: 'Dune Part Two 2024 4K',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 7200000,
          sizeBytes: 4000000000,
          width: 3840,
          height: 2160,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000500,
        ),
        VideoItem(
          id: 2,
          contentUri: 'qa://series/breaking_bad_s01e01.mkv',
          displayName: 'Breaking.Bad.S01E01.1080p.mkv',
          title: 'Breaking Bad S01E01',
          folderId: 'series',
          folderName: 'Series',
          durationMs: 3480000,
          sizeBytes: 1200000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000300,
        ),
      ];
}

class _NoopBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  testWidgets('OHMainShell boots Home and navigates Folders, Settings, Customizer',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_NoopBridge()),
          mediaSourceServiceProvider
              .overrideWithValue(_TestMediaSourceService()),
        ],
        child: const OHPlayerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OH Player'), findsOneWidget);
    expect(find.text('All Videos'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Folders'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Home overflow');

    // Navigate to Folders
    await tester.tap(find.text('Folders'));
    await tester.pumpAndSettle();
    expect(find.text('Private Vault'), findsOneWidget);
    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Series'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Folders overflow');

    // Navigate to Settings
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Custom Skip Defaults'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Customize Action Bar'), 200);
    expect(find.text('Customize Action Bar'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Settings overflow');

    // Open Action Bar Customizer
    await tester.ensureVisible(find.text('Customize Action Bar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize Action Bar'));
    await tester.pumpAndSettle();
    expect(find.text('LIVE PLAYER BAR PREVIEW'), findsOneWidget);

    expect(tester.takeException(), isNull, reason: 'Customizer overflow');
  });

  testWidgets('OHPlayerApp switches to Arabic RTL cleanly', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_NoopBridge()),
          mediaSourceServiceProvider
              .overrideWithValue(_TestMediaSourceService()),
        ],
        child: const OHPlayerApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('كل الفيديوهات'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('كل الفيديوهات'))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });
}
