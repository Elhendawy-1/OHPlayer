import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/app_update_sheet.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ShellPrefsNotifier extends UserPreferencesNotifier {
  _ShellPrefsNotifier(this._initial);
  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _FakeBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> eventController =
      StreamController<Map<String, dynamic>>.broadcast();
  final List<({String version, String title, String body, bool isUrgent})>
      notifications = [];
  bool notificationReturnValue = true;

  @override
  Stream<Map<String, dynamic>> get events => eventController.stream;

  @override
  Future<IncomingMediaPayload?> getInitialExternalPayload() async => null;

  @override
  Future<String?> getInitialExternalUri() async => null;

  @override
  Future<List<String>> getInitialExternalUriQueue() async => const [];

  @override
  Future<String?> getInitialQuickAction() async => null;

  @override
  Future<List<String>> getDeviceAbis() async => const ['arm64-v8a'];

  @override
  Future<String?> resolveUriDisplayName(String uri) async => 'Sample.mp4';

  @override
  Future<bool> showUpdateAvailableNotification({
    required String version,
    required String title,
    required String body,
    bool isUrgent = false,
  }) async {
    notifications.add((
      version: version,
      title: title,
      body: body,
      isUrgent: isUrgent,
    ));
    return notificationReturnValue;
  }

  @override
  void dispose() {
    eventController.close();
    super.dispose();
  }
}

class _EmptyMediaSourceService extends MediaSourceService {
  _EmptyMediaSourceService(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> requestVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [];
}

class _CountingUpdateTransport implements AppUpdateTransport {
  _CountingUpdateTransport({this.manifestJson, this.completer});

  String? manifestJson;
  Completer<void>? completer;
  int fetchCalls = 0;

  @override
  Future<String?> fetchText(String url) async {
    if (url == AppUpdateSecurity.manifestUrl) {
      fetchCalls++;
      if (completer != null && !completer!.isCompleted) {
        await completer!.future;
      }
      return manifestJson;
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
  }) async {
    return '/cache/updates/$fileName';
  }
}

class _SpyResumeUpdateNotifier extends AppUpdateNotifier {
  int checkCalls = 0;
  int checkIfStaleCalls = 0;

  @override
  Future<void> checkForUpdate({bool manual = false}) async {
    checkCalls++;
  }

  @override
  Future<void> checkForUpdateIfStale({
    Duration minInterval = const Duration(hours: 6),
  }) async {
    checkIfStaleCalls++;
  }
}

Future<ProviderContainer> _pumpMainShell(
  WidgetTester tester, {
  Key? shellKey,
  required _FakeBridge bridge,
  required _CountingUpdateTransport transport,
  String currentVersion = '4.3.0',
  UserPreferences prefs = const UserPreferences(
    audioSectionEnabled: true,
    autoCheckUpdatesOnStartup: true,
  ),
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final store = InMemoryOHStore();
  final container = ProviderContainer(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider
          .overrideWithValue(_EmptyMediaSourceService(bridge)),
      userPreferencesProvider.overrideWith(() => _ShellPrefsNotifier(prefs)),
      appUpdateTransportProvider.overrideWithValue(transport),
      appUpdateCurrentVersionProvider.overrideWithValue(currentVersion),
      extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: OHMainShell(key: shellKey),
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }
  return container;
}

String _manifestFor(String version, {String priority = 'routine'}) {
  return jsonEncode({
    'version': version,
    'priority': priority,
    'titleEn': 'OH Player v$version',
    'titleAr': 'تحديث OH Player v$version',
    'notesEn': 'Bug fixes and improvements.',
    'notesAr': 'إصلاحات وتحسينات.',
    'arm64Url':
        'https://github.com/Elhendawy-1/OHPlayer/releases/download/v$version/OH-Player.apk',
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_app_version': AppConstants.currentAppVersion,
    });
  });

  group('R5: Proactive Available Update Notification', () {
    testWidgets(
      'proactive top toast appears on automatic update detection and Update Now opens AppUpdateSheet',
      (tester) async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.4.0'),
        );

        await _pumpMainShell(
          tester,
          bridge: bridge,
          transport: transport,
          currentVersion: '4.3.0',
        );

        expect(find.text('Update v4.4.0 is available'), findsOneWidget);
        expect(find.text('Update Now'), findsWidgets);

        // Tap the CTA inside the top toast
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('oh_top_toast')),
            matching: find.text('Update Now'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppUpdateSheet), findsOneWidget);
        expect(find.text('OH Player v4.4.0'), findsOneWidget);
      },
    );

    testWidgets(
      'does NOT show top toast or device notification when app is up-to-date',
      (tester) async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.3.0'),
        );

        final container = await _pumpMainShell(
          tester,
          bridge: bridge,
          transport: transport,
          currentVersion: '4.3.0',
        );

        expect(container.read(appUpdateProvider).availableUpdate, isNull);
        expect(find.byKey(const ValueKey('oh_top_toast')), findsNothing);
        expect(bridge.notifications, isEmpty);
      },
    );

    testWidgets(
      'deduplicates top toast per version in the same session and notifies again only for a newer version',
      (tester) async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.4.0'),
        );

        final container = await _pumpMainShell(
          tester,
          bridge: bridge,
          transport: transport,
          currentVersion: '4.3.0',
        );

        expect(find.text('Update v4.4.0 is available'), findsOneWidget);

        // Dismiss the toast
        await tester.drag(
          find.byKey(const ValueKey('oh_top_toast')),
          const Offset(0, -200),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('oh_top_toast')), findsNothing);

        // Re-check finding the exact same version: toast must stay suppressed
        await container.read(appUpdateProvider.notifier).checkForUpdate();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('oh_top_toast')), findsNothing);

        // A newer version (4.5.0) DOES trigger a fresh toast
        transport.manifestJson = _manifestFor('4.5.0');
        await container.read(appUpdateProvider.notifier).checkForUpdate();
        await tester.pumpAndSettle();
        expect(find.text('Update v4.5.0 is available'), findsOneWidget);
      },
    );

    testWidgets(
      'defers proactive toast while PlayerScreen route is active and displays it once playback closes',
      (tester) async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final checkGate = Completer<void>();
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.4.0'),
          completer: checkGate,
        );

        await _pumpMainShell(
          tester,
          bridge: bridge,
          transport: transport,
          currentVersion: '4.3.0',
          settle: false,
        );

        // Open full-screen PlayerScreen before update check finishes
        bridge.eventController.add({
          'type': 'externalUri',
          'uri': 'qa://video/movie.mp4',
          'mediaType': 'video',
          'title': 'Movie',
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(PlayerScreen), findsOneWidget);

        // Complete update check while PlayerScreen is active
        checkGate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Toast must be deferred while PlayerScreen is on top
        expect(find.byKey(const ValueKey('oh_top_toast')), findsNothing);

        // Pop PlayerScreen -> deferred toast should now appear once route finishes popping
        Navigator.of(tester.element(find.byType(PlayerScreen))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(PlayerScreen), findsNothing);
        expect(find.text('Update v4.4.0 is available'), findsOneWidget);
      },
    );

    test(
      'checkForUpdateIfStale respects 6h cooldown and notifies device once per version',
      () async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.4.0', priority: 'urgent'),
        );

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.3.0'),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appUpdateProvider.notifier);
        await notifier.checkForUpdateIfStale();
        expect(transport.fetchCalls, 1);
        expect(bridge.notifications.length, 1);
        expect(bridge.notifications.first.version, '4.4.0');
        expect(bridge.notifications.first.isUrgent, isTrue);

        // Immediate second call within 6h cooldown must skip network check
        await notifier.checkForUpdateIfStale();
        expect(transport.fetchCalls, 1);
        expect(bridge.notifications.length, 1);

        // Bypassing cooldown for same version still suppresses duplicate device notification
        await notifier.checkForUpdateIfStale(minInterval: Duration.zero);
        expect(transport.fetchCalls, 2);
        expect(bridge.notifications.length, 1);

        // Newer version triggers device notification again
        transport.manifestJson = _manifestFor('4.5.0');
        await notifier.checkForUpdateIfStale(minInterval: Duration.zero);
        expect(transport.fetchCalls, 3);
        expect(bridge.notifications.length, 2);
        expect(bridge.notifications.last.version, '4.5.0');
      },
    );

    test(
      'up-to-date check never triggers device notification',
      () async {
        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.3.0'),
        );

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(bridge),
            appUpdateTransportProvider.overrideWithValue(transport),
            appUpdateCurrentVersionProvider.overrideWithValue('4.3.0'),
          ],
        );
        addTearDown(container.dispose);

        await container.read(appUpdateProvider.notifier).checkForUpdate();
        expect(container.read(appUpdateProvider).availableUpdate, isNull);
        expect(bridge.notifications, isEmpty);
      },
    );

    testWidgets(
      'openUpdateSheet platform event restores persisted update state and opens AppUpdateSheet',
      (tester) async {
        final persisted = const AppUpdateState(
          phase: AppUpdatePhase.available,
          selectedVariant: 'ARM64',
          availableUpdate: AppUpdateInfo(
            version: '4.4.0',
            priority: UpdatePriority.routine,
            titleEn: 'OH Player v4.4.0',
            titleAr: 'تحديث OH Player v4.4.0',
            notesEn: 'Proactive notifications update.',
            notesAr: 'تحديث الإشعارات.',
            arm64Url:
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.4.0/OH-Player.apk',
          ),
        );
        SharedPreferences.setMockInitialValues({
          'has_seen_onboarding_tips': true,
          'last_seen_app_version': AppConstants.currentAppVersion,
          kUpdateDownloadStatePrefKey: jsonEncode(persisted.toPersistJson()),
        });

        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport();

        await _pumpMainShell(
          tester,
          bridge: bridge,
          transport: transport,
          prefs: const UserPreferences(
            audioSectionEnabled: true,
            autoCheckUpdatesOnStartup: false,
          ),
        );

        // Emit notification tap event
        bridge.eventController.add({'type': 'openUpdateSheet'});
        await tester.pumpAndSettle();

        expect(find.byType(AppUpdateSheet), findsOneWidget);
        expect(find.text('OH Player v4.4.0'), findsOneWidget);
      },
    );

    testWidgets(
      'OHMainShell calls checkForUpdateIfStale on AppLifecycleState.resumed only when autoCheckUpdatesOnStartup is true',
      (tester) async {
        // Simulate last check 7 hours ago so resume check is stale
        final sevenHoursAgo = DateTime.now()
            .subtract(const Duration(hours: 7))
            .millisecondsSinceEpoch;
        SharedPreferences.setMockInitialValues({
          'has_seen_onboarding_tips': true,
          'last_seen_app_version': AppConstants.currentAppVersion,
          kUpdateLastCheckAtMsPrefKey: sevenHoursAgo,
        });

        final bridge = _FakeBridge();
        addTearDown(bridge.dispose);
        final transport = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.3.0'),
        );

        await _pumpMainShell(
          tester,
          shellKey: const ValueKey('resume_off'),
          bridge: bridge,
          transport: transport,
          prefs: const UserPreferences(
            audioSectionEnabled: true,
            autoCheckUpdatesOnStartup: false,
          ),
        );

        // autoCheckUpdatesOnStartup == false -> resume must NOT check
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(transport.fetchCalls, 0);

        // Now with autoCheckUpdatesOnStartup == true (distinct shellKey so state mounts fresh)
        SharedPreferences.setMockInitialValues({
          'has_seen_onboarding_tips': true,
          'last_seen_app_version': AppConstants.currentAppVersion,
          kUpdateLastCheckAtMsPrefKey: sevenHoursAgo,
        });
        final bridgeOn = _FakeBridge();
        addTearDown(bridgeOn.dispose);
        final transportOn = _CountingUpdateTransport(
          manifestJson: _manifestFor('4.3.0'),
        );

        await _pumpMainShell(
          tester,
          shellKey: const ValueKey('resume_on'),
          bridge: bridgeOn,
          transport: transportOn,
          prefs: const UserPreferences(
            audioSectionEnabled: true,
            autoCheckUpdatesOnStartup: true,
          ),
        );
        expect(transportOn.fetchCalls, 1);

        // Immediate resume within 6h cooldown -> still 1 fetch call
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(transportOn.fetchCalls, 1);

        // Verify OHMainShell wires AppLifecycleState.resumed -> checkForUpdateIfStale
        final spyUpdate = _SpyResumeUpdateNotifier();
        final bridgeSpy = _FakeBridge();
        addTearDown(bridgeSpy.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(bridgeSpy),
              mediaSourceServiceProvider
                  .overrideWithValue(_EmptyMediaSourceService(bridgeSpy)),
              userPreferencesProvider.overrideWith(
                () => _ShellPrefsNotifier(
                  const UserPreferences(
                    audioSectionEnabled: true,
                    autoCheckUpdatesOnStartup: true,
                  ),
                ),
              ),
              appUpdateProvider.overrideWith(() => spyUpdate),
              extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
            ],
            child: const MaterialApp(
              locale: Locale('en'),
              supportedLocales: [Locale('en'), Locale('ar')],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: OHMainShell(key: ValueKey('resume_spy')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(spyUpdate.checkCalls, 1);
        expect(spyUpdate.checkIfStaleCalls, 0);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(spyUpdate.checkIfStaleCalls, 1);
      },
    );

    test(
      'OHPlatformBridge.showUpdateAvailableNotification invokes MethodChannel on Android and returns false on non-Android',
      () async {
        final calls = <MethodCall>[];
        const channel = MethodChannel('com.ohplayer.app/platform');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'showUpdateAvailableNotification') return true;
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final bridge = OHPlatformBridge();
        addTearDown(bridge.dispose);

        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final iosResult = await bridge.showUpdateAvailableNotification(
          version: '4.4.0',
          title: 'Update',
          body: 'Available',
        );
        expect(iosResult, isFalse);
        expect(calls, isEmpty);

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final androidResult = await bridge.showUpdateAvailableNotification(
          version: '4.4.0',
          title: 'OH Player v4.4.0',
          body: 'Update ready',
          isUrgent: true,
        );
        debugDefaultTargetPlatformOverride = null;

        expect(androidResult, isTrue);
        expect(calls.length, 1);
        expect(calls.first.method, 'showUpdateAvailableNotification');
        expect(calls.first.arguments, {
          'version': '4.4.0',
          'title': 'OH Player v4.4.0',
          'body': 'Update ready',
          'isUrgent': true,
        });
      },
    );
  });
}
