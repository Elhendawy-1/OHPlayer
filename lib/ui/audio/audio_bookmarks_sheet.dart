import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../../player/tools/bookmark_label_formatter.dart';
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

  void _showBookmarkDialog({
    required BuildContext context,
    required String title,
    required int positionMs,
    required String initialName,
    required AppLocalizations l10n,
    required Color accent,
    required ValueChanged<String> onSave,
  }) {
    final textCtrl = TextEditingController(text: initialName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          title,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Formatters.ltrIsolate(Formatters.formatDurationMs(positionMs)),
              style: TextStyle(
                color: accent,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              autofocus: true,
              style: const TextStyle(color: OHPalette.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.bookmarkNameHint,
                hintStyle: const TextStyle(color: OHPalette.textMuted),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () {
              final value = textCtrl.text.trim();
              Navigator.pop(ctx);
              onSave(value);
            },
            child: Text(
              l10n.bookmarkSaveBtn,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(textCtrl.dispose);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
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
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent.withValues(alpha: 0.65)),
                backgroundColor: accent.withValues(alpha: 0.18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onPressed: () {
                final frozenPosMs = ref.read(audioPlaybackProvider).positionMs;
                _showBookmarkDialog(
                  context: context,
                  title: l10n.audioBookmarkAdd,
                  positionMs: frozenPosMs,
                  initialName: '',
                  l10n: l10n,
                  accent: accent,
                  onSave: (name) {
                    final label = BookmarkLabelFormatter.resolveSavedLabel(
                      name,
                      l10n.bookmarkDefaultScene,
                    );
                    store.addBookmark(
                      contentUri: track.contentUri,
                      positionMs: frozenPosMs,
                      label: label,
                    );
                  },
                );
              },
              icon: Icon(Icons.bookmark_add_rounded, color: accent, size: 18),
              label: Text(
                l10n.audioBookmarkAdd,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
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
                    return GestureDetector(
                      onTap: () {
                        notifier.seekTo(b.positionMs);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: OHPalette.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: OHPalette.borderHairline),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                Formatters.ltrIsolate(
                                  Formatters.formatDurationMs(b.positionMs),
                                ),
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                BookmarkLabelFormatter.resolveSavedLabel(
                                  BookmarkLabelFormatter.editableInitialName(
                                    b.label,
                                  ),
                                  l10n.bookmarkDefaultScene,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _showBookmarkDialog(
                                context: context,
                                title: l10n.bookmarkRenameTitle,
                                positionMs: b.positionMs,
                                initialName:
                                    BookmarkLabelFormatter.editableInitialName(
                                  b.label,
                                ),
                                l10n: l10n,
                                accent: accent,
                                onSave: (name) {
                                  if (name.trim().isNotEmpty) {
                                    store.renameBookmark(b.id, name.trim());
                                  }
                                },
                              ),
                              icon: const Icon(
                                Icons.edit_rounded,
                                size: 16,
                                color: OHPalette.textSecondary,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: OHPalette.textSecondary,
                                size: 18,
                              ),
                              onPressed: () => store.deleteBookmark(b.id),
                            ),
                          ],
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
