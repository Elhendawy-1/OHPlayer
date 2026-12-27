import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/update/app_update_io_stub.dart'
    if (dart.library.io) 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/app_update_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingUpdateBridge extends OHPlatformBridge {
  _RecordingUpdateBridge({
    this.openExternalUrlResult = true,
  });

  final bool openExternalUrlResult;
  final List<String> openedUrls = [];

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<String>> getDeviceAbis() async => const ['arm64-v8a'];

  @override
  Future<bool> openExternalUrl(String url) async {
    if (!AppUpdateSecurity.isAllowedBrowserUpdateUrl(url)) return false;
    openedUrls.add(url);
    return openExternalUrlResult;
  }
}

class _StaticManifestTransport implements AppUpdateTransport {
  _StaticManifestTransport(this.manifest);

  final Map<String, dynamic> manifest;

  @override
  Future<String?> fetchText(String url) async {
    if (url == AppUpdateSecurity.manifestUrl) {
      return jsonEncode(manifest);
    }
    return null;
  }

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) async =>
      '/cache/updates/$fileName';
}

Widget _wrapSheet({
  required ProviderContainer container,
  required Locale locale,
  ThemeData? theme,
}) {
  return UncontrolledProviderScope(
    container: container,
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
      home: const Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: AppUpdateSheet(),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sampleApkUrl =
      'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.3.0/OH-Player-Universal.apk';

  group('AppUpdateSheet Browser Fallback & Responsive EN/AR UI', () {
    testWidgets(
      'renders Download in Browser button in English and opens verified HTTPS URL',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _RecordingUpdateBridge();
        final transport = _StaticManifestTransport({
          'version': '4.3.0',
          'priority': 'routine',
          'titleEn': 'OH Player v4.3.0',
          'titleAr': 'تحديث OH Player v4.3.0',
          'notesEn': 'Faster parallel multi-stream updater.',
          'notesAr': 'مُنزّل تحديثات متوازي فائق السرعة.',
          'universalUrl': sampleApkUrl,
        });
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.2.0'),
          ],
        );
        addTearDown(container.dispose);

        await container.read(appUpdateProvider.notifier).checkForUpdate();

        await tester.pumpWidget(
          _wrapSheet(container: container, locale: const Locale('en')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Download & Install'), findsOneWidget);
        expect(find.text('Download in Browser'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('update_download_in_browser_btn')));
        await tester.pumpAndSettle();

        expect(bridge.openedUrls, [sampleApkUrl]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders تنزيل عبر المتصفح in Arabic RTL on narrow 320px screen with zero overflow across themes',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _RecordingUpdateBridge();
        final transport = _StaticManifestTransport({
          'version': '4.3.0',
          'priority': 'urgent',
          'titleEn': 'OH Player v4.3.0',
          'titleAr': 'تحديث OH Player v4.3.0',
          'notesEn': 'Faster parallel updater.',
          'notesAr': 'تحسين سرعة التنزيل مع خيار التنزيل عبر المتصفح.',
          'universalUrl': sampleApkUrl,
        });
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.2.0'),
          ],
        );
        addTearDown(container.dispose);

        await container.read(appUpdateProvider.notifier).checkForUpdate();

        for (final theme in [
          OHTheme.light(AccentPreset.galaxyBlue),
          OHTheme.dark(AccentPreset.galaxyBlue),
          OHTheme.amoled(AccentPreset.galaxyBlue),
        ]) {
          await tester.pumpWidget(
            _wrapSheet(
              container: container,
              locale: const Locale('ar'),
              theme: theme,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('تنزيل عبر المتصفح'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        await tester.tap(find.text('تنزيل عبر المتصفح'));
        await tester.pumpAndSettle();
        expect(bridge.openedUrls, [sampleApkUrl]);
      },
    );

    testWidgets(
      'shows Download in Browser on error state and displays snackbar if browser fails to launch',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _RecordingUpdateBridge(openExternalUrlResult: false);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateCurrentVersionProvider.overrideWithValue('4.2.0'),
          ],
        );
        addTearDown(container.dispose);

        SharedPreferences.setMockInitialValues({
          kUpdateDownloadStatePrefKey: jsonEncode(
            const AppUpdateState(
              phase: AppUpdatePhase.error,
              errorMessage: 'sha256_mismatch',
              availableUpdate: AppUpdateInfo(
                version: '4.3.0',
                priority: UpdatePriority.routine,
                titleEn: 'OH Player v4.3.0',
                titleAr: 'OH Player v4.3.0',
                notesEn: 'Notes',
                notesAr: 'ملاحظات',
                universalUrl: sampleApkUrl,
              ),
            ).toPersistJson(),
          ),
        });
        await container.read(appUpdateProvider.notifier).restorePersistedState();

        await tester.pumpWidget(
          _wrapSheet(container: container, locale: const Locale('en')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Download in Browser'), findsOneWidget);
        expect(
          find.textContaining('Update verification failed'),
          findsOneWidget,
        );

        await tester.tap(find.text('Download in Browser'));
        await tester.pumpAndSettle();

        expect(bridge.openedUrls, [sampleApkUrl]);
        expect(
          find.text('Could not open browser. Try downloading in-app.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows Pause/Cancel and Download in Browser while downloading at 320px Arabic RTL',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _RecordingUpdateBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateCurrentVersionProvider.overrideWithValue('4.2.0'),
          ],
        );
        addTearDown(container.dispose);

        SharedPreferences.setMockInitialValues({
          kUpdateDownloadStatePrefKey: jsonEncode(
            const AppUpdateState(
              phase: AppUpdatePhase.downloading,
              downloadProgress: 0.42,
              downloadedBytes: 21 * 1024 * 1024,
              totalBytes: 50 * 1024 * 1024,
              availableUpdate: AppUpdateInfo(
                version: '4.3.0',
                priority: UpdatePriority.routine,
                titleEn: 'OH Player v4.3.0',
                titleAr: 'تحديث OH Player v4.3.0',
                notesEn: 'Notes',
                notesAr: 'ملاحظات',
                universalUrl: sampleApkUrl,
              ),
            ).toPersistJson(),
          ),
        });
        await container.read(appUpdateProvider.notifier).restorePersistedState();

        await tester.pumpWidget(
          _wrapSheet(container: container, locale: const Locale('ar')),
        );
        await tester.pumpAndSettle();

        expect(find.text('إيقاف مؤقت'), findsOneWidget);
        expect(find.text('إلغاء التحميل'), findsOneWidget);
        expect(find.text('تنزيل عبر المتصفح'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
