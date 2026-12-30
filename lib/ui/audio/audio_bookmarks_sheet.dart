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
    this.followActiveTrack = false,
  });

  final AudioItem track;
  final bool followActiveTrack;

  static Future<void> show(
    BuildContext context, {
    required AudioItem track,
    bool followActiveTrack = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioBookmarksSheet(
        track: track,
        followActiveTrack: followActiveTrack,
      ),
    );
  }

  Future<void> _showBookmarkDialog({
    required BuildContext context,
    required String title,
    required int positionMs,
    required String initialName,
    required AppLocalizations l10n,
    required Color accent,
    required ValueChanged<String> onSave,
  }) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _BookmarkTextDialog(
        title: title,
        positionMs: positionMs,
        initialName: initialName,
        hintText: l10n.bookmarkNameHint,
        cancelLabel: l10n.cancelBtn,
        saveLabel: l10n.bookmarkSaveBtn,
        accent: accent,
      ),
    );
    if (result != null) {
      onSave(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final store = ref.read(dataStoreProvider);
    final effectiveTrack = followActiveTrack
        ? (ref.watch(audioPlaybackProvider.select((s) => s.activeTrack)) ??
            track)
        : track;

    return OhBottomSheetContainer(
      title: l10n.audioBookmarksTitle,
      subtitle: effectiveTrack.title,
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
                    // Store empty string when blank so default label localizes dynamically on read.
                    store.addBookmark(
                      contentUri: effectiveTrack.contentUri,
                      positionMs: frozenPosMs,
                      label: name.trim(),
                    );
                  },
                );
              },
              icon: Icon(Icons.bookmark_add_rounded, color: accent, size: 18),
              label: Text(
                l10n.audioBookmarkAdd,
                style: TextStyle(
                  color: oh.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Flexible(
            child: StreamBuilder<List<VideoBookmark>>(
              stream: store.watchBookmarksForVideo(effectiveTrack.contentUri),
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
                        style: TextStyle(color: oh.textSecondary),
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
                      color: oh.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: oh.borderHairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          notifier.seekTo(b.positionMs);
                          Navigator.of(context).pop();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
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
                                  style: TextStyle(
                                    color: oh.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.bookmarkRenameTitle,
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                onPressed: () => _showBookmarkDialog(
                                  context: context,
                                  title: l10n.bookmarkRenameTitle,
                                  positionMs: b.positionMs,
                                  initialName: BookmarkLabelFormatter
                                      .editableInitialName(b.label),
                                  l10n: l10n,
                                  accent: accent,
                                  onSave: (name) {
                                    if (name.trim().isNotEmpty) {
                                      store.renameBookmark(b.id, name.trim());
                                    }
                                  },
                                ),
                                icon: Icon(
                                  Icons.edit_rounded,
                                  size: 17,
                                  color: oh.textSecondary,
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.fileOpDelete,
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: oh.textSecondary,
                                  size: 18,
                                ),
                                onPressed: () => store.deleteBookmark(b.id),
                              ),
                            ],
                          ),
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

/// Owns and disposes its [TextEditingController] cleanly in [State.dispose]
/// so dialog exit animations never touch a disposed controller.
class _BookmarkTextDialog extends StatefulWidget {
  const _BookmarkTextDialog({
    required this.title,
    required this.positionMs,
    required this.initialName,
    required this.hintText,
    required this.cancelLabel,
    required this.saveLabel,
    required this.accent,
  });

  final String title;
  final int positionMs;
  final String initialName;
  final String hintText;
  final String cancelLabel;
  final String saveLabel;
  final Color accent;

  @override
  State<_BookmarkTextDialog> createState() => _BookmarkTextDialogState();
}

class _BookmarkTextDialogState extends State<_BookmarkTextDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return AlertDialog(
      backgroundColor: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: oh.borderHairline),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: oh.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            Formatters.ltrIsolate(
              Formatters.formatDurationMs(widget.positionMs),
            ),
            style: TextStyle(
              color: widget.accent,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => Navigator.of(context).pop(_ctrl.text.trim()),
            style: TextStyle(color: oh.textPrimary),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: TextStyle(color: oh.textMuted),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            widget.cancelLabel,
            style: TextStyle(color: oh.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: Text(
            widget.saveLabel,
            style: TextStyle(
              color: widget.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
