import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/vault_pin_crypto.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/audio_extractor_service.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/library/video_actions_sheet.dart';
import 'package:oh_player/ui/vault/private_vault_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeExtractBridge extends OHPlatformBridge {
  String? lastUri;
  String? lastFileName;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<String?> extractAudioTrack({
    required String uri,
    required String outputFileName,
  }) async {
    lastUri = uri;
    lastFileName = outputFileName;
    return 'content://media/external/audio/media/999';
  }
}

class _FakeAudioMediaService extends MediaSourceService {
  _FakeAudioMediaService(super.bridge);

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/track1.mp3',
          title: 'Podcast Ep 1',
          artist: 'Host A',
          album: 'Show',
          durationMs: 120000,
          sizeBytes: 3000000,
          formatBadge: 'MP3',
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/track2.mp3',
          title: 'Podcast Ep 2',
          artist: 'Host A',
          album: 'Show',
          durationMs: 180000,
          sizeBytes: 4000000,
          formatBadge: 'MP3',
        ),
      ];
}

class _PreseededVaultPrefsNotifier extends UserPreferencesNotifier {
  _PreseededVaultPrefsNotifier(this._initial);

  final UserPreferences _initial;
  String? savedNewPin;

  @override
  Future<UserPreferences> build() async => _initial;

  @override
  Future<void> setVaultPin(String pin) async {
    savedNewPin = pin;
    final hash = await VaultPinCrypto.hashPin(pin);
    state = AsyncData(
      (state.value ?? _initial).copyWith(vaultPinHash: hash),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Category 7: Private Vault Security Hardening', () {
    testWidgets(
      'Fail-closed lock triggers when lockedFolders is non-empty without PIN',
      (tester) async {
        const folder = FolderSummary(
          folderId: 'f_secret',
          folderName: 'Private Docs',
          videoCount: 2,
          totalDurationMs: 60000,
          totalSizeBytes: 1000,
          coverUri: null,
          isExcluded: false,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(_FakeExtractBridge()),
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
                  entries: const [],
                  lockedFolders: const [folder],
                  onPlayEntry: (_) {},
                  onRemoveEntry: (_) {},
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(find.text('Set Vault PIN'), findsNothing);
        expect(find.byIcon(Icons.lock_rounded), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Unlock, unhide confirm dialog, locked folders, and Change PIN current-PIN verification',
      (tester) async {
        final initialHash =
            (await tester.runAsync(() => VaultPinCrypto.hashPin('1234')))!;
        final prefsNotifier = _PreseededVaultPrefsNotifier(
          UserPreferences(vaultPinHash: initialHash),
        );
        final removedUris = <String>[];
        final unlockedFolders = <String>[];
        final playedLockedVideos = <String>[];

        final entry = VaultEntry(
          contentUri: 'file:///vault/clip.mp4',
          title: 'Secret Clip',
          durationMs: 45000,
          addedAt: 1000,
        );
        const lockedFolder = FolderSummary(
          folderId: 'f_lock',
          folderName: 'Locked Folder',
          videoCount: 1,
          totalDurationMs: 60000,
          totalSizeBytes: 2048,
          coverUri: null,
          isExcluded: false,
        );
        const lockedVideo = VideoItem(
          id: 77,
          contentUri: 'file:///locked/v1.mp4',
          displayName: 'v1.mp4',
          title: 'Locked Video 1',
          folderId: 'f_lock',
          folderName: 'Locked Folder',
          durationMs: 60000,
          sizeBytes: 2048,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1000,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(_FakeExtractBridge()),
              userPreferencesProvider.overrideWith(() => prefsNotifier),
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
                  lockedFolders: const [lockedFolder],
                  lockedFolderVideos: const [lockedVideo],
                  onPlayEntry: (_) {},
                  onPlayLockedVideo: (v) => playedLockedVideos.add(v.contentUri),
                  onRemoveEntry: removedUris.add,
                  onUnlockFolder: (f) => unlockedFolders.add(f.folderId),
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Unlock with correct PIN (real PBKDF2 yields via Future.delayed)
        await tester.enterText(find.byType(TextField), '1234');
        await tester.tap(find.byIcon(Icons.lock_open_rounded));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (find.text('Locked Folders').evaluate().isNotEmpty) break;
        }
        await tester.pumpAndSettle();

        expect(find.text('Locked Folders'), findsOneWidget);
        expect(find.text('Locked Folder'), findsOneWidget);
        expect(find.text('Locked Video 1'), findsOneWidget);
        expect(find.text('Secret Clip'), findsOneWidget);

        // Tap locked video
        await tester.tap(find.text('Locked Video 1'));
        expect(playedLockedVideos, ['file:///locked/v1.mp4']);

        // Unhide entry requires confirmation (cancel keeps it)
        await tester.tap(find.byTooltip('Restore to Library'));
        await tester.pumpAndSettle();
        expect(find.text('Restore to Library?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(removedUris, isEmpty);

        // Confirm unhide removes it
        await tester.tap(find.byTooltip('Restore to Library'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Restore to Library'));
        await tester.pumpAndSettle();
        expect(removedUris, ['file:///vault/clip.mp4']);

        // Change PIN rejects wrong current PIN
        await tester.tap(find.byTooltip('Change Vault PIN'));
        await tester.pumpAndSettle();
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), '9999');
        await tester.enterText(fields.at(1), '5678');
        await tester.enterText(fields.at(2), '5678');
        await tester.tap(find.widgetWithText(TextButton, 'Change Vault PIN'));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (find.text('Incorrect PIN. Try again.').evaluate().isNotEmpty) {
            break;
          }
        }
        await tester.pumpAndSettle();
        expect(prefsNotifier.savedNewPin, isNull);
        expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);

        // Change PIN succeeds with correct current PIN
        await tester.enterText(fields.at(0), '1234');
        await tester.tap(find.widgetWithText(TextButton, 'Change Vault PIN'));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (prefsNotifier.savedNewPin == '5678') break;
        }
        await tester.pumpAndSettle();
        expect(prefsNotifier.savedNewPin, '5678');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Category 8: Audio & Podcast (8.2, 8.3, 8.4, 8.5)', () {
    test('8.2 & 8.4: playVideoAsAudio + Smart Resume + Sleep Timer + Skip Silence', () async {
      final store = InMemoryOHStore();
      const video = VideoItem(
        id: 10,
        contentUri: 'file:///videos/lecture.mp4',
        displayName: 'lecture.mp4',
        title: 'Dart Architecture Lecture',
        folderId: 'courses',
        folderName: 'Courses',
        durationMs: 600000,
        sizeBytes: 50000000,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1000,
      );
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: video.contentUri,
          title: video.title,
          lastPositionMs: 42000,
          durationMs: 600000,
          savedSpeed: const Value(1.5),
          lastPlayedAt: 1000,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(store),
          platformBridgeProvider.overrideWithValue(_FakeExtractBridge()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(audioPlaybackProvider.notifier);
      await notifier.playVideoAsAudio(
        video,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(
          initialDuration: const Duration(minutes: 10),
        ),
      );

      final s = container.read(audioPlaybackProvider);
      expect(s.activeTrack?.contentUri, video.contentUri);
      expect(s.positionMs, 42000);
      expect(s.speed, 1.5);

      notifier.setSleepTimer(AudioSleepTimerMode.minutes15);
      expect(container.read(audioPlaybackProvider).sleepRemainingSec, 900);
      notifier.setSleepTimer(AudioSleepTimerMode.off);
      expect(container.read(audioPlaybackProvider).hasSleepTimer, isFalse);

      notifier.toggleSkipSilence();
      expect(container.read(audioPlaybackProvider).skipSilenceEnabled, isTrue);
    });

    test('8.3: Audio queue management (add, playNext, reorder, remove, repeat, shuffle)', () async {
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          platformBridgeProvider.overrideWithValue(_FakeExtractBridge()),
        ],
      );
      addTearDown(container.dispose);

      const t1 = AudioItem(
        id: 1,
        contentUri: 'qa://a1.mp3',
        title: 'A1',
        artist: 'X',
        album: 'Y',
        durationMs: 60000,
        sizeBytes: 1000,
        formatBadge: 'MP3',
      );
      const t2 = AudioItem(
        id: 2,
        contentUri: 'qa://a2.mp3',
        title: 'A2',
        artist: 'X',
        album: 'Y',
        durationMs: 60000,
        sizeBytes: 1000,
        formatBadge: 'MP3',
      );
      const t3 = AudioItem(
        id: 3,
        contentUri: 'qa://a3.mp3',
        title: 'A3',
        artist: 'X',
        album: 'Y',
        durationMs: 60000,
        sizeBytes: 1000,
        formatBadge: 'MP3',
      );

      final notifier = container.read(audioPlaybackProvider.notifier);
      await notifier.playTrack(
        t1,
        queue: [t1, t2],
        startIndex: 0,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );
      notifier.playNext(t3);
      expect(
        container.read(audioPlaybackProvider).queue.map((e) => e.title).toList(),
        ['A1', 'A3', 'A2'],
      );

      notifier.cycleRepeatMode();
      expect(container.read(audioPlaybackProvider).repeatMode, AudioRepeatMode.all);
      notifier.cycleRepeatMode();
      expect(container.read(audioPlaybackProvider).repeatMode, AudioRepeatMode.one);
      notifier.toggleShuffle();
      expect(container.read(audioPlaybackProvider).shuffleEnabled, isTrue);

      notifier.removeFromQueue(1);
      expect(
        container.read(audioPlaybackProvider).queue.map((e) => e.title).toList(),
        ['A1', 'A2'],
      );
    });

    test('8.5: AudioExtractorService sanitizes filename and calls bridge', () async {
      final bridge = _FakeExtractBridge();
      final mediaService = _FakeAudioMediaService(bridge);
      const video = VideoItem(
        id: 9,
        contentUri: 'file:///movies/my:cool/video.mp4',
        displayName: 'video.mp4',
        title: 'My: Cool / Lecture .. 1',
        folderId: 'f1',
        folderName: 'Movies',
        durationMs: 60000,
        sizeBytes: 10000,
        width: 1280,
        height: 720,
        mimeType: 'video/mp4',
        dateAddedSec: 1000,
      );

      final out = await AudioExtractorService.extractFromVideo(
        video: video,
        bridge: bridge,
        mediaService: mediaService,
      );
      expect(out, 'content://media/external/audio/media/999');
      expect(bridge.lastFileName?.endsWith('_audio.m4a'), isTrue);
      expect(bridge.lastFileName?.contains('..'), isFalse);
      expect(bridge.lastFileName?.contains('/'), isFalse);
    });

    testWidgets(
      'AudioSectionScreen opens Up-Next Queue sheet and VideoActionsBottomSheet shows audio actions (AR RTL)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _FakeExtractBridge();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider
                  .overrideWithValue(_FakeAudioMediaService(bridge)),
            ],
            child: MaterialApp(
              locale: const Locale('ar'),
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
                    initialDuration: const Duration(seconds: 120),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Podcast Ep 1'));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byType(Dismissible).first);
        await tester.pumpAndSettle();

        // Open Queue sheet
        await tester.tap(find.byIcon(Icons.queue_music_rounded));
        await tester.pumpAndSettle();
        expect(find.text('قائمة التشغيل التالية'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // VideoActionsBottomSheet exposes Play as Audio-Only & Extract Audio
        const sampleVideo = VideoItem(
          id: 5,
          contentUri: 'file:///sample.mp4',
          displayName: 'sample.mp4',
          title: 'Sample Video',
          folderId: 'f1',
          folderName: 'Movies',
          durationMs: 90000,
          sizeBytes: 5000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1000,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(bridge),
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
                body: VideoActionsBottomSheet(
                  video: sampleVideo,
                  onPlay: () {},
                  onPlayAsAudio: () {},
                  onExtractAudio: () {},
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('More options'));
        await tester.pumpAndSettle();
        expect(find.text('Play as Audio-Only'), findsOneWidget);
        expect(find.text('Extract Audio (.m4a)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
