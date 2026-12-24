import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../player/player_controller.dart';
import 'audio_playback_notifier.dart';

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
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioQueueSheet(engineFactory: engineFactory),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final queue = audioState.queue;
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
      subtitle: Formatters.ltrIsolate('${queue.length}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: Icon(
                    Icons.shuffle_rounded,
                    size: 16,
                    color: audioState.shuffleEnabled
                        ? Colors.black
                        : OHPalette.textSecondary,
                  ),
                  label: Text(
                    audioState.shuffleEnabled
                        ? l10n.audioShuffleOn
                        : l10n.audioShuffleOff,
                    style: TextStyle(
                      color: audioState.shuffleEnabled
                          ? Colors.black
                          : OHPalette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: audioState.shuffleEnabled
                      ? accent
                      : OHPalette.surfaceElevated,
                  side: BorderSide(
                    color: audioState.shuffleEnabled
                        ? accent
                        : OHPalette.borderHairline,
                  ),
                  onPressed: notifier.toggleShuffle,
                ),
                ActionChip(
                  avatar: Icon(
                    repeatIcon,
                    size: 16,
                    color: audioState.repeatMode != AudioRepeatMode.off
                        ? Colors.black
                        : OHPalette.textSecondary,
                  ),
                  label: Text(
                    repeatLabel,
                    style: TextStyle(
                      color: audioState.repeatMode != AudioRepeatMode.off
                          ? Colors.black
                          : OHPalette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: audioState.repeatMode != AudioRepeatMode.off
                      ? accent
                      : OHPalette.surfaceElevated,
                  side: BorderSide(
                    color: audioState.repeatMode != AudioRepeatMode.off
                        ? accent
                        : OHPalette.borderHairline,
                  ),
                  onPressed: notifier.cycleRepeatMode,
                ),
                if (hasUpcoming)
                  ActionChip(
                    avatar: const Icon(
                      Icons.clear_all_rounded,
                      size: 16,
                      color: OHPalette.textSecondary,
                    ),
                    label: Text(
                      l10n.audioClearUpcoming,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: OHPalette.surfaceElevated,
                    side: const BorderSide(color: OHPalette.borderHairline),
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
                style: const TextStyle(color: OHPalette.textSecondary),
              ),
            )
          else
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: queue.length,
                onReorderItem: (oldIndex, newIndex) => notifier.reorderQueue(
                  oldIndex,
                  newIndex > oldIndex ? newIndex + 1 : newIndex,
                ),
                itemBuilder: (context, index) {
                  final track = queue[index];
                  final isCurrent = index == audioState.currentIndex;
                  return Padding(
                    key: ValueKey('${track.contentUri}_$index'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: isCurrent
                          ? accent.withValues(alpha: 0.14)
                          : OHPalette.surfaceElevated,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isCurrent
                              ? accent.withValues(alpha: 0.65)
                              : OHPalette.borderHairline,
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
                          color: isCurrent ? accent : OHPalette.textSecondary,
                          size: 20,
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent ? accent : OHPalette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${track.artist} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs))}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textMuted,
                            fontSize: 11,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: OHPalette.textMuted,
                              ),
                              onPressed: () => notifier.removeFromQueue(index),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: const Icon(
                                Icons.drag_handle_rounded,
                                color: OHPalette.textMuted,
                                size: 20,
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
        ],
      ),
    );
  }
}
