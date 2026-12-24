import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/vault/private_vault_screen.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  Future<bool> isAndroidEmulator() async => false;

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();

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
  Future<void> stopBackgroundAudio() async {}
}

class _FakeMediaService extends MediaSourceService {
  _FakeMediaService() : super(_FakeBridge());

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('C2: copyFilesSafelyIntoDirectory prevents traversal, self-copy truncation, and overwrites', () async {
    final tmp = await Directory.systemTemp.createTemp('oh_c2_test_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });
    final srcDir = Directory(p.join(tmp.path, 'src'))..createSync();
    final destDir = Directory(p.join(tmp.path, 'dest'))..createSync();

    final srcFile = File(p.join(srcDir.path, 'clip.mp4'))
      ..writeAsBytesSync([1, 2, 3, 4, 5]);
    final existingDest = File(p.join(destDir.path, 'clip.mp4'))
      ..writeAsBytesSync([9, 9, 9]);

    final count = await MediaSourceService.copyFilesSafelyIntoDirectory(
      [
        // Self-copy inside destDir must NOT truncate existingDest
        (path: existingDest.path, name: 'clip.mp4'),
        // Missing file must NOT abort remaining files
        (path: p.join(srcDir.path, 'missing.mp4'), name: 'missing.mp4'),
        // Traversal name must be sanitized to basename inside destDir
        (path: srcFile.path, name: '../escaped.mp4'),
        // Collision must rename to clip (1).mp4 instead of overwriting
        (path: srcFile.path, name: 'clip.mp4'),
      ],
      destDir.path,
    );

    expect(count, 2);
    expect(existingDest.readAsBytesSync(), [9, 9, 9]);
    expect(File(p.join(destDir.path, 'escaped.mp4')).existsSync(), isTrue);
    expect(File(p.join(destDir.path, 'clip (1).mp4')).existsSync(), isTrue);
    expect(File(p.join(tmp.path, 'escaped.mp4')).existsSync(), isFalse);
  });

  testWidgets('C4: PrivateVaultScreen fails closed when vault entries exist without readable PIN', (tester) async {
    final entry = VaultEntry(
      contentUri: 'file:///private.mp4',
      title: 'Secret',
      durationMs: 60000,
      addedAt: 1000,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: PrivateVaultScreen(
              entries: [entry],
              onPlayEntry: (_) {},
              onRemoveEntry: (_) {},
              onBack: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();

    // Must NOT show PIN setup when vault already contains entries!
    expect(find.text('Set Vault PIN'), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('C6: LibraryNotifier excludes vaulted items from selection and VideoListRowCard hides overflow menu', () async {
    final store = InMemoryOHStore();
    final container = ProviderContainer(
      overrides: [
        dataStoreProvider.overrideWithValue(store),
        platformBridgeProvider.overrideWithValue(_FakeBridge()),
        mediaSourceServiceProvider.overrideWithValue(_FakeMediaService()),
      ],
    );
    addTearDown(container.dispose);

    const v1 = VideoItem(
      id: 1,
      contentUri: 'file:///v1.mp4',
      displayName: 'v1.mp4',
      title: 'V1',
      folderId: 'f1',
      folderName: 'F1',
      durationMs: 10000,
      sizeBytes: 100,
      width: 1280,
      height: 720,
      mimeType: 'video/mp4',
      dateAddedSec: 100,
    );
    final notifier = container.read(libraryProvider.notifier);
    notifier.enterSelectionWith(v1);
    expect(container.read(libraryProvider).selectedUris, {v1.contentUri});

    await notifier.addToVault(v1);
    expect(container.read(libraryProvider).selectedUris, isEmpty);
    expect(notifier.getSelectedVideos(), isEmpty);
  });

  testWidgets('C6: VideoListRowCard hides overflow menu in selection mode', (tester) async {
    const v1 = VideoItem(
      id: 1,
      contentUri: 'file:///v1.mp4',
      displayName: 'v1.mp4',
      title: 'V1',
      folderId: 'f1',
      folderName: 'F1',
      durationMs: 10000,
      sizeBytes: 100,
      width: 1280,
      height: 720,
      mimeType: 'video/mp4',
      dateAddedSec: 100,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_FakeBridge()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: VideoListRowCard(
              video: v1,
              isSelectionMode: true,
              isSelected: true,
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('C8: disposing PlayerController before init finishes does not wipe saved watch history', () async {
    final store = InMemoryOHStore();
    await store.upsertHistory(
      VideoHistoriesCompanion.insert(
        contentUri: 'qa://movies/resume.mp4',
        title: 'Resume Movie',
        lastPositionMs: 42000,
        durationMs: 120000,
        savedSpeed: const Value(1.5),
        lastPlayedAt: 1000,
      ),
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://movies/resume.mp4',
        title: 'Resume Movie',
        initialDurationMs: 120000,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      platformBridge: _FakeBridge(),
      hardwareController: NoopSystemHardwareController(),
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
    );

    // Dispose immediately before init() completes
    unawaited(ctrl.init());
    ctrl.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final saved = await store.getHistory('qa://movies/resume.mp4');
    expect(saved?.lastPositionMs, 42000);
    expect(saved?.savedSpeed, 1.5);
  });
}
