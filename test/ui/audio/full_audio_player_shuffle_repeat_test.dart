import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

AudioItem _makeTrack(int i, {String title = ''}) => AudioItem(
      id: i,
      contentUri: 'content://audio/$i',
      title: title.isEmpty ? 'Track $i' : title,
      artist: 'Artist $i',
      album: 'Album $i',
      durationMs: 180000,
      sizeBytes: 1024 * 1024,
      formatBadge: 'MP3',
      filePath: '/storage/emulated/0/Music/track_$i.mp3',
      folderId: 'music',
      folderName: 'Music',
      dateAddedSec: 1700000000 + i,
      dateModifiedSec: 1700000000 + i,
      albumId: i,
      mimeType: 'audio/mpeg',
    );

class _InteractiveAudioNotifier extends AudioPlaybackNotifier {
  _InteractiveAudioNotifier(this._initial);

  final AudioPlaybackState _initial;

  @override
  AudioPlaybackState build() => _initial;

  @override
  Future<void> restorePersistedSession() async {}

  @override
  void toggleShuffle() {
    state = state.copyWith(shuffleEnabled: !state.shuffleEnabled);
  }

  @override
  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      AudioRepeatMode.off => AudioRepeatMode.all,
      AudioRepeatMode.all => AudioRepeatMode.one,
      AudioRepeatMode.one => AudioRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
  }
}

Widget _wrapWithApp(
  Widget child,
  AudioPlaybackState state, {
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      audioPlaybackProvider.overrideWith(
        () => _InteractiveAudioNotifier(state),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      theme: OHTheme.dark(AccentPreset.galaxyBlue),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'FullAudioPlayerSheet renders Shuffle & Repeat symmetrically and toggles state/icons/dots',
    (tester) async {
      final t1 = _makeTrack(1, title: 'Midnight Echo');
      final t2 = _makeTrack(2, title: 'Solar Drift');
      final initialState = AudioPlaybackState(
        activeTrack: t1,
        queue: [t1, t2],
        currentIndex: 0,
        durationMs: 180000,
        positionMs: 30000,
        isPlaying: true,
        shuffleEnabled: false,
        repeatMode: AudioRepeatMode.off,
      );

      await tester.pumpWidget(
        _wrapWithApp(const FullAudioPlayerSheet(), initialState),
      );
      await tester.pumpAndSettle();

      final shuffleFinder = find.byKey(const ValueKey('full_audio_shuffle_btn'));
      final prevFinder = find.byKey(const ValueKey('full_audio_prev'));
      final playFinder = find.byKey(const ValueKey('full_audio_play_pause'));
      final nextFinder = find.byKey(const ValueKey('full_audio_next'));
      final repeatFinder = find.byKey(const ValueKey('full_audio_repeat_btn'));

      expect(shuffleFinder, findsOneWidget);
      expect(repeatFinder, findsOneWidget);

      // Equal size and symmetric positioning around Play/Pause.
      final shuffleSize = tester.getSize(shuffleFinder);
      final repeatSize = tester.getSize(repeatFinder);
      expect((shuffleSize.width - repeatSize.width).abs(), lessThan(0.5));

      final playCenterX = tester.getCenter(playFinder).dx;
      final shuffleDist = playCenterX - tester.getCenter(shuffleFinder).dx;
      final repeatDist = tester.getCenter(repeatFinder).dx - playCenterX;
      expect((shuffleDist - repeatDist).abs(), lessThan(1.5));
      expect(
        tester.getCenter(shuffleFinder).dx,
        lessThan(tester.getCenter(prevFinder).dx),
      );
      expect(
        tester.getCenter(repeatFinder).dx,
        greaterThan(tester.getCenter(nextFinder).dx),
      );

      // Initial state: off -> no active dots, repeat icon is repeat_rounded.
      expect(
        find.byKey(const ValueKey('full_audio_shuffle_active_dot')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('full_audio_repeat_active_dot')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: repeatFinder,
          matching: find.byIcon(Icons.repeat_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Tooltip>(
          find.descendant(of: shuffleFinder, matching: find.byType(Tooltip)),
        ),
        isA<Tooltip>().having((t) => t.message, 'message', 'Shuffle Off'),
      );
      expect(
        tester.widget<Tooltip>(
          find.descendant(of: repeatFinder, matching: find.byType(Tooltip)),
        ),
        isA<Tooltip>().having((t) => t.message, 'message', 'Repeat Off'),
      );

      // Tap Shuffle -> enabled + active dot + accent color + tooltip updates.
      await tester.tap(shuffleFinder);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FullAudioPlayerSheet)),
      );
      expect(container.read(audioPlaybackProvider).shuffleEnabled, isTrue);
      expect(
        find.byKey(const ValueKey('full_audio_shuffle_active_dot')),
        findsOneWidget,
      );
      expect(
        tester.widget<Tooltip>(
          find.descendant(of: shuffleFinder, matching: find.byType(Tooltip)),
        ),
        isA<Tooltip>().having((t) => t.message, 'message', 'Shuffle On'),
      );

      // Tap Shuffle again -> disabled.
      await tester.tap(shuffleFinder);
      await tester.pumpAndSettle();
      expect(container.read(audioPlaybackProvider).shuffleEnabled, isFalse);
      expect(
        find.byKey(const ValueKey('full_audio_shuffle_active_dot')),
        findsNothing,
      );

      // Tap Repeat -> all -> one -> off.
      await tester.tap(repeatFinder);
      await tester.pumpAndSettle();
      expect(
        container.read(audioPlaybackProvider).repeatMode,
        AudioRepeatMode.all,
      );
      expect(
        find.byKey(const ValueKey('full_audio_repeat_active_dot')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: repeatFinder,
          matching: find.byIcon(Icons.repeat_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Tooltip>(
          find.descendant(of: repeatFinder, matching: find.byType(Tooltip)),
        ),
        isA<Tooltip>().having((t) => t.message, 'message', 'Repeat All'),
      );

      // All -> One
      await tester.tap(repeatFinder);
      await tester.pumpAndSettle();
      expect(
        container.read(audioPlaybackProvider).repeatMode,
        AudioRepeatMode.one,
      );
      expect(
        find.byKey(const ValueKey('full_audio_repeat_active_dot')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: repeatFinder,
          matching: find.byIcon(Icons.repeat_one_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Tooltip>(
          find.descendant(of: repeatFinder, matching: find.byType(Tooltip)),
        ),
        isA<Tooltip>().having((t) => t.message, 'message', 'Repeat One'),
      );

      // One -> Off
      await tester.tap(repeatFinder);
      await tester.pumpAndSettle();
      expect(
        container.read(audioPlaybackProvider).repeatMode,
        AudioRepeatMode.off,
      );
      expect(
        find.byKey(const ValueKey('full_audio_repeat_active_dot')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: repeatFinder,
          matching: find.byIcon(Icons.repeat_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FullAudioPlayerSheet transport with Shuffle & Repeat fits 320x640 cleanly in EN LTR and AR RTL',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final t1 = _makeTrack(1, title: 'Compact Layout Track');
      final t2 = _makeTrack(2, title: 'Second Track');

      for (final locale in const [Locale('en'), Locale('ar')]) {
        final state = AudioPlaybackState(
          activeTrack: t1,
          queue: [t1, t2],
          currentIndex: 0,
          durationMs: 180000,
          positionMs: 15000,
          isPlaying: true,
          shuffleEnabled: true,
          repeatMode: AudioRepeatMode.one,
        );

        await tester.pumpWidget(
          _wrapWithApp(
            const FullAudioPlayerSheet(),
            state,
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();

        final shuffleFinder =
            find.byKey(const ValueKey('full_audio_shuffle_btn'));
        final repeatFinder =
            find.byKey(const ValueKey('full_audio_repeat_btn'));
        final playFinder = find.byKey(const ValueKey('full_audio_play_pause'));

        expect(shuffleFinder, findsOneWidget);
        expect(repeatFinder, findsOneWidget);
        expect(
          find.byKey(const ValueKey('full_audio_shuffle_active_dot')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('full_audio_repeat_active_dot')),
          findsOneWidget,
        );

        // Transport stays LTR even in AR RTL: Shuffle on left, Repeat on right.
        expect(
          tester.getCenter(shuffleFinder).dx,
          lessThan(tester.getCenter(playFinder).dx),
        );
        expect(
          tester.getCenter(repeatFinder).dx,
          greaterThan(tester.getCenter(playFinder).dx),
        );

        // Clean bounds inside 320px viewport.
        expect(tester.getRect(shuffleFinder).left, greaterThanOrEqualTo(0));
        expect(tester.getRect(repeatFinder).right, lessThanOrEqualTo(320));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
