import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'audio_playback_notifier.dart';

/// Manager sheet for creating, switching, renaming, merging, replacing,
/// and deleting up to 20 independent audio queues.
class AudioQueuesManagerSheet extends ConsumerWidget {
  const AudioQueuesManagerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioQueuesManagerSheet(),
    );
  }

  Future<void> _createQueue(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.audioNewQueue,
      confirmLabel: l10n.audioCreateQueueButton,
      cancelLabel: l10n.cancelBtn,
      hintText: l10n.audioQueueNameHint,
      maxLength: AudioQueueManager.maxQueueNameLength,
    );
    if (!context.mounted || name == null || name.trim().isEmpty) return;
    final res = await notifier.createQueue(name.trim(), switchTo: false);
    if (!context.mounted) return;
    if (res.isLimitReached) {
      showOhSnackBar(context, l10n.audioQueueLimitReached);
    } else if (res.isOk && res.affectedQueue != null) {
      showOhSnackBar(
        context,
        l10n.audioQueueCreatedNotice(res.affectedQueue!.name),
      );
    }
  }

  Future<void> _renameQueue(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AudioQueueEntry queue,
  ) async {
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.audioQueueRename,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      initialValue: queue.name,
      hintText: l10n.audioQueueNameHint,
      maxLength: AudioQueueManager.maxQueueNameLength,
    );
    if (!context.mounted || name == null || name.trim().isEmpty) return;
    ref.read(audioPlaybackProvider.notifier).renameQueue(queue.id, name.trim());
  }

  Future<void> _deleteQueue(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AudioQueueEntry queue,
  ) async {
    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.audioQueueDeleteConfirmTitle,
      message: l10n.audioQueueDeleteConfirmBody(queue.name),
      confirmLabel: l10n.audioQueueDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!context.mounted || !confirmed) return;
    await ref.read(audioPlaybackProvider.notifier).deleteQueue(queue.id);
  }

  Future<AudioQueueEntry?> _pickOtherQueue(
    BuildContext context, {
    required String title,
    required List<AudioQueueEntry> candidates,
    required AppLocalizations l10n,
  }) async {
    if (candidates.isEmpty) {
      showOhSnackBar(context, l10n.audioQueueNoOtherQueues);
      return null;
    }
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return showDialog<AudioQueueEntry>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: oh.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: oh.borderHairline),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: oh.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: candidates.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, idx) {
              final item = candidates[idx];
              return Material(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(Icons.queue_music_rounded, color: accent),
                  title: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: oh.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.audioTracksCountPlural(item.tracks.length),
                    style: TextStyle(color: oh.textSecondary, fontSize: 11.5),
                  ),
                  onTap: () => Navigator.of(ctx).pop(item),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              l10n.cancelBtn,
              style: TextStyle(color: oh.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _mergeInto(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AudioQueueEntry source,
    List<AudioQueueEntry> allQueues,
  ) async {
    final others = allQueues.where((q) => q.id != source.id).toList();
    final target = await _pickOtherQueue(
      context,
      title: l10n.audioQueueMergeTargetTitle,
      candidates: others,
      l10n: l10n,
    );
    if (!context.mounted || target == null) return;
    final res = await ref.read(audioPlaybackProvider.notifier).mergeQueues(
          sourceQueueId: source.id,
          targetQueueId: target.id,
        );
    if (context.mounted && res.isOk) {
      showOhSnackBar(context, l10n.audioQueueMergedNotice(target.name));
    }
  }

  Future<void> _replaceWith(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AudioQueueEntry target,
    List<AudioQueueEntry> allQueues,
  ) async {
    final others = allQueues.where((q) => q.id != target.id).toList();
    final source = await _pickOtherQueue(
      context,
      title: l10n.audioQueueReplaceTargetTitle,
      candidates: others,
      l10n: l10n,
    );
    if (!context.mounted || source == null) return;
    final res = await ref.read(audioPlaybackProvider.notifier).replaceQueue(
          targetQueueId: target.id,
          sourceQueueId: source.id,
        );
    if (context.mounted && res.isOk) {
      showOhSnackBar(context, l10n.audioQueueReplacedNotice(target.name));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final audioState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          queues: s.queues,
          activeQueueId: s.activeQueueId,
          activeTrackUri: s.activeTrack?.contentUri,
          isPlaying: s.isPlaying,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final queues = audioState.queues;
    final activeId = audioState.activeQueueId;
    final atLimit = queues.length >= AudioQueueManager.maxQueues;

    return OhBottomSheetContainer(
      title: l10n.audioQueuesTitle,
      subtitle: Formatters.ltrIsolate(
        l10n.audioQueueCountBadge(queues.length, AudioQueueManager.maxQueues),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  key: const ValueKey('audio_queues_new_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed:
                      atLimit ? null : () => _createQueue(context, ref, l10n),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    l10n.audioNewQueue,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (atLimit) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.audioQueueLimitReached,
                    key: const ValueKey('audio_queues_limit_notice'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: oh.warning,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: queues.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, idx) {
                final q = queues[idx];
                final isActive = q.id == activeId;
                final resolvedTrack = q.resolvedActiveTrack;
                final posLabel = Formatters.ltrIsolate(
                  Formatters.formatDurationMs(
                    isActive
                        ? notifier.positionNotifier.value
                        : q.lastPositionMs,
                  ),
                );
                final subtitleText = resolvedTrack != null
                    ? '${l10n.audioTracksCountPlural(q.tracks.length)} · ${l10n.audioQueueLastPlayedAt(resolvedTrack.title, posLabel)}'
                    : (q.tracks.isEmpty
                        ? l10n.audioQueueEmptyTracks
                        : l10n.audioTracksCountPlural(q.tracks.length));

                return Material(
                  key: ValueKey('queue_card_${q.id}'),
                  color: isActive
                      ? accent.withValues(alpha: 0.14)
                      : oh.surfaceElevated,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isActive
                          ? accent.withValues(alpha: 0.65)
                          : oh.borderHairline,
                    ),
                  ),
                  child: ListTile(
                    onTap: () => notifier.switchQueue(q.id),
                    leading: Icon(
                      isActive
                          ? Icons.playlist_play_rounded
                          : Icons.queue_music_rounded,
                      color: isActive ? accent : oh.textSecondary,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            q.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isActive ? accent : oh.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isActive) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Text(
                              l10n.audioQueueActiveBadge,
                              style: TextStyle(
                                color: onAccent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      subtitleText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      key: ValueKey('queue_menu_${q.id}'),
                      color: oh.surfaceCard,
                      icon: Icon(Icons.more_vert_rounded, color: oh.textMuted),
                      onSelected: (action) {
                        switch (action) {
                          case 'switch':
                            notifier.switchQueue(q.id);
                          case 'rename':
                            _renameQueue(context, ref, l10n, q);
                          case 'merge':
                            _mergeInto(context, ref, l10n, q, queues);
                          case 'replace':
                            _replaceWith(context, ref, l10n, q, queues);
                          case 'delete':
                            _deleteQueue(context, ref, l10n, q);
                        }
                      },
                      itemBuilder: (_) => [
                        if (!isActive)
                          PopupMenuItem(
                            value: 'switch',
                            child: Text(
                              l10n.audioQueueSwitch,
                              style: TextStyle(color: oh.textPrimary),
                            ),
                          ),
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(
                            l10n.audioQueueRename,
                            style: TextStyle(color: oh.textPrimary),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'merge',
                          child: Text(
                            l10n.audioQueueMergeInto,
                            style: TextStyle(color: oh.textPrimary),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'replace',
                          child: Text(
                            l10n.audioQueueReplaceWith,
                            style: TextStyle(color: oh.textPrimary),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            l10n.audioQueueDelete,
                            style: TextStyle(color: oh.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
