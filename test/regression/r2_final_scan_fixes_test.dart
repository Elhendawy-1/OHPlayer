import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';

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

      // FH1: Refresh lives once inside header More menu (never repeated per track row)
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      await tester.tap(find.byKey(const ValueKey('audio_header_more_btn')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      // Dismiss popup menu cleanly
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Start playback to verify compact mini player & full player LTR isolation (FM1)
      await tester.tap(find.text('Track A'));
      await tester.pump(const Duration(milliseconds: 200));

      // Tap compact mini-player to open FullAudioPlayerSheet
      await tester.tap(find.byType(Dismissible).first);
      await tester.pumpAndSettle();

      final rewBtn = find.byKey(const ValueKey('full_audio_rew'));
      expect(rewBtn, findsOneWidget);
      final dir = tester.widget<Directionality>(
        find.ancestor(of: rewBtn, matching: find.byType(Directionality)).first,
      );
      expect(dir.textDirection, TextDirection.ltr);
    },
  );
}
