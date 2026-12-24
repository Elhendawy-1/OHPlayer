import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../../player/skip/custom_skip_controller.dart';

const List<double> kSpeedPresets = [
  0.25,
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  1.75,
  2.0,
  2.5,
  3.0,
];

String formatPlaybackSpeed(double speed) {
  if (speed % 1.0 == 0) {
    return '${speed.toStringAsFixed(1)}x';
  }
  return '${speed.toStringAsFixed(2)}x'.replaceAll('0x', 'x');
}

class CustomSkipButton extends StatelessWidget {
  const CustomSkipButton({
    super.key,
    required this.direction,
    required this.seconds,
    required this.onTap,
    required this.onLongPress,
  });

  final SkipDirection direction;
  final int seconds;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isBackward = direction == SkipDirection.backward;
    final label = isBackward
        ? l10n.a11yRewindSeconds(seconds)
        : l10n.a11yForwardSeconds(seconds);

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onLongPress();
        },
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.50),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: CustomPaint(
                    painter: _SkipArcPainter(isBackward: isBackward),
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, 1),
                child: Text(
                  Formatters.ltrIsolate('$seconds'),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: seconds >= 100 ? 11 : 13.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    height: 1.0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkipArcPainter extends CustomPainter {
  const _SkipArcPainter({required this.isBackward});

  final bool isBackward;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.3;
    const inset = strokeWidth / 2 + 2;
    final center = Offset(size.width / 2, size.height / 2);
    final r = (math.min(size.width, size.height) - inset * 2) / 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    const arm = 4.2;

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const startAngle = -math.pi / 2;
    final sweepAngle = isBackward ? 1.5 * math.pi : -1.5 * math.pi;
    canvas.drawArc(rect, startAngle, sweepAngle, false, paint);

    final chevron = Path();
    if (isBackward) {
      final tipX = center.dx - 1;
      final tipY = center.dy - r;
      chevron
        ..moveTo(tipX + arm, tipY - arm * 0.85)
        ..lineTo(tipX, tipY)
        ..lineTo(tipX + arm, tipY + arm * 0.85);
    } else {
      final tipX = center.dx + 1;
      final tipY = center.dy - r;
      chevron
        ..moveTo(tipX - arm, tipY - arm * 0.85)
        ..lineTo(tipX, tipY)
        ..lineTo(tipX - arm, tipY + arm * 0.85);
    }
    canvas.drawPath(chevron, paint);
  }

  @override
  bool shouldRepaint(covariant _SkipArcPainter oldDelegate) =>
      oldDelegate.isBackward != isBackward;
}

class CenterPlayPauseButton extends StatelessWidget {
  const CenterPlayPauseButton({
    super.key,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
  });

  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      label: isPlaying ? l10n.a11yPause : l10n.a11yPlay,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: const Color(0xA60B0D14),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: isBuffering
              ? const SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.8,
                  ),
                )
              : CustomPaint(
                  size: const Size(32, 32),
                  painter: _PlayPausePainter(isPlaying: isPlaying),
                ),
        ),
      ),
    );
  }
}

class _PlayPausePainter extends CustomPainter {
  const _PlayPausePainter({required this.isPlaying});

  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    final center = Offset(size.width / 2, size.height / 2);

    if (isPlaying) {
      const barW = 6.0;
      const barH = 24.0;
      const gap = 7.0;
      const radius = Radius.circular(3);
      final topY = center.dy - barH / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx - gap / 2 - barW, topY, barW, barH),
          radius,
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx + gap / 2, topY, barW, barH),
          radius,
        ),
        paint,
      );
    } else {
      const h = 26.0;
      const w = 22.0;
      const r = 3.5;
      final cx = center.dx + 2;
      final leftX = cx - w / 2;
      final rightX = cx + w / 2;
      final topY = center.dy - h / 2;
      final botY = center.dy + h / 2;
      final midY = center.dy;

      final path = Path()
        ..moveTo(leftX, topY + r)
        ..quadraticBezierTo(leftX, topY, leftX + r, topY + r * 0.55)
        ..lineTo(rightX - r * 0.9, midY - r * 0.5)
        ..quadraticBezierTo(rightX, midY, rightX - r * 0.9, midY + r * 0.5)
        ..lineTo(leftX + r, botY - r * 0.55)
        ..quadraticBezierTo(leftX, botY, leftX, botY - r)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PlayPausePainter oldDelegate) =>
      oldDelegate.isPlaying != isPlaying;
}

class SkipBurstOverlay extends StatelessWidget {
  const SkipBurstOverlay({
    super.key,
    required this.burst,
  });

  final SkipBurstState burst;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isBackward = burst.direction == SkipDirection.backward;
    final prefix = isBackward ? '-' : '+';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isBackward
                ? Icons.fast_rewind_rounded
                : Icons.fast_forward_rounded,
            color: accent,
            size: 22,
          ),
          const SizedBox(width: 6),
          Text(
            Formatters.ltrIsolate('$prefix${burst.totalDeltaSeconds}s'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class LiveSkipDurationPicker extends StatefulWidget {
  const LiveSkipDurationPicker({
    super.key,
    required this.direction,
    required this.currentSeconds,
    required this.onSelect,
    required this.onDismiss,
  });

  final SkipDirection direction;
  final int currentSeconds;
  final ValueChanged<int> onSelect;
  final VoidCallback onDismiss;

  @override
  State<LiveSkipDurationPicker> createState() => _LiveSkipDurationPickerState();
}

class _LiveSkipDurationPickerState extends State<LiveSkipDurationPicker> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.currentSeconds}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final isBackward = widget.direction == SkipDirection.backward;
    final prefix = isBackward ? '-' : '+';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDismiss,
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Dialog(
              backgroundColor: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isBackward
                    ? l10n.skipPickerBackwardTitle
                    : l10n.skipPickerForwardTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.skipPickerSubtitle,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in AppConstants.skipPresets)
                    GestureDetector(
                      onTap: () => widget.onSelect(preset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: preset == widget.currentSeconds
                              ? accent
                              : OHPalette.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: preset == widget.currentSeconds
                                ? accent
                                : OHPalette.borderHairline,
                          ),
                        ),
                        child: Text(
                          Formatters.ltrIsolate('$prefix${preset}s'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: preset == widget.currentSeconds
                                ? Colors.black
                                : OHPalette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
                      TextField(
                        controller: _controller,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        onChanged: (_) {
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                        style: const TextStyle(color: OHPalette.textPrimary),
                        decoration: InputDecoration(
                          labelText: l10n.skipPickerCustomHint,
                          errorText: _errorText,
                  labelStyle: const TextStyle(color: OHPalette.textSecondary),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: OHPalette.borderHairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: accent),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: widget.onDismiss,
                    child: Text(
                      l10n.sheetClose,
                      style: const TextStyle(color: OHPalette.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final parsed = int.tryParse(_controller.text.trim());
                      if (parsed != null &&
                          parsed >= AppConstants.minSkipSeconds &&
                          parsed <= AppConstants.maxSkipSeconds) {
                        widget.onSelect(parsed);
                      } else {
                        setState(
                          () => _errorText = l10n.skipPickerInvalidRange,
                        );
                      }
                    },
                    child: Text(
                      l10n.applyBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
          ),
        ),
      ),
    );
  }
}

class SpeedPickerBottomSheet extends StatelessWidget {
  const SpeedPickerBottomSheet({
    super.key,
    required this.currentSpeed,
    required this.onSelectSpeed,
    required this.onDismiss,
  });

  final double currentSpeed;
  final ValueChanged<double> onSelectSpeed;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              decoration: const BoxDecoration(
                color: OHPalette.surfaceCard,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                border: Border(
                  top: BorderSide(color: OHPalette.borderHairline),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.speedSheetTitle,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final preset in kSpeedPresets)
                          GestureDetector(
                            onTap: () => onSelectSpeed(preset),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: (preset - currentSpeed).abs() < 0.01
                                    ? accent
                                    : OHPalette.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: (preset - currentSpeed).abs() < 0.01
                                      ? accent
                                      : OHPalette.borderHairline,
                                ),
                              ),
                              child: Text(
                                Formatters.ltrIsolate(
                                  formatPlaybackSpeed(preset),
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: (preset - currentSpeed).abs() < 0.01
                                      ? Colors.black
                                      : OHPalette.textPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
