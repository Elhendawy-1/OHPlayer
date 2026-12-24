import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/oh_theme.dart';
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
  static const double _width = 212;
  static const double _height = 120;
  Offset? _position;
  bool _isAutoAdvancing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    _onControllerUpdated();
  }

  @override
  void didUpdateWidget(covariant FloatingMiniPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerUpdated);
      widget.controller.addListener(_onControllerUpdated);
      _isAutoAdvancing = false;
      _onControllerUpdated();
    }
  }

  void _onControllerUpdated() {
    final st = widget.controller.state;
    if (!kIsWeb) {
      WakelockPlus.toggle(enable: st.isPlaying).catchError((_) {});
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
    widget.controller.removeListener(_onControllerUpdated);
    if (!kIsWeb) {
      WakelockPlus.toggle(enable: false).catchError((_) {});
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final size = MediaQuery.of(context).size;
    final safe = MediaQuery.of(context).padding;
    final maxLeft = (size.width - _width - 12).clamp(12.0, double.infinity);
    final maxTop =
        (size.height - _height - safe.bottom - 88).clamp(safe.top + 12, double.infinity);

    final pos = _position ?? Offset(maxLeft, maxTop);
    final clampedLeft = pos.dx.clamp(12.0, maxLeft);
    final clampedTop = pos.dy.clamp(safe.top + 12, maxTop);

    return Positioned(
      left: clampedLeft,
      top: clampedTop,
      width: _width,
      height: _height,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position = Offset(
              (clampedLeft + details.delta.dx).clamp(12.0, maxLeft),
              (clampedTop + details.delta.dy).clamp(safe.top + 12, maxTop),
            );
          });
        },
        onTap: widget.onExpand,
        child: Material(
          color: OHPalette.surfaceCard,
          elevation: 12,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final st = widget.controller.state;
                final videoController = widget.controller.engine?.videoController;
                final progress = st.durationMs > 0
                    ? (st.positionMs / st.durationMs).clamp(0.0, 1.0)
                    : 0.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (videoController != null)
                      Video(
                        key: ValueKey(videoController),
                        controller: videoController,
                        controls: NoVideoControls,
                        fit: BoxFit.cover,
                        pauseUponEnteringBackgroundMode: false,
                        subtitleViewConfiguration:
                            const SubtitleViewConfiguration(visible: false),
                      )
                    else
                      const QaCinemaPreviewFrame(fit: BoxFit.cover),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.55),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.72),
                          ],
                        ),
                      ),
                    ),
                    // Top-right close button
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: widget.onClose,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                    // Bottom title & controls
                    Positioned(
                      left: 8,
                      right: 6,
                      bottom: 6,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              st.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              if (!st.isPlaying) {
                                widget.onBeforeResume?.call();
                              }
                              widget.controller.togglePlayPause();
                            },
                            icon: Icon(
                              st.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: widget.onExpand,
                            icon: Icon(
                              Icons.open_in_full_rounded,
                              color: accent,
                              size: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Bottom progress strip
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 2.5,
                        color: accent,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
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
