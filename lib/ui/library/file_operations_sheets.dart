import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

enum FolderTransferMode { move, copy }

typedef FolderChildrenLoader = Future<List<TargetFolderOption>> Function(
  String dirPath,
  String? treeUri,
);

typedef CreateFolderInCurrentCallback = Future<TargetFolderOption?> Function(
  String parentPath,
  String? parentTreeUri,
  String folderName,
);

// ---------------------------------------------------------------------------
// Selection Bars (backed by SelectionController — stay active at 0 selected)
// ---------------------------------------------------------------------------

class SelectionTopBar extends StatelessWidget {
  const SelectionTopBar({
    super.key,
    required this.selectedCount,
    required this.onClose,
    required this.onSelectAll,
    this.controller,
    this.totalVisibleCount,
    this.allSelected,
    this.onDeselectAll,
  });

  final int selectedCount;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final SelectionController? controller;
  final int? totalVisibleCount;
  final bool? allSelected;
  final VoidCallback? onDeselectAll;

  Widget _buildBar(BuildContext context, int effectiveCount) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final computedAllSelected = allSelected ??
        (totalVisibleCount != null &&
            totalVisibleCount! > 0 &&
            effectiveCount >= totalVisibleCount!);
    final canToggleDeselect =
        computedAllSelected && (onDeselectAll != null || controller != null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(
          bottom: BorderSide(color: colors.borderHairline),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: colors.textPrimary),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              l10n.fileOpSelectedCount(effectiveCount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              if (canToggleDeselect) {
                if (onDeselectAll != null) {
                  onDeselectAll!();
                } else {
                  controller?.deselectAll();
                }
              } else {
                onSelectAll();
              }
            },
            child: Text(
              canToggleDeselect ? l10n.fileOpDeselectAll : l10n.fileOpSelectAll,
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

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null) {
      return _buildBar(context, selectedCount);
    }
    return ListenableBuilder(
      listenable: ctrl,
      builder: (ctx, _) => _buildBar(ctx, ctrl.count),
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
    this.onShare,
    this.onCopy,
    this.onTranscribe,
    this.onFavorite,
    this.selectedCount,
    this.controller,
    this.isBusy = false,
    this.showVault = true,
  });

  final VoidCallback onMove;
  final VoidCallback onVault;
  final VoidCallback onDelete;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onShare;
  final VoidCallback? onCopy;
  final VoidCallback? onTranscribe;
  final VoidCallback? onFavorite;
  final int? selectedCount;
  final SelectionController? controller;
  final bool isBusy;
  final bool showVault;

  Widget _buildBar(BuildContext context, bool disabled) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScaleLarge = MediaQuery.textScalerOf(context).scale(14) > 16.5;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.glassFill,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: colors.glassStroke),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final hasSecondary = onAddToPlaylist != null ||
              showVault ||
              onTranscribe != null ||
              onFavorite != null;
          final compact =
              hasSecondary && (constraints.maxWidth < 380 || textScaleLarge);

          return Row(
            children: [
              if (onShare != null)
                Expanded(
                  child: _ActionBarButton(
                    icon: Icons.share_rounded,
                    label: l10n.actionShare,
                    color: colors.textPrimary,
                    onTap: disabled ? null : onShare,
                  ),
                ),
              if (onCopy != null)
                Expanded(
                  child: _ActionBarButton(
                    icon: Icons.file_copy_outlined,
                    label: l10n.fileOpCopy,
                    color: colors.textPrimary,
                    onTap: disabled ? null : onCopy,
                  ),
                ),
              Expanded(
                child: _ActionBarButton(
                  icon: Icons.drive_file_move_rounded,
                  label: l10n.fileOpMove,
                  color: colors.textPrimary,
                  onTap: disabled ? null : onMove,
                ),
              ),
              if (!compact) ...[
                if (onAddToPlaylist != null)
                  Expanded(
                    child: _ActionBarButton(
                      icon: Icons.playlist_add_rounded,
                      label: l10n.playlistsTitle,
                      color: accent,
                      onTap: disabled ? null : onAddToPlaylist,
                    ),
                  ),
                if (showVault)
                  Expanded(
                    child: _ActionBarButton(
                      icon: Icons.lock_rounded,
                      label: l10n.fileOpVault,
                      color: accent,
                      onTap: disabled ? null : onVault,
                    ),
                  ),
              ],
              Expanded(
                child: _ActionBarButton(
                  icon: Icons.delete_outline_rounded,
                  label: l10n.fileOpDelete,
                  color: colors.danger,
                  onTap: disabled ? null : onDelete,
                ),
              ),
              if (compact || onTranscribe != null || onFavorite != null)
                Expanded(
                  child: _SelectionOverflowMenuButton(
                    label: l10n.actionMore,
                    color: disabled ? colors.textMuted : colors.textPrimary,
                    enabled: !disabled,
                    playlistLabel: compact && onAddToPlaylist != null
                        ? l10n.playlistsTitle
                        : null,
                    onAddToPlaylist: compact ? onAddToPlaylist : null,
                    vaultLabel: compact && showVault ? l10n.fileOpVault : null,
                    onVault: compact && showVault ? onVault : null,
                    onTranscribe: onTranscribe,
                    onFavorite: onFavorite,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null) {
      final hasZero = selectedCount != null && selectedCount! <= 0;
      return _buildBar(context, isBusy || hasZero);
    }
    return ListenableBuilder(
      listenable: ctrl,
      builder: (ctx, _) => _buildBar(ctx, isBusy || ctrl.count == 0),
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
    final colors = context.ohColors;
    final enabled = onTap != null;
    final effectiveColor = enabled ? color : colors.textMuted;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: effectiveColor, size: 21),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: effectiveColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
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

class _SelectionOverflowMenuButton extends StatelessWidget {
  const _SelectionOverflowMenuButton({
    required this.label,
    required this.color,
    required this.enabled,
    this.playlistLabel,
    this.onAddToPlaylist,
    this.vaultLabel,
    this.onVault,
    this.onTranscribe,
    this.onFavorite,
  });

  final String label;
  final Color color;
  final bool enabled;
  final String? playlistLabel;
  final VoidCallback? onAddToPlaylist;
  final String? vaultLabel;
  final VoidCallback? onVault;
  final VoidCallback? onTranscribe;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: PopupMenuButton<String>(
        enabled: enabled,
        tooltip: label,
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.borderHairline),
        ),
        onSelected: (value) {
          if (value == 'playlist') {
            onAddToPlaylist?.call();
          } else if (value == 'vault') {
            onVault?.call();
          } else if (value == 'favorite') {
            onFavorite?.call();
          } else if (value == 'transcribe') {
            onTranscribe?.call();
          }
        },
        itemBuilder: (ctx) => [
          if (onFavorite != null)
            PopupMenuItem<String>(
              value: 'favorite',
              child: Row(
                children: [
                  Icon(Icons.favorite_outline_rounded,
                      size: 18, color: colors.accent),
                  const SizedBox(width: 10),
                  Text(
                    isRtl ? 'المفضلة والتصنيفات' : 'Favorites & Categories',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          if (onTranscribe != null)
            PopupMenuItem<String>(
              value: 'transcribe',
              child: Row(
                children: [
                  Icon(Icons.subtitles_outlined,
                      size: 18, color: colors.accent),
                  const SizedBox(width: 10),
                  Text(
                    isRtl ? 'تحويل الصوت لنص' : 'Transcribe Audio',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          if (playlistLabel != null && onAddToPlaylist != null)
            PopupMenuItem<String>(
              value: 'playlist',
              child: Row(
                children: [
                  Icon(Icons.playlist_add_rounded,
                      size: 18, color: colors.accent),
                  const SizedBox(width: 10),
                  Text(
                    playlistLabel!,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          if (vaultLabel != null && onVault != null)
            PopupMenuItem<String>(
              value: 'vault',
              child: Row(
                children: [
                  Icon(Icons.lock_rounded, size: 18, color: colors.accent),
                  const SizedBox(width: 10),
                  Text(
                    vaultLabel!,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.more_horiz_rounded, color: color, size: 21),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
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

// ---------------------------------------------------------------------------
// Navigable Move / Copy-to-Folder Picker w/ Inline Create-New-Folder
// ---------------------------------------------------------------------------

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
    this.excludedSubtreePaths = const [],
    this.isCopyMode = false,
    this.storageVolumes = const [],
    this.loadChildren,
    this.onCreateFolderInCurrent,
    this.onConfirm,
  });

  final List<TargetFolderOption> folders;
  final ValueChanged<TargetFolderOption> onSelectFolder;
  final void Function(String parentPath, String folderName)
      onCreateFolderAndMove;
  final String? title;
  final String? subtitle;
  final String? excludeSubtreePath;
  final String? excludeExactParentPath;
  final List<String> excludedSubtreePaths;
  final bool isCopyMode;
  final List<StorageVolumeInfo> storageVolumes;
  final FolderChildrenLoader? loadChildren;
  final CreateFolderInCurrentCallback? onCreateFolderInCurrent;
  final ValueChanged<TargetFolderOption>? onConfirm;

  bool get _isBrowserMode =>
      loadChildren != null ||
      onCreateFolderInCurrent != null ||
      storageVolumes.isNotEmpty;

  @override
  State<MoveToFolderBottomSheet> createState() =>
      _MoveToFolderBottomSheetState();
}

class _MoveToFolderBottomSheetState extends State<MoveToFolderBottomSheet> {
  bool _creatingFolder = false;
  bool _isLoadingChildren = false;
  bool _isCreatingAsync = false;
  String? _errorText;
  final TextEditingController _nameController = TextEditingController();

  late List<StorageVolumeInfo> _volumes;
  int _activeVolumeIndex = 0;
  final List<TargetFolderOption> _breadcrumbStack = [];
  List<TargetFolderOption> _children = const [];
  TargetFolderOption? _selectedTarget;

  String _normPath(String raw) => raw
      .replaceAll('\\', '/')
      .trim()
      .replaceAll(RegExp(r'/+$'), '')
      .toLowerCase();

  List<String> get _allExcludedSubtrees => [
        if (widget.excludeSubtreePath?.trim().isNotEmpty == true)
          widget.excludeSubtreePath!.trim(),
        for (final p in widget.excludedSubtreePaths)
          if (p.trim().isNotEmpty) p.trim(),
      ];

  bool _isBlockedSubtree(String path) {
    final norm = _normPath(path);
    if (norm.isEmpty) return false;
    for (final blocked in _allExcludedSubtrees) {
      if (VideoFileOperationMath.isParentOrSameDirectory(blocked, path)) {
        return true;
      }
      final blockedNorm = _normPath(blocked);
      if (norm == blockedNorm || norm.startsWith('$blockedNorm/')) {
        return true;
      }
    }
    return false;
  }

  bool _isBlockedExactParent(String path) {
    if (widget.isCopyMode) return false;
    final parent = widget.excludeExactParentPath?.trim();
    if (parent == null || parent.isEmpty) return false;
    return _normPath(path) == _normPath(parent);
  }

  TargetFolderOption get _currentDirectory {
    if (_breadcrumbStack.isNotEmpty) return _breadcrumbStack.last;
    final vol = _volumes[_activeVolumeIndex];
    final tree = vol.treeUri.trim().isNotEmpty ? vol.treeUri : null;
    return TargetFolderOption(
      path: vol.path,
      displayName: vol.name,
      relativePath: vol.name,
      treeUri: tree,
      isExternal: vol.isRemovable || !vol.isPrimary,
    );
  }

  @override
  void initState() {
    super.initState();
    _initVolumes();
    if (widget._isBrowserMode) {
      _loadDirectory(_currentDirectory);
    }
  }

  void _initVolumes() {
    if (widget.storageVolumes.isNotEmpty) {
      _volumes = widget.storageVolumes;
    } else {
      final defaultRootPath = _inferDefaultRootPath();
      _volumes = [
        StorageVolumeInfo(
          name: 'Internal Storage',
          path: defaultRootPath,
          isPrimary: true,
          isRemovable: false,
          storageType: 'internal',
        ),
      ];
    }
    _activeVolumeIndex = 0;
  }

  String _inferDefaultRootPath() {
    for (final f in widget.folders) {
      final p = f.path.replaceAll('\\', '/');
      if (p.startsWith('/storage/emulated/0')) {
        return '/storage/emulated/0';
      }
    }
    return widget.folders.isNotEmpty ? widget.folders.first.path : '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  List<TargetFolderOption> _filterVisibleFolders(
    List<TargetFolderOption> source,
  ) {
    return source.where((f) {
      if (_isBlockedSubtree(f.path)) return false;
      if (_isBlockedExactParent(f.path)) return false;
      return true;
    }).toList();
  }

  Future<void> _loadDirectory(TargetFolderOption dir) async {
    if (widget.loadChildren == null) {
      setState(() {
        _children = _filterVisibleFolders(widget.folders);
        _isLoadingChildren = false;
        _errorText = null;
      });
      return;
    }
    setState(() {
      _isLoadingChildren = true;
      _errorText = null;
    });
    try {
      final loaded = await widget.loadChildren!(dir.path, dir.treeUri);
      if (!mounted) return;
      setState(() {
        _children = _filterVisibleFolders(loaded);
        _isLoadingChildren = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _children = const [];
        _isLoadingChildren = false;
        _errorText = 'load_failed';
      });
    }
  }

  void _switchVolume(int index) {
    if (index == _activeVolumeIndex || index < 0 || index >= _volumes.length) {
      return;
    }
    setState(() {
      _activeVolumeIndex = index;
      _breadcrumbStack.clear();
      _selectedTarget = null;
      _creatingFolder = false;
      _nameController.clear();
    });
    _loadDirectory(_currentDirectory);
  }

  void _enterSubfolder(TargetFolderOption folder) {
    if (_isBlockedSubtree(folder.path)) return;
    setState(() {
      _breadcrumbStack.add(folder);
      _selectedTarget = null;
      _creatingFolder = false;
      _nameController.clear();
    });
    _loadDirectory(folder);
  }

  void _stepBack() {
    if (_breadcrumbStack.isEmpty) return;
    setState(() {
      _breadcrumbStack.removeLast();
      _selectedTarget = null;
    });
    _loadDirectory(_currentDirectory);
  }

  void _jumpToBreadcrumb(int stackIndex) {
    setState(() {
      if (stackIndex < 0) {
        _breadcrumbStack.clear();
      } else if (stackIndex < _breadcrumbStack.length) {
        _breadcrumbStack.removeRange(stackIndex + 1, _breadcrumbStack.length);
      }
      _selectedTarget = null;
    });
    _loadDirectory(_currentDirectory);
  }

  Future<void> _handleCreateFolderInCurrent() async {
    final l10n = AppLocalizations.of(context)!;
    final clean = VideoFileOperationMath.sanitizeFolderName(_nameController.text);
    if (clean.isEmpty || _isCreatingAsync) return;

    final creator = widget.onCreateFolderInCurrent;
    final parent = _currentDirectory;
    if (creator == null) {
      Navigator.pop(context);
      widget.onCreateFolderAndMove(parent.path, clean);
      return;
    }

    setState(() {
      _isCreatingAsync = true;
      _errorText = null;
    });
    try {
      final created = await creator(parent.path, parent.treeUri, clean);
      if (!mounted) return;
      if (created == null) {
        setState(() {
          _isCreatingAsync = false;
          _errorText = l10n.fileOpCreateFolderFailed;
        });
        return;
      }

      // Immediately refresh the list, keep the user inside the Move/Copy
      // picker, and auto-select the newly created folder.
      List<TargetFolderOption> refreshed = _children;
      if (widget.loadChildren != null) {
        try {
          refreshed = _filterVisibleFolders(
            await widget.loadChildren!(parent.path, parent.treeUri),
          );
        } catch (_) {}
      }
      final alreadyListed = refreshed.any(
        (f) => _normPath(f.path) == _normPath(created.path),
      );
      if (!alreadyListed && !_isBlockedSubtree(created.path)) {
        refreshed = [created, ...refreshed];
      }

      if (!mounted) return;
      setState(() {
        _children = refreshed;
        _selectedTarget = created;
        _creatingFolder = false;
        _isCreatingAsync = false;
        _nameController.clear();
      });
      showOhSnackBar(context, l10n.folderCreatedSuccess);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCreatingAsync = false;
        _errorText = l10n.fileOpCreateFolderFailed;
      });
    }
  }

  void _confirmSelection(TargetFolderOption target) {
    if (_isBlockedSubtree(target.path) || _isBlockedExactParent(target.path)) {
      return;
    }
    Navigator.of(context).pop(target);
    if (widget.onConfirm != null) {
      widget.onConfirm!(target);
    } else {
      widget.onSelectFolder(target);
    }
  }

  String _defaultLegacyParent() {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (isIos) {
      for (final f in widget.folders) {
        if (f.displayName == 'OH Player' || f.relativePath == 'OH Player') {
          return f.path;
        }
      }
    } else {
      for (final f in widget.folders) {
        if (f.displayName.toLowerCase() == 'movies' &&
            f.relativePath.toLowerCase() == 'movies') {
          return f.path;
        }
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget._isBrowserMode) {
      return _buildBrowserSheet(context);
    }
    return _buildLegacySheet(context);
  }

  Widget _buildBrowserSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final currentDir = _currentDirectory;
    final effectiveTarget = _selectedTarget ?? currentDir;
    final canConfirmTarget = effectiveTarget.path.isNotEmpty &&
        !_isBlockedSubtree(effectiveTarget.path) &&
        !_isBlockedExactParent(effectiveTarget.path);
    final isCopy = widget.isCopyMode;
    final sheetTitle = widget.title ??
        (isCopy ? l10n.fileOpCopyToFolderTitle : l10n.fileOpMoveToFolderTitle);
    final confirmLabel = isCopy ? l10n.fileOpCopy : l10n.fileOpMove;

    final oh = context.ohColors;
    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: oh.borderHairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: oh.borderHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Row(
              children: [
                if (_breadcrumbStack.isNotEmpty)
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: _stepBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: OHPalette.textPrimary,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sheetTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                  icon: Icon(
                    Icons.create_new_folder_rounded,
                    color: accent,
                    size: 18,
                  ),
                  label: Text(
                    l10n.fileOpCreateHere,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            // Storage volume switcher (Internal + External StorageVolumeInfos)
            if (_volumes.length > 1) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _volumes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final vol = _volumes[idx];
                    final selected = idx == _activeVolumeIndex;
                    return ChoiceChip(
                      selected: selected,
                      onSelected: (_) => _switchVolume(idx),
                      selectedColor: accent.withValues(alpha: 0.2),
                      backgroundColor: OHPalette.surfaceElevated,
                      side: BorderSide(
                        color: selected ? accent : OHPalette.borderHairline,
                      ),
                      avatar: Icon(
                        vol.isPrimary
                            ? Icons.phone_android_rounded
                            : Icons.usb_rounded,
                        size: 15,
                        color: selected ? accent : OHPalette.textSecondary,
                      ),
                      label: Text(
                        vol.name,
                        style: TextStyle(
                          color: selected ? accent : OHPalette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Breadcrumb bar
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _PathChip(
                    label: _volumes[_activeVolumeIndex].name,
                    active: _breadcrumbStack.isEmpty,
                    accent: accent,
                    onTap: () => _jumpToBreadcrumb(-1),
                  ),
                  for (var i = 0; i < _breadcrumbStack.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 16,
                        color: OHPalette.textMuted,
                      ),
                    ),
                    _PathChip(
                      label: _breadcrumbStack[i].displayName,
                      active: i == _breadcrumbStack.length - 1,
                      accent: accent,
                      onTap: () => _jumpToBreadcrumb(i),
                    ),
                  ],
                ],
              ),
            ),

            // Inline Create New Folder inside current directory
            if (_creatingFolder) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      autofocus: true,
                      enabled: !_isCreatingAsync,
                      onSubmitted: (_) => _handleCreateFolderInCurrent(),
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
                          borderSide: const BorderSide(
                            color: OHPalette.borderHairline,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isCreatingAsync
                        ? null
                        : _handleCreateFolderInCurrent,
                    child: _isCreatingAsync
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : Text(
                            l10n.applyBtn,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ],
              ),
            ],

            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText == 'load_failed' ? l10n.fileOpFailed : _errorText!,
                style: const TextStyle(
                  color: OHPalette.cinemaRed,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 10),

            if (_isLoadingChildren)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_children.isEmpty)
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
                  itemCount: _children.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: OHPalette.borderHairline, height: 1),
                  itemBuilder: (ctx, idx) {
                    final folder = _children[idx];
                    final isSelected = _selectedTarget != null &&
                        _normPath(_selectedTarget!.path) ==
                            _normPath(folder.path);
                    return ListTile(
                      contentPadding: const EdgeInsetsDirectional.only(
                        start: 4,
                        end: 0,
                      ),
                      selected: isSelected,
                      selectedTileColor: accent.withValues(alpha: 0.14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.folder_rounded,
                        color: accent,
                      ),
                      title: Text(
                        folder.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected ? accent : OHPalette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        folder.relativePath.isNotEmpty
                            ? folder.relativePath
                            : folder.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: l10n.folderViewTree,
                        onPressed: () => _enterSubfolder(folder),
                        icon: Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          color: OHPalette.textSecondary,
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedTarget = isSelected ? null : folder;
                        });
                      },
                      onLongPress: () => _enterSubfolder(folder),
                    );
                  },
                ),
              ),

            const SizedBox(height: 12),

            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                disabledBackgroundColor: OHPalette.surfaceElevated,
                disabledForegroundColor: OHPalette.textMuted,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: canConfirmTarget
                  ? () => _confirmSelection(effectiveTarget)
                  : null,
              icon: Icon(
                isCopy
                    ? Icons.file_copy_outlined
                    : Icons.drive_file_move_rounded,
                size: 19,
              ),
              label: Text(
                '$confirmLabel · ${effectiveTarget.displayName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildLegacySheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final visibleFolders = _filterVisibleFolders(widget.folders);
    final defaultParent = _defaultLegacyParent();

    final oh = context.ohColors;
    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: oh.borderHairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: oh.borderHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title ??
                            (widget.isCopyMode
                                ? l10n.fileOpCopyToFolderTitle
                                : l10n.fileOpMoveToFolderTitle),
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
                  icon: Icon(
                    Icons.create_new_folder_rounded,
                    color: accent,
                    size: 18,
                  ),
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
                          borderSide: const BorderSide(
                            color: OHPalette.borderHairline,
                          ),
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
                      onTap: () => _confirmSelection(folder),
                    );
                  },
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }
}

class _PathChip extends StatelessWidget {
  const _PathChip({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.16)
              : OHPalette.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.5)
                : OHPalette.borderHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : OHPalette.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Conflict Resolution Dialog (Replace / Keep Both / Skip / Cancel)
// ---------------------------------------------------------------------------

/// Shows an OLED conflict dialog for duplicate destination names.
/// Never defaults to silent Replace; returns `null` if dismissed via scrim.
Future<({FileConflictPolicy policy, bool applyToAll})?> showFileConflictDialog(
  BuildContext context, {
  required List<String> conflictingNames,
  bool allowApplyToAll = false,
}) {
  return showDialog<({FileConflictPolicy policy, bool applyToAll})>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _FileConflictDialog(
      conflictingNames: conflictingNames,
      allowApplyToAll: allowApplyToAll || conflictingNames.length > 1,
    ),
  );
}

class _FileConflictDialog extends StatefulWidget {
  const _FileConflictDialog({
    required this.conflictingNames,
    required this.allowApplyToAll,
  });

  final List<String> conflictingNames;
  final bool allowApplyToAll;

  @override
  State<_FileConflictDialog> createState() => _FileConflictDialogState();
}

class _FileConflictDialogState extends State<_FileConflictDialog> {
  bool _applyToAll = false;

  void _choose(FileConflictPolicy policy) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop((policy: policy, applyToAll: _applyToAll));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final count = widget.conflictingNames.length;
    final bodyText = count <= 1
        ? l10n.conflictDialogBody(
            count == 1 ? widget.conflictingNames.first : '',
          )
        : l10n.conflictDialogBatchBody(count);

    return AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      title: Row(
        children: [
          Icon(Icons.file_copy_rounded, color: accent, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.conflictDialogTitle,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              bodyText,
              style: const TextStyle(
                color: OHPalette.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (count > 1) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: OHPalette.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final name in widget.conflictingNames.take(4))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (count > 4)
                      Text(
                        '+${count - 4}',
                        style: const TextStyle(
                          color: OHPalette.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (widget.allowApplyToAll) ...[
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _applyToAll = !_applyToAll),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _applyToAll,
                        activeColor: accent,
                        onChanged: (v) =>
                            setState(() => _applyToAll = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          l10n.conflictApplyToAll,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _choose(FileConflictPolicy.keepBoth),
              child: Text(
                l10n.conflictActionKeepBoth,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: OHPalette.textPrimary,
                side: const BorderSide(color: OHPalette.borderHairline),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _choose(FileConflictPolicy.skip),
              child: Text(
                l10n.conflictActionSkip,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: OHPalette.cinemaRed,
                side: BorderSide(
                  color: OHPalette.cinemaRed.withValues(alpha: 0.45),
                ),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _choose(FileConflictPolicy.replace),
              child: Text(
                l10n.conflictActionReplace,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _choose(FileConflictPolicy.cancel),
          child: Text(
            l10n.fileOpCancel,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Reusable Media Sort Sheet (8 fields + Asc/Desc)
// ---------------------------------------------------------------------------

Future<MediaSortConfig?> showMediaSortSheet(
  BuildContext context, {
  required MediaSortConfig current,
  List<MediaSortField>? fields,
  String? title,
}) {
  return showModalBottomSheet<MediaSortConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (_) => _MediaSortSheet(
      current: current,
      fields: fields ?? MediaSortField.values,
      title: title,
    ),
  );
}

class _MediaSortSheet extends StatefulWidget {
  const _MediaSortSheet({
    required this.current,
    required this.fields,
    this.title,
  });

  final MediaSortConfig current;
  final List<MediaSortField> fields;
  final String? title;

  @override
  State<_MediaSortSheet> createState() => _MediaSortSheetState();
}

class _MediaSortSheetState extends State<_MediaSortSheet> {
  late MediaSortField _selectedField;
  late SortDirection _selectedDirection;

  @override
  void initState() {
    super.initState();
    _selectedField = widget.current.field;
    _selectedDirection = widget.current.direction;
  }

  static String _fieldLabel(MediaSortField field, AppLocalizations l10n) =>
      switch (field) {
        MediaSortField.name => l10n.sortFieldName,
        MediaSortField.dateCreated => l10n.sortFieldDateCreated,
        MediaSortField.dateModified => l10n.sortFieldDateModified,
        MediaSortField.dateAdded => l10n.sortFieldDateAdded,
        MediaSortField.size => l10n.sortFieldSize,
        MediaSortField.mediaType => l10n.sortFieldMediaType,
        MediaSortField.duration => l10n.sortFieldDuration,
        MediaSortField.recentlyPlayed => l10n.sortFieldRecentlyPlayed,
      };

  static IconData _fieldIcon(MediaSortField field) => switch (field) {
        MediaSortField.name => Icons.sort_by_alpha_rounded,
        MediaSortField.dateCreated => Icons.event_available_rounded,
        MediaSortField.dateModified => Icons.update_rounded,
        MediaSortField.dateAdded => Icons.schedule_rounded,
        MediaSortField.size => Icons.storage_rounded,
        MediaSortField.mediaType => Icons.category_outlined,
        MediaSortField.duration => Icons.timer_outlined,
        MediaSortField.recentlyPlayed => Icons.history_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;

    return OhBottomSheetContainer(
      title: widget.title ?? l10n.librarySortTitle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _SortDirectionButton(
                    icon: Icons.arrow_upward_rounded,
                    label: l10n.sortDirectionAsc,
                    selected: _selectedDirection == SortDirection.asc,
                    accent: accent,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedDirection = SortDirection.asc);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SortDirectionButton(
                    icon: Icons.arrow_downward_rounded,
                    label: l10n.sortDirectionDesc,
                    selected: _selectedDirection == SortDirection.desc,
                    accent: accent,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedDirection = SortDirection.desc);
                    },
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: widget.fields.length,
              itemBuilder: (ctx, index) {
                final field = widget.fields[index];
                final selected = field == _selectedField;
                return Material(
                  color: selected
                      ? accent.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (_selectedField == field) {
                          _selectedDirection = _selectedDirection.toggled;
                        } else {
                          _selectedField = field;
                        }
                      });
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          8,
                          12,
                          8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _fieldIcon(field),
                              size: 20,
                              color:
                                  selected ? accent : OHPalette.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _fieldLabel(field, l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected
                                      ? accent
                                      : OHPalette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (selected)
                              Icon(
                                _selectedDirection == SortDirection.asc
                                    ? Icons.arrow_upward_rounded
                                    : Icons.arrow_downward_rounded,
                                size: 18,
                                color: accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(
                  MediaSortConfig(
                    field: _selectedField,
                    direction: _selectedDirection,
                  ),
                );
              },
              child: Text(
                l10n.applyBtn,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortDirectionButton extends StatelessWidget {
  const _SortDirectionButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.14)
          : colors.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? accent : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? accent : colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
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

// ---------------------------------------------------------------------------
// Non-Blocking Folder Info Sheet (backed by FolderStatsInfo Future)
// ---------------------------------------------------------------------------

Future<void> showFolderInfoSheet(
  BuildContext context, {
  required String folderName,
  required String path,
  required Future<FolderStatsInfo> statsFuture,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (_) => _FolderInfoSheet(
      folderName: folderName,
      path: path,
      statsFuture: statsFuture,
    ),
  );
}

class _FolderInfoSheet extends StatelessWidget {
  const _FolderInfoSheet({
    required this.folderName,
    required this.path,
    required this.statsFuture,
  });

  final String folderName;
  final String path;
  final Future<FolderStatsInfo> statsFuture;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;

    return OhBottomSheetContainer(
      title: l10n.folderInfoTitle,
      subtitle: folderName,
      child: FutureBuilder<FolderStatsInfo>(
        future: statsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Center(
                child: Text(
                  l10n.fileOpFailed,
                  style: const TextStyle(color: OHPalette.textSecondary),
                ),
              ),
            );
          }

          final stats = snapshot.data ?? const FolderStatsInfo();
          final sizeStr = Formatters.formatFileSize(stats.totalSizeBytes);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: OHPalette.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OHPalette.borderHairline),
                  ),
                  child: Column(
                    children: [
                      _FolderStatRow(
                        icon: Icons.folder_rounded,
                        label: l10n.mediaInfoFolder,
                        value: folderName,
                        accent: accent,
                      ),
                      const Divider(height: 18, color: OHPalette.borderHairline),
                      _FolderStatRow(
                        icon: Icons.movie_outlined,
                        label: l10n.recycleBinTypeVideo,
                        value: l10n.videosCountPlural(stats.videoCount),
                        accent: accent,
                      ),
                      const Divider(height: 18, color: OHPalette.borderHairline),
                      _FolderStatRow(
                        icon: Icons.audiotrack_rounded,
                        label: l10n.recycleBinTypeAudio,
                        value: l10n.audioTracksCountPlural(stats.audioCount),
                        accent: accent,
                      ),
                      const Divider(height: 18, color: OHPalette.borderHairline),
                      _FolderStatRow(
                        icon: Icons.perm_media_outlined,
                        label: l10n.catAll,
                        value: l10n.folderInfoMediaSummary(
                          stats.videoCount,
                          stats.audioCount,
                          sizeStr,
                        ),
                        accent: accent,
                      ),
                      const Divider(height: 18, color: OHPalette.borderHairline),
                      _FolderStatRow(
                        icon: Icons.storage_rounded,
                        label: l10n.mediaInfoFileSize,
                        value: sizeStr,
                        accent: accent,
                      ),
                    ],
                  ),
                ),
                if (path.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: OHPalette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: OHPalette.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.mediaInfoPath,
                                style: const TextStyle(
                                  color: OHPalette.textMuted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: path));
                                showOhSnackBar(
                                  context,
                                  l10n.mediaInfoPathCopied,
                                );
                              },
                              icon: Icon(
                                Icons.copy_rounded,
                                size: 15,
                                color: accent,
                              ),
                              label: Text(
                                l10n.mediaInfoCopyPath,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          Formatters.ltrIsolate(path),
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FolderStatRow extends StatelessWidget {
  const _FolderStatRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: accent),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            color: OHPalette.textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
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
            backgroundColor: OHPalette.cinemaRed,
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
