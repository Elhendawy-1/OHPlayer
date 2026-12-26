import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/util/formatters.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/audio/audio_section_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMediaSourceService extends MediaSourceService {
  _FakeMediaSourceService() : super(OHPlatformBridge());

  @override
  Future<bool> hasAudioAccess() async => true;

  @override
  Future<List<AudioItem>> scanLocalAudio() async => const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/midnight_jazz.mp3',
          title: 'Midnight Jazz Podcast',
          artist: 'Studio Sessions',
          album: 'Late Night',
          durationMs: 185000,
          sizeBytes: 4200000,
          formatBadge: 'MP3',
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/symphony_9.flac',
          title: 'Beethoven Symphony No. 9',
          artist: 'Vienna Orchestra',
          album: 'Classical Masterpieces',
          durationMs: 540000,
          sizeBytes: 38400000,
          formatBadge: 'FLAC',
        ),
      ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'AudioSectionScreen filters tracks and launches Floating Mini Audio Player',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
          mediaSourceServiceProvider
              .overrideWithValue(_FakeMediaSourceService()),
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
                initialDuration: const Duration(seconds: 185),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Audio Library'), findsOneWidget);
    expect(find.text('Midnight Jazz Podcast'), findsOneWidget);

    // Search filters list
    await tester.enterText(find.byType(TextField), 'Beethoven');
    await tester.pump();
    expect(find.text('Midnight Jazz Podcast'), findsNothing);
    expect(find.text('Beethoven Symphony No. 9'), findsOneWidget);

    // Tap track to launch compact Floating Mini Audio Player & open Full Player
    await tester.tap(find.text('Beethoven Symphony No. 9'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    // Tapping the compact mini-player opens FullAudioPlayerSheet
    await tester.tap(find.byType(Dismissible).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full_audio_play_pause')), findsOneWidget);
    expect(find.text('1x'), findsOneWidget);
    await tester.tap(find.text('1x'));
    await tester.pump();
    expect(find.text('1.25x'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
