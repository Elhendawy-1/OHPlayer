import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingEngineAdapter extends QaPreviewPlayerEngineAdapter {
  _RecordingEngineAdapter()
      : super(initialDuration: const Duration(seconds: 60));

  final Map<String, String> setProps = {};

  @override
  Future<void> setMpvProperty(String key, String value) async {
    setProps[key] = value;
  }
}

class _TrackingPlatformBridge extends OHPlatformBridge {
  int startBgCalls = 0;
  int stopBgCalls = 0;
  bool? lastForceSdr;

  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  Future<bool> isAndroidEmulator() async => false;

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<void> setKidsLock(bool enabled) async {}

  @override
  Future<void> setHdrMode({required bool forceSdr}) async {
    lastForceSdr = forceSdr;
  }

  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}

  @override
  Future<void> startBackgroundAudio({
    required String title,
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    bool moveToBack = false,
  }) async {
    startBgCalls++;
  }

  @override
  Future<void> stopBackgroundAudio() async {
    stopBgCalls++;
  }
}

Widget _wrapL10n(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('H2: iOS Photos pagination & canonical deduplication', () {
    test('keeps same-filename videos in different folders and drops duplicate URIs', () {
      const a = VideoItem(
        id: 1,
        contentUri: 'file:///docs/FolderA/movie.mp4',
        displayName: 'movie.mp4',
        title: 'movie',
        folderId: 'a',
        folderName: 'FolderA',
        durationMs: 10000,
        sizeBytes: 100,
        width: 1280,
        height: 720,
        mimeType: 'video/mp4',
        dateAddedSec: 200,
      );
      const b = VideoItem(
        id: 2,
        contentUri: 'file:///docs/FolderB/movie.mp4',
        displayName: 'movie.mp4',
        title: 'movie',
        folderId: 'b',
        folderName: 'FolderB',
        durationMs: 10000,
        sizeBytes: 200,
        width: 1280,
        height: 720,
        mimeType: 'video/mp4',
        dateAddedSec: 300,
      );
      const dupA = VideoItem(
        id: 3,
        contentUri: 'file:///docs/FolderA/movie.mp4',
        displayName: 'movie.mp4',
        title: 'movie',
        folderId: 'a',
        folderName: 'FolderA',
        durationMs: 10000,
        sizeBytes: 100,
        width: 1280,
        height: 720,
        mimeType: 'video/mp4',
        dateAddedSec: 150,
      );

      final merged = MediaSourceService.mergeAndDeduplicateVideos([a, dupA], [b]);
      expect(merged.length, 2);
      expect(merged.first.contentUri, b.contentUri);
      expect(merged.last.contentUri, a.contentUri);
    });

    test('handles >250 iOS Photos items with sizes preserved', () {
      final many = List.generate(
        260,
        (i) => VideoItem(
          id: i,
          contentUri: 'ph://ASSET_$i',
          displayName: 'clip.mp4',
          title: 'clip',
          folderId: 'photos',
          folderName: 'Photos',
          durationMs: 5000,
          sizeBytes: 1024 * (i + 1),
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: i,
        ),
      );
      final merged = MediaSourceService.mergeAndDeduplicateVideos(const [], many);
      expect(merged.length, 260);
      expect(merged.first.sizeBytes, 1024 * 260);
    });
  });

  group('H3: Cross-platform Force SDR libmpv tone-mapping', () {
    test('applies hable/bt.1886 when forceSdr is true and restores auto when false', () async {
      final store = InMemoryOHStore();
      final bridge = _TrackingPlatformBridge();
      final engine = _RecordingEngineAdapter();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = (await container.read(userPreferencesProvider.future))
          .copyWith(forceSdr: true);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/hdr.mkv',
          title: 'HDR Test',
          initialDurationMs: 60000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) => engine,
      );
      addTearDown(ctrl.dispose);

      await ctrl.init();
      expect(engine.setProps['tone-mapping'], 'hable');
      expect(engine.setProps['target-trc'], 'bt.1886');
      expect(engine.setProps['hdr-compute-peak'], 'no');

      await ctrl.toggleForceSdr(false);
      expect(bridge.lastForceSdr, isFalse);
      expect(engine.setProps['tone-mapping'], 'auto');
      expect(engine.setProps['target-trc'], 'auto');
      expect(engine.setProps['hdr-compute-peak'], 'auto');
    });
  });

  group('H5: VideoFileOperationMath & DB migration', () {
    test('sanitizeFolderName strips illegal chars, dots, and caps length', () {
      expect(VideoFileOperationMath.sanitizeFolderName('  ..My:Movies*2025.. '), 'My_Movies_2025');
      expect(VideoFileOperationMath.sanitizeFolderName('a' * 100).length, 64);
    });

    test('resolveUniqueFileName appends numeric suffix on collision', () {
      final existing = {'movie.mp4', 'movie (1).mp4'};
      expect(VideoFileOperationMath.resolveUniqueFileName('movie.mp4', existing), 'movie (2).mp4');
      expect(VideoFileOperationMath.resolveUniqueFileName('other.mkv', existing), 'other.mkv');
    });

    test('isSameDirectory and formatRelativeDisplayPath behave consistently', () {
      expect(
        VideoFileOperationMath.isSameDirectory('/storage/emulated/0/Movies/a.mp4', '/storage/emulated/0/Movies/'),
        isTrue,
      );
      expect(
        VideoFileOperationMath.isSameDirectory('/storage/emulated/0/Download/a.mp4', '/storage/emulated/0/Movies'),
        isFalse,
      );
      expect(
        VideoFileOperationMath.formatRelativeDisplayPath('/storage/emulated/0/Movies/Action'),
        'Movies/Action',
      );
    });

    test('InMemoryOHStore.migrateVideoUri & deleteVideoMetadata update all tables', () async {
      final store = InMemoryOHStore();
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///a.mp4',
          title: 'A',
          lastPositionMs: 12000,
          durationMs: 60000,
          lastPlayedAt: 100,
        ),
      );
      await store.addBookmark(contentUri: 'file:///a.mp4', positionMs: 5000, label: 'Intro');
      await store.addVaultEntry(
        VaultEntriesCompanion.insert(
          contentUri: 'file:///a.mp4',
          title: 'A',
          durationMs: 60000,
          addedAt: 200,
        ),
      );

      await store.migrateVideoUri('file:///a.mp4', 'file:///b.mp4');
      expect(await store.getHistory('file:///a.mp4'), isNull);
      expect((await store.getHistory('file:///b.mp4'))?.lastPositionMs, 12000);
      expect((await store.getBookmarksByUri('file:///b.mp4')).length, 1);
      expect((await store.getAllVaultEntries()).single.contentUri, 'file:///b.mp4');

      await store.deleteVideoMetadata('file:///b.mp4');
      expect(await store.getHistory('file:///b.mp4'), isNull);
      expect(await store.getBookmarksByUri('file:///b.mp4'), isEmpty);
      expect(await store.getAllVaultEntries(), isEmpty);
    });

    testWidgets('File operation sheets render cleanly in EN and AR RTL', (tester) async {
      const folders = [
        TargetFolderOption(
          path: '/storage/emulated/0/Movies',
          displayName: 'Movies',
          relativePath: 'Movies',
          videoCount: 4,
        ),
      ];

      await tester.pumpWidget(
        _wrapL10n(
          Column(
            children: [
              SelectionTopBar(
                selectedCount: 3,
                onClose: () {},
                onSelectAll: () {},
              ),
              Expanded(
                child: MoveToFolderBottomSheet(
                  folders: folders,
                  onSelectFolder: (_) {},
                  onCreateFolderAndMove: (_, _) {},
                ),
              ),
              SelectionBottomActionBar(
                onMove: () {},
                onVault: () {},
                onDelete: () {},
              ),
            ],
          ),
          locale: const Locale('ar'),
        ),
      );
      await tester.pump();
      expect(find.text('تم تحديد 3'), findsOneWidget);
      expect(find.text('نقل'), findsOneWidget);
      expect(find.text('حذف'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('H8 & H9: Android notification permission & BackgroundPlaybackService guard', () {
    test('dispose does not call stopBackgroundAudio when BG audio was never started', () async {
      final store = InMemoryOHStore();
      final bridge = _TrackingPlatformBridge();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/bg.mp4',
          title: 'BG Test',
          initialDurationMs: 60000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );

      await ctrl.init();
      ctrl.dispose();
      expect(bridge.stopBgCalls, 0);
    });

    test('enterBackgroundAudio requests notification permission before starting service', () async {
      final store = InMemoryOHStore();
      final bridge = _TrackingPlatformBridge();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);
      var permAsked = false;

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/bg2.mp4',
          title: 'BG Perm Test',
          initialDurationMs: 60000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        requestNotificationPermission: () async {
          permAsked = true;
          return true;
        },
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );

      await ctrl.init();
      await ctrl.enterBackgroundAudio();
      expect(permAsked, isTrue);
      expect(bridge.startBgCalls, 1);

      ctrl.dispose();
      expect(bridge.stopBgCalls, 1);
    });
  });
}
