import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../../player/skip/custom_skip_controller.dart';
import 'player_controller.dart';
import 'player_screen.dart';

class FloatingMiniPlayer extends StatefulWidget {
  const FloatingMiniPlayer({
    super.key,
    required this.controller,
    required this.onExpand,
    required this.onClose,
    this.onBeforeResume,
  });

  final PlayerController controller;
  final VoidCallback onExpand;
  final VoidCallback onClose;
  final VoidCallback? onBeforeResume;

  @override
  State<FloatingMiniPlayer> createState() => _FloatingMiniPlayerState();
}

class _FloatingMiniPlayerState extends State<FloatingMiniPlayer>
    with WidgetsBindingObserver {
  static const double _maxWidth = 248;
  static const double _aspectRatio = 16 / 9;

  Offset? _position;
  bool _isAutoAdvancing = false;
  bool _controlsVisible = true;
  bool? _lastWakelockPlaying;
  bool _isExpandingToFullscreen = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    _onControllerUpdated();
    _scheduleAutoHide();
  }

  @override
  void didUpdateWidget(covariant FloatingMiniPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerUpdated);
      widget.controller.addListener(_onControllerUpdated);
      _isAutoAdvancing = false;
      _onControllerUpdated();
      _scheduleAutoHide();
    }
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    if (!widget.controller.state.isPlaying) {
      if (!_controlsVisible && mounted) {
        setState(() => _controlsVisible = true);
      }
      return;
    }
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.controller.state.isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleAutoHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _handleExpand() {
    _isExpandingToFullscreen = true;
    widget.onExpand();
  }

  void _onControllerUpdated() {
    final st = widget.controller.state;
    if (!kIsWeb && _lastWakelockPlaying != st.isPlaying) {
      _lastWakelockPlaying = st.isPlaying;
      WakelockPlus.toggle(enable: st.isPlaying).catchError((_) {});
    }
    if (!st.isPlaying && !_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
    }
    if (st.autoAdvanceRequested && !_isAutoAdvancing) {
      _isAutoAdvancing = true;
      Future.microtask(() {
        if (!mounted) {
          _isAutoAdvancing = false;
          return;
        }
        widget.controller.consumeAutoAdvance();
        widget.controller.playNextEpisode().whenComplete(() {
          _isAutoAdvancing = false;
        });
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      widget.controller.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.controller.removeListener(_onControllerUpdated);
    // Avoid disabling wakelock when handing playback directly to fullscreen PlayerScreen.
    if (!kIsWeb && !_isExpandingToFullscreen && _lastWakelockPlaying == true) {
      WakelockPlus.toggle(enable: false).catchError((_) {});
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _formatSpeedLabel(double speed) {
    if ((speed - speed.roundToDouble()).abs() < 0.01) {
      return '${speed.round()}x';
    }
    final formatted = speed.toStringAsFixed(2);
    return '${formatted.endsWith('0') ? speed.toStringAsFixed(1) : formatted}x';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final size = MediaQuery.of(context).size;
    final safe = MediaQuery.of(context).padding;
    final st = widget.controller.state;
    final rawAspect = (st.hasVideoDimensions && st.videoHeight > 0)
        ? (st.videoWidth / st.videoHeight)
        : _aspectRatio;
    final effectiveAspect = rawAspect.clamp(0.75, 2.4);
    final width = (size.width - 24).clamp(196.0, _maxWidth);
    final height = (width / effectiveAspect).clamp(104.0, 220.0);
    final maxLeft = (size.width - width - 12).clamp(12.0, double.infinity);
    final maxTop =
        (size.height - height - safe.bottom - 88).clamp(safe.top + 12, double.infinity);

    final pos = _position ?? Offset(maxLeft, maxTop);
    final clampedLeft = pos.dx.clamp(12.0, maxLeft);
    final clampedTop = pos.dy.clamp(safe.top + 12, maxTop);

    return Positioned(
      left: clampedLeft,
      top: clampedTop,
      width: width,
      height: height,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position = Offset(
              (clampedLeft + details.delta.dx).clamp(12.0, maxLeft),
              (clampedTop + details.delta.dy).clamp(safe.top + 12, maxTop),
            );
          });
        },
        child: Material(
          color: OHPalette.trueBlack,
          elevation: 14,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x2EFFFFFF)),
            ),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final st = widget.controller.state;
                final videoController = widget.controller.engine?.videoController;
                final showOverlay = _controlsVisible || !st.isPlaying;
                final speedLabel = _formatSpeedLabel(st.playbackSpeed);
                final isFastSpeed = (st.playbackSpeed - 1.0).abs() >= 0.05;
                final transientPill = st.activeSkipBurst != null
                    ? Formatters.ltrIsolate(
                        Formatters.formatSkipLabel(
                          st.activeSkipBurst!.totalDeltaSeconds,
                          isForward: st.activeSkipBurst!.direction ==
                              SkipDirection.forward,
                        ),
                      )
                    : st.transientNotice;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleControls,
                      onDoubleTap: _handleExpand,
                      child: ColoredBox(
                        color: OHPalette.trueBlack,
                        child: Center(
                          child: videoController != null
                              ? Video(
                                  key: ValueKey(videoController),
                                  controller: videoController,
                                  controls: NoVideoControls,
                                  fit: BoxFit.contain,
                                  pauseUponEnteringBackgroundMode: false,
                                  subtitleViewConfiguration:
                                      const SubtitleViewConfiguration(
                                    visible: false,
                                  ),
                                )
                              : const QaCinemaPreviewFrame(fit: BoxFit.contain),
                        ),
                      ),
                    ),

                    // Subtle transient feedback pill when controls are hidden
                    if (!showOverlay && transientPill != null)
                      Align(
                        alignment: Alignment.topCenter,
                        child: IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: OHPalette.glassFill,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.6),
                                ),
                              ),
                              child: Text(
                                transientPill,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Interactive Controls Overlay
                    IgnorePointer(
                      ignoring: !showOverlay,
                      child: AnimatedOpacity(
                        opacity: showOverlay ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _toggleControls,
                              onDoubleTap: _handleExpand,
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xA6000000),
                                      Color(0x52000000),
                                      Color(0xC2000000),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Top Bar: Speed Toggle Pill + Expand + Close
                            Positioned(
                              top: 6,
                              left: 6,
                              right: 6,
                              child: Row(
                                children: [
                                  Tooltip(
                                    message: l10n?.pipSpeedTooltip ?? 'Speed',
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () {
                                        widget.controller.cyclePipSpeed();
                                        _scheduleAutoHide();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isFastSpeed
                                              ? accent.withValues(alpha: 0.24)
                                              : Colors.black
                                                  .withValues(alpha: 0.62),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: isFastSpeed
                                                ? accent.withValues(alpha: 0.8)
                                                : Colors.white
                                                    .withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: Text(
                                          Formatters.ltrIsolate(speedLabel),
                                          style: TextStyle(
                                            color: isFastSpeed
                                                ? accent
                                                : Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  _MiniIconCircle(
                                    icon: Icons.open_in_full_rounded,
                                    iconColor: accent,
                                    iconSize: 14,
                                    tooltip:
                                        l10n?.pipExpandTooltip ?? 'Full screen',
                                    onTap: _handleExpand,
                                  ),
                                  const SizedBox(width: 5),
                                  _MiniIconCircle(
                                    icon: Icons.close_rounded,
                                    iconColor: Colors.white,
                                    iconSize: 15,
                                    tooltip: l10n?.pipCloseTooltip ?? 'Close',
                                    onTap: widget.onClose,
                                  ),
                                ],
                              ),
                            ),

                            // Center Transport Trio: Rewind · Play/Pause · Forward
                            Center(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _MiniTransportButton(
                                        icon: Icons.replay_10_rounded,
                                        size: 44,
                                        iconSize: 25,
                                        tooltip: l10n?.pipRewindTooltip(
                                              10,
                                            ) ??
                                            'Rewind',
                                        onTap: () {
                                          widget.controller.triggerSkip(
                                            SkipDirection.backward,
                                            fromMiniPlayer: true,
                                          );
                                          _scheduleAutoHide();
                                        },
                                      ),
                                      _MiniTransportButton(
                                        icon: st.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 44,
                                        iconSize: st.isPlaying ? 26 : 28,
                                        primary: true,
                                        tooltip: st.isPlaying
                                            ? (l10n?.a11yPause ?? 'Pause')
                                            : (l10n?.a11yPlay ?? 'Play'),
                                        onTap: () {
                                          if (!st.isPlaying) {
                                            widget.onBeforeResume?.call();
                                          }
                                          widget.controller.togglePlayPause();
                                          _scheduleAutoHide();
                                        },
                                      ),
                                      _MiniTransportButton(
                                        icon: Icons.forward_10_rounded,
                                        size: 44,
                                        iconSize: 25,
                                        tooltip: l10n?.pipForwardTooltip(
                                              10,
                                            ) ??
                                            'Forward',
                                        onTap: () {
                                          widget.controller.triggerSkip(
                                            SkipDirection.forward,
                                            fromMiniPlayer: true,
                                          );
                                          _scheduleAutoHide();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Bottom Title & Position
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 6,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      st.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OHPalette.textPrimary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (st.durationMs > 0) ...[
                                    const SizedBox(width: 6),
                                    ValueListenableBuilder<int>(
                                      valueListenable:
                                          widget.controller.positionNotifier,
                                      builder: (_, livePosMs, _) => Text(
                                        Formatters.ltrIsolate(
                                          Formatters.formatDurationMs(
                                            livePosMs,
                                          ),
                                        ),
                                        style: const TextStyle(
                                          color: OHPalette.textSecondary,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Bottom Accent Progress Strip (position-scoped)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.controller.positionNotifier,
                        builder: (_, livePosMs, _) {
                          final liveProgress = st.durationMs > 0
                              ? (livePosMs / st.durationMs).clamp(0.0, 1.0)
                              : 0.0;
                          return LinearProgressIndicator(
                            value: liveProgress,
                            minHeight: 2.5,
                            color: accent,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.22),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniIconCircle extends StatelessWidget {
  const _MiniIconCircle({
    required this.icon,
    required this.iconColor,
    required this.iconSize,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final double iconSize;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.62),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Icon(icon, color: iconColor, size: iconSize),
        ),
      ),
    );
  }
}

class _MiniTransportButton extends StatelessWidget {
  const _MiniTransportButton({
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.tooltip,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final String tooltip;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xBD000000),
            shape: BoxShape.circle,
            border: Border.all(
              color: primary
                  ? accent
                  : Colors.white.withValues(alpha: 0.30),
              width: 1.2,
            ),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: iconSize,
          ),
        ),
      ),
    );
  }
}
