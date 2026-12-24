import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../l10n/app_localizations.dart';

class SelectionTopBar extends StatelessWidget {
  const SelectionTopBar({
    super.key,
    required this.selectedCount,
    required this.onClose,
    required this.onSelectAll,
  });

  final int selectedCount;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: OHPalette.surfaceCard,
        border: Border(
          bottom: BorderSide(color: OHPalette.borderHairline),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: OHPalette.textPrimary),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              l10n.fileOpSelectedCount(selectedCount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: onSelectAll,
            child: Text(
              l10n.fileOpSelectAll,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SelectionBottomActionBar extends StatelessWidget {
  const SelectionBottomActionBar({
    super.key,
    required this.onMove,
    required this.onVault,
    required this.onDelete,
    this.onAddToPlaylist,
    this.isBusy = false,
  });

  final VoidCallback onMove;
  final VoidCallback onVault;
  final VoidCallback onDelete;
  final VoidCallback? onAddToPlaylist;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: OHPalette.glassFill,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: OHPalette.glassStroke),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (onAddToPlaylist != null)
            Expanded(
              child: _ActionBarButton(
                icon: Icons.playlist_add_rounded,
                label: l10n.playlistsTitle,
                color: Theme.of(context).colorScheme.primary,
                onTap: isBusy ? null : onAddToPlaylist,
              ),
            ),
          Expanded(
            child: _ActionBarButton(
              icon: Icons.drive_file_move_rounded,
              label: l10n.fileOpMove,
              color: OHPalette.textPrimary,
              onTap: isBusy ? null : onMove,
            ),
          ),
          Expanded(
            child: _ActionBarButton(
              icon: Icons.lock_rounded,
              label: l10n.fileOpVault,
              color: Theme.of(context).colorScheme.primary,
              onTap: isBusy ? null : onVault,
            ),
          ),
          Expanded(
            child: _ActionBarButton(
              icon: Icons.delete_outline_rounded,
              label: l10n.fileOpDelete,
              color: Colors.redAccent,
              onTap: isBusy ? null : onDelete,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBarButton extends StatelessWidget {
  const _ActionBarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MoveToFolderBottomSheet extends StatefulWidget {
  const MoveToFolderBottomSheet({
    super.key,
    required this.folders,
    required this.onSelectFolder,
    required this.onCreateFolderAndMove,
    this.title,
    this.subtitle,
    this.excludeSubtreePath,
    this.excludeExactParentPath,
  });

  final List<TargetFolderOption> folders;
  final ValueChanged<TargetFolderOption> onSelectFolder;
  final void Function(String parentPath, String folderName) onCreateFolderAndMove;
  final String? title;
  final String? subtitle;
  final String? excludeSubtreePath;
  final String? excludeExactParentPath;

  @override
  State<MoveToFolderBottomSheet> createState() =>
      _MoveToFolderBottomSheetState();
}

class _MoveToFolderBottomSheetState extends State<MoveToFolderBottomSheet> {
  bool _creatingFolder = false;
  final TextEditingController _nameController = TextEditingController();

  String _normPath(String raw) =>
      raw.replaceAll('\\', '/').trim().replaceAll(RegExp(r'/+$'), '').toLowerCase();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final subtreeLower = widget.excludeSubtreePath?.trim().isNotEmpty == true
        ? _normPath(widget.excludeSubtreePath!)
        : null;
    final parentLower = widget.excludeExactParentPath?.trim().isNotEmpty == true
        ? _normPath(widget.excludeExactParentPath!)
        : null;
    final visibleFolders = widget.folders.where((f) {
      final p = _normPath(f.path);
      if (subtreeLower != null &&
          (p == subtreeLower || p.startsWith('$subtreeLower/'))) {
        return false;
      }
      if (parentLower != null && p == parentLower) {
        return false;
      }
      return true;
    }).toList();
    String defaultParent = '';
    if (isIos) {
      for (final f in widget.folders) {
        if (f.displayName == 'OH Player' || f.relativePath == 'OH Player') {
          defaultParent = f.path;
          break;
        }
      }
    } else {
      for (final f in widget.folders) {
        if (f.displayName.toLowerCase() == 'movies' &&
            f.relativePath.toLowerCase() == 'movies') {
          defaultParent = f.path;
          break;
        }
      }
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title ?? l10n.fileOpMoveToFolderTitle,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: OHPalette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (widget.subtitle != null &&
                          widget.subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _creatingFolder = !_creatingFolder),
                  icon: Icon(Icons.create_new_folder_rounded,
                      color: accent, size: 18),
                  label: Text(
                    l10n.fileOpCreateFolder,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (_creatingFolder) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      autofocus: true,
                      style: const TextStyle(color: OHPalette.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.fileOpFolderNameHint,
                        hintStyle: const TextStyle(color: OHPalette.textMuted),
                        filled: true,
                        fillColor: OHPalette.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: OHPalette.borderHairline),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OHPalette.pureWhite,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final raw = _nameController.text;
                      final clean =
                          VideoFileOperationMath.sanitizeFolderName(raw);
                      if (clean.isEmpty) return;
                      Navigator.pop(context);
                      widget.onCreateFolderAndMove(defaultParent, clean);
                    },
                    child: Text(
                      l10n.fileOpCreateAndMove,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (visibleFolders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    l10n.fileOpNoFolders,
                    style: const TextStyle(color: OHPalette.textMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: visibleFolders.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: OHPalette.borderHairline, height: 1),
                  itemBuilder: (ctx, idx) {
                    final folder = visibleFolders[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_rounded, color: accent),
                      title: Text(
                        folder.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        folder.relativePath,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Text(
                        '${folder.videoCount}',
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onSelectFolder(folder);
                      },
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

class DeleteVideosConfirmDialog extends StatelessWidget {
  const DeleteVideosConfirmDialog({
    super.key,
    required this.count,
    required this.onConfirm,
  });

  final int count;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      title: Text(
        l10n.fileOpDeleteConfirmTitle,
        style: const TextStyle(
          color: OHPalette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        l10n.fileOpDeleteConfirmBody(count),
        style: const TextStyle(color: OHPalette.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            l10n.fileOpCancel,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () {
            Navigator.pop(context);
            onConfirm();
          },
          child: Text(
            l10n.fileOpDelete,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
