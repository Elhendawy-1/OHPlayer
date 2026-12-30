import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/smart_library_hints.dart';
import '../../l10n/app_localizations.dart';

class SmartLibraryHintBanner extends StatelessWidget {
  const SmartLibraryHintBanner({
    super.key,
    required this.hint,
    required this.onAction,
    required this.onDismiss,
  });

  final SmartLibraryHint hint;
  final VoidCallback onAction;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final (icon, title, cta) = switch (hint.type) {
      SmartLibraryHintType.duplicates => (
          Icons.copy_all_rounded,
          l10n.smartHintDuplicatesTitle(
            Formatters.formatFileSize(hint.reclaimableBytes),
          ),
          l10n.smartHintOpenCleaner,
        ),
      SmartLibraryHintType.watchedCleanup => (
          Icons.cleaning_services_rounded,
          l10n.smartHintWatchedTitle(
            hint.count,
            Formatters.formatFileSize(hint.reclaimableBytes),
          ),
          l10n.smartHintOpenCleaner,
        ),
      SmartLibraryHintType.folderPreset => (
          Icons.tune_rounded,
          l10n.smartHintPresetTitle(hint.folder?.folderName ?? ''),
          l10n.smartHintConfigure,
        ),
    };

    final colors = context.ohColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(
              cta,
              style: TextStyle(
                color: accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              color: colors.textMuted,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}
