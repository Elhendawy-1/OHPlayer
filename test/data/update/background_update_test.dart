import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/update/app_update_io_stub.dart'
    if (dart.library.io) 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeUpdateBridge extends OHPlatformBridge {
  @override
  Future<List<String>> getDeviceAbis() async => ['arm64-v8a'];
  @override
  Future<bool> canInstallPackages() async => true;
  @override
  Future<bool> installDownloadedApk(String filePath) async => true;
  @override
  Future<bool> openInstallUnknownAppsSettings() async => true;
}

class _FakeUpdateTransport implements AppUpdateTransport {
  String? manifestJson;
  bool shouldPause = false;
  bool shouldThrowInsufficientStorage = false;
  int lastResumeFromBytes = 0;

  @override
  Future<String?> fetchText(String url) async => manifestJson;

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) async {
    lastResumeFromBytes = resumeFromBytes;
    if (shouldThrowInsufficientStorage) {
      throw const AppUpdateInsufficientStorageException(
        requiredBytes: 60 * 1024 * 1024,
        availableBytes: 10 * 1024 * 1024,
      );
    }
    onProgress(resumeFromBytes + 500000, 1000000);
    if (shouldPause) {
      throw AppUpdatePausedException(
        downloadedBytes: resumeFromBytes + 500000,
        totalBytes: 1000000,
      );
    }
    onProgress(1000000, 1000000);
    return '/cache/updates/$fileName';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Background App Updates', () {
    test('pauseDownload, resumeDownload, and retryDownload update state properly', () async {
      final transport = _FakeUpdateTransport()
        ..manifestJson = jsonEncode({
          'version': '99.0.0',
          'priority': 'routine',
          'arm64Url': 'https://github.com/Elhendawy-1/OHPlayer/releases/download/v99.0.0/OH-Player-arm64.apk',
        });
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_FakeUpdateBridge()),
          appUpdateTransportProvider.overrideWithValue(transport),
          appUpdateCurrentVersionProvider.overrideWithValue('1.0.0'),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appUpdateProvider.notifier);
      await notifier.checkForUpdate(manual: true);
      expect(container.read(appUpdateProvider).phase, AppUpdatePhase.available);

      // Pause mid-download
      transport.shouldPause = true;
      await notifier.downloadAndInstallUpdate();
      final pausedState = container.read(appUpdateProvider);
      expect(pausedState.phase, AppUpdatePhase.paused);
      expect(pausedState.isPaused, isTrue);
      expect(pausedState.downloadedBytes, 500000);
      expect(pausedState.totalBytes, 1000000);

      // Resume from persisted offset
      transport.shouldPause = false;
      await notifier.resumeDownload();
      expect(transport.lastResumeFromBytes, 500000);
      expect(container.read(appUpdateProvider).phase, AppUpdatePhase.readyToInstall);
    });

    test('insufficientStorage exception sets flag and errorMessage', () async {
      final transport = _FakeUpdateTransport()
        ..manifestJson = jsonEncode({
          'version': '99.0.0',
          'priority': 'urgent',
          'arm64Url': 'https://github.com/Elhendawy-1/OHPlayer/releases/download/v99.0.0/OH-Player-arm64.apk',
        })
        ..shouldThrowInsufficientStorage = true;
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_FakeUpdateBridge()),
          appUpdateTransportProvider.overrideWithValue(transport),
          appUpdateCurrentVersionProvider.overrideWithValue('1.0.0'),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appUpdateProvider.notifier);
      await notifier.checkForUpdate(manual: true);
      await notifier.downloadAndInstallUpdate();

      final st = container.read(appUpdateProvider);
      expect(st.phase, AppUpdatePhase.error);
      expect(st.insufficientStorage, isTrue);
      expect(st.errorMessage, 'insufficient_storage');
    });

    test('restorePersistedState restores paused download state', () async {
      final persisted = const AppUpdateState(
        phase: AppUpdatePhase.paused,
        downloadedBytes: 2048,
        totalBytes: 4096,
        downloadProgress: 0.5,
        isPaused: true,
        selectedVariant: 'ARM64',
        availableUpdate: AppUpdateInfo(
          version: '2.0.0',
          priority: UpdatePriority.routine,
          titleEn: 'OH Player v2.0.0',
          titleAr: 'OH Player v2.0.0',
          notesEn: 'notes',
          notesAr: 'notes',
          arm64Url: 'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.0.0/app.apk',
        ),
      );
      SharedPreferences.setMockInitialValues({
        kUpdateDownloadStatePrefKey: jsonEncode(persisted.toPersistJson()),
      });

      final container = ProviderContainer(
        overrides: [
          platformBridgeProvider.overrideWithValue(_FakeUpdateBridge()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(appUpdateProvider.notifier).restorePersistedState();
      final restored = container.read(appUpdateProvider);
      expect(restored.phase, AppUpdatePhase.paused);
      expect(restored.isPaused, isTrue);
      expect(restored.downloadedBytes, 2048);
      expect(restored.totalBytes, 4096);
      expect(restored.availableUpdate?.version, '2.0.0');
    });
  });
}
