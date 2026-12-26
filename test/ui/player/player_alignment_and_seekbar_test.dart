import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';
import 'package:oh_player/ui/player/cinema_seek_bar.dart';
import 'package:oh_player/ui/player/custom_skip_controls.dart';

Widget _wrapWithLocale({
  required Widget child,
  required Locale locale,
  Size size = const Size(412, 915),
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(size: size, padding: padding),
      child: Scaffold(body: child),
    ),
  );
}

Widget _buildSymmetricTransportCluster({
  required bool isPlaying,
  required bool isBuffering,
  required Size size,
  required EdgeInsets padding,
}) {
  final isLandscape = size.width > size.height;
  final symInset =
      padding.left > padding.right ? padding.left : padding.right;
  final gap =
      (size.width * (isLandscape ? 0.06 : 0.08)).clamp(24.0, 48.0);
  return Padding(
    padding: EdgeInsets.symmetric(horizontal: symInset),
    child: SizedBox(
      width: double.infinity,
      child: Center(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Center(
                  child: CustomSkipButton(
                    key: const Key('rewind_btn'),
                    direction: SkipDirection.backward,
                    seconds: 10,
                    onTap: () {},
                    onLongPress: () {},
                  ),
                ),
              ),
              SizedBox(width: gap),
              CenterPlayPauseButton(
                key: const Key('play_pause_btn'),
                isPlaying: isPlaying,
                isBuffering: isBuffering,
                onTap: () {},
              ),
              SizedBox(width: gap),
              SizedBox(
                width: 72,
                height: 72,
                child: Center(
                  child: CustomSkipButton(
                    key: const Key('forward_btn'),
                    direction: SkipDirection.forward,
                    seconds: 10,
                    onTap: () {},
                    onLongPress: () {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Geometrically centered playback controls', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final scenario in const [
        ('portrait', Size(412, 915), EdgeInsets.only(top: 40)),
        ('landscape cutout', Size(915, 412), EdgeInsets.only(left: 48, right: 0)),
      ]) {
        testWidgets(
            'Play/Pause center matches Rewind/Forward midpoint (${locale.languageCode}, ${scenario.$1})',
            (tester) async {
          final size = scenario.$2;
          final padding = scenario.$3;
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapWithLocale(
              locale: locale,
              size: size,
              padding: padding,
              child: _buildSymmetricTransportCluster(
                isPlaying: false,
                isBuffering: false,
                size: size,
                padding: padding,
              ),
            ),
          );
          await tester.pump();

          final rewindCenter =
              tester.getCenter(find.byKey(const Key('rewind_btn')));
          final playCenter =
              tester.getCenter(find.byKey(const Key('play_pause_btn')));
          final forwardCenter =
              tester.getCenter(find.byKey(const Key('forward_btn')));
          final midpointX = (rewindCenter.dx + forwardCenter.dx) / 2.0;

          expect((playCenter.dx - midpointX).abs(), lessThanOrEqualTo(1.0));
          expect((playCenter.dx - size.width / 2.0).abs(), lessThanOrEqualTo(1.0));
        });
      }
    }

    testWidgets('zero layout shift between Play, Pause, and Buffering states',
        (tester) async {
      const size = Size(412, 915);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<Rect> pumpAndMeasure(bool isPlaying, bool isBuffering) async {
        await tester.pumpWidget(
          _wrapWithLocale(
            locale: const Locale('en'),
            size: size,
            child: _buildSymmetricTransportCluster(
              isPlaying: isPlaying,
              isBuffering: isBuffering,
              size: size,
              padding: EdgeInsets.zero,
            ),
          ),
        );
        await tester.pump();
        return tester.getRect(find.byKey(const Key('play_pause_btn')));
      }

      final playRect = await pumpAndMeasure(false, false);
      final pauseRect = await pumpAndMeasure(true, false);
      final bufferRect = await pumpAndMeasure(true, true);

      expect(playRect, pauseRect);
      expect(playRect, bufferRect);
      expect(playRect.width, 76.0);
      expect(playRect.height, 76.0);
    });
  });

  group('CinemaSeekBar', () {
    testWidgets('handles zero duration and buffered fraction safely',
        (tester) async {
      double? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: CinemaSeekBar(
                  value: 0.0,
                  bufferedFraction: 0.6,
                  durationMs: 0,
                  accent: Colors.amber,
                  onTapSeek: (f) => tapped = f,
                  onScrubStart: (_) {},
                  onScrubUpdate: (_) {},
                  onScrubEnd: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final barRect = tester.getRect(find.byType(CinemaSeekBar));
      await tester.tapAt(Offset(barRect.left + barRect.width * 0.5, barRect.center.dy));
      await tester.pump();
      expect(tapped, isNotNull);
      expect(tapped!, inInclusiveRange(0.4, 0.6));
    });
  });
}
