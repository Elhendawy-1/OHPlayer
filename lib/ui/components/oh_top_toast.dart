import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/oh_theme.dart';

OverlayEntry? _activeTopToastEntry;
VoidCallback? _activeTopToastCancel;

/// Displays a sleek pure-OLED floating notification toast anchored near the top
/// safe area so it never covers bottom navigation docks or screen controls.
void showOhTopToast(
  BuildContext context,
  String message, {
  String? subtitle,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
  IconData? icon,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: duration,
        ),
      );
    return;
  }

  // Dismiss any currently visible toast cleanly without stacking.
  _dismissActiveTopToastImmediate();

  final accent = Theme.of(context).colorScheme.primary;
  late final OverlayEntry entry;

  void removeEntry() {
    if (_activeTopToastEntry == entry) {
      _activeTopToastEntry = null;
      _activeTopToastCancel = null;
    }
    if (entry.mounted) {
      entry.remove();
    }
  }

  entry = OverlayEntry(
    builder: (ctx) => _OhTopToastCard(
      message: message,
      subtitle: subtitle,
      accent: accent,
      icon: icon ?? Icons.check_circle_rounded,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      onDismissed: removeEntry,
      registerCancel: (cancel) {
        if (_activeTopToastEntry == entry) {
          _activeTopToastCancel = cancel;
        }
      },
    ),
  );

  _activeTopToastEntry = entry;
  overlay.insert(entry);
}

void _dismissActiveTopToastImmediate() {
  final cancel = _activeTopToastCancel;
  _activeTopToastCancel = null;
  if (cancel != null) {
    cancel();
  }
  final entry = _activeTopToastEntry;
  _activeTopToastEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

class _OhTopToastCard extends StatefulWidget {
  const _OhTopToastCard({
    required this.message,
    this.subtitle,
    required this.accent,
    required this.icon,
    required this.duration,
    required this.onDismissed,
    required this.registerCancel,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? subtitle;
  final Color accent;
  final IconData icon;
  final Duration duration;
  final VoidCallback onDismissed;
  final ValueChanged<VoidCallback> registerCancel;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<_OhTopToastCard> createState() => _OhTopToastCardState();
}

class _OhTopToastCardState extends State<_OhTopToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _anim,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));
    _fade = CurvedAnimation(
      parent: _anim,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    widget.registerCancel(_cancelTimer);
    _anim.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _cancelTimer();
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _anim.reverse();
      } catch (_) {}
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _cancelTimer();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final card = Material(
      color: Colors.transparent,
      child: Dismissible(
        key: const ValueKey('oh_top_toast'),
        direction: DismissDirection.up,
        onDismissed: (_) {
          _cancelTimer();
          widget.onDismissed();
        },
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: const Color(0xF5141722),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: widget.accent.withValues(alpha: 0.38),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0xA6000000),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  widget.icon,
                  color: widget.accent,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    if (widget.subtitle != null &&
                        widget.subtitle!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: OHPalette.textPrimary.withValues(alpha: 0.72),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.actionLabel != null && widget.onAction != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: widget.accent,
                    backgroundColor: widget.accent.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                  onPressed: () {
                    widget.onAction!();
                    _dismiss();
                  },
                  child: Text(
                    widget.actionLabel!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final content = reduceMotion
        ? card
        : SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: card,
            ),
          );

    final hasAction = widget.actionLabel != null && widget.onAction != null;
    final positionedContent = hasAction
        ? content
        : _PassThroughHitTest(child: content);

    return Positioned(
      top: 10,
      left: 16,
      right: 16,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: positionedContent,
          ),
        ),
      ),
    );
  }
}

/// Allows its child (e.g. a swipe-to-dismiss [Dismissible] toast) to receive
/// pointer events while still returning `false` from [RenderBox.hitTest] so
/// underlying [Overlay] siblings (such as AppBar buttons) remain tappable.
class _PassThroughHitTest extends SingleChildRenderObjectWidget {
  const _PassThroughHitTest({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPassThroughHitTest();
}

class _RenderPassThroughHitTest extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    super.hitTest(result, position: position);
    return false;
  }
}
