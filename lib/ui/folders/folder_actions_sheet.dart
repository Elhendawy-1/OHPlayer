import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_shared_widgets.dart';
import 'folder_settings_sheet.dart';

/// Pure-OLED bottom sheet shown on long-press (or `⋮` tap) of any folder.
/// Provides Add to Playlist, Share Folder (Media / ZIP), Copy Folder, Move
/// Folder, Move to Private Vault, 4 quick utilities (Pin, Hide/Restore,
/// Rename, Settings), and a separated Delete card.
class FolderActionsBottomSheet extends StatelessWidget {
  const FolderActionsBottomSheet({
    super.key,
    required this.folder,
    this.isPinned = false,
    this.tag = FolderTag.general,
    required this.onAddToPlaylist,
    required this.onMoveFolder,
    required this.onMoveToVault,
    required this.onTogglePin,
    required this.onToggleHide,
    required this.onRename,
    required this.onOpenSettings,
    required this.onDelete,
    this.onCopyFolder,
    this.onShareFolder,
    this.onShowFolderInfo,
  });

  final FolderSummary folder;
  final bool isPinned;
  final FolderTag tag;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onMoveFolder;
  final VoidCallback onMoveToVault;
  final VoidCallback onTogglePin;
  final VoidCallback onToggleHide;
  final VoidCallback onRename;
  final VoidCallback onOpenSettings;
  final VoidCallback onDelete;
  final VoidCallback? onCopyFolder;
  final ValueChanged<FolderShareChoice>? onShareFolder;
  final VoidCallback? onShowFolderInfo;

  static Future<void> show(
    BuildContext context, {
    required FolderSummary folder,
    bool isPinned = false,
    FolderTag tag = FolderTag.general,
    required VoidCallback onAddToPlaylist,
    required VoidCallback onMoveFolder,
    required VoidCallback onMoveToVault,
    required VoidCallback onTogglePin,
    required VoidCallback onToggleHide,
    required VoidCallback onRename,
    required VoidCallback onOpenSettings,
    required VoidCallback onDelete,
    VoidCallback? onCopyFolder,
    ValueChanged<FolderShareChoice>? onShareFolder,
    VoidCallback? onShowFolderInfo,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => FolderActionsBottomSheet(
        folder: folder,
        isPinned: isPinned,
        tag: tag,
        onAddToPlaylist: onAddToPlaylist,
        onMoveFolder: onMoveFolder,
        onMoveToVault: onMoveToVault,
        onTogglePin: onTogglePin,
        onToggleHide: onToggleHide,
        onRename: onRename,
        onOpenSettings: onOpenSettings,
        onDelete: onDelete,
        onCopyFolder: onCopyFolder,
        onShareFolder: onShareFolder,
        onShowFolderInfo: onShowFolderInfo,
      ),
    );
  }

  void _run(BuildContext context, VoidCallback callback) {
    Navigator.of(context).pop();
    callback();
  }

  Future<void> _handleShareFolder(BuildContext context) async {
    final cb = onShareFolder;
    if (cb == null) return;
    final navigator = Navigator.of(context);
    final rootContext = navigator.context;
    navigator.pop();
    final choice = await showFolderShareChoiceSheet(
      rootContext,
      folderName: folder.folderName,
      mediaCount: folder.videoCount + folder.audioCount,
    );
    if (choice != null) {
      cb(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.84;
    final isEmpty = folder.videoCount == 0;
    final sizeLabel = Formatters.formatFileSize(folder.totalSizeBytes);

    final metaParts = <String>[
      l10n.videosCountPlural(folder.videoCount),
      if (folder.totalDurationMs > 0)
        Formatters.formatDurationMs(folder.totalDurationMs),
      if (folder.totalSizeBytes > 0) sizeLabel,
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: OHPalette.surfaceCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: OHPalette.borderHairline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: OHPalette.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Compact Folder Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        height: 42,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: folder.coverUri == null
                                  ? DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: OHPalette.surfaceElevated,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: OHPalette.borderHairline,
                                        ),
                                      ),
                                      child: Icon(
                                        folderTagIcon(tag),
                                        color: accent,
                                        size: 20,
                                      ),
                                    )
                                  : VideoThumbnailBox(
                                      contentUri: folder.coverUri,
                                      iconSize: 18,
                                    ),
                            ),
                            if (folder.coverUri != null &&
                                tag != FolderTag.general)
                              PositionedDirectional(
                                bottom: 3,
                                end: 3,
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.78),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Icon(
                                    folderTagIcon(tag),
                                    size: 11,
                                    color: accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    folder.folderName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (isPinned) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.push_pin_rounded,
                                    size: 13,
                                    color: accent,
                                  ),
                                ],
                                if (folder.isExcluded) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: OHPalette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: OHPalette.borderHairline,
                                      ),
                                    ),
                                    child: Text(
                                      l10n.folderHiddenBadge,
                                      style: const TextStyle(
                                        color: OHPalette.textSecondary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              Formatters.ltrIsolate(metaParts.join('  •  ')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).closeButtonTooltip,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: OHPalette.textSecondary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Primary Actions Card
                Material(
                  color: OHPalette.surfaceCard,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: OHPalette.borderHairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FolderActionRow(
                        icon: Icons.playlist_add_rounded,
                        iconColor: accent,
                        title: l10n.folderActionAddToPlaylist,
                        subtitle: isEmpty
                            ? l10n.folderEmptyNoVideosHint
                            : l10n.folderActionAddToPlaylistHint(
                                folder.videoCount,
                              ),
                        enabled: !isEmpty,
                        onTap: isEmpty
                            ? null
                            : () => _run(context, onAddToPlaylist),
                      ),
                      if (onShareFolder != null) ...[
                        const Divider(height: 1, color: OHPalette.borderHairline),
                        _FolderActionRow(
                          icon: Icons.share_rounded,
                          iconColor: accent,
                          title: l10n.shareFolderTitle,
                          subtitle: isEmpty && folder.audioCount == 0
                              ? l10n.shareEmptyFolderNotice
                              : '${l10n.shareFolderMediaFiles} · ${l10n.shareFolderAsZip}',
                          enabled: !isEmpty || folder.audioCount > 0,
                          onTap: (isEmpty && folder.audioCount == 0)
                              ? null
                              : () => _handleShareFolder(context),
                        ),
                      ],
                      if (onCopyFolder != null) ...[
                        const Divider(height: 1, color: OHPalette.borderHairline),
                        _FolderActionRow(
                          icon: Icons.file_copy_outlined,
                          iconColor: OHPalette.electricCyan,
                          title: l10n.fileOpCopyToFolderTitle,
                          subtitle: l10n.fileOpCopy,
                          onTap: () => _run(context, onCopyFolder!),
                        ),
                      ],
                      const Divider(height: 1, color: OHPalette.borderHairline),
                      _FolderActionRow(
                        icon: Icons.drive_file_move_rounded,
                        iconColor: OHPalette.electricCyan,
                        title: l10n.folderActionMove,
                        subtitle: l10n.folderActionMoveHint,
                        onTap: () => _run(context, onMoveFolder),
                      ),
                      if (onShowFolderInfo != null) ...[
                        const Divider(height: 1, color: OHPalette.borderHairline),
                        _FolderActionRow(
                          icon: Icons.info_outline_rounded,
                          iconColor: OHPalette.textSecondary,
                          title: l10n.folderInfoTitle,
                          subtitle: l10n.folderInfoMediaSummary(
                            folder.videoCount,
                            folder.audioCount,
                            sizeLabel,
                          ),
                          onTap: () => _run(context, onShowFolderInfo!),
                        ),
                      ],
                      const Divider(height: 1, color: OHPalette.borderHairline),
                      _FolderActionRow(
                        icon: Icons.lock_rounded,
                        iconColor: OHPalette.warmGold,
                        title: l10n.folderActionMoveToVault,
                        subtitle: l10n.folderLockVaultHint,
                        onTap: () => _run(context, onMoveToVault),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Quick Utilities Row (4 equal tiles)
                Row(
                  children: [
                    Expanded(
                      child: _QuickUtilityTile(
                        icon: isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        label: isPinned
                            ? l10n.folderActionQuickUnpin
                            : l10n.folderActionQuickPin,
                        highlighted: isPinned,
                        accent: accent,
                        onTap: () => _run(context, onTogglePin),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickUtilityTile(
                        icon: folder.isExcluded
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        label: folder.isExcluded
                            ? l10n.folderRestore
                            : l10n.folderHide,
                        accent: accent,
                        onTap: () => _run(context, onToggleHide),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickUtilityTile(
                        icon: Icons.drive_file_rename_outline_rounded,
                        label: l10n.folderActionQuickRename,
                        accent: accent,
                        onTap: () => _run(context, onRename),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickUtilityTile(
                        icon: Icons.tune_rounded,
                        label: l10n.folderActionQuickSettings,
                        accent: accent,
                        onTap: () => _run(context, onOpenSettings),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Separated Destructive Card
                Material(
                  color: OHPalette.cinemaRed.withValues(alpha: 0.08),
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: OHPalette.cinemaRed.withValues(alpha: 0.32),
                    ),
                  ),
                  child: InkWell(
                    onTap: () => _run(context, onDelete),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: OHPalette.cinemaRed.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: OHPalette.cinemaRed,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.folderDelete,
                                  style: const TextStyle(
                                    color: OHPalette.cinemaRed,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isEmpty
                                      ? l10n.folderDeleteEmptyFolderHint
                                      : l10n.folderDeleteSummary(
                                          folder.videoCount,
                                          sizeLabel,
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: OHPalette.cinemaRed
                                        .withValues(alpha: 0.8),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

class _FolderActionRow extends StatelessWidget {
  const _FolderActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.enabled = true,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = InkWell(
      onTap: enabled ? onTap : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OHPalette.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OHPalette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (enabled)
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: OHPalette.textMuted,
                size: 18,
              ),
          ],
        ),
      ),
    );
    return Semantics(
      enabled: enabled,
      button: true,
      child: enabled ? row : Opacity(opacity: 0.42, child: row),
    );
  }
}

class _QuickUtilityTile extends StatelessWidget {
  const _QuickUtilityTile({
    required this.icon,
    required this.label,
    required this.accent,
    this.highlighted = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = highlighted ? accent : OHPalette.textPrimary;
    return Material(
      color: highlighted
          ? accent.withValues(alpha: 0.14)
          : OHPalette.surfaceCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: highlighted
              ? accent.withValues(alpha: 0.45)
              : OHPalette.borderHairline,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: fg),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
