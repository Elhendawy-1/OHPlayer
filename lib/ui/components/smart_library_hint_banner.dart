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

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.38)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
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
              style: const TextStyle(
                color: OHPalette.textPrimary,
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
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: onDismiss,
            icon: const Icon(
              Icons.close_rounded,
              color: OHPalette.textMuted,
              size: 16,
            ),
          ),
        ],
      ),
    );
  }
}
