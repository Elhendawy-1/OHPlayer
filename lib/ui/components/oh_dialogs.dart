import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../l10n/app_localizations.dart';
import 'oh_top_toast.dart';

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
    final colors = context.ohColors;
    final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: colors.borderHairline),
              left: BorderSide(color: colors.borderHairline),
              right: BorderSide(color: colors.borderHairline),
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
                    color: colors.textMuted.withValues(alpha: 0.45),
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
                            style: TextStyle(
                              color: colors.textPrimary,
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
                              style: TextStyle(
                                color: colors.textSecondary,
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
                      color: colors.textSecondary,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.borderHairline),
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
  String? _errorText;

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
    if (trimmed.isEmpty) {
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorText = l10n?.fieldRequiredError ?? 'Please enter a value';
      });
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return AlertDialog(
      backgroundColor: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.borderHairline),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: widget.maxLength,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        onSubmitted: (_) => _submit(),
        style: TextStyle(color: colors.textPrimary),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(color: colors.textMuted),
          counterStyle: TextStyle(color: colors.textMuted),
          errorText: _errorText,
          filled: true,
          fillColor: colors.surfaceElevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colors.borderHairline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colors.borderHairline),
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
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            widget.cancelLabel,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: onAccent,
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
    final colors = context.ohColors;
    final btnColor =
        isDanger ? colors.danger : Theme.of(context).colorScheme.primary;
    final onBtnColor = OHTheme.contrastSafeOnColor(btnColor);
    return AlertDialog(
      backgroundColor: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.borderHairline),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        message,
        style: TextStyle(color: colors.textSecondary, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            cancelLabel,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: btnColor,
            foregroundColor: onBtnColor,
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
    final colors = context.ohColors;
    final canDelete = !widget.requireAcknowledge || _acknowledged;
    return AlertDialog(
      backgroundColor: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.danger.withValues(alpha: 0.45)),
      ),
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: colors.danger, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: TextStyle(
                color: colors.textPrimary,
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
              color: colors.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.danger.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              widget.summary,
              style: TextStyle(
                color: colors.textPrimary,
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
                      activeColor: colors.danger,
                      onChanged: (v) =>
                          setState(() => _acknowledged = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        widget.acknowledgeLabel,
                        style: TextStyle(
                          color: colors.textSecondary,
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
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.borderHairline),
              minimumSize: const Size.fromHeight(48),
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
              backgroundColor: colors.danger,
              foregroundColor: OHTheme.contrastSafeOnColor(colors.danger),
              minimumSize: const Size.fromHeight(48),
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
            style: TextStyle(color: colors.textSecondary),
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
  IconData? icon,
}) {
  showOhTopToast(
    context,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: duration,
    icon: icon,
  );
}
