import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../player/player_controller.dart';
import 'audio_playback_notifier.dart';
import 'audio_queues_manager_sheet.dart';

class AudioQueueSheet extends ConsumerWidget {
  const AudioQueueSheet({
    super.key,
    this.engineFactory,
  });

  final PlayerEngineFactory? engineFactory;

  static Future<void> show(
    BuildContext context, {
    PlayerEngineFactory? engineFactory,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioQueueSheet(engineFactory: engineFactory),
    );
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
          queue: s.queue,
          queues: s.queues,
          activeQueue: s.activeQueue,
          activeQueueId: s.activeQueueId,
          currentIndex: s.currentIndex,
          repeatMode: s.repeatMode,
          shuffleEnabled: s.shuffleEnabled,
          isPlaying: s.isPlaying,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final queue = audioState.queue;
    final queues = audioState.queues;
    final queueCount = queues.isEmpty ? 1 : queues.length;
    final activeQueueName =
        audioState.activeQueue?.name ?? AudioQueueManager.defaultQueueName;
    final hasUpcoming =
        queue.length > 1 && audioState.currentIndex >= 0;

    final repeatLabel = switch (audioState.repeatMode) {
      AudioRepeatMode.off => l10n.audioRepeatOff,
      AudioRepeatMode.all => l10n.audioRepeatAll,
      AudioRepeatMode.one => l10n.audioRepeatOne,
    };
    final repeatIcon = switch (audioState.repeatMode) {
      AudioRepeatMode.one => Icons.repeat_one_rounded,
      _ => Icons.repeat_rounded,
    };

    return OhBottomSheetContainer(
      title: l10n.audioQueueTitle,
      subtitle: Formatters.ltrIsolate(
        '${l10n.audioTracksCountPlural(queue.length)} · ${l10n.audioQueueCountBadge(queueCount, AudioQueueManager.maxQueues)}',
      ),
      trailing: TextButton.icon(
        key: const ValueKey('audio_queue_manage_btn'),
        onPressed: () => AudioQueuesManagerSheet.show(context),
        icon: Icon(Icons.layers_rounded, size: 17, color: accent),
        label: Text(
          l10n.audioManageQueues,
          style: TextStyle(
            color: accent,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Queue Switcher Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Container(
              key: const ValueKey('audio_queue_switcher_bar'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.playlist_play_rounded, color: accent, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          activeQueueName,
                          key: const ValueKey('audio_queue_active_name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        key: const ValueKey('audio_queue_count_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            l10n.audioQueueCountBadge(
                              queueCount,
                              AudioQueueManager.maxQueues,
                            ),
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (queues.length > 1) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: queues.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (ctx, idx) {
                          final q = queues[idx];
                          final isSelected = q.id == audioState.activeQueueId;
                          return ChoiceChip(
                            key: ValueKey('audio_queue_switch_chip_${q.id}'),
                            showCheckmark: false,
                            label: Text(
                              q.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            selected: isSelected,
                            selectedColor: accent,
                            backgroundColor: oh.surfaceCard,
                            visualDensity: VisualDensity.compact,
                            labelStyle: TextStyle(
                              color: isSelected ? onAccent : oh.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(
                              color: isSelected ? accent : oh.borderHairline,
                            ),
                            onSelected: (_) => notifier.switchQueue(q.id),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: Icon(
                    Icons.shuffle_rounded,
                    size: 16,
                    color: audioState.shuffleEnabled
                        ? onAccent
                        : oh.textSecondary,
                  ),
                  label: Text(
                    audioState.shuffleEnabled
                        ? l10n.audioShuffleOn
                        : l10n.audioShuffleOff,
                    style: TextStyle(
                      color: audioState.shuffleEnabled
                          ? onAccent
                          : oh.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: audioState.shuffleEnabled
                      ? accent
                      : oh.surfaceElevated,
                  side: BorderSide(
                    color: audioState.shuffleEnabled
                        ? accent
                        : oh.borderHairline,
                  ),
                  onPressed: notifier.toggleShuffle,
                ),
                ActionChip(
                  avatar: Icon(
                    repeatIcon,
                    size: 16,
                    color: audioState.repeatMode != AudioRepeatMode.off
                        ? onAccent
                        : oh.textSecondary,
                  ),
                  label: Text(
                    repeatLabel,
                    style: TextStyle(
                      color: audioState.repeatMode != AudioRepeatMode.off
                          ? onAccent
                          : oh.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: audioState.repeatMode != AudioRepeatMode.off
                      ? accent
                      : oh.surfaceElevated,
                  side: BorderSide(
                    color: audioState.repeatMode != AudioRepeatMode.off
                        ? accent
                        : oh.borderHairline,
                  ),
                  onPressed: notifier.cycleRepeatMode,
                ),
                if (hasUpcoming)
                  ActionChip(
                    avatar: Icon(
                      Icons.clear_all_rounded,
                      size: 16,
                      color: oh.textSecondary,
                    ),
                    label: Text(
                      l10n.audioClearUpcoming,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: oh.surfaceElevated,
                    side: BorderSide(color: oh.borderHairline),
                    onPressed: notifier.clearUpcomingQueue,
                  ),
              ],
            ),
          ),
          if (queue.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
              child: Text(
                l10n.audioQueueEmpty,
                style: TextStyle(color: oh.textSecondary),
              ),
            )
          else
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (queue.length * 76.0 + 24.0).clamp(
                    120.0,
                    MediaQuery.sizeOf(context).height * 0.58,
                  ),
                ),
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: queue.length,
                proxyDecorator: (child, index, animation) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (ctx, child) {
                      final t = Curves.easeOut.transform(animation.value);
                      final scale = 1.0 + (0.02 * t);
                      return Transform.scale(
                        scale: scale,
                        child: Material(
                          color: Colors.transparent,
                          elevation: 0,
                          borderRadius: BorderRadius.circular(14),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.55 * t),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: 0.30 * t,
                                  ),
                                  blurRadius: 16 * t,
                                  offset: Offset(0, 6 * t),
                                ),
                              ],
                            ),
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: child,
                  );
                },
                onReorderItem: (oldIndex, newIndex) => notifier.reorderQueue(
                  oldIndex,
                  newIndex > oldIndex ? newIndex + 1 : newIndex,
                ),
                itemBuilder: (context, index) {
                  final track = queue[index];
                  final isCurrent = index == audioState.currentIndex;
                  return Padding(
                    key: ValueKey(track.contentUri),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: isCurrent
                          ? accent.withValues(alpha: 0.14)
                          : oh.surfaceElevated,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isCurrent
                              ? accent.withValues(alpha: 0.65)
                              : oh.borderHairline,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        onTap: () => notifier.jumpToQueueIndex(
                          index,
                          engineFactory: engineFactory,
                        ),
                        leading: Icon(
                          isCurrent && audioState.isPlaying
                              ? Icons.graphic_eq_rounded
                              : Icons.music_note_rounded,
                          color: isCurrent ? accent : oh.textSecondary,
                          size: 20,
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent ? accent : oh.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${track.artist} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs))}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textMuted,
                            fontSize: 11,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.playlistRemoveItem,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: oh.textMuted,
                              ),
                              onPressed: () => notifier.removeFromQueue(index),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Center(
                                  child: Icon(
                                    Icons.drag_handle_rounded,
                                    color: oh.textMuted,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              ),
            ),
        ],
      ),
    );
  }
}
