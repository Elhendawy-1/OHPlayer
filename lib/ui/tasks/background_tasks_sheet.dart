import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_design_tokens.dart';
import '../../core/util/formatters.dart';
import '../../data/tasks/background_task_manager.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Global Background Tasks Center displaying active, queued, completed, failed,
/// and cancelled tasks with real progress and playback-safe controls.
class BackgroundTasksSheet extends ConsumerWidget {
  const BackgroundTasksSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BackgroundTasksSheet(),
    );
  }

  String _statusLabel(AppLocalizations l10n, BackgroundTaskStatus status) {
    switch (status) {
      case BackgroundTaskStatus.queued:
        return l10n.taskStatusQueued;
      case BackgroundTaskStatus.preparing:
        return l10n.taskStatusPreparing;
      case BackgroundTaskStatus.running:
        return l10n.taskStatusActive;
      case BackgroundTaskStatus.paused:
        return l10n.a11yPause;
      case BackgroundTaskStatus.completed:
        return l10n.watchStatsCompleted;
      case BackgroundTaskStatus.failed:
        return l10n.taskStatusFailed;
      case BackgroundTaskStatus.cancelled:
        return l10n.cancelBtn;
    }
  }

  Color _statusColor(OHThemeColors colors, BackgroundTaskStatus status) {
    switch (status) {
      case BackgroundTaskStatus.running:
      case BackgroundTaskStatus.preparing:
        return colors.accent;
      case BackgroundTaskStatus.queued:
      case BackgroundTaskStatus.paused:
        return colors.warning;
      case BackgroundTaskStatus.completed:
        return colors.success;
      case BackgroundTaskStatus.failed:
        return colors.danger;
      case BackgroundTaskStatus.cancelled:
        return colors.textMuted;
    }
  }

  String _formatSpeed(int bytesPerSec) {
    if (bytesPerSec <= 0) return '';
    return '${Formatters.formatFileSize(bytesPerSec)}/s';
  }

  String _formatEta(AppLocalizations l10n, int etaMs) {
    if (etaMs <= 0) return '';
    final seconds = (etaMs / 1000).ceil();
    if (seconds < 60) return l10n.taskEtaSeconds(seconds);
    final minutes = seconds ~/ 60;
    final rem = seconds % 60;
    return l10n.taskEtaMinutesSeconds(minutes, rem);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final state = ref.watch(backgroundTaskManagerProvider);
    final manager = ref.read(backgroundTaskManagerProvider.notifier);
    final tasks = state.tasks;
    final bottomPad = MediaQuery.paddingOf(context).bottom + 24;

    return OhBottomSheetContainer(
      title: l10n.backgroundTasksTitle,
      subtitle: state.activeCount > 0
          ? l10n.backgroundTasksActiveCount(state.activeCount)
          : l10n.backgroundTasksTotalCount(tasks.length),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: tasks.isEmpty
            ? Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.task_alt_rounded,
                      color: colors.textMuted,
                      size: 36,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.backgroundTasksEmpty,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.completedTasks.isNotEmpty)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: TextButton(
                          onPressed: manager.clearCompleted,
                          child: Text(
                            l10n.backgroundTasksClearCompleted,
                            style:
                                TextStyle(color: colors.accent, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPad),
                      itemCount: tasks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        final badgeColor = _statusColor(colors, task.status);
                        final pct = (task.progress * 100).round().clamp(0, 100);
                        final bytesText = task.totalBytes > 0
                            ? '${Formatters.formatFileSize(task.bytesProcessed)} / ${Formatters.formatFileSize(task.totalBytes)}'
                            : '';
                        final speedText = _formatSpeed(task.speedBytesPerSec);
                        final etaText = _formatEta(l10n, task.etaMs);
                        final metaParts = [
                          if (bytesText.isNotEmpty) bytesText,
                          if (speedText.isNotEmpty) speedText,
                          if (etaText.isNotEmpty) etaText,
                        ];

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(OHRadii.md),
                            border: Border.all(color: colors.borderHairline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      task.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.16),
                                      borderRadius:
                                          BorderRadius.circular(OHRadii.pill),
                                    ),
                                    child: Text(
                                      _statusLabel(l10n, task.status),
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (task.status.isActive) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(OHRadii.pill),
                                  child: LinearProgressIndicator(
                                    value: task.progress > 0
                                        ? task.progress
                                        : null,
                                    minHeight: 6,
                                    backgroundColor: colors.surfaceCard,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      badgeColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Text(
                                      Formatters.ltrIsolate('$pct%'),
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (metaParts.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          Formatters.ltrIsolate(
                                            metaParts.join(' · '),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colors.textMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                              if (task.errorMessage != null &&
                                  task.status ==
                                      BackgroundTaskStatus.failed) ...[
                                const SizedBox(height: 6),
                                Text(
                                  task.errorMessage!,
                                  style: TextStyle(
                                    color: colors.danger,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (task.status ==
                                          BackgroundTaskStatus.running &&
                                      task.canPause)
                                    TextButton.icon(
                                      onPressed: () =>
                                          manager.pauseTask(task.id),
                                      icon: const Icon(
                                        Icons.pause_rounded,
                                        size: 16,
                                      ),
                                      label: Text(l10n.a11yPause),
                                    ),
                                  if (task.status ==
                                      BackgroundTaskStatus.paused)
                                    TextButton.icon(
                                      onPressed: () =>
                                          manager.resumeTask(task.id),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                      ),
                                      label: Text(l10n.actionResumeNow),
                                    ),
                                  if (task.status.isActive)
                                    TextButton.icon(
                                      onPressed: () =>
                                          manager.cancelTask(task.id),
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: colors.danger,
                                      ),
                                      label: Text(
                                        l10n.cancelBtn,
                                        style: TextStyle(color: colors.danger),
                                      ),
                                    ),
                                  if (task.status ==
                                          BackgroundTaskStatus.failed &&
                                      task.canRetry)
                                    TextButton.icon(
                                      onPressed: () =>
                                          manager.retryTask(task.id),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      label: Text(l10n.retryBtn),
                                    ),
                                  if (task.status.isTerminal)
                                    TextButton.icon(
                                      onPressed: () =>
                                          manager.dismissTask(task.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                      ),
                                      label: Text(l10n.sheetClose),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
