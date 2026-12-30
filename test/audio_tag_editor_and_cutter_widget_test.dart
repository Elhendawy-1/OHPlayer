import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_cover_viewer_screen.dart';
import 'package:oh_player/ui/audio/audio_cutter_sheet.dart';
import 'package:oh_player/ui/audio/audio_tag_editor_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal valid 1x1 opaque PNG bytes for real image decoding in tests.
final Uint8List _valid1x1Png = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR chunk
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, // 1x1
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE,
  0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54, // IDAT chunk
  0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00,
  0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, // IEND chunk
  0xAE, 0x42, 0x60, 0x82,
]);

/// Valid 2x2 PNG bytes generated via package:image to distinguish custom cover
/// from 1x1 embedded bytes.
final Uint8List _valid2x2Png =
    Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));

class _FakeBridge extends OHPlatformBridge {
  int shareCalls = 0;
  int artworkCalls = 0;

  @override
  Future<Uint8List?> getAudioArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) async {
    artworkCalls++;
    return null;
  }

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, String>> items,
    String chooserTitle = 'Share',
  }) async {
    shareCalls++;
    return const NativeShareResult(success: true, sharedCount: 1);
  }
}

const _trackA = AudioItem(
  id: 1,
  contentUri: 'content://audio/1',
  title: 'Morning Echoes',
  artist: 'Nadia Karim',
  album: 'Horizon',
  albumArtist: 'Nadia Karim',
  genre: 'Jazz',
  year: 2023,
  trackNumber: 2,
  comment: 'Mastered edition',
  durationMs: 20000,
  sizeBytes: 3500000,
  formatBadge: 'MP3',
);

const _trackB = AudioItem(
  id: 2,
  contentUri: 'content://audio/2',
  title: 'Evening Mist',
  artist: 'Omar Farid',
  album: 'Horizon',
  albumArtist: 'Various Artists',
  genre: 'Classical',
  year: 2024,
  trackNumber: 5,
  comment: '',
  durationMs: 15000,
  sizeBytes: 2800000,
  formatBadge: 'MP3',
);

Widget _wrap({
  required Widget child,
  _FakeBridge? bridge,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      platformBridgeProvider.overrideWithValue(bridge ?? _FakeBridge()),
    ],
    child: MaterialApp(
      locale: locale,
      theme: OHTheme.amoled(AccentPreset.galaxyBlue),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AudioTagEditorSheet', () {
    testWidgets('single mode pre-fills all fields and submits edited values',
        (tester) async {
      AudioTagEditorResult? savedResult;

      await tester.pumpWidget(
        _wrap(
          child: AudioTagEditorSheet(
            tracks: const [_trackA],
            onPickCoverPath: () async => '/tmp/new_cover.jpg',
            onSave: (res) async {
              savedResult = res;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Audio Tags'), findsOneWidget);
      expect(find.text('Morning Echoes'), findsWidgets);
      expect(find.text('Nadia Karim'), findsWidgets);
      expect(find.text('2023'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('tag_field_title')),
        'Morning Echoes (Remastered)',
      );
      await tester.enterText(
        find.byKey(const ValueKey('tag_field_year')),
        '2025',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('tag_editor_change_cover_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('tag_editor_change_cover_btn')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('tag_editor_save_btn')));
      await tester.pumpAndSettle();

      expect(savedResult, isNotNull);
      expect(savedResult!.isBatch, isFalse);
      expect(savedResult!.title, 'Morning Echoes (Remastered)');
      expect(savedResult!.artist, 'Nadia Karim');
      expect(savedResult!.album, 'Horizon');
      expect(savedResult!.year, 2025);
      expect(savedResult!.trackNumber, 2);
      expect(savedResult!.coverPath, '/tmp/new_cover.jpg');
      expect(savedResult!.clearCover, isFalse);
    });

    testWidgets('batch mode preserves untouched differing fields as null',
        (tester) async {
      AudioTagEditorResult? savedResult;

      await tester.pumpWidget(
        _wrap(
          child: AudioTagEditorSheet(
            tracks: const [_trackA, _trackB],
            onSave: (res) async {
              savedResult = res;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Tags (2 tracks)'), findsOneWidget);
      // Shared album pre-filled; differing title has Keep existing placeholder
      final albumField = tester.widget<TextField>(
        find.byKey(const ValueKey('tag_field_album')),
      );
      expect(albumField.controller?.text, 'Horizon');

      final titleField = tester.widget<TextField>(
        find.byKey(const ValueKey('tag_field_title')),
      );
      expect(titleField.controller?.text, isEmpty);
      expect(titleField.decoration?.hintText, 'Keep existing');

      // Type into differing title then erase back to empty -> remains null!
      await tester.enterText(
        find.byKey(const ValueKey('tag_field_title')),
        'Temporary Title',
      );
      await tester.enterText(
        find.byKey(const ValueKey('tag_field_title')),
        '',
      );

      // Touch ONLY genre + remove cover
      await tester.enterText(
        find.byKey(const ValueKey('tag_field_genre')),
        'Ambient',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('tag_editor_remove_cover_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('tag_editor_remove_cover_btn')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('tag_editor_save_btn')));
      await tester.pumpAndSettle();

      expect(savedResult, isNotNull);
      expect(savedResult!.isBatch, isTrue);
      expect(savedResult!.tracks.length, 2);
      expect(savedResult!.genre, 'Ambient');
      expect(savedResult!.clearCover, isTrue);
      // Every untouched (or erased-back-to-empty differing) field MUST remain null!
      expect(savedResult!.title, isNull);
      expect(savedResult!.artist, isNull);
      expect(savedResult!.album, isNull);
      expect(savedResult!.albumArtist, isNull);
      expect(savedResult!.year, isNull);
      expect(savedResult!.trackNumber, isNull);
      expect(savedResult!.comment, isNull);
    });
  });

  group('AudioCoverViewerScreen', () {
    testWidgets('renders pure OLED viewer, resolution badge, zoom & actions',
        (tester) async {
      Uint8List? savedBytes;
      Uint8List? sharedBytes;

      await tester.pumpWidget(
        _wrap(
          child: AudioCoverViewerScreen(
            track: _trackA,
            artworkBytes: _valid1x1Png,
            onSaveToGallery: (bytes) async {
              savedBytes = bytes;
              return true;
            },
            onShareCover: (bytes) async {
              sharedBytes = bytes;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify pure #000000 OLED scaffold background
      final scaffolds = tester.widgetList<Scaffold>(find.byType(Scaffold));
      expect(
        scaffolds.any((s) => s.backgroundColor == OHPalette.trueBlack),
        isTrue,
      );

      // Verify InteractiveViewer constraints
      final viewer = tester.widget<InteractiveViewer>(
        find.byKey(const ValueKey('cover_viewer_interactive')),
      );
      expect(viewer.minScale, 1.0);
      expect(viewer.maxScale, 5.0);

      // Verify metadata & resolution badge (1 x 1 px)
      expect(find.text('Morning Echoes'), findsOneWidget);
      expect(find.text('Nadia Karim • Horizon'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cover_viewer_resolution_badge')),
        findsOneWidget,
      );
      expect(find.textContaining('1 × 1 px'), findsOneWidget);

      // Double-tap zooms to 2.5x, second double-tap resets to 1.0x
      final canvasCenter =
          tester.getCenter(find.byKey(const ValueKey('cover_viewer_canvas')));
      await tester.tapAt(canvasCenter);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(canvasCenter);
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(2.5, 0.05),
      );

      await tester.tapAt(canvasCenter);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(canvasCenter);
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(1.0, 0.05),
      );

      // Tap Save to Gallery and Share Cover buttons
      await tester.tap(find.byKey(const ValueKey('cover_viewer_save_btn')));
      await tester.pumpAndSettle();
      expect(savedBytes, _valid1x1Png);

      await tester.tap(find.byKey(const ValueKey('cover_viewer_share_btn')));
      await tester.pumpAndSettle();
      expect(sharedBytes, _valid1x1Png);
    });

    testWidgets('prefers customCoverPath over embedded artworkBytes',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('oh_cover_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final customFile = File('${tempDir.path}/custom_2x2.png')
        ..writeAsBytesSync(_valid2x2Png, flush: true);

      await tester.pumpWidget(
        _wrap(
          child: AudioCoverViewerScreen(
            track: _trackA,
            artworkBytes: _valid1x1Png,
            customCoverPath: customFile.path,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Displays 2x2 custom cover instead of 1x1 embedded bytes
      expect(find.textContaining('2 × 2 px'), findsOneWidget);
    });

    testWidgets('shows empty artwork placeholder and disables actions when null',
        (tester) async {
      final bridge = _FakeBridge();
      await tester.pumpWidget(
        _wrap(
          bridge: bridge,
          child: const AudioCoverViewerScreen(track: _trackA),
        ),
      );
      await tester.pumpAndSettle();

      expect(bridge.artworkCalls, 1);
      expect(find.text('No embedded cover artwork'), findsOneWidget);
      final saveBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('cover_viewer_save_btn')),
      );
      expect(saveBtn.onPressed, isNull);
    });
  });

  group('AudioCutterSheet', () {
    testWidgets('nudges range, validates >=500ms, previews, and exports cut',
        (tester) async {
      final bridge = _FakeBridge();
      ({int start, int end})? previewed;
      var stopPreviewCount = 0;
      Map<String, dynamic>? exportArgs;

      const shortTrack = AudioItem(
        id: 9,
        contentUri: 'content://audio/9',
        title: 'Clip Demo',
        artist: 'Tester',
        album: 'Samples',
        durationMs: 2200,
        sizeBytes: 220000,
        formatBadge: 'MP3',
      );

      await tester.pumpWidget(
        _wrap(
          bridge: bridge,
          child: AudioCutterSheet(
            track: shortTrack,
            loadWaveform: (_) async => const AudioWaveformResult(
              success: true,
              peaks: [0.3, 0.7, 0.9, 0.5, 0.8, 0.4, 0.6, 0.2],
              durationMs: 2200,
            ),
            onPreviewRange: (s, e) async {
              previewed = (start: s, end: e);
            },
            onStopPreview: () => stopPreviewCount++,
            onExport: ({
              required startMs,
              required endMs,
              required outputName,
              required format,
              required fadeInMs,
              required fadeOutMs,
            }) async {
              exportArgs = {
                'startMs': startMs,
                'endMs': endMs,
                'outputName': outputName,
                'format': format,
                'fadeInMs': fadeInMs,
                'fadeOutMs': fadeOutMs,
              };
              return const AudioCutResult(
                success: true,
                outputPath: '/storage/emulated/0/Music/OHPlayer Cuts/my_clip.wav',
                sizeBytes: 524288,
                durationMs: 1100,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Start at 00:00.0, End at 00:02.2
      expect(find.textContaining('00:00.0'), findsWidgets);
      expect(find.textContaining('00:02.2'), findsWidgets);

      // Nudge start +1s -> 1000ms, nudge end -1s -> 1200ms (200ms < 500ms => INVALID!)
      await tester.tap(find.byKey(const ValueKey('cutter_start_plus_1s')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cutter_end_minus_1s')));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('cutter_invalid_range_banner')),
        findsOneWidget,
      );
      final disabledExportBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('cutter_export_btn')),
      );
      expect(disabledExportBtn.onPressed, isNull);

      // Nudge end +1s -> 2200ms, nudge start +100ms -> 1100ms (duration 1100ms => VALID!)
      await tester.tap(find.byKey(const ValueKey('cutter_end_plus_1s')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cutter_start_plus_100ms')));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('cutter_invalid_range_banner')),
        findsNothing,
      );

      // Toggle preview start & stop
      await tester.ensureVisible(find.byKey(const ValueKey('cutter_preview_btn')));
      await tester.tap(find.byKey(const ValueKey('cutter_preview_btn')));
      await tester.pump();
      expect(previewed, (start: 1100, end: 2200));

      await tester.tap(find.byKey(const ValueKey('cutter_preview_btn')));
      await tester.pump();
      expect(stopPreviewCount, 1);

      // Switch format to WAV & update output file name
      await tester.ensureVisible(find.text('WAV'));
      await tester.tap(find.text('WAV'));
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const ValueKey('cutter_output_name_field')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('cutter_output_name_field')),
        'my_clip',
      );
      await tester.pump();

      // Export cut
      await tester.tap(find.byKey(const ValueKey('cutter_export_btn')));
      await tester.pumpAndSettle();

      expect(exportArgs, isNotNull);
      expect(exportArgs!['startMs'], 1100);
      expect(exportArgs!['endMs'], 2200);
      expect(exportArgs!['outputName'], 'my_clip');
      expect(exportArgs!['format'], 'wav');

      // Verify result banner & share action
      await tester.ensureVisible(
        find.byKey(const ValueKey('cutter_result_banner')),
      );
      expect(
        find.byKey(const ValueKey('cutter_result_banner')),
        findsOneWidget,
      );
      expect(find.textContaining('my_clip.wav'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('cutter_share_result_btn')));
      await tester.pump();
      expect(bridge.shareCalls, 1);
    });

    testWidgets('localizes native error codes cleanly on failed export',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          child: AudioCutterSheet(
            track: _trackA,
            loadWaveform: (_) async => const AudioWaveformResult(
              success: true,
              peaks: [0.3, 0.7, 0.9, 0.5],
              durationMs: 20000,
            ),
            onExport: ({
              required startMs,
              required endMs,
              required outputName,
              required format,
              required fadeInMs,
              required fadeOutMs,
            }) async =>
                const AudioCutResult(success: false, error: 'save_failed'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('cutter_export_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Could not save exported audio file'),
        findsWidgets,
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('renders cutter & tag editor overflow-free at 390x844 (EN & AR)',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final locale in const [Locale('en'), Locale('ar')]) {
        await tester.pumpWidget(
          _wrap(
            locale: locale,
            child: AudioCutterSheet(
              track: _trackA,
              loadWaveform: (_) async => const AudioWaveformResult(
                success: true,
                peaks: [0.3, 0.7, 0.9, 0.5, 0.8, 0.4],
                durationMs: 20000,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final suffixFinder = find.byKey(const ValueKey('cutter_format_suffix'));
        expect(suffixFinder, findsOneWidget);
        final suffixDir = tester.widget<Directionality>(
          find.ancestor(
            of: suffixFinder,
            matching: find.byType(Directionality),
          ).first,
        );
        expect(suffixDir.textDirection, TextDirection.ltr);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            locale: locale,
            child: AudioTagEditorSheet(
              tracks: const [_trackA, _trackB],
              onSave: (_) async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
