import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/transcription/transcription_service.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Bottom sheet for managing official offline Whisper GGML speech-to-text models.
class SttModelsSheet extends ConsumerStatefulWidget {
  const SttModelsSheet({
    super.key,
    this.selectedModelId,
    this.onModelSelected,
  });

  final String? selectedModelId;
  final ValueChanged<String>? onModelSelected;

  static Future<String?> show(
    BuildContext context, {
    String? selectedModelId,
    ValueChanged<String>? onModelSelected,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SttModelsSheet(
        selectedModelId: selectedModelId,
        onModelSelected: onModelSelected,
      ),
    );
  }

  @override
  ConsumerState<SttModelsSheet> createState() => _SttModelsSheetState();
}

class _SttModelsSheetState extends ConsumerState<SttModelsSheet> {
  String? _activeModelId;
  final Set<String> _cancelledIds = {};

  @override
  void initState() {
    super.initState();
    _activeModelId = widget.selectedModelId ?? WhisperModelSpec.baseQ51.id;
    Future.microtask(() {
      if (!mounted) return;
      ref.read(transcriptionServiceProvider.notifier).listDownloadedModels();
    });
  }

  Future<void> _confirmAndDownload(WhisperModelSpec spec) async {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OHRadii.lg),
          side: BorderSide(color: colors.borderHairline),
        ),
        title: Text(
          'Download ${spec.displayName}?',
          style: TextStyle(color: colors.textPrimary, fontSize: 16),
        ),
        content: Text(
          '${spec.approxSizeLabel} · ${l10n.sttOfflinePrivacyNotice}',
          style: TextStyle(color: colors.textSecondary, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelBtn, style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: OHTheme.contrastSafeOnColor(colors.accent),
            ),
            child: const Text('Download'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    _cancelledIds.remove(spec.id);
    await ref
        .read(transcriptionServiceProvider.notifier)
        .downloadModel(spec.id, userConsented: true);
  }

  Future<void> _deleteModel(WhisperModelSpec spec) async {
    await ref.read(transcriptionServiceProvider.notifier).deleteModel(spec.id);
    if (!mounted) return;
    if (_activeModelId == spec.id) {
      setState(() => _activeModelId = null);
    }
  }

  void _selectModel(WhisperModelSpec spec) {
    setState(() => _activeModelId = spec.id);
    widget.onModelSelected?.call(spec.id);
    Navigator.of(context).pop(spec.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final sttState = ref.watch(transcriptionServiceProvider);

    return OhBottomSheetContainer(
      title: l10n.sttOfflineModelsTitle,
      subtitle: 'Whisper GGML',
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(OHRadii.md),
                border: Border.all(
                  color: colors.success.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: colors.success, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.sttOfflinePrivacyNotice,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final spec in WhisperModelSpec.catalog) ...[
              _ModelCard(
                spec: spec,
                isDownloaded: sttState.isModelDownloaded(spec.id),
                isSelected: _activeModelId == spec.id,
                download: sttState.modelDownloads[spec.id],
                isCancelling: _cancelledIds.contains(spec.id),
                onDownload: () => _confirmAndDownload(spec),
                onCancel: () {
                  setState(() => _cancelledIds.add(spec.id));
                  ref
                      .read(transcriptionServiceProvider.notifier)
                      .cancelModelDownload(spec.id);
                },
                onSelect: () => _selectModel(spec),
                onDelete: () => _deleteModel(spec),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.spec,
    required this.isDownloaded,
    required this.isSelected,
    required this.download,
    required this.isCancelling,
    required this.onDownload,
    required this.onCancel,
    required this.onSelect,
    required this.onDelete,
  });

  final WhisperModelSpec spec;
  final bool isDownloaded;
  final bool isSelected;
  final ModelDownloadProgress? download;
  final bool isCancelling;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final isDownloading = (download?.isDownloading ?? false) && !isCancelling;
    final pct = ((download?.progress ?? 0) * 100).round().clamp(0, 100);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(OHRadii.md),
        border: Border.all(
          color: isSelected
              ? colors.accent.withValues(alpha: 0.7)
              : colors.borderHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  spec.displayName,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surfaceCard,
                  borderRadius: BorderRadius.circular(OHRadii.pill),
                  border: Border.all(color: colors.borderHairline),
                ),
                child: Text(
                  Formatters.ltrIsolate(spec.approxSizeLabel),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (isDownloaded && isSelected) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_circle_rounded, color: colors.accent, size: 18),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            spec.description,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          if (download?.errorMessage != null && !isDownloading) ...[
            const SizedBox(height: 6),
            Text(
              download!.errorMessage!,
              style: TextStyle(color: colors.danger, fontSize: 12),
            ),
          ],
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(OHRadii.pill),
              child: LinearProgressIndicator(
                value: (download?.progress ?? 0) > 0 ? download!.progress : null,
                minHeight: 6,
                backgroundColor: colors.surfaceCard,
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Downloading ${Formatters.ltrIsolate('$pct%')}',
                  style: TextStyle(color: colors.accent, fontSize: 12),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onCancel,
                  child: Text(
                    AppLocalizations.of(context)!.sttCancelBtn,
                    style: TextStyle(color: colors.danger),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (isDownloaded) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isSelected ? null : onSelect,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor:
                            OHTheme.contrastSafeOnColor(colors.accent),
                        disabledBackgroundColor:
                            colors.accent.withValues(alpha: 0.2),
                        disabledForegroundColor: colors.accent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(OHRadii.sm),
                        ),
                      ),
                      icon: Icon(
                        isSelected ? Icons.check_rounded : Icons.play_arrow_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isSelected
                            ? AppLocalizations.of(context)!.sttModelInstalled
                            : 'Select',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Delete model',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline_rounded, color: colors.danger),
                  ),
                ] else
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDownload,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.accent.withValues(alpha: 0.6)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(OHRadii.sm),
                        ),
                      ),
                      icon: Icon(Icons.download_rounded, color: colors.accent, size: 18),
                      label: Text(
                        'Download',
                        style: TextStyle(
                          color: colors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
