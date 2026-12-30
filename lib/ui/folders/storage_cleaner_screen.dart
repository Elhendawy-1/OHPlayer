import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/storage_cleaner_analyzer.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/library_notifier.dart';

class StorageCleanerScreen extends ConsumerStatefulWidget {
  const StorageCleanerScreen({super.key});

  @override
  ConsumerState<StorageCleanerScreen> createState() =>
      _StorageCleanerScreenState();
}

class _StorageCleanerScreenState extends ConsumerState<StorageCleanerScreen> {
  int _tab = 0; // 0: Duplicates, 1: Largest, 2: Watched
  final Set<String> _selectedUris = {};
  StorageCleanerReport? _report;
  List<VideoItem>? _analyzedVideosRef;
  int _analysisGen = 0;

  void _scheduleAnalysisIfNeeded(List<VideoItem> allVideos) {
    if (identical(_analyzedVideosRef, allVideos) && _report != null) return;
    _analyzedVideosRef = allVideos;
    final gen = ++_analysisGen;
    unawaited(
      analyzeStorageCleanerInIsolate(allVideos).then((computed) {
        if (!mounted || gen != _analysisGen) return;
        setState(() => _report = computed);
      }),
    );
  }

  int _selectedBytes(List<VideoItem> allVideos) {
    var total = 0;
    for (final v in allVideos) {
      if (_selectedUris.contains(v.contentUri)) {
        total += v.sizeBytes;
      }
    }
    return total;
  }

  void _toggleUri(String uri) {
    setState(() {
      if (!_selectedUris.remove(uri)) {
        _selectedUris.add(uri);
      }
    });
  }

  Future<void> _deleteSelected(List<VideoItem> allVideos) async {
    if (_selectedUris.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final targets =
        allVideos.where((v) => _selectedUris.contains(v.contentUri)).toList();
    if (targets.isEmpty) return;
    final bytes = targets.fold<int>(0, (s, v) => s + v.sizeBytes);
    final sizeLabel = Formatters.ltrIsolate(Formatters.formatFileSize(bytes));

    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.storageCleanerConfirmTitle,
      message: l10n.storageCleanerConfirmMessage(targets.length, sizeLabel),
      confirmLabel: l10n.fileOpDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!confirmed || !mounted) return;

    await ref.read(libraryProvider.notifier).deleteVideos(targets);
    if (!mounted) return;
    setState(() => _selectedUris.clear());
    showOhSnackBar(context, l10n.storageCleanerDone(sizeLabel, targets.length));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final libState = ref.watch(libraryProvider);
    final allVideos = libState.allUnvaultedVideos;
    _scheduleAnalysisIfNeeded(allVideos);
    final report = _report;
    if (report == null) {
      return Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          title: Text(
            l10n.storageCleanerTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        body: Center(
          child: CircularProgressIndicator(color: accent),
        ),
      );
    }
    final selBytes = _selectedBytes(allVideos);
    final maxSize = report.largestVideos.isNotEmpty
        ? report.largestVideos.first.sizeBytes
        : 1;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        title: Text(
          l10n.storageCleanerTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // Summary Banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surfaceCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.borderHairline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryMetric(
                      label: l10n.storageCleanerTotalLibrary,
                      value: Formatters.ltrIsolate(
                        Formatters.formatFileSize(report.totalLibraryBytes),
                      ),
                      color: colors.textPrimary,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    color: colors.borderHairline,
                  ),
                  Expanded(
                    child: _SummaryMetric(
                      label: l10n.storageCleanerReclaimable,
                      value: Formatters.ltrIsolate(
                        Formatters.formatFileSize(
                          report.totalReclaimableBytes,
                        ),
                      ),
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3 Segmented Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _CleanerTab(
                  label:
                      '${l10n.storageCleanerTabDuplicates} (${report.duplicateGroups.length})',
                  active: _tab == 0,
                  accent: accent,
                  onTap: () => setState(() => _tab = 0),
                ),
                const SizedBox(width: 8),
                _CleanerTab(
                  label: l10n.storageCleanerTabLargest,
                  active: _tab == 1,
                  accent: accent,
                  onTap: () => setState(() => _tab = 1),
                ),
                const SizedBox(width: 8),
                _CleanerTab(
                  label:
                      '${l10n.storageCleanerTabWatched} (${report.watchedVideos.length})',
                  active: _tab == 2,
                  accent: accent,
                  onTap: () => setState(() => _tab = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Tab Content
          Expanded(
            child: switch (_tab) {
              0 => _buildDuplicates(l10n, report, colors),
              1 => _buildLargest(l10n, report, maxSize, accent, colors),
              _ => _buildWatched(l10n, report, colors),
            },
          ),
        ],
      ),
      bottomNavigationBar: _selectedUris.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surfaceCard,
                  border: Border(
                    top: BorderSide(color: colors.borderHairline),
                  ),
                ),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _deleteSelected(allVideos),
                  icon: const Icon(Icons.cleaning_services_rounded),
                  label: Text(
                    l10n.storageCleanerFreeCta(
                      Formatters.ltrIsolate(Formatters.formatFileSize(selBytes)),
                      _selectedUris.length,
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildDuplicates(
    AppLocalizations l10n,
    StorageCleanerReport report,
    OHThemeColors colors,
  ) {
    if (report.duplicateGroups.isEmpty) {
      return _EmptyCleanerMessage(
        icon: Icons.verified_rounded,
        message: l10n.storageCleanerNoDuplicates,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: report.duplicateGroups.length,
      itemBuilder: (context, index) {
        final group = report.duplicateGroups[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CleanerVideoRow(
                video: group.keep,
                selected: _selectedUris.contains(group.keep.contentUri),
                trailingBadge: l10n.storageCleanerKeepBadge,
                badgeColor: colors.success,
                onTap: () => _toggleUri(group.keep.contentUri),
              ),
              for (final dup in group.duplicates) ...[
                Divider(height: 12, color: colors.borderHairline),
                _CleanerVideoRow(
                  video: dup,
                  selected: _selectedUris.contains(dup.contentUri),
                  onTap: () => _toggleUri(dup.contentUri),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildLargest(
    AppLocalizations l10n,
    StorageCleanerReport report,
    int maxSize,
    Color accent,
    OHThemeColors colors,
  ) {
    if (report.largestVideos.isEmpty) {
      return _EmptyCleanerMessage(
        icon: Icons.storage_rounded,
        message: l10n.storageCleanerNoVideos,
      );
    }
    final safeMax = maxSize > 0 ? maxSize : 1;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: report.largestVideos.length,
      itemBuilder: (context, index) {
        final v = report.largestVideos[index];
        final ratio = (v.sizeBytes / safeMax).clamp(0.03, 1.0);
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.borderHairline),
          ),
          child: Column(
            children: [
              _CleanerVideoRow(
                video: v,
                selected: _selectedUris.contains(v.contentUri),
                onTap: () => _toggleUri(v.contentUri),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 4,
                  backgroundColor: colors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWatched(
    AppLocalizations l10n,
    StorageCleanerReport report,
    OHThemeColors colors,
  ) {
    if (report.watchedVideos.isEmpty) {
      return _EmptyCleanerMessage(
        icon: Icons.done_all_rounded,
        message: l10n.storageCleanerNoWatched,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: report.watchedVideos.length,
      itemBuilder: (context, index) {
        final v = report.watchedVideos[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.borderHairline),
          ),
          child: _CleanerVideoRow(
            video: v,
            selected: _selectedUris.contains(v.contentUri),
            onTap: () => _toggleUri(v.contentUri),
          ),
        );
      },
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CleanerTab extends StatelessWidget {
  const _CleanerTab({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.16)
                : colors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? accent.withValues(alpha: 0.55)
                  : colors.borderHairline,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? accent : colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _CleanerVideoRow extends StatelessWidget {
  const _CleanerVideoRow({
    required this.video,
    required this.selected,
    required this.onTap,
    this.trailingBadge,
    this.badgeColor,
  });

  final VideoItem video;
  final bool selected;
  final VoidCallback onTap;
  final String? trailingBadge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Row(
        children: [
          Checkbox(
            value: selected,
            activeColor: colors.danger,
            onChanged: (_) => onTap(),
          ),
          SizedBox(
            width: 60,
            height: 38,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: VideoThumbnailBox(contentUri: video.contentUri),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${video.folderName} · ${Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (trailingBadge != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (badgeColor ?? colors.success).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                trailingBadge!,
                style: TextStyle(
                  color: badgeColor ?? colors.success,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCleanerMessage extends StatelessWidget {
  const _EmptyCleanerMessage({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: colors.textMuted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
