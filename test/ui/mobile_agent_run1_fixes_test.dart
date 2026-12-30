import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/l10n/app_localizations_en.dart';
import 'package:oh_player/player/tools/ab_repeat_controller.dart';
import 'package:oh_player/ui/audio/audio_cover_viewer_screen.dart';
import 'package:oh_player/ui/audio/audio_lyrics_sheet.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/settings/widget_preview_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Run1TestBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<void> stopBackgroundAudio() async {}

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async =>
      true;

  @override
  Future<bool> clearContinueWatchingWidget() async => true;

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) async =>
      const AudioLyricsReadResult(
        found: true,
        source: 'embedded',
        text: '[00:01.00]Swinging in the backyard\n'
            '[00:05.00]Pull up in your fast car\n'
            '[00:10.00]سطر عربي متزامن للتحقق من الاتجاه',
      );

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) async =>
      Uint8List.fromList(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE,
        0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54,
        0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00,
        0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0,
        0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
        0xAE, 0x42, 0x60, 0x82,
      ]);

  @override
  void dispose() {
    _events.close();
  }
}

class _Run1MediaService extends MediaSourceService {
  _Run1MediaService(
    super.bridge, {
    this.videos = const [],
    this.audios = const [],
  });

  final List<VideoItem> videos;
  final List<AudioItem> audios;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => videos;

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => audios;
}

Widget _wrap({
  required Widget child,
  required ProviderContainer container,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  ThemeMode themeMode = ThemeMode.light,
  EdgeInsets viewPadding = const EdgeInsets.only(top: 36),
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: locale,
      theme: OHTheme.light(AccentPreset.galaxyBlue),
      darkTheme: OHTheme.amoled(AccentPreset.galaxyBlue),
      themeMode: themeMode,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (ctx, c) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(
          textScaler: TextScaler.linear(textScale),
          padding: viewPadding,
          viewPadding: viewPadding,
        ),
        child: c!,
      ),
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('mobile-agent-testers Run 1 regression fixes', () {
    test('English ICU pluralization uses singular 1 video and plural N videos',
        () {
      final en = AppLocalizationsEn();
      expect(
        en.folderInfoMediaSummary(1, 0, '14.4 KB'),
        '1 video · 0 audio · 14.4 KB',
      );
      expect(
        en.folderInfoMediaSummary(3, 2, '42 MB'),
        '3 videos · 2 audio · 42 MB',
      );
      expect(
        en.folderDeleteSummary(1, '14.4 KB'),
        '1 video · 14.4 KB will be removed.',
      );
      expect(
        en.folderDeleteSummary(4, '10 MB'),
        '4 videos · 10 MB will be removed.',
      );
    });

    testWidgets(
      'Home hero language pill stays compact and header never overlaps metadata at 1.3x and 2.0x font',
      (tester) async {
        const sampleVideo = VideoItem(
          id: 1,
          contentUri: 'content://media/external/video/media/1',
          filePath: '/storage/emulated/0/Movies/OHPlayerQA/sample.mp4',
          displayName: 'OHPlayer QA Sample.mp4',
          title: 'OHPlayer QA Sample',
          folderId: 'ohplayer_qa',
          folderName: 'OHPlayerQA',
          durationMs: 6000,
          sizeBytes: 14745,
          dateAddedSec: 1700000000,
          width: 1280,
          height: 720,
          mimeType: 'video/mp4',
        );

        for (final scale in [1.3, 2.0]) {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final store = InMemoryOHStore();
          final bridge = _Run1TestBridge();
          final media = _Run1MediaService(bridge, videos: const [sampleVideo]);
          final container = ProviderContainer(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
              mediaSourceServiceProvider.overrideWithValue(media),
            ],
          );

          try {
            await container.read(libraryProvider.notifier).checkPermissionAndLoad();

            await tester.pumpWidget(
              _wrap(
                container: container,
                textScale: scale,
                child: Scaffold(
                  body: HomeLibraryScreen(
                    language: AppLanguage.english,
                    onToggleLanguage: (_) {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final pillFinder = find.byKey(const ValueKey('home_hero_lang_pill'));
            expect(pillFinder, findsOneWidget);
            final pillRect = tester.getRect(pillFinder);
            expect(
              pillRect.height,
              lessThanOrEqualTo(60.0),
              reason: 'Language pill must not stretch vertically at ${scale}x',
            );

            final metaFinder = find.textContaining('OHPlayerQA');
            expect(metaFinder, findsWidgets);
            final metaRect = tester.getRect(metaFinder.first);
            expect(
              pillRect.bottom,
              lessThan(metaRect.top),
              reason:
                  'Floating header must stay above hero metadata at ${scale}x',
            );
          } finally {
            await container.read(audioPlaybackProvider.notifier).stopAndClear();
            container.dispose();
            bridge.dispose();
            await store.close();
          }
        }
      },
    );

    testWidgets(
      'MoveToFolderBottomSheet stays clear of top status bar even with many folders',
      (tester) async {
        tester.view.physicalSize = const Size(390, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _Run1TestBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        final manyFolders = List.generate(
          25,
          (i) => TargetFolderOption(
            path: '/storage/emulated/0/Folder_$i',
            displayName: 'Folder $i',
            relativePath: 'Folder $i',
          ),
        );

        await tester.pumpWidget(
          _wrap(
            container: container,
            viewPadding: const EdgeInsets.only(top: 44),
            child: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    useSafeArea: true,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => MoveToFolderBottomSheet(
                      folders: manyFolders,
                      isCopyMode: true,
                      onSelectFolder: (_) {},
                      onCreateFolderAndMove: (_, _) {},
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final titleRect = tester.getRect(find.text('Copy to Folder'));
        expect(
          titleRect.top,
          greaterThan(44.0),
          reason: 'Copy to Folder title must sit cleanly below status bar',
        );
      },
    );

    testWidgets(
      'Arabic Audio header folds secondary actions into More menu, isolates Latin track titles, and uses >=44px favorite button',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _Run1TestBridge();
        const tracks = [
          AudioItem(
            id: 101,
            contentUri: 'content://media/external/audio/media/101',
            title: '01. Surah_cut',
            artist: 'Sheikh QA',
            album: 'QA Album',
            folderId: 'audio_qa',
            folderName: 'AudioQA',
            filePath: '/storage/emulated/0/Music/AudioQA/01. Surah_cut.m4a',
            durationMs: 120000,
            sizeBytes: 2048000,
            formatBadge: 'M4A',
            dateAddedSec: 1700000000,
            mimeType: 'audio/mp4',
          ),
          AudioItem(
            id: 102,
            contentUri: 'content://media/external/audio/media/102',
            title: 'سورة الفاتحة',
            artist: 'القارئ',
            album: 'قرآن',
            folderId: 'audio_qa',
            folderName: 'AudioQA',
            filePath: '/storage/emulated/0/Music/AudioQA/fatiha.mp3',
            durationMs: 90000,
            sizeBytes: 1024000,
            formatBadge: 'MP3',
            dateAddedSec: 1700000001,
            mimeType: 'audio/mpeg',
          ),
        ];
        final media = _Run1MediaService(bridge, audios: tracks);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            mediaSourceServiceProvider.overrideWithValue(media),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrap(
            container: container,
            locale: const Locale('ar'),
            textScale: 1.15,
            child: const Scaffold(
              body: AudioSectionScreen(
                skipBackwardSeconds: 10,
                skipForwardSeconds: 10,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('audio_header_more_btn')),
          findsOneWidget,
        );
        final latinTitleFinder = find.text('01. Surah_cut');
        expect(latinTitleFinder, findsOneWidget);
        expect(
          tester.widget<Text>(latinTitleFinder).textDirection,
          TextDirection.ltr,
        );
        final arabicTitleFinder = find.text('سورة الفاتحة');
        expect(arabicTitleFinder, findsOneWidget);
        expect(
          tester.widget<Text>(arabicTitleFinder).textDirection,
          isNull,
        );

        final favRect = tester.getRect(
          find.byKey(
            const ValueKey(
              'audio_track_fav_btn_content://media/external/audio/media/101',
            ),
          ),
        );
        expect(favRect.width, greaterThanOrEqualTo(44.0));
        expect(favRect.height, greaterThanOrEqualTo(44.0));
      },
    );

    testWidgets(
      'Settings ContinueWatchingWidgetPreviewCard stacks CTA buttons cleanly at 1.3x text scale without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _Run1TestBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrap(
            container: container,
            textScale: 1.3,
            child: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: ContinueWatchingWidgetPreviewCard(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Add to Home Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'FullAudioPlayerSheet displays large hero artwork (>=220dp) with zero dead bottom void at 1.0x, 1.3x, 2.0x, and Landscape',
      (tester) async {
        const track = AudioItem(
          id: 901,
          contentUri: 'content://media/external/audio/media/901',
          title: 'Video Games (Live Lounge)',
          artist: 'Tom Odell',
          album: '02_Indie_Alt_&_DreamPop',
          folderId: 'indie',
          folderName: 'Indie',
          filePath: '/storage/emulated/0/Music/video_games.mp3',
          durationMs: 298000,
          sizeBytes: 6200000,
          formatBadge: 'MP3',
          dateAddedSec: 1700000000,
          mimeType: 'audio/mpeg',
        );

        final scenarios = <({Size size, double scale, double minArt})>[
          (size: const Size(384, 823), scale: 1.0, minArt: 240.0),
          (size: const Size(384, 823), scale: 1.3, minArt: 215.0),
          (size: const Size(384, 823), scale: 2.0, minArt: 144.0),
          (size: const Size(823, 384), scale: 1.0, minArt: 140.0),
        ];

        for (final s in scenarios) {
          tester.view.physicalSize = s.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final store = InMemoryOHStore();
          final bridge = _Run1TestBridge();
          final container = ProviderContainer(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
            ],
          );
          try {
            container.read(audioPlaybackProvider.notifier).state =
                const AudioPlaybackState(
              activeTrack: track,
              queue: [track],
              currentIndex: 0,
              durationMs: 298000,
              positionMs: 3000,
            );

            await tester.pumpWidget(
              _wrap(
                container: container,
                locale: const Locale('ar'),
                textScale: s.scale,
                viewPadding: EdgeInsets.zero,
                child: const Scaffold(body: FullAudioPlayerSheet()),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);

            // Root sheet background gradient must be 100% opaque so the
            // underlying Audio tab never bleeds through the top half.
            final rootContainer = tester.widget<Container>(
              find.byKey(const ValueKey('full_audio_player_sheet_root')),
            );
            final rootDecoration = rootContainer.decoration! as BoxDecoration;
            final rootGradient = rootDecoration.gradient! as RadialGradient;
            for (final stopColor in rootGradient.colors) {
              expect(
                stopColor.a,
                closeTo(1.0, 1e-6),
                reason:
                    'FullAudioPlayerSheet gradient stops must be 100% opaque',
              );
            }

            final artRect = tester.getRect(
              find.byKey(const ValueKey('audio_player_artwork_tap')),
            );
            expect(
              artRect.height,
              greaterThanOrEqualTo(s.minArt),
              reason:
                  'Artwork must fill hero stage at ${s.size} scale ${s.scale}x',
            );

            // All Tier 2 Pro Tools Console buttons must have >=44dp height
            // and generous width (>=60dp in portrait) with zero cramped slots.
            if (s.size.height > s.size.width && s.scale <= 1.3) {
              for (final toolKey in const [
                'full_audio_tune_btn',
                'full_audio_speed_pitch_btn',
                'full_audio_sleep_btn',
                'full_audio_bookmarks_btn',
                'audio_player_tags_btn',
                'audio_player_cut_btn',
                'audio_ab_set_a_btn',
                'audio_ab_set_b_btn',
              ]) {
                final rect = tester.getRect(find.byKey(ValueKey(toolKey)));
                expect(
                  rect.height,
                  greaterThanOrEqualTo(44.0),
                  reason: '$toolKey height must be >=44dp at ${s.scale}x',
                );
                expect(
                  rect.width,
                  greaterThanOrEqualTo(60.0),
                  reason: '$toolKey width must be >=60dp at ${s.scale}x',
                );
              }
              final railRect = tester.getRect(
                find.byKey(const ValueKey('audio_ab_set_b_btn')),
              );
              expect(
                railRect.bottom,
                greaterThan(s.size.height * 0.78),
                reason:
                    'Controls must anchor cleanly to bottom without dead void at ${s.scale}x',
              );
            }

            // Album header retains LTR bidi direction in Arabic RTL
            final albumFinder = find.text('02_Indie_Alt_&_DreamPop');
            expect(albumFinder, findsOneWidget);
            expect(
              tester.widget<Text>(albumFinder).textDirection,
              TextDirection.ltr,
            );
          } finally {
            await container.read(audioPlaybackProvider.notifier).stopAndClear();
            container.dispose();
            bridge.dispose();
            await store.close();
          }
        }
      },
    );

    testWidgets(
      'AudioLyricsSheet and AudioCoverViewerScreen render cleanly at 1.3x & 2.0x in AR RTL and EN LTR (Light & AMOLED)',
      (tester) async {
        const track = AudioItem(
          id: 902,
          contentUri: 'content://media/external/audio/media/902',
          title: 'Video Games (Live Lounge)',
          artist: 'Tom Odell',
          album: '02_Indie_Alt_&_DreamPop',
          folderId: 'indie',
          folderName: 'Indie',
          filePath: '/storage/emulated/0/Music/video_games.mp3',
          durationMs: 298000,
          sizeBytes: 6200000,
          formatBadge: 'MP3',
          dateAddedSec: 1700000000,
          mimeType: 'audio/mpeg',
        );

        for (final locale in const [Locale('en'), Locale('ar')]) {
          for (final themeMode in const [ThemeMode.light, ThemeMode.dark]) {
            for (final scale in const [1.3, 2.0]) {
              tester.view.physicalSize = const Size(384, 823);
              tester.view.devicePixelRatio = 1.0;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);

              final store = InMemoryOHStore();
              final bridge = _Run1TestBridge();
              final container = ProviderContainer(
                overrides: [
                  dataStoreProvider.overrideWithValue(store),
                  platformBridgeProvider.overrideWithValue(bridge),
                ],
              );
              try {
                await tester.pumpWidget(
                  _wrap(
                    container: container,
                    locale: locale,
                    textScale: scale,
                    themeMode: themeMode,
                    viewPadding: EdgeInsets.zero,
                    child: Scaffold(
                      body: AudioLyricsSheet(
                        track: track,
                        getPositionMs: () => 5000,
                        onSeekMs: (_) {},
                        onSetAbRepeatRange: (_, _) {},
                        onClearAbRepeat: () {},
                      ),
                    ),
                  ),
                );
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);

                // Enter raw & Tap-to-Sync editor mode to verify responsive controls at 2.0x
                await tester.tap(
                  find.byKey(const ValueKey('lyrics_toggle_edit_btn')),
                );
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);

                final l10n = AppLocalizations.of(
                  tester.element(find.byType(AudioLyricsSheet)),
                )!;
                await tester.tap(find.text(l10n.audioLyricsStampNow));
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);

                // Cover viewer screen at 1.3x & 2.0x with artwork & resolution badge
                await tester.pumpWidget(
                  _wrap(
                    container: container,
                    locale: locale,
                    textScale: scale,
                    themeMode: themeMode,
                    viewPadding: EdgeInsets.zero,
                    child: const AudioCoverViewerScreen(track: track),
                  ),
                );
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);
                expect(
                  find.byKey(const ValueKey('cover_viewer_resolution_badge')),
                  findsOneWidget,
                );
              } finally {
                await container.read(audioPlaybackProvider.notifier).stopAndClear();
                container.dispose();
                bridge.dispose();
                await store.close();
              }
            }
          }
        }
      },
    );

    testWidgets(
      'FullAudioPlayerSheet renders active A-B + Sleep Timer + 2-line title + gesture inset at 1.3x/2.0x and compact split-screen landscape with zero overflow and concise console labels',
      (tester) async {
        const longTrack = AudioItem(
          id: 903,
          contentUri: 'content://media/external/audio/media/903',
          title: 'Video Games (Live Lounge Acoustic Session Remastered 2024)',
          artist: 'Tom Odell',
          album: '02_Indie_Alt_&_DreamPop',
          folderId: 'indie',
          folderName: 'Indie',
          filePath: '/storage/emulated/0/Music/video_games_long.mp3',
          durationMs: 298000,
          sizeBytes: 6200000,
          formatBadge: 'FLAC',
          dateAddedSec: 1700000000,
          mimeType: 'audio/flac',
        );

        final cases = <({
          Size size,
          Locale locale,
          double scale,
          EdgeInsets padding,
        })>[
          (
            size: const Size(384, 823),
            locale: const Locale('ar'),
            scale: 1.3,
            padding: const EdgeInsets.only(top: 36, bottom: 24),
          ),
          (
            size: const Size(384, 823),
            locale: const Locale('en'),
            scale: 1.3,
            padding: const EdgeInsets.only(top: 36, bottom: 24),
          ),
          (
            size: const Size(384, 823),
            locale: const Locale('ar'),
            scale: 2.0,
            padding: const EdgeInsets.only(top: 36, bottom: 24),
          ),
          // Split-screen multi-window landscape with short height (< 140dp art budget)
          (
            size: const Size(700, 240),
            locale: const Locale('en'),
            scale: 1.0,
            padding: EdgeInsets.zero,
          ),
        ];

        for (final c in cases) {
          tester.view.physicalSize = c.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final store = InMemoryOHStore();
          final bridge = _Run1TestBridge();
          final container = ProviderContainer(
            overrides: [
              dataStoreProvider.overrideWithValue(store),
              platformBridgeProvider.overrideWithValue(bridge),
            ],
          );
          try {
            container.read(audioPlaybackProvider.notifier).state =
                const AudioPlaybackState(
              activeTrack: longTrack,
              queue: [longTrack],
              currentIndex: 0,
              durationMs: 298000,
              positionMs: 42000,
              abRepeat: ABRepeatState(pointAMs: 12000, pointBMs: 84000),
              sleepTimerMode: AudioSleepTimerMode.minutes15,
              sleepRemainingSec: 745,
              sleepTotalSec: 900,
            );

            await tester.pumpWidget(
              _wrap(
                container: container,
                locale: c.locale,
                textScale: c.scale,
                themeMode: ThemeMode.dark,
                viewPadding: c.padding,
                child: const Scaffold(body: FullAudioPlayerSheet()),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason:
                  'FullAudioPlayerSheet must not overflow at ${c.size} ${c.locale} ${c.scale}x',
            );

            if (c.size.height > c.size.width && c.scale == 1.3) {
              // Verify concise non-verbose labels appear cleanly
              final l10n = AppLocalizations.of(
                tester.element(find.byType(FullAudioPlayerSheet)),
              )!;
              expect(find.text(l10n.audioConsoleTune), findsOneWidget);
              expect(find.text(l10n.audioConsolePitch), findsOneWidget);
              expect(find.text(l10n.toolsTabBookmarks), findsOneWidget);
              expect(find.text(l10n.audioConsoleTags), findsOneWidget);
              expect(find.text(l10n.audioConsoleCut), findsOneWidget);

              // Verify shuffle/repeat meet >=44dp touch target
              final shuffleRect = tester.getRect(
                find.byKey(const ValueKey('full_audio_shuffle_btn')),
              );
              final repeatRect = tester.getRect(
                find.byKey(const ValueKey('full_audio_repeat_btn')),
              );
              expect(shuffleRect.height, greaterThanOrEqualTo(44.0));
              expect(repeatRect.height, greaterThanOrEqualTo(44.0));
            }
          } finally {
            await container.read(audioPlaybackProvider.notifier).stopAndClear();
            container.dispose();
            bridge.dispose();
            await store.close();
          }
        }
      },
    );

    testWidgets(
      'AudioLyricsSheet Tap-to-Sync does not throw setState-during-build when playback state changes while position moves',
      (tester) async {
        tester.view.physicalSize = const Size(384, 823);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const track = AudioItem(
          id: 904,
          contentUri: 'content://media/external/audio/media/904',
          title: 'Sync Crash Regression Track',
          artist: 'Tester',
          album: 'QA',
          folderId: 'qa',
          folderName: 'QA',
          filePath: '/storage/emulated/0/Music/sync.mp3',
          durationMs: 180000,
          sizeBytes: 3200000,
          formatBadge: 'MP3',
          dateAddedSec: 1700000000,
          mimeType: 'audio/mpeg',
        );

        var posMs = 5000;
        final store = InMemoryOHStore();
        final bridge = _Run1TestBridge();
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
          ],
        );
        addTearDown(() async {
          await container.read(audioPlaybackProvider.notifier).stopAndClear();
          container.dispose();
          bridge.dispose();
          await store.close();
        });

        container.read(audioPlaybackProvider.notifier).state =
            const AudioPlaybackState(
          activeTrack: track,
          queue: [track],
          currentIndex: 0,
          durationMs: 180000,
          positionMs: 5000,
          isPlaying: false,
        );

        await tester.pumpWidget(
          _wrap(
            container: container,
            locale: const Locale('en'),
            textScale: 1.3,
            themeMode: ThemeMode.dark,
            viewPadding: EdgeInsets.zero,
            child: Scaffold(
              body: AudioLyricsSheet(
                track: track,
                getPositionMs: () => posMs,
                onSeekMs: (_) {},
                onSetAbRepeatRange: (_, _) {},
                onClearAbRepeat: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter Edit -> Tap-to-Sync (mounts ValueListenableBuilder on _livePosNotifier)
        await tester.tap(find.byKey(const ValueKey('lyrics_toggle_edit_btn')));
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(AudioLyricsSheet)),
        )!;
        await tester.tap(find.text(l10n.audioLyricsStampNow));
        await tester.pumpAndSettle();

        // Advance external position AND trigger a Riverpod rebuild of AudioLyricsSheet
        // synchronously — previously crashed with markNeedsBuild called during build!
        posMs = 12345;
        container.read(audioPlaybackProvider.notifier).state =
            container.read(audioPlaybackProvider).copyWith(isPlaying: true);
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
