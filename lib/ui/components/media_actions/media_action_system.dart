import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/oh_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../oh_dialogs.dart';

/// Unified media actions across Videos, Audio, Folders, Playlists,
/// External Storage, and Multi-Selection toolbars.
enum MediaAction {
  play,
  playNext,
  addToQueue,
  playAsAudio,
  extractAudio,
  share,
  addToPlaylist,
  favorite,
  move,
  copy,
  rename,
  delete,
  fileInfo,
  openWith,
  openContainingFolder,
  moveToVault,
  folderSettings,
  pinFolder,
  hideFolder,
  editTags,
  cutAudio,
  viewCover,
  pinShortcut,
}

enum MediaActionContext {
  video,
  audio,
  folder,
  externalVideo,
  externalAudio,
  externalFolder,
  playlistVideo,
  multiSelection,
}

enum MediaActionGroup {
  primary,
  organize,
  destructive,
}

@immutable
class MediaActionItemSpec {
  const MediaActionItemSpec({
    required this.action,
    required this.icon,
    required this.group,
    this.isDestructive = false,
  });

  final MediaAction action;
  final IconData icon;
  final MediaActionGroup group;
  final bool isDestructive;
}

/// Returns ONLY context-appropriate actions for [context] ordered cleanly in
/// Primary → Organize → Destructive groups.
List<MediaAction> actionsForContext(
  MediaActionContext context, {
  bool isFavorite = false,
  bool isPinned = false,
  bool isHidden = false,
  bool allowVault = true,
  bool allowOpenWith = true,
  bool allowOpenContainingFolder = true,
  bool allowMoveCopy = true,
  bool allowRename = true,
  bool allowExtractAudio = true,
}) {
  final list = switch (context) {
    MediaActionContext.video => <MediaAction>[
        MediaAction.play,
        MediaAction.playNext,
        MediaAction.playAsAudio,
        if (allowExtractAudio) MediaAction.extractAudio,
        MediaAction.favorite,
        MediaAction.addToPlaylist,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.move,
        if (allowMoveCopy) MediaAction.copy,
        if (allowRename) MediaAction.rename,
        if (allowVault) MediaAction.moveToVault,
        MediaAction.fileInfo,
        if (allowOpenContainingFolder) MediaAction.openContainingFolder,
        if (allowOpenWith) MediaAction.openWith,
        MediaAction.delete,
      ],
    MediaActionContext.audio => <MediaAction>[
        MediaAction.play,
        MediaAction.playNext,
        MediaAction.addToQueue,
        MediaAction.addToPlaylist,
        MediaAction.favorite,
        MediaAction.editTags,
        MediaAction.cutAudio,
        MediaAction.viewCover,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.move,
        if (allowMoveCopy) MediaAction.copy,
        if (allowRename) MediaAction.rename,
        MediaAction.fileInfo,
        if (allowOpenContainingFolder) MediaAction.openContainingFolder,
        if (allowOpenWith) MediaAction.openWith,
        MediaAction.delete,
      ],
    MediaActionContext.folder => <MediaAction>[
        MediaAction.play,
        MediaAction.addToPlaylist,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.move,
        if (allowMoveCopy) MediaAction.copy,
        if (allowRename) MediaAction.rename,
        MediaAction.pinFolder,
        MediaAction.pinShortcut,
        MediaAction.hideFolder,
        MediaAction.folderSettings,
        if (allowVault) MediaAction.moveToVault,
        MediaAction.fileInfo,
        MediaAction.delete,
      ],
    MediaActionContext.externalVideo => <MediaAction>[
        MediaAction.play,
        MediaAction.playAsAudio,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.copy,
        if (allowMoveCopy) MediaAction.move,
        if (allowRename) MediaAction.rename,
        MediaAction.fileInfo,
        if (allowOpenWith) MediaAction.openWith,
        MediaAction.delete,
      ],
    MediaActionContext.externalAudio => <MediaAction>[
        MediaAction.play,
        MediaAction.playNext,
        MediaAction.addToQueue,
        MediaAction.favorite,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.copy,
        if (allowMoveCopy) MediaAction.move,
        if (allowRename) MediaAction.rename,
        MediaAction.fileInfo,
        if (allowOpenWith) MediaAction.openWith,
        MediaAction.delete,
      ],
    MediaActionContext.externalFolder => <MediaAction>[
        MediaAction.play,
        MediaAction.share,
        if (allowMoveCopy) MediaAction.copy,
        if (allowMoveCopy) MediaAction.move,
        if (allowRename) MediaAction.rename,
        MediaAction.fileInfo,
        MediaAction.delete,
      ],
    MediaActionContext.playlistVideo => <MediaAction>[
        MediaAction.play,
        MediaAction.playNext,
        MediaAction.playAsAudio,
        MediaAction.favorite,
        MediaAction.share,
        MediaAction.fileInfo,
        if (allowOpenContainingFolder) MediaAction.openContainingFolder,
        MediaAction.delete,
      ],
    MediaActionContext.multiSelection => <MediaAction>[
        MediaAction.share,
        MediaAction.addToPlaylist,
        if (allowMoveCopy) MediaAction.copy,
        if (allowMoveCopy) MediaAction.move,
        if (allowVault) MediaAction.moveToVault,
        MediaAction.delete,
      ],
  };
  return List<MediaAction>.unmodifiable(list);
}

MediaActionItemSpec specForMediaAction(
  MediaAction action, {
  bool isFavorite = false,
  bool isPinned = false,
  bool isHidden = false,
}) {
  return switch (action) {
    MediaAction.play => const MediaActionItemSpec(
        action: MediaAction.play,
        icon: Icons.play_arrow_rounded,
        group: MediaActionGroup.primary,
      ),
    MediaAction.playNext => const MediaActionItemSpec(
        action: MediaAction.playNext,
        icon: Icons.queue_play_next_rounded,
        group: MediaActionGroup.primary,
      ),
    MediaAction.addToQueue => const MediaActionItemSpec(
        action: MediaAction.addToQueue,
        icon: Icons.queue_music_rounded,
        group: MediaActionGroup.primary,
      ),
    MediaAction.playAsAudio => const MediaActionItemSpec(
        action: MediaAction.playAsAudio,
        icon: Icons.headphones_rounded,
        group: MediaActionGroup.primary,
      ),
    MediaAction.extractAudio => const MediaActionItemSpec(
        action: MediaAction.extractAudio,
        icon: Icons.audiotrack_rounded,
        group: MediaActionGroup.primary,
      ),
    MediaAction.share => const MediaActionItemSpec(
        action: MediaAction.share,
        icon: Icons.share_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.favorite => MediaActionItemSpec(
        action: MediaAction.favorite,
        icon: isFavorite
            ? Icons.favorite_rounded
            : Icons.favorite_border_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.addToPlaylist => const MediaActionItemSpec(
        action: MediaAction.addToPlaylist,
        icon: Icons.playlist_add_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.move => const MediaActionItemSpec(
        action: MediaAction.move,
        icon: Icons.drive_file_move_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.copy => const MediaActionItemSpec(
        action: MediaAction.copy,
        icon: Icons.file_copy_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.rename => const MediaActionItemSpec(
        action: MediaAction.rename,
        icon: Icons.drive_file_rename_outline_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.moveToVault => const MediaActionItemSpec(
        action: MediaAction.moveToVault,
        icon: Icons.lock_outline_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.folderSettings => const MediaActionItemSpec(
        action: MediaAction.folderSettings,
        icon: Icons.tune_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.pinFolder => MediaActionItemSpec(
        action: MediaAction.pinFolder,
        icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.hideFolder => MediaActionItemSpec(
        action: MediaAction.hideFolder,
        icon: isHidden
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.fileInfo => const MediaActionItemSpec(
        action: MediaAction.fileInfo,
        icon: Icons.info_outline_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.openContainingFolder => const MediaActionItemSpec(
        action: MediaAction.openContainingFolder,
        icon: Icons.folder_open_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.openWith => const MediaActionItemSpec(
        action: MediaAction.openWith,
        icon: Icons.open_in_new_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.editTags => const MediaActionItemSpec(
        action: MediaAction.editTags,
        icon: Icons.sell_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.cutAudio => const MediaActionItemSpec(
        action: MediaAction.cutAudio,
        icon: Icons.content_cut_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.viewCover => const MediaActionItemSpec(
        action: MediaAction.viewCover,
        icon: Icons.image_outlined,
        group: MediaActionGroup.organize,
      ),
    MediaAction.pinShortcut => const MediaActionItemSpec(
        action: MediaAction.pinShortcut,
        icon: Icons.add_to_home_screen_rounded,
        group: MediaActionGroup.organize,
      ),
    MediaAction.delete => const MediaActionItemSpec(
        action: MediaAction.delete,
        icon: Icons.delete_outline_rounded,
        group: MediaActionGroup.destructive,
        isDestructive: true,
      ),
  };
}

String labelForMediaAction(
  MediaAction action,
  AppLocalizations l10n, {
  required MediaActionContext actionContext,
  bool isFavorite = false,
  bool isPinned = false,
  bool isHidden = false,
}) {
  final isFolder = actionContext == MediaActionContext.folder ||
      actionContext == MediaActionContext.externalFolder;
  final isAudio = actionContext == MediaActionContext.audio ||
      actionContext == MediaActionContext.externalAudio;

  return switch (action) {
    MediaAction.play => isFolder ? l10n.playlistPlayAll : l10n.actionPlayNow,
    MediaAction.playNext => l10n.audioPlayNext,
    MediaAction.addToQueue => l10n.audioAddToQueue,
    MediaAction.playAsAudio => l10n.actionPlayAsAudio,
    MediaAction.extractAudio => l10n.actionExtractAudio,
    MediaAction.share => isFolder ? l10n.shareFolderTitle : l10n.actionShare,
    MediaAction.addToPlaylist =>
      isAudio ? l10n.audioPlaylistAddBtn : l10n.playlistAddBtn,
    MediaAction.favorite => isAudio
        ? (isFavorite ? l10n.audioFavoriteRemove : l10n.audioFavoriteAdd)
        : (isFavorite ? l10n.favoriteRemove : l10n.favoriteAdd),
    MediaAction.move => isFolder ? l10n.folderActionMove : l10n.fileOpMove,
    MediaAction.copy => l10n.fileOpCopy,
    MediaAction.rename => isFolder ? l10n.folderRename : l10n.videoRename,
    MediaAction.delete => isFolder ? l10n.folderDelete : l10n.fileOpDelete,
    MediaAction.fileInfo =>
      isFolder ? l10n.folderInfoTitle : l10n.mediaInfoTitle,
    MediaAction.openWith => l10n.actionOpenWith,
    MediaAction.openContainingFolder => l10n.audioOpenContainingFolder,
    MediaAction.moveToVault =>
      isFolder ? l10n.folderActionMoveToVault : l10n.moveToVault,
    MediaAction.folderSettings => l10n.folderSettingsTitle,
    MediaAction.pinFolder => isPinned ? l10n.folderUnpin : l10n.folderPin,
    MediaAction.hideFolder => isHidden ? l10n.folderRestore : l10n.folderHide,
    MediaAction.editTags => l10n.mediaActionEditTags,
    MediaAction.cutAudio => l10n.mediaActionCutAudio,
    MediaAction.viewCover => l10n.mediaActionViewCover,
    MediaAction.pinShortcut => l10n.mediaActionPinShortcut,
  };
}

/// Unified OLED action sheet built on [OhBottomSheetContainer] with 48dp touch
/// targets, visual grouping (Primary / Organize / Destructive), and RTL support.
Future<MediaAction?> showMediaActionsSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required MediaActionContext actionContext,
  required ValueChanged<MediaAction> onAction,
  List<MediaAction>? actions,
  bool isFavorite = false,
  bool isPinned = false,
  bool isHidden = false,
  bool allowVault = true,
  bool allowOpenWith = true,
  bool allowOpenContainingFolder = true,
  bool allowMoveCopy = true,
  bool allowRename = true,
  bool allowExtractAudio = true,
}) async {
  final effectiveActions = actions ??
      actionsForContext(
        actionContext,
        isFavorite: isFavorite,
        isPinned: isPinned,
        isHidden: isHidden,
        allowVault: allowVault,
        allowOpenWith: allowOpenWith,
        allowOpenContainingFolder: allowOpenContainingFolder,
        allowMoveCopy: allowMoveCopy,
        allowRename: allowRename,
        allowExtractAudio: allowExtractAudio,
      );

  final picked = await showModalBottomSheet<MediaAction>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (_) => MediaActionSystemSheet(
      title: title,
      subtitle: subtitle,
      actionContext: actionContext,
      actions: effectiveActions,
      isFavorite: isFavorite,
      isPinned: isPinned,
      isHidden: isHidden,
    ),
  );

  if (picked != null) {
    onAction(picked);
  }
  return picked;
}

class MediaActionSystemSheet extends StatelessWidget {
  const MediaActionSystemSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.actionContext,
    required this.actions,
    this.isFavorite = false,
    this.isPinned = false,
    this.isHidden = false,
  });

  final String title;
  final String? subtitle;
  final MediaActionContext actionContext;
  final List<MediaAction> actions;
  final bool isFavorite;
  final bool isPinned;
  final bool isHidden;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;

    final primary = <MediaActionItemSpec>[];
    final organize = <MediaActionItemSpec>[];
    final destructive = <MediaActionItemSpec>[];

    for (final action in actions) {
      final spec = specForMediaAction(
        action,
        isFavorite: isFavorite,
        isPinned: isPinned,
        isHidden: isHidden,
      );
      switch (spec.group) {
        case MediaActionGroup.primary:
          primary.add(spec);
        case MediaActionGroup.organize:
          organize.add(spec);
        case MediaActionGroup.destructive:
          destructive.add(spec);
      }
    }

    final groups = <List<MediaActionItemSpec>>[
      if (primary.isNotEmpty) primary,
      if (organize.isNotEmpty) organize,
      if (destructive.isNotEmpty) destructive,
    ];

    return OhBottomSheetContainer(
      title: title,
      subtitle: subtitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Divider(height: 1, color: colors.borderHairline),
                ),
              for (final spec in groups[i])
                _UnifiedActionTile(
                  spec: spec,
                  label: labelForMediaAction(
                    spec.action,
                    l10n,
                    actionContext: actionContext,
                    isFavorite: isFavorite,
                    isPinned: isPinned,
                    isHidden: isHidden,
                  ),
                  accent: accent,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(spec.action);
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UnifiedActionTile extends StatelessWidget {
  const _UnifiedActionTile({
    required this.spec,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final MediaActionItemSpec spec;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final fg = spec.isDestructive
        ? colors.danger
        : (spec.group == MediaActionGroup.primary
            ? accent
            : colors.textPrimary);
    final iconBg = spec.isDestructive
        ? colors.danger.withValues(alpha: 0.14)
        : (spec.group == MediaActionGroup.primary
            ? accent.withValues(alpha: 0.14)
            : colors.surfaceElevated);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 12, 6),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(spec.icon, color: fg, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: spec.isDestructive
                          ? colors.danger
                          : colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Share choice sheet for folders: "Share Media Files" vs "Share as ZIP Archive".
enum FolderShareChoice { mediaFiles, zipArchive }

Future<FolderShareChoice?> showFolderShareChoiceSheet(
  BuildContext context, {
  required String folderName,
  int mediaCount = 0,
}) {
  final l10n = AppLocalizations.of(context)!;
  final accent = Theme.of(context).colorScheme.primary;
  return showModalBottomSheet<FolderShareChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => OhBottomSheetContainer(
      title: l10n.shareFolderTitle,
      subtitle: mediaCount > 0
          ? '$folderName · ${l10n.videosCountPlural(mediaCount)}'
          : folderName,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ShareChoiceTile(
              icon: Icons.perm_media_rounded,
              title: l10n.shareFolderMediaFiles,
              accent: accent,
              onTap: () => Navigator.of(ctx).pop(FolderShareChoice.mediaFiles),
            ),
            const SizedBox(height: 8),
            _ShareChoiceTile(
              icon: Icons.folder_zip_rounded,
              title: l10n.shareFolderAsZip,
              accent: accent,
              onTap: () => Navigator.of(ctx).pop(FolderShareChoice.zipArchive),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ShareChoiceTile extends StatelessWidget {
  const _ShareChoiceTile({
    required this.icon,
    required this.title,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
            child: Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.textMuted,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
