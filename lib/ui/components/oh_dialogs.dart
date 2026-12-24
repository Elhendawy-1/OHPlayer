import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';

/// Shared pure-OLED modal chrome, safe dialogs, and snackbar helpers.
class OhBottomSheetContainer extends StatelessWidget {
  const OhBottomSheetContainer({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.trailing,
    this.maxHeightFactor = 0.86,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: OHPalette.surfaceCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: OHPalette.borderHairline),
              left: BorderSide(color: OHPalette.borderHairline),
              right: BorderSide(color: OHPalette.borderHairline),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: OHPalette.textMuted.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OHPalette.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ?trailing,
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: OHPalette.textSecondary,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: OHPalette.borderHairline),
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Safe text input dialog that owns and disposes its [TextEditingController]
/// inside [State.dispose], preventing exit-animation disposal crashes.
class OhTextInputDialog extends StatefulWidget {
  const OhTextInputDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.cancelLabel,
    this.initialValue = '',
    this.hintText,
    this.resetLabel,
    this.onReset,
    this.maxLength = 80,
  });

  final String title;
  final String confirmLabel;
  final String cancelLabel;
  final String initialValue;
  final String? hintText;
  final String? resetLabel;
  final VoidCallback? onReset;
  final int maxLength;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    required String cancelLabel,
    String initialValue = '',
    String? hintText,
    String? resetLabel,
    VoidCallback? onReset,
    int maxLength = 80,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => OhTextInputDialog(
        title: title,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        initialValue: initialValue,
        hintText: hintText,
        resetLabel: resetLabel,
        onReset: onReset,
        maxLength: maxLength,
      ),
    );
  }

  @override
  State<OhTextInputDialog> createState() => _OhTextInputDialogState();
}

class _OhTextInputDialogState extends State<OhTextInputDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _ctrl.text.trim();
    if (trimmed.isEmpty) return;
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      title: Text(
        widget.title,
        style: const TextStyle(
          color: OHPalette.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: widget.maxLength,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        style: const TextStyle(color: OHPalette.textPrimary),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: const TextStyle(color: OHPalette.textMuted),
          counterStyle: const TextStyle(color: OHPalette.textMuted),
          filled: true,
          fillColor: OHPalette.surfaceElevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: OHPalette.borderHairline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        ),
      ),
      actions: [
        if (widget.resetLabel != null && widget.onReset != null)
          TextButton(
            onPressed: () {
              widget.onReset!();
              Navigator.of(context).pop();
            },
            child: Text(
              widget.resetLabel!,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            widget.cancelLabel,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submit,
          child: Text(
            widget.confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class OhConfirmDialog extends StatelessWidget {
  const OhConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    this.isDanger = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDanger;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    bool isDanger = false,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (_) => OhConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDanger: isDanger,
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final btnColor =
        isDanger ? OHPalette.cinemaRed : Theme.of(context).colorScheme.primary;
    return AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: OHPalette.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(color: OHPalette.textSecondary, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            cancelLabel,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: btnColor,
            foregroundColor: isDanger ? Colors.white : Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

enum FolderDeleteChoice { cancel, emptyOnly, deleteAll }

/// Double-confirmation destructive dialog for deleting an entire folder
/// showing exact video count and size before execution.
class OhDangerDoubleConfirmDialog extends StatefulWidget {
  const OhDangerDoubleConfirmDialog({
    super.key,
    required this.title,
    required this.summary,
    required this.emptyOnlyLabel,
    required this.deleteAllLabel,
    required this.cancelLabel,
    required this.acknowledgeLabel,
    this.requireAcknowledge = false,
  });

  final String title;
  final String summary;
  final String emptyOnlyLabel;
  final String deleteAllLabel;
  final String cancelLabel;
  final String acknowledgeLabel;
  final bool requireAcknowledge;

  static Future<FolderDeleteChoice> show(
    BuildContext context, {
    required String title,
    required String summary,
    required String emptyOnlyLabel,
    required String deleteAllLabel,
    required String cancelLabel,
    required String acknowledgeLabel,
    bool requireAcknowledge = false,
  }) async {
    final res = await showDialog<FolderDeleteChoice>(
      context: context,
      builder: (_) => OhDangerDoubleConfirmDialog(
        title: title,
        summary: summary,
        emptyOnlyLabel: emptyOnlyLabel,
        deleteAllLabel: deleteAllLabel,
        cancelLabel: cancelLabel,
        acknowledgeLabel: acknowledgeLabel,
        requireAcknowledge: requireAcknowledge,
      ),
    );
    return res ?? FolderDeleteChoice.cancel;
  }

  @override
  State<OhDangerDoubleConfirmDialog> createState() =>
      _OhDangerDoubleConfirmDialogState();
}

class _OhDangerDoubleConfirmDialogState
    extends State<OhDangerDoubleConfirmDialog> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    final canDelete = !widget.requireAcknowledge || _acknowledged;
    return AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: OHPalette.cinemaRed.withValues(alpha: 0.45)),
      ),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: OHPalette.cinemaRed, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: OHPalette.cinemaRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: OHPalette.cinemaRed.withValues(alpha: 0.3)),
            ),
            child: Text(
              widget.summary,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          if (widget.requireAcknowledge) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _acknowledged = !_acknowledged),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Checkbox(
                      value: _acknowledged,
                      activeColor: OHPalette.cinemaRed,
                      onChanged: (v) =>
                          setState(() => _acknowledged = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        widget.acknowledgeLabel,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: OHPalette.textPrimary,
              side: const BorderSide(color: OHPalette.borderHairline),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: canDelete
                ? () => Navigator.of(context).pop(FolderDeleteChoice.emptyOnly)
                : null,
            child: Text(widget.emptyOnlyLabel),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: OHPalette.cinemaRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: canDelete
                ? () => Navigator.of(context).pop(FolderDeleteChoice.deleteAll)
                : null,
            child: Text(
              widget.deleteAllLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(FolderDeleteChoice.cancel),
          child: Text(
            widget.cancelLabel,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
      ],
    );
  }
}

void showOhSnackBar(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: OHPalette.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: OHPalette.borderHairline),
        ),
        duration: duration,
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: Theme.of(context).colorScheme.primary,
                onPressed: onAction,
              )
            : null,
      ),
    );
}
