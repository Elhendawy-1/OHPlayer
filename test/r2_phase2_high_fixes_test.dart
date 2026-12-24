import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/episode_grouper.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/gesture_math.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/player/custom_skip_controls.dart';
import 'package:oh_player/ui/player/player_controller.dart';

VideoItem _video({
  required int id,
  required String uri,
  required String displayName,
  required String title,
  String folderId = 'f1',
}) {
  return VideoItem(
    id: id,
    contentUri: uri,
    filePath: '/sdcard/Movies/$displayName',
    displayName: displayName,
    title: title,
    folderId: folderId,
    folderName: 'Movies',
    durationMs: 60000,
    sizeBytes: 1024,
    width: 1280,
    height: 720,
    mimeType: 'video/mp4',
    dateAddedSec: 1000,
  );
}

void main() {
  test('H8: EpisodeGrouper groups multi-series folders without interleaving', () {
    final items = [
      _video(id: 1, uri: 'u1', displayName: 'Beta.S01E01.mp4', title: 'Beta S01E01'),
      _video(id: 2, uri: 'u2', displayName: 'Alpha.S01E01.mp4', title: 'Alpha S01E01'),
      _video(id: 3, uri: 'u3', displayName: 'Beta.S01E02.mp4', title: 'Beta S01E02'),
      _video(id: 4, uri: 'u4', displayName: 'Alpha.S01E02.mp4', title: 'Alpha S01E02'),
    ];
    final sorted = EpisodeGrouper.sortEpisodes(items);
    expect(sorted.map((e) => e.title).toList(), [
      'Alpha S01E01',
      'Alpha S01E02',
      'Beta S01E01',
      'Beta S01E02',
    ]);

    final nextAlpha = EpisodeGrouper.findNextEpisode(sorted[0], sorted);
    expect(nextAlpha?.title, 'Alpha S01E02');

    // End of Alpha must NOT jump into Beta
    expect(EpisodeGrouper.findNextEpisode(sorted[1], sorted), isNull);
  });

  test('H8: EpisodeGrouper matches by contentUri, falls back to displayName, and guards empty seriesKey', () {
    final ep1 = _video(id: 99, uri: 'uri://ep1', displayName: 'S01E01.mp4', title: 'Pilot');
    final namedEp2 = _video(id: 99, uri: 'uri://ep2', displayName: 'Show.S01E02.mp4', title: 'Second');
    expect(EpisodeGrouper.findNextEpisode(ep1, [ep1, namedEp2]), isNull);

    final sameEp2 = _video(id: 99, uri: 'uri://ep2b', displayName: 'S01E02.mp4', title: 'Second');
    final found = EpisodeGrouper.findNextEpisode(ep1, [ep1, sameEp2]);
    expect(found?.contentUri, 'uri://ep2b');
  });

  test('H11: GestureMath.computeVolumePercentFloat preserves fractional deltas across slow drags', () {
    var vol = 50.0;
    for (var i = 0; i < 20; i++) {
      vol = GestureMath.computeVolumePercentFloat(
        currentPercent: vol,
        deltaY: -1.5, // small per-frame move on 120Hz screen
        viewportHeight: 800,
        allowBoost: false,
      );
    }
    expect(vol.round(), greaterThan(50));
  });

  test('H9: QaPreviewPlayerEngineAdapter dispose is idempotent and safe after dispose', () async {
    final adapter = QaPreviewPlayerEngineAdapter();
    await adapter.dispose();
    await adapter.dispose();
    await adapter.play();
    await adapter.pause();
    await adapter.seek(const Duration(seconds: 1));
  });

  test('H5: PlayerLaunchArgs stores raw displayName', () {
    const args = PlayerLaunchArgs(
      contentUri: 'content://test/1',
      title: 'Dr Strange',
      displayName: 'Dr.Strange.2022.mkv',
    );
    expect(args.displayName, 'Dr.Strange.2022.mkv');
  });

  testWidgets('H15: MoveToFolderBottomSheet picks smart defaultParent instead of first alphabetical folder', (tester) async {
    String? pickedParent;
    final folders = [
      const TargetFolderOption(
        path: '/storage/emulated/0/Alarms',
        displayName: 'Alarms',
        relativePath: 'Alarms',
        videoCount: 0,
      ),
      const TargetFolderOption(
        path: '/storage/emulated/0/Movies',
        displayName: 'Movies',
        relativePath: 'Movies',
        videoCount: 2,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: Scaffold(
            body: MoveToFolderBottomSheet(
              folders: folders,
              onSelectFolder: (_) {},
              onCreateFolderAndMove: (parent, name) {
                pickedParent = parent;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.create_new_folder_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SciFi');
    await tester.tap(find.text('Create & Move'));
    await tester.pumpAndSettle();

    expect(pickedParent, '/storage/emulated/0/Movies');
  });

  testWidgets('H18: LiveSkipDurationPicker dismisses on scrim tap', (tester) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: LiveSkipDurationPicker(
                  direction: SkipDirection.forward,
                  currentSeconds: 10,
                  onSelect: (_) {},
                  onDismiss: () => dismissed = true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Tap top-left corner outside the centered Dialog
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(dismissed, isTrue);
  });
}
