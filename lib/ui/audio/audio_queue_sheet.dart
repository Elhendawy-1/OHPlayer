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
    final oh = context.ohColors;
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
                        ? oh.onAccent
                        : oh.textSecondary,
                  ),
                  label: Text(
                    audioState.shuffleEnabled
                        ? l10n.audioShuffleOn
                        : l10n.audioShuffleOff,
                    style: TextStyle(
                      color: audioState.shuffleEnabled
                          ? oh.onAccent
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
                        ? oh.onAccent
                        : oh.textSecondary,
                  ),
                  label: Text(
                    repeatLabel,
                    style: TextStyle(
                      color: audioState.repeatMode != AudioRepeatMode.off
                          ? oh.onAccent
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
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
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
                              visualDensity: VisualDensity.compact,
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
        ],
      ),
    );
  }
}
