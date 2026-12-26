import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/library_notifier.dart';

class _FakeAudioMediaService extends MediaSourceService {
  _FakeAudioMediaService() : super(OHPlatformBridge());

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/a.mp3',
          title: 'Track A',
          artist: 'Artist',
          album: 'Album',
          durationMs: 60000,
          sizeBytes: 1000,
          formatBadge: 'MP3',
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/b.mp3',
          title: 'Track B',
          artist: 'Artist',
          album: 'Album',
          durationMs: 60000,
          sizeBytes: 1000,
          formatBadge: 'MP3',
        ),
      ];
}

class _IosPhotosDeniedLibraryNotifier extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState(
        hasPermission: true,
        isLoading: false,
        iosPhotosPermissionDenied: true,
      );
}

void main() {
  testWidgets(
    'FH1 & FM1: AudioSectionScreen renders only one refresh icon and isolates mini transport in LTR',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaSourceServiceProvider
                .overrideWithValue(_FakeAudioMediaService()),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: Scaffold(
              body: AudioSectionScreen(
                skipBackwardSeconds: 10,
                skipForwardSeconds: 10,
                engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                  initialDuration: const Duration(seconds: 60),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // FH1: Header refresh button ONLY (not repeated in each track row)
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

      // Start playback to verify compact mini player & full player LTR isolation (FM1)
      await tester.tap(find.text('Track A'));
      await tester.pump(const Duration(milliseconds: 200));

      // Tap compact mini-player to open FullAudioPlayerSheet
      await tester.tap(find.byKey(const ValueKey('mini_audio_file:///storage/emulated/0/Music/a.mp3')));
      await tester.pumpAndSettle();

      final rewBtn = find.byKey(const ValueKey('full_audio_rew'));
      expect(rewBtn, findsOneWidget);
      final dir = tester.widget<Directionality>(
        find.ancestor(of: rewBtn, matching: find.byType(Directionality)).first,
      );
      expect(dir.textDirection, TextDirection.ltr);
    },
  );

  testWidgets(
    'FM3: HomeLibraryScreen shows and dismisses iOS Photos denied banner',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              libraryProvider
                  .overrideWith(_IosPhotosDeniedLibraryNotifier.new),
            ],
            child: MaterialApp(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('en'), Locale('ar')],
              home: Scaffold(
                body: HomeLibraryScreen(
                  language: AppLanguage.english,
                  onToggleLanguage: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
        expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.photo_library_outlined), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
