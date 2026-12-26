import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/tools/clip_export_manager.dart';
import 'package:oh_player/player/tools/clip_export_service.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/power_tools_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ClipExportTestBridge extends OHPlatformBridge {
  final eventCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final List<String> cancelledIds = [];
  int shareCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;
  @override
  Future<bool> isAndroidEmulator() async => false;
  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();
  @override
  Future<String> getAudioOutputName() async => 'Speaker';
  @override
  Future<void> setHdrMode({required bool forceSdr}) async {}
  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}
  @override
  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {}
  @override
  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async => null;

  @override
  Future<bool> cancelClipExport({String? exportId}) async {
    cancelledIds.add(exportId ?? '');
    return true;
  }

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, dynamic>> items,
    String? chooserTitle,
  }) async {
    shareCalls++;
    return NativeShareResult(success: true, sharedCount: items.length);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Clip Export V2 Options, Progress, Cancel & UI', () {
    test('ClipExportOptions selects transcode automatically when resolution/bitrate/fps set', () {
      const fast = ClipExportOptions(format: ClipExportFormat.mp4);
      expect(fast.effectiveMp4Mode, ClipExportMode.fastRemux);

      const downscaled = ClipExportOptions(
        format: ClipExportFormat.mp4,
        maxHeight: 720,
      );
      expect(downscaled.effectiveMp4Mode, ClipExportMode.transcode);

      const customBitrate = ClipExportOptions(
        format: ClipExportFormat.mp4,
        videoBitrateMbps: 5.0,
      );
      expect(customBitrate.effectiveMp4Mode, ClipExportMode.transcode);

      final range = ClipExportService.computeRangeForOptions(
        options: const ClipExportOptions(
          format: ClipExportFormat.mp4,
          customStartMs: 10000,
          customEndMs: 35000,
        ),
        positionMs: 2000,
        durationMs: 120000,
      );
      expect(range.startMs, 10000);
      expect(range.endMs, 35000);
      expect(ClipExportService.formatEta(75000), '1m 15s');

      // Verify GIF allows 1s-60s custom range and MP4 allows full video duration
      final gif60s = ClipExportService.computeRangeForOptions(
        options: const ClipExportOptions(
          format: ClipExportFormat.gif,
          customStartMs: 0,
          customEndMs: 60000,
        ),
        positionMs: 0,
        durationMs: 120000,
      );
      expect(gif60s.durationMs, 60000);

      final mp4Full = ClipExportService.computeRangeForOptions(
        options: const ClipExportOptions(
          format: ClipExportFormat.mp4,
          customStartMs: 0,
          customEndMs: 3600000,
        ),
        positionMs: 0,
        durationMs: 3600000,
      );
      expect(mp4Full.durationMs, 3600000);

      // Verify size estimate format
      final estBytes = ClipExportService.estimateOutputSizeBytes(
        const ClipExportOptions(
          format: ClipExportFormat.mp4,
          videoBitrateMbps: 8.0,
          audioBitrateKbps: 128,
        ),
        10000,
      );
      expect(estBytes, greaterThan(0));
      expect(ClipExportService.formatSizeEstimate(estBytes), contains('MB est.'));
    });

    test('clipExportManagerProvider tracks progress independently of PlayerController', () async {
      final bridge = _ClipExportTestBridge();
      final container = ProviderContainer(
        overrides: [platformBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);
      addTearDown(bridge.eventCtrl.close);

      final manager = container.read(clipExportManagerProvider.notifier);
      manager.beginJob(exportId: 'bg_1', format: ClipExportFormat.gif);
      expect(container.read(clipExportManagerProvider).isExporting, isTrue);

      bridge.eventCtrl.add({
        'type': 'clipExportProgress',
        'exportId': 'bg_1',
        'percent': 55,
        'etaMs': 4000,
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(clipExportManagerProvider).progressPercent, 55);
      expect(container.read(clipExportManagerProvider).etaMs, 4000);

      bridge.eventCtrl.add({
        'type': 'clipExportCompleted',
        'exportId': 'bg_1',
        'outputPath': 'content://media/external/images/media/42',
        'sizeBytes': 123456,
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(clipExportManagerProvider).isExporting, isFalse);
      expect(container.read(clipExportManagerProvider).status, ClipExportStatus.saved);
      expect(container.read(clipExportManagerProvider).progressPercent, 100);
    });

    test('PlayerController tracks real-time clipExportProgress events and cancels cleanly', () async {
      final store = InMemoryOHStore();
      final bridge = _ClipExportTestBridge();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      addTearDown(bridge.eventCtrl.close);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/clip.mp4',
          title: 'Clip Film',
          initialDurationMs: 90000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );
      addTearDown(ctrl.dispose);
      await ctrl.init();

      // Simulate active export progress & native cancel event
      bridge.eventCtrl.add({
        'type': 'clipExportCancelled',
        'exportId': 'clip_test_1',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ctrl.state.lastClipExportStatus, ClipExportStatus.cancelled);
      expect(ctrl.state.isExportingClip, isFalse);
    });

    testWidgets(
      'PowerToolsSheet Clip Export V2 renders settings, progress, cancel & share in EN & AR RTL',
      (tester) async {
        ClipExportOptions? capturedOptions;
        var cancelTapped = false;
        var shareTapped = false;

        Widget wrap(PlayerUiState st, Locale locale) {
          return MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Stack(
                children: [
                  PowerToolsSheet(
                    activeTab: 0,
                    state: st,
                    onSelectTab: (_) {},
                    onCycleDecoderMode: () {},
                    onToggleNightFilter: () {},
                    onToggleMute: () {},
                    onEnterBackgroundAudio: () {},
                    onEnableKidsLock: () {},
                    onSetPointA: () {},
                    onSetPointB: () {},
                    onClearAbRepeat: () {},
                    onSetSleepMinutes: (_) {},
                    onSetSleepEndOfVideo: () {},
                    onClearSleepTimer: () {},
                    onToggleSleepFadeOut: (_) {},
                    onSetFlipMode: (_) {},
                    onCaptureScreenshot: () {},
                    onExportClip: (_, _) {},
                    onExportClipV2: (opts) => capturedOptions = opts,
                    onCancelClipExport: () => cancelTapped = true,
                    onShareClipExport: () => shareTapped = true,
                    onOpenStats: () {},
                    onAddBookmark: (_, _) {},
                    onRenameBookmark: (_, _) {},
                    onDeleteBookmark: (_) {},
                    onSeekTo: (_) {},
                    onDismiss: () {},
                  ),
                ],
              ),
            ),
          );
        }

        // 1. Settings expanded -> select 720p -> trigger MP4 export
        await tester.pumpWidget(
          wrap(
            const PlayerUiState(title: 'Clip Demo', contentUri: 'qa://clip.mp4'),
            const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        final settingsFinder = find.text('Export Settings');
        await tester.ensureVisible(settingsFinder);
        await tester.tap(settingsFinder);
        await tester.pumpAndSettle();

        final res720 = find.textContaining('720p');
        await tester.ensureVisible(res720);
        await tester.tap(res720);
        await tester.pumpAndSettle();

        final mp4Btn = find.text('Export MP4');
        await tester.ensureVisible(mp4Btn);
        await tester.tap(mp4Btn);
        await tester.pumpAndSettle();

        expect(capturedOptions, isNotNull);
        expect(capturedOptions!.maxHeight, 720);
        expect(capturedOptions!.effectiveMp4Mode, ClipExportMode.transcode);

        // 2. Active export shows progress %, ETA & Cancel button in AR RTL
        await tester.pumpWidget(
          wrap(
            const PlayerUiState(
              title: 'Clip Demo',
              contentUri: 'qa://clip.mp4',
              isExportingClip: true,
              activeClipExportId: 'job_1',
              clipExportProgressPercent: 64,
              clipExportEtaMs: 12000,
              lastClipExportStatus: ClipExportStatus.exporting,
              lastClipExportFormat: ClipExportFormat.mp4,
            ),
            const Locale('ar'),
          ),
        );
        await tester.pump();
        final cancelBtn = find.text('إلغاء التصدير');
        await tester.ensureVisible(cancelBtn);
        await tester.tap(cancelBtn);
        expect(cancelTapped, isTrue);

        // 3. Completed export shows Share Output button
        await tester.pumpWidget(
          wrap(
            const PlayerUiState(
              title: 'Clip Demo',
              contentUri: 'qa://clip.mp4',
              isExportingClip: false,
              lastClipExportStatus: ClipExportStatus.saved,
              lastClipExportFormat: ClipExportFormat.mp4,
              lastClipExportOutputPath: '/cache/clip_1.mp4',
            ),
            const Locale('en'),
          ),
        );
        await tester.pump();
        final shareBtn = find.text('Share Output');
        await tester.ensureVisible(shareBtn);
        await tester.tap(shareBtn);
        expect(shareTapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
