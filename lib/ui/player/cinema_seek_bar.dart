import 'package:flutter/material.dart';

import '../../data/db/oh_database.dart';
import '../../player/tools/ab_repeat_controller.dart';
import '../../player/tools/video_chapter.dart';

/// Precision OLED cinema seekbar supporting immediate single-tap direct seek,
/// smooth horizontal drag scrubbing, and pixel-accurate A–B / chapter / bookmark
/// markers directly on the track.
class CinemaSeekBar extends StatefulWidget {
  const CinemaSeekBar({
    super.key,
    required this.value,
    required this.durationMs,
    required this.accent,
    required this.onTapSeek,
    required this.onScrubStart,
    required this.onScrubUpdate,
    required this.onScrubEnd,
    this.abRepeat = const ABRepeatState(),
    this.bookmarks = const [],
    this.chapters = const [],
    this.bufferedFraction = 0.0,
  });

  final double value;
  final int durationMs;
  final Color accent;
  final ABRepeatState abRepeat;
  final List<VideoBookmark> bookmarks;
  final List<VideoChapter> chapters;
  final double bufferedFraction;
  final ValueChanged<double> onTapSeek;
  final ValueChanged<double> onScrubStart;
  final ValueChanged<double> onScrubUpdate;
  final ValueChanged<double> onScrubEnd;

  @override
  State<CinemaSeekBar> createState() => _CinemaSeekBarState();
}

class _CinemaSeekBarState extends State<CinemaSeekBar> {
  static const double _padH = 10.0;
  static const double _barHeight = 44.0;
  static const double _dragSlopPx = 6.0;

  int? _activePointer;
  double _pointerDownDx = 0.0;
  bool _isDragging = false;
  double _dragFraction = 0.0;

  double _fractionForDx(double dx, double width) {
    final trackWidth = (width - 2 * _padH).clamp(1.0, double.infinity);
    return ((dx - _padH) / trackWidth).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final displayFraction =
        (_isDragging ? _dragFraction : widget.value).clamp(0.0, 1.0);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Semantics(
        slider: true,
        value: '${(displayFraction * 100).round()}%',
        increasedValue:
            '${((displayFraction + 0.05).clamp(0.0, 1.0) * 100).round()}%',
        decreasedValue:
            '${((displayFraction - 0.05).clamp(0.0, 1.0) * 100).round()}%',
        onIncrease: () =>
            widget.onTapSeek((displayFraction + 0.05).clamp(0.0, 1.0)),
        onDecrease: () =>
            widget.onTapSeek((displayFraction - 0.05).clamp(0.0, 1.0)),
        child: SizedBox(
          height: _barHeight,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  if (_activePointer != null) return;
                  _activePointer = event.pointer;
                  _pointerDownDx = event.localPosition.dx;
                  _isDragging = false;
                  _dragFraction = _fractionForDx(_pointerDownDx, width);
                },
                onPointerMove: (event) {
                  if (_activePointer != event.pointer) return;
                  final dx = event.localPosition.dx;
                  if (!_isDragging && (dx - _pointerDownDx).abs() >= _dragSlopPx) {
                    final frac = _fractionForDx(dx, width);
                    if (mounted) {
                      setState(() {
                        _isDragging = true;
                        _dragFraction = frac;
                      });
                    }
                    widget.onScrubStart(frac);
                  } else if (_isDragging) {
                    final frac = _fractionForDx(dx, width);
                    if (mounted) {
                      setState(() => _dragFraction = frac);
                    }
                    widget.onScrubUpdate(frac);
                  }
                },
                onPointerUp: (event) {
                  if (_activePointer != event.pointer) return;
                  _activePointer = null;
                  final frac = _fractionForDx(event.localPosition.dx, width);
                  if (_isDragging) {
                    _isDragging = false;
                    if (mounted) setState(() {});
                    widget.onScrubEnd(frac);
                  } else {
                    widget.onTapSeek(frac);
                  }
                },
                onPointerCancel: (event) {
                  if (_activePointer != event.pointer) return;
                  _activePointer = null;
                  if (_isDragging) {
                    final committed = _dragFraction;
                    _isDragging = false;
                    if (mounted) setState(() {});
                    widget.onScrubEnd(committed);
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  onHorizontalDragStart: (_) {},
                  child: CustomPaint(
                    size: Size(width, _barHeight),
                    painter: _CinemaSeekBarPainter(
                      fraction: displayFraction,
                      bufferedFraction: widget.bufferedFraction.clamp(0.0, 1.0),
                      durationMs: widget.durationMs,
                      accent: widget.accent,
                      abRepeat: widget.abRepeat,
                      bookmarks: widget.bookmarks,
                      chapters: widget.chapters,
                      isDragging: _isDragging,
                      padH: _padH,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CinemaSeekBarPainter extends CustomPainter {
  _CinemaSeekBarPainter({
    required this.fraction,
    required this.bufferedFraction,
    required this.durationMs,
    required this.accent,
    required this.abRepeat,
    required this.bookmarks,
    required this.chapters,
    required this.isDragging,
    required this.padH,
  });

  final double fraction;
  final double bufferedFraction;
  final int durationMs;
  final Color accent;
  final ABRepeatState abRepeat;
  final List<VideoBookmark> bookmarks;
  final List<VideoChapter> chapters;
  final bool isDragging;
  final double padH;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final left = padH;
    final right = size.width - padH;
    final trackWidth = (right - left).clamp(1.0, double.infinity);
    final trackH = isDragging ? 6.0 : 4.0;
    final radius = Radius.circular(trackH / 2);

    // 1. Inactive track
    final inactivePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;
    final inactiveRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, cy - trackH / 2, trackWidth, trackH),
      radius,
    );
    canvas.drawRRect(inactiveRect, inactivePaint);

    // 1b. Buffered track
    final clampedBuf = bufferedFraction.clamp(0.0, 1.0);
    if (clampedBuf > 0.0) {
      final bufPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.36)
        ..style = PaintingStyle.fill;
      final bufRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, cy - trackH / 2, trackWidth * clampedBuf, trackH),
        radius,
      );
      canvas.drawRRect(bufRect, bufPaint);
    }

    // 2. Active track
    final thumbX = left + trackWidth * fraction.clamp(0.0, 1.0);
    if (thumbX > left) {
      final activePaint = Paint()
        ..color = accent
        ..style = PaintingStyle.fill;
      final activeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, cy - trackH / 2, thumbX - left, trackH),
        radius,
      );
      canvas.drawRRect(activeRect, activePaint);
    }

    // 3. A-B repeat highlight span directly on the track
    if (durationMs > 0) {
      final aMs = abRepeat.pointAMs;
      final bMs = abRepeat.pointBMs;
      if (aMs != null && bMs != null && bMs > aMs) {
        final aX = left + trackWidth * (aMs / durationMs).clamp(0.0, 1.0);
        final bX = left + trackWidth * (bMs / durationMs).clamp(0.0, 1.0);
        final spanPaint = Paint()
          ..color = accent.withValues(alpha: 0.95)
          ..style = PaintingStyle.fill;
        final spanRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            aX,
            cy - (trackH + 2) / 2,
            (bX - aX).clamp(4.0, trackWidth),
            trackH + 2,
          ),
          Radius.circular((trackH + 2) / 2),
        );
        canvas.drawRRect(spanRect, spanPaint);

        final capPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.9)
          ..style = PaintingStyle.fill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(aX - 1, cy - 5.5, 2.2, 11),
            const Radius.circular(1.2),
          ),
          capPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(bX - 1, cy - 5.5, 2.2, 11),
            const Radius.circular(1.2),
          ),
          capPaint,
        );
      } else if (aMs != null) {
        final aX = left + trackWidth * (aMs / durationMs).clamp(0.0, 1.0);
        final capPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.9)
          ..style = PaintingStyle.fill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(aX - 1, cy - 5.5, 2.2, 11),
            const Radius.circular(1.2),
          ),
          capPaint,
        );
      }

      // 4. Chapter notches
      final chapterPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.65)
        ..style = PaintingStyle.fill;
      for (final ch in chapters) {
        if (ch.startMs <= 0 || ch.startMs >= durationMs) continue;
        final cx = left + trackWidth * (ch.startMs / durationMs).clamp(0.0, 1.0);
        canvas.drawRect(
          Rect.fromLTWH(cx - 0.75, cy - trackH / 2, 1.5, trackH),
          chapterPaint,
        );
      }

      // 5. Bookmark markers (golden pills centered on track)
      final bmPaint = Paint()
        ..color = const Color(0xFFFFD54F)
        ..style = PaintingStyle.fill;
      for (final bm in bookmarks) {
        final bx = left + trackWidth * (bm.positionMs / durationMs).clamp(0.0, 1.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(bx - 1.5, cy - 4.5, 3.0, 9.0),
            const Radius.circular(1.5),
          ),
          bmPaint,
        );
      }
    }

    // 6. Luminous thumb + subtle accent halo
    final haloRadius = isDragging ? 14.0 : 10.5;
    final haloPaint = Paint()
      ..color = accent.withValues(alpha: isDragging ? 0.34 : 0.20)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(thumbX, cy), haloRadius, haloPaint);

    final thumbRadius = isDragging ? 8.5 : 6.5;
    final thumbPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(thumbX, cy), thumbRadius, thumbPaint);
  }

  @override
  bool shouldRepaint(covariant _CinemaSeekBarPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.bufferedFraction != bufferedFraction ||
        oldDelegate.durationMs != durationMs ||
        oldDelegate.accent != accent ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.abRepeat != abRepeat ||
        oldDelegate.bookmarks != bookmarks ||
        oldDelegate.chapters != chapters;
  }
}
