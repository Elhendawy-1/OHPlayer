import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/audio/audio_queue_sheet.dart';
import 'package:oh_player/ui/audio/full_audio_player_sheet.dart';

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

class _FakeAudioPlaybackNotifier extends AudioPlaybackNotifier {
  _FakeAudioPlaybackNotifier(this._initial);

  final AudioPlaybackState _initial;

  @override
  AudioPlaybackState build() => _initial;

  @override
  Future<void> restorePersistedSession() async {}
}

Widget _wrapWithApp(Widget child, AudioPlaybackState state) {
  return ProviderScope(
    overrides: [
      audioPlaybackProvider.overrideWith(
        () => _FakeAudioPlaybackNotifier(state),
      ),
    ],
    child: MaterialApp(
      theme: OHTheme.dark(AccentPreset.galaxyBlue),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('FullAudioPlayerSheet renders metadata and centered transport', (
    tester,
  ) async {
    final t1 = _makeTrack(1, title: 'Studio Session');
    final t2 = _makeTrack(2, title: 'Next Cut');
    final state = AudioPlaybackState(
      activeTrack: t1,
      queue: [t1, t2],
      currentIndex: 0,
      durationMs: 180000,
      positionMs: 42000,
      isPlaying: true,
    );

    await tester.pumpWidget(_wrapWithApp(const FullAudioPlayerSheet(), state));
    await tester.pumpAndSettle();

    expect(find.text('Studio Session'), findsOneWidget);
    expect(find.text('Artist 1'), findsOneWidget);

    final prevFinder = find.byKey(const ValueKey('full_audio_prev'));
    final rewFinder = find.byKey(const ValueKey('full_audio_rew'));
    final playFinder = find.byKey(const ValueKey('full_audio_play_pause'));
    final fwdFinder = find.byKey(const ValueKey('full_audio_fwd'));
    final nextFinder = find.byKey(const ValueKey('full_audio_next'));

    expect(prevFinder, findsOneWidget);
    expect(rewFinder, findsOneWidget);
    expect(playFinder, findsOneWidget);
    expect(fwdFinder, findsOneWidget);
    expect(nextFinder, findsOneWidget);

    // Play/Pause center should be symmetrically between Prev/Next and Rew/Fwd.
    final playCenterX = tester.getCenter(playFinder).dx;
    final rewDist = playCenterX - tester.getCenter(rewFinder).dx;
    final fwdDist = tester.getCenter(fwdFinder).dx - playCenterX;
    expect((rewDist - fwdDist).abs(), lessThan(1.5));

    final prevDist = playCenterX - tester.getCenter(prevFinder).dx;
    final nextDist = tester.getCenter(nextFinder).dx - playCenterX;
    expect((prevDist - nextDist).abs(), lessThan(1.5));
  });

  testWidgets('AudioQueueSheet exposes proxyDecorator and reorders cleanly', (
    tester,
  ) async {
    final t1 = _makeTrack(1);
    final t2 = _makeTrack(2);
    final t3 = _makeTrack(3);
    final state = AudioPlaybackState(
      activeTrack: t1,
      queue: [t1, t2, t3],
      currentIndex: 0,
      durationMs: 180000,
    );

    await tester.pumpWidget(_wrapWithApp(const AudioQueueSheet(), state));
    await tester.pumpAndSettle();

    final listFinder = find.byType(ReorderableListView);
    expect(listFinder, findsOneWidget);
    final listWidget = tester.widget<ReorderableListView>(listFinder);
    expect(listWidget.proxyDecorator, isNotNull);

    // Drag handles should be 48dp touch targets.
    final handles = find.byType(ReorderableDragStartListener);
    expect(handles, findsNWidgets(3));
    final handleSize = tester.getSize(handles.first);
    expect(handleSize.width, greaterThanOrEqualTo(48));
    expect(handleSize.height, greaterThanOrEqualTo(48));

    // Reorder via notifier should work without exceptions.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AudioQueueSheet)),
    );
    container.read(audioPlaybackProvider.notifier).reorderQueue(0, 3);
    await tester.pumpAndSettle();

    final updated = container.read(audioPlaybackProvider);
    expect(updated.queue.map((t) => t.id).toList(), [2, 3, 1]);
    await tester.pump(const Duration(seconds: 3));
  });

  test('positionNotifier updates on seekTo without throwing', () {
    final t1 = _makeTrack(1);
    final container = ProviderContainer(
      overrides: [
        audioPlaybackProvider.overrideWith(
          () => _FakeAudioPlaybackNotifier(
            AudioPlaybackState(
              activeTrack: t1,
              queue: [t1],
              currentIndex: 0,
              durationMs: 180000,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(audioPlaybackProvider.notifier);
    final seen = <int>[];
    notifier.positionNotifier.addListener(() {
      seen.add(notifier.positionNotifier.value);
    });

    notifier.seekTo(65000);
    expect(notifier.positionNotifier.value, 65000);
    expect(container.read(audioPlaybackProvider).positionMs, 65000);
    expect(seen, [65000]);
  });
}
