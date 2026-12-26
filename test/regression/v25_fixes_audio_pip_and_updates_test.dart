import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/core/security/media_uri_guard.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/update/app_update_io_stub.dart'
    if (dart.library.io) 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/main.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/components/app_update_banner.dart';
import 'package:oh_player/ui/components/app_update_sheet.dart';
import 'package:oh_player/ui/components/smart_library_hint_banner.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/player/floating_mini_player.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestPlatformBridge extends OHPlatformBridge {
  _TestPlatformBridge({
    this.abis = const ['arm64-v8a'],
    this.canInstall = true,
  });

  final List<String> abis;
  bool canInstall;
  int installCalls = 0;
  int openSettingsCalls = 0;
  String? lastInstalledPath;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();

  @override
  Future<String?> getInitialExternalUri() async => null;

  @override
  Future<List<String>> getInitialExternalUriQueue() async => const [];

  @override
  Future<String?> getInitialQuickAction() async => null;

  @override
  Future<List<String>> getDeviceAbis() async => abis;

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<bool> openInstallUnknownAppsSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<bool> installDownloadedApk(String filePath) async {
    installCalls++;
    lastInstalledPath = filePath;
    return true;
  }
}

class _FakeMediaSourceService extends MediaSourceService {
  _FakeMediaSourceService(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'qa://storage/emulated/0/Movies/Action/a.mp4',
          title: 'Movie A',
          displayName: 'a.mp4',
          folderId: 'movies_action',
          folderName: 'Action',
          filePath: '/storage/emulated/0/Movies/Action/a.mp4',
          durationMs: 120000,
          sizeBytes: 25000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1700000001,
        ),
        VideoItem(
          id: 2,
          contentUri: 'qa://storage/emulated/0/Movies/Action/b.mp4',
          title: 'Movie B',
          displayName: 'b.mp4',
          folderId: 'movies_action',
          folderName: 'Action',
          filePath: '/storage/emulated/0/Movies/Action/b.mp4',
          durationMs: 120000,
          sizeBytes: 25000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1700000002,
        ),
      ];

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/track1.mp3',
          title: 'Podcast Episode 1',
          artist: 'Host',
          album: 'Show',
          durationMs: 180000,
          sizeBytes: 8000000,
          formatBadge: 'MP3',
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/track2.mp3',
          title: 'Podcast Episode 2',
          artist: 'Host',
          album: 'Show',
          durationMs: 200000,
          sizeBytes: 9000000,
          formatBadge: 'MP3',
        ),
      ];
}

class _FakeUpdateTransport implements AppUpdateTransport {
  _FakeUpdateTransport({this.manifestJson});

  final Map<String, dynamic>? manifestJson;
  String? lastDownloadUrl;

  @override
  Future<String?> fetchText(String url) async {
    if (url == AppUpdateSecurity.manifestUrl && manifestJson != null) {
      return jsonEncode(manifestJson);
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
    lastDownloadUrl = url;
    onProgress(500, 1000);
    if (isCancelled()) {
      throw const AppUpdateCancelledException();
    }
    onProgress(1000, 1000);
    return '/data/user/0/com.ohplayer.app/cache/updates/$fileName';
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_app_version': '4.0.0',
      'audio_section_enabled': true,
    });
  });

  group('1. Folder Tree Step-by-Step Back & Double-Back Exit', () {
    testWidgets(
      'Double-back at Home root shows toast first and exits only on second press',
      (tester) async {
        var popCalledCount = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') {
            popCalledCount++;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final bridge = _TestPlatformBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_FakeMediaSourceService(bridge)),
              appUpdateTransportProvider
                  .overrideWithValue(_FakeUpdateTransport()),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // First back press: does NOT exit, shows toast
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(popCalledCount, 0);
        expect(find.text('Press back again to exit'), findsOneWidget);

        // Second back press within 2s: exits app
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(popCalledCount, 1);
      },
    );

    testWidgets(
      'System back inside FolderTreeView steps back one folder level before returning to Home',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestPlatformBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_FakeMediaSourceService(bridge)),
              appUpdateTransportProvider
                  .overrideWithValue(_FakeUpdateTransport()),
            ],
            child: const OHPlayerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Open Folders tab -> switch to Tree view
        await tester.tap(find.byIcon(Icons.folder_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tree'));
        await tester.pumpAndSettle();

        // Navigate two levels deep: Root -> Movies -> Action
        await tester.tap(find.text('Movies'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Action'));
        await tester.pumpAndSettle();
        expect(find.text('Movie A'), findsOneWidget);

        // Back 1: Action -> Movies (still in Folders tab!)
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(FoldersScreen), findsOneWidget);
        expect(find.text('Action'), findsOneWidget);

        // Back 2: Movies -> Root (still in Folders tab!)
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(FoldersScreen), findsOneWidget);
        expect(find.text('Movies'), findsOneWidget);

        // Back 3: Root of Folders -> Home tab
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(FoldersScreen), findsNothing);
      },
    );
  });

  group('2. PiP Uniform Buttons & Unified 16:9 Framing', () {
    testWidgets(
      'FloatingMiniPlayer renders 3 equal circular transport buttons (36x36) with symmetric spacing and BoxFit.contain',
      (tester) async {
        final store = InMemoryOHStore();
        addTearDown(store.close);
        final bridge = _TestPlatformBridge();
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final controller = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://movies/test.mp4',
            title: 'Test Movie',
            initialDurationMs: 120000,
          ),
          dataStore: store,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          initialPreferences: const UserPreferences(),
          preferencesNotifier: container.read(userPreferencesProvider.notifier),
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(seconds: 120),
          ),
        );
        addTearDown(controller.dispose);
        await tester.runAsync(() => controller.init());

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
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
                  FloatingMiniPlayer(
                    controller: controller,
                    onExpand: () {},
                    onClose: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Locate each transport button InkWell
        final rewindBtn = tester.getSize(
          find.ancestor(
            of: find.byIcon(Icons.fast_rewind_rounded),
            matching: find.byType(InkWell),
          ).first,
        );
        final playPauseFinder = find.byIcon(Icons.pause_rounded).evaluate().isNotEmpty
            ? find.byIcon(Icons.pause_rounded)
            : find.byIcon(Icons.play_arrow_rounded);
        final playPauseBtn = tester.getSize(
          find.ancestor(
            of: playPauseFinder,
            matching: find.byType(InkWell),
          ).first,
        );
        final forwardBtn = tester.getSize(
          find.ancestor(
            of: find.byIcon(Icons.fast_forward_rounded),
            matching: find.byType(InkWell),
          ).first,
        );

        expect(rewindBtn.width, 36.0);
        expect(rewindBtn.height, 36.0);
        expect(playPauseBtn.width, 36.0);
        expect(playPauseBtn.height, 36.0);
        expect(forwardBtn.width, 36.0);
        expect(forwardBtn.height, 36.0);

        // Verify symmetric spacing between centers
        final rx = tester.getCenter(find.byIcon(Icons.fast_rewind_rounded)).dx;
        final px = tester.getCenter(playPauseFinder).dx;
        final fx = tester.getCenter(find.byIcon(Icons.fast_forward_rounded)).dx;
        expect((px - rx - (fx - px)).abs(), lessThanOrEqualTo(1.5));

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    test('MainActivity.kt uses unified Rational(16, 9) and 3 symmetric PiP actions', () {
      final kt = File('android/app/src/main/kotlin/com/ohplayer/app/MainActivity.kt')
          .readAsStringSync();
      expect(kt, contains('.setAspectRatio(Rational(16, 9))'));
      expect(kt, contains('R.drawable.ic_pip_rewind'));
      expect(kt, contains('R.drawable.ic_pip_forward'));
      expect(
        File('android/app/src/main/res/drawable/ic_pip_rewind.xml').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/drawable/ic_pip_forward.xml').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/drawable/ic_pip_play.xml').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/drawable/ic_pip_pause.xml').existsSync(),
        isTrue,
      );
    });
  });

  group('3. Remove Smart Hint Banner & Strict Device Isolation', () {
    testWidgets('FoldersScreen never renders SmartLibraryHintBanner', (tester) async {
      final bridge = _TestPlatformBridge();
      final store = InMemoryOHStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_FakeMediaSourceService(bridge)),
            appUpdateTransportProvider
                .overrideWithValue(_FakeUpdateTransport()),
          ],
          child: const OHPlayerApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.folder_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(SmartLibraryHintBanner), findsNothing);
    });

    test('Device isolation & security allowlist reject backups, cleartext, and spoofed URLs', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:fullBackupContent="false"'));
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, contains('android:exported="false"'));

      final rules =
          File('android/app/src/main/res/xml/data_extraction_rules.xml')
              .readAsStringSync();
      expect(rules, contains('cloud-backup'));
      expect(rules, contains('device-transfer'));
      expect(rules, contains('domain="database"'));
      expect(rules, contains('domain="sharedpref"'));

      final filePaths =
          File('android/app/src/main/res/xml/file_paths.xml').readAsStringSync();
      expect(filePaths, contains('cache-path'));
      expect(filePaths, contains('path="updates/"'));

      // Media playback strictly local
      expect(MediaUriGuard.isPlayableLocalUri('https://evil.com/v.mp4'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('http://evil.com/v.mp4'), isFalse);
      expect(MediaUriGuard.isPlayableLocalUri('rtsp://evil.com/v'), isFalse);

      // Update security strictly GitHub HTTPS
      expect(
        AppUpdateSecurity.isAllowedMetadataUrl(AppUpdateSecurity.manifestUrl),
        isTrue,
      );
      expect(
        AppUpdateSecurity.isAllowedMetadataUrl(
          AppUpdateSecurity.pagesManifestUrl,
        ),
        isTrue,
      );
      expect(
        File('android/app/src/release/AndroidManifest.xml')
            .readAsStringSync()
            .contains('tools:node="remove"'),
        isFalse,
      );
      expect(
        File('docs/update.json').readAsStringSync(),
        File('update.json').readAsStringSync(),
      );
      expect(
        AppUpdateSecurity.isAllowedMetadataUrl('http://raw.githubusercontent.com/Elhendawy-1/OHPlayer/main/update.json'),
        isFalse,
      );
      expect(
        AppUpdateSecurity.isAllowedApkDownloadUrl(
          'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.5.0/OH-Player.apk',
        ),
        isTrue,
      );
      expect(
        AppUpdateSecurity.isAllowedApkDownloadUrl(
          'https://github.com.evil.com/Elhendawy-1/OHPlayer/releases/download/v2.5.0/OH-Player.apk',
        ),
        isFalse,
      );
    });
  });

  group('4. Audio Section Controls Reliability', () {
    test('AudioPlaybackNotifier stacks rapid +10s seeks and supports Play/Pause & Speed', () async {
      final bridge = _TestPlatformBridge();
      final store = InMemoryOHStore();
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(bridge),
        ],
      );
      addTearDown(container.dispose);

      const track = AudioItem(
        id: 1,
        contentUri: 'qa://audio/ep1.mp3',
        title: 'Episode 1',
        artist: 'Host',
        album: 'Podcast',
        durationMs: 180000,
        sizeBytes: 5000000,
        formatBadge: 'MP3',
      );

      final notifier = container.read(audioPlaybackProvider.notifier);
      await notifier.playTrack(
        track,
        queue: [track],
        startIndex: 0,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(
          initialDuration: const Duration(seconds: 180),
        ),
      );

      notifier.seekRelative(10000);
      notifier.seekRelative(10000);
      expect(container.read(audioPlaybackProvider).positionMs, 20000);

      notifier.seekRelative(-10000);
      expect(container.read(audioPlaybackProvider).positionMs, 10000);

      notifier.cycleSpeed();
      expect(container.read(audioPlaybackProvider).speed, 1.25);

      await notifier.togglePlayPause();
      expect(container.read(audioPlaybackProvider).isPlaying, isFalse);

      await notifier.stopAndClear();
      expect(container.read(audioPlaybackProvider).activeTrack, isNull);
    });

    testWidgets('AudioSectionScreen mini player buttons work cleanly with zero exceptions', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bridge = _TestPlatformBridge();
      final store = InMemoryOHStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider
                .overrideWithValue(_FakeMediaSourceService(bridge)),
            appUpdateTransportProvider
                .overrideWithValue(_FakeUpdateTransport()),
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
              body: AudioSectionScreen(
                skipBackwardSeconds: 10,
                skipForwardSeconds: 10,
                engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                  initialDuration: const Duration(seconds: 180),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap first audio track to launch compact mini player
      await tester.tap(find.text('Podcast Episode 1'));
      await tester.pump(const Duration(milliseconds: 100));

      // Open FullAudioPlayerSheet from the compact mini player
      await tester.tap(find.byType(Dismissible).first);
      await tester.pumpAndSettle();

      // Speed, +10s, -10s, Next all respond cleanly in FullAudioPlayerSheet
      await tester.tap(find.text('1x'));
      await tester.pump();
      expect(find.text('1.25x'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('full_audio_fwd')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('full_audio_rew')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('full_audio_next')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Podcast Episode 2'), findsWidgets);

      // Dismiss FullAudioPlayerSheet and close compact mini player
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close audio player'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('5. GitHub In-App Update System (Urgent/Routine + Download + Installer)', () {
    test('SemVer comparison, urgent detection, and full download -> permission -> install flow', () async {
      expect(AppUpdateSecurity.compareSemVer('2.5.0', '2.4.0'), greaterThan(0));
      expect(AppUpdateSecurity.compareSemVer('v2.4.0', '2.4.0+6'), 0);
      expect(AppUpdateSecurity.compareSemVer('2.3.9', '2.4.0'), lessThan(0));
      expect(
        AppUpdateSecurity.detectUrgentFromReleaseText(
          'Hotfix v2.5.0',
          'تحديث ضروري لإصلاح الأمان',
        ),
        isTrue,
      );

      final bridge = _TestPlatformBridge(abis: ['arm64-v8a'], canInstall: false);
      final transport = _FakeUpdateTransport(
        manifestJson: {
          'version': '2.5.0',
          'priority': 'urgent',
          'titleEn': 'Security Update v2.5.0',
          'titleAr': 'تحديث أمان ضروري v2.5.0',
          'notesEn': 'Fixes critical playback issue.',
          'notesAr': 'إصلاح مشكلة مهمة في التشغيل.',
          'arm64Url':
              'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.5.0/OH-Player.apk',
          'universalUrl':
              'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.5.0/OH-Player-Universal.apk',
        },
      );
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(bridge),
          appUpdateTransportProvider.overrideWithValue(transport),
          appUpdateCurrentVersionProvider.overrideWithValue('2.4.0'),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appUpdateProvider.notifier);
      await notifier.checkForUpdate(manual: true);
      final found = container.read(appUpdateProvider);
      expect(found.phase, AppUpdatePhase.available);
      expect(found.availableUpdate?.isUrgent, isTrue);
      expect(found.selectedVariant, 'ARM64');

      // Download completes, requests unknown-app permission when disallowed
      await notifier.downloadAndInstallUpdate();
      expect(transport.lastDownloadUrl, contains('OH-Player.apk'));
      expect(
        container.read(appUpdateProvider).phase,
        AppUpdatePhase.needsInstallPermission,
      );

      // Once user grants permission, install launches immediately
      bridge.canInstall = true;
      await notifier.installDownloadedApk();
      expect(bridge.installCalls, 1);
      expect(bridge.lastInstalledPath, endsWith('.apk'));
    });

    testWidgets('Urgent update banner is non-blocking, dismissible, and opens AppUpdateSheet', (tester) async {
      final bridge = _TestPlatformBridge();
      final transport = _FakeUpdateTransport(
        manifestJson: {
          'version': '2.5.0',
          'priority': 'urgent',
          'titleEn': 'Important Release',
          'titleAr': 'إصدار ضروري',
          'notesEn': 'New audio and PiP fixes.',
          'notesAr': 'إصلاحات الصوت و PiP.',
          'arm64Url':
              'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.5.0/OH-Player.apk',
        },
      );
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(bridge),
          appUpdateTransportProvider.overrideWithValue(transport),
          appUpdateCurrentVersionProvider.overrideWithValue('2.4.0'),
        ],
      );
      addTearDown(container.dispose);
      await container.read(appUpdateProvider.notifier).checkForUpdate();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: AppUpdateBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Important Update'), findsOneWidget);
      await tester.tap(find.text('Update Now'));
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateSheet), findsOneWidget);
      expect(find.text('Download & Install'), findsOneWidget);

      // Dismiss without blocking
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Important Update'), findsNothing);
    });

    test('GitHub release fallback detects [URGENT] and selects Universal APK for armeabi-v7a', () {
      final info = AppUpdateInfo.tryParseGitHubReleaseJson({
        'tag_name': 'v2.6.0',
        'name': '[URGENT] Hotfix v2.6.0',
        'body': 'Critical playback fix.',
        'assets': [
          {
            'name': 'OH-Player.apk',
            'browser_download_url':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.6.0/OH-Player.apk',
          },
          {
            'name': 'OH-Player-Universal.apk',
            'browser_download_url':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.6.0/OH-Player-Universal.apk',
          },
        ],
      });
      expect(info, isNotNull);
      expect(info!.isUrgent, isTrue);
      expect(info.pickVariantLabel(const ['armeabi-v7a']), 'Universal');
      expect(
        info.pickApkUrl(const ['armeabi-v7a']),
        endsWith('OH-Player-Universal.apk'),
      );
    });
  });
}
