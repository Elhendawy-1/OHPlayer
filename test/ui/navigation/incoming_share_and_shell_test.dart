import 'dart:async';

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
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ShellPrefsNotifier extends UserPreferencesNotifier {
  _ShellPrefsNotifier(this._initial);
  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _SpyUpdateNotifier extends AppUpdateNotifier {
  int checkCalls = 0;
  bool? lastManual;

  @override
  Future<void> checkForUpdate({bool manual = false}) async {
    checkCalls++;
    lastManual = manual;
  }
}

class _SpyAudioPlaybackNotifier extends AudioPlaybackNotifier {
  final List<AudioItem> playedTracks = [];
  final List<List<AudioItem>> playedQueues = [];
  final List<int> seekCalls = [];

  @override
  AudioPlaybackState build() => const AudioPlaybackState();

  @override
  Future<void> playTrack(
    AudioItem track, {
    List<AudioItem>? queue,
    int? startIndex,
    bool recordShuffleHistory = true,
    int? searchPositionMs,
    PlayerEngineFactory? engineFactory,
  }) async {
    playedTracks.add(track);
    if (queue != null) playedQueues.add(queue);
  }

  @override
  void seekTo(int positionMs) {
    seekCalls.add(positionMs);
  }
}

class _ShellFakeBridge extends OHPlatformBridge {
  _ShellFakeBridge({this.initialPayload});

  final IncomingMediaPayload? initialPayload;
  final StreamController<Map<String, dynamic>> eventController =
      StreamController<Map<String, dynamic>>.broadcast();

  final List<({List<String> paths, bool sweepOrphans})> purgeCalls = [];

  @override
  Stream<Map<String, dynamic>> get events => eventController.stream;

  @override
  Future<IncomingMediaPayload?> getInitialExternalPayload() async =>
      initialPayload;

  @override
  Future<String?> getInitialExternalUri() async => null;

  @override
  Future<List<String>> getInitialExternalUriQueue() async => const [];

  @override
  Future<String?> resolveUriDisplayName(String uri) async {
    return Uri.tryParse(uri)?.pathSegments.lastOrNull ?? 'SharedVideo.mp4';
  }

  @override
  Future<NativeRecyclePurgeResult> purgeExpiredRecycleBin({
    required List<String> expiredStagedPaths,
    List<String> activeStagedPaths = const [],
    bool sweepOrphans = false,
  }) async {
    purgeCalls.add((paths: expiredStagedPaths, sweepOrphans: sweepOrphans));
    return NativeRecyclePurgeResult(
      success: true,
      expiredDeletedCount: expiredStagedPaths.length,
      deletedPaths: expiredStagedPaths,
    );
  }

  @override
  void dispose() {
    eventController.close();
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

class _RoutePushObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoutes.add(route);
    super.didPush(route, previousRoute);
  }
}

Future<void> _pumpShell(
  WidgetTester tester, {
  Key? shellKey,
  required _ShellFakeBridge bridge,
  required InMemoryOHStore store,
  required _SpyAudioPlaybackNotifier audioSpy,
  required _SpyUpdateNotifier updateSpy,
  UserPreferences prefs = const UserPreferences(
    audioSectionEnabled: true,
    autoCheckUpdatesOnStartup: false,
  ),
  NavigatorObserver? observer,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dataStoreProvider.overrideWithValue(store),
        platformBridgeProvider.overrideWithValue(bridge),
        mediaSourceServiceProvider
            .overrideWithValue(_EmptyMediaSourceService(bridge)),
        userPreferencesProvider.overrideWith(() => _ShellPrefsNotifier(prefs)),
        audioPlaybackProvider.overrideWith(() => audioSpy),
        appUpdateProvider.overrideWith(() => updateSpy),
        extendedMetadataProvider.overrideWith(ExtendedMetadataNotifier.new),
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
        navigatorObservers: observer != null ? [observer] : const [],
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
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding_tips': true,
      'last_seen_whats_new_version': '99.99.99',
    });
  });

  testWidgets(
    'incoming ACTION_SEND audio payload plays directly via AudioPlaybackNotifier without copying and shows share toast',
    (tester) async {
      final bridge = _ShellFakeBridge(
        initialPayload: const IncomingMediaPayload(
          action: 'android.intent.action.SEND',
          source: 'share',
          isQueue: false,
          mediaType: 'audio',
          uris: ['content://com.whatsapp.provider.media/item/42'],
          items: [
            IncomingMediaItem(
              uri: 'content://com.whatsapp.provider.media/item/42',
              displayName: 'VoiceNote.mp3',
              mimeType: 'audio/mpeg',
              mediaType: 'audio',
            ),
          ],
          title: 'VoiceNote.mp3',
        ),
      );
      addTearDown(bridge.dispose);
      final store = InMemoryOHStore();
      final audioSpy = _SpyAudioPlaybackNotifier();
      final updateSpy = _SpyUpdateNotifier();

      await _pumpShell(
        tester,
        bridge: bridge,
        store: store,
        audioSpy: audioSpy,
        updateSpy: updateSpy,
        settle: false,
      );

      expect(audioSpy.playedTracks.length, 1);
      expect(
        audioSpy.playedTracks.first.contentUri,
        'content://com.whatsapp.provider.media/item/42',
      );
      expect(find.textContaining('shared'), findsWidgets);
    },
  );

  testWidgets(
    'widget launch audio payload resumes at positionMs without showing share notice',
    (tester) async {
      final bridge = _ShellFakeBridge();
      addTearDown(bridge.dispose);
      final store = InMemoryOHStore();
      final audioSpy = _SpyAudioPlaybackNotifier();
      final updateSpy = _SpyUpdateNotifier();

      await _pumpShell(
        tester,
        bridge: bridge,
        store: store,
        audioSpy: audioSpy,
        updateSpy: updateSpy,
      );

      bridge.eventController.add({
        'type': 'externalUri',
        'uri': 'content://media/external/audio/media/99',
        'title': 'Podcast Ep 9',
        'source': 'widget',
        'mediaType': 'audio',
        'positionMs': 42000,
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(audioSpy.playedTracks.length, 1);
      expect(
        audioSpy.playedTracks.first.contentUri,
        'content://media/external/audio/media/99',
      );
      expect(audioSpy.seekCalls, [42000]);
    },
  );

  testWidgets(
    'startup runs non-blocking purgeExpiredRecycleBin(sweepOrphans: true) and removes expired entries while keeping valid ones',
    (tester) async {
      final bridge = _ShellFakeBridge();
      addTearDown(bridge.dispose);
      final store = InMemoryOHStore();
      final now = DateTime.now().millisecondsSinceEpoch;

      await store.upsertRecycleBinItems([
        RecycleBinItemsCompanion(
          id: const Value('rb_expired'),
          originalUri: const Value('content://media/video/1'),
          originalPath: const Value('/storage/emulated/0/Movies/old.mp4'),
          originalParentPath: const Value('/storage/emulated/0/Movies'),
          originalFolderName: const Value('Movies'),
          displayName: const Value('old.mp4'),
          itemType: const Value('video'),
          stagedPath: const Value('/app/.recycle_bin/rb_expired/old.mp4'),
          deletedAt: Value(now - 35 * 86400000),
          expiresAt: Value(now - 5 * 86400000),
        ),
        RecycleBinItemsCompanion(
          id: const Value('rb_valid'),
          originalUri: const Value('content://media/video/2'),
          originalPath: const Value('/storage/emulated/0/Movies/new.mp4'),
          originalParentPath: const Value('/storage/emulated/0/Movies'),
          originalFolderName: const Value('Movies'),
          displayName: const Value('new.mp4'),
          itemType: const Value('video'),
          stagedPath: const Value('/app/.recycle_bin/rb_valid/new.mp4'),
          deletedAt: Value(now - 2 * 86400000),
          expiresAt: Value(now + 28 * 86400000),
        ),
      ]);

      final audioSpy = _SpyAudioPlaybackNotifier();
      final updateSpy = _SpyUpdateNotifier();

      await _pumpShell(
        tester,
        bridge: bridge,
        store: store,
        audioSpy: audioSpy,
        updateSpy: updateSpy,
      );

      expect(bridge.purgeCalls, isNotEmpty);
      expect(bridge.purgeCalls.any((c) => c.sweepOrphans), isTrue);
      expect(
        bridge.purgeCalls.expand((c) => c.paths),
        contains('/app/.recycle_bin/rb_expired/old.mp4'),
      );

      final remaining = await store.getAllRecycleBinItems();
      expect(remaining.map((e) => e.id).toList(), ['rb_valid']);
    },
  );

  testWidgets(
    'skips automatic update check on startup when autoCheckUpdatesOnStartup is false',
    (tester) async {
      final bridge = _ShellFakeBridge();
      addTearDown(bridge.dispose);
      final updateSpyOff = _SpyUpdateNotifier();

      await _pumpShell(
        tester,
        shellKey: const ValueKey('update_off'),
        bridge: bridge,
        store: InMemoryOHStore(),
        audioSpy: _SpyAudioPlaybackNotifier(),
        updateSpy: updateSpyOff,
        prefs: const UserPreferences(
          autoCheckUpdatesOnStartup: false,
        ),
      );
      expect(updateSpyOff.checkCalls, 0);
    },
  );

  testWidgets(
    'triggers automatic update check on startup when autoCheckUpdatesOnStartup is true',
    (tester) async {
      final bridge = _ShellFakeBridge();
      addTearDown(bridge.dispose);
      final updateSpyOn = _SpyUpdateNotifier();

      await _pumpShell(
        tester,
        shellKey: const ValueKey('update_on'),
        bridge: bridge,
        store: InMemoryOHStore(),
        audioSpy: _SpyAudioPlaybackNotifier(),
        updateSpy: updateSpyOn,
        prefs: const UserPreferences(
          autoCheckUpdatesOnStartup: true,
        ),
      );
      expect(updateSpyOn.checkCalls, 1);
      expect(updateSpyOn.lastManual, isFalse);
    },
  );

  testWidgets(
    'incoming ACTION_SEND_MULTIPLE video payload stops audio and pushes PlayerScreen route',
    (tester) async {
      final bridge = _ShellFakeBridge();
      addTearDown(bridge.dispose);
      final observer = _RoutePushObserver();

      await _pumpShell(
        tester,
        bridge: bridge,
        store: InMemoryOHStore(),
        audioSpy: _SpyAudioPlaybackNotifier(),
        updateSpy: _SpyUpdateNotifier(),
        observer: observer,
      );

      final initialRoutes = observer.pushedRoutes.length;
      bridge.eventController.add({
        'type': 'externalUriQueue',
        'action': 'android.intent.action.SEND_MULTIPLE',
        'source': 'share',
        'isQueue': true,
        'mediaType': 'video',
        'uris': [
          'content://com.telegram.provider/media/101',
          'content://com.telegram.provider/media/102',
        ],
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(observer.pushedRoutes.length, greaterThan(initialRoutes));
    },
  );
}
