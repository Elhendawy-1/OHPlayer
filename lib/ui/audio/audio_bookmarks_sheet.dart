import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'audio_playback_notifier.dart';

class AudioBookmarksSheet extends ConsumerWidget {
  const AudioBookmarksSheet({
    super.key,
    required this.track,
  });

  final AudioItem track;

  static Future<void> show(BuildContext context, {required AudioItem track}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioBookmarksSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final store = ref.read(dataStoreProvider);

    return OhBottomSheetContainer(
      title: l10n.audioBookmarksTitle,
      subtitle: track.title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: OHPalette.pureWhite,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final posMs = audioState.positionMs;
                final formatted = Formatters.formatDurationMs(posMs);
                final label = await OhTextInputDialog.show(
                  context,
                  title: l10n.audioBookmarkAdd,
                  initialValue: formatted,
                  confirmLabel: l10n.bookmarkSaveBtn,
                  cancelLabel: l10n.cancelBtn,
                );
                if (label == null) return;
                final clean = label.trim().isEmpty ? formatted : label.trim();
                await store.addBookmark(
                  contentUri: track.contentUri,
                  positionMs: posMs,
                  label: clean,
                );
              },
              icon: const Icon(Icons.bookmark_add_rounded, size: 18),
              label: Text(
                '${l10n.audioBookmarkAdd} (${Formatters.ltrIsolate(Formatters.formatDurationMs(audioState.positionMs))})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Flexible(
            child: StreamBuilder<List<VideoBookmark>>(
              stream: store.watchBookmarksForVideo(track.contentUri),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const [];
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 32,
                      horizontal: 24,
                    ),
                    child: Center(
                      child: Text(
                        l10n.audioBookmarksEmpty,
                        style: const TextStyle(color: OHPalette.textSecondary),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final b = items[index];
                    return Material(
                      color: OHPalette.surfaceElevated,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: OHPalette.borderHairline),
                      ),
                      child: ListTile(
                        dense: true,
                        onTap: () {
                          notifier.seekTo(b.positionMs);
                          Navigator.of(context).pop();
                        },
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            Formatters.ltrIsolate(
                              Formatters.formatDurationMs(b.positionMs),
                            ),
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          b.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: OHPalette.textMuted,
                            size: 18,
                          ),
                          onPressed: () => store.deleteBookmark(b.id),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
