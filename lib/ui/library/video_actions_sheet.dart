import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_shared_widgets.dart';

/// Minimalist OLED bottom sheet using progressive disclosure:
/// shows only the essential actions upfront, with a smooth expandable
/// "More options" section for secondary & destructive actions.
class VideoActionsBottomSheet extends StatefulWidget {
  const VideoActionsBottomSheet({
    super.key,
    required this.video,
    required this.onPlay,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onAddToPlaylist,
    this.onShare,
    this.onStartOver,
    this.onMarkWatched,
    this.onPlayAsAudio,
    this.onExtractAudio,
    this.onShowMediaInfo,
    this.onRename,
    this.onMoveToVault,
    this.onCopyToFolder,
    this.onMoveToFolder,
    this.onDelete,
  });

  final VideoItem video;
  final VoidCallback onPlay;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onShare;
  final VoidCallback? onStartOver;
  final VoidCallback? onMarkWatched;
  final VoidCallback? onPlayAsAudio;
  final VoidCallback? onExtractAudio;
  final VoidCallback? onShowMediaInfo;
  final VoidCallback? onRename;
  final VoidCallback? onMoveToVault;
  final VoidCallback? onCopyToFolder;
  final VoidCallback? onMoveToFolder;
  final VoidCallback? onDelete;

  static Future<void> show(
    BuildContext context, {
    required VideoItem video,
    required VoidCallback onPlay,
    bool isFavorite = false,
    VoidCallback? onToggleFavorite,
    VoidCallback? onAddToPlaylist,
    VoidCallback? onShare,
    VoidCallback? onStartOver,
    VoidCallback? onMarkWatched,
    VoidCallback? onPlayAsAudio,
    VoidCallback? onExtractAudio,
    VoidCallback? onShowMediaInfo,
    VoidCallback? onRename,
    VoidCallback? onMoveToVault,
    VoidCallback? onCopyToFolder,
    VoidCallback? onMoveToFolder,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => VideoActionsBottomSheet(
        video: video,
        onPlay: onPlay,
        isFavorite: isFavorite,
        onToggleFavorite: onToggleFavorite,
        onAddToPlaylist: onAddToPlaylist,
        onShare: onShare,
        onStartOver: onStartOver,
        onMarkWatched: onMarkWatched,
        onPlayAsAudio: onPlayAsAudio,
        onExtractAudio: onExtractAudio,
        onShowMediaInfo: onShowMediaInfo,
        onRename: onRename,
        onMoveToVault: onMoveToVault,
        onCopyToFolder: onCopyToFolder,
        onMoveToFolder: onMoveToFolder,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<VideoActionsBottomSheet> createState() =>
      _VideoActionsBottomSheetState();
}

class _VideoActionsBottomSheetState extends State<VideoActionsBottomSheet> {
  bool _expanded = false;

  bool get _hasSecondary =>
      widget.onShare != null ||
      widget.onStartOver != null ||
      widget.onMarkWatched != null ||
      widget.onPlayAsAudio != null ||
      widget.onExtractAudio != null ||
      widget.onShowMediaInfo != null ||
      widget.onRename != null ||
      widget.onMoveToVault != null ||
      widget.onCopyToFolder != null ||
      widget.onMoveToFolder != null ||
      widget.onDelete != null;

  void _run(VoidCallback? callback) {
    Navigator.of(context).pop();
    callback?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    final v = widget.video;

    final metaParts = <String>[
      if (v.durationMs > 0) Formatters.formatDurationMs(v.durationMs),
      v.containerBadge,
      if (v.sizeBytes > 0) Formatters.formatFileSize(v.sizeBytes),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: colors.borderHairline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                      color: colors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Compact Video Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 64,
                          height: 38,
                          child: VideoThumbnailBox(
                            contentUri: v.contentUri,
                            iconSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 15,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (metaParts.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                Formatters.ltrIsolate(metaParts.join('  •  ')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (widget.isFavorite)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: Icon(
                            Icons.favorite_rounded,
                            color: accent,
                            size: 18,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                Divider(color: colors.borderHairline, height: 1),
                const SizedBox(height: 10),

                // Primary Action 1: Play / Resume
                _PrimarySheetRow(
                  icon: Icons.play_arrow_rounded,
                  label: v.isInProgress
                      ? l10n.actionResumeNow
                      : l10n.actionPlayNow,
                  accent: accent,
                  emphasized: true,
                  onTap: () => _run(widget.onPlay),
                ),
                if (widget.onToggleFavorite != null) ...[
                  const SizedBox(height: 4),
                  _PrimarySheetRow(
                    icon: widget.isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    label: widget.isFavorite
                        ? l10n.favoriteRemove
                        : l10n.favoriteAdd,
                    accent: accent,
                    iconColor:
                        widget.isFavorite ? accent : colors.textPrimary,
                    onTap: () => _run(widget.onToggleFavorite),
                  ),
                ],
                if (widget.onAddToPlaylist != null) ...[
                  const SizedBox(height: 4),
                  _PrimarySheetRow(
                    icon: Icons.playlist_add_rounded,
                    label: l10n.playlistAddBtn,
                    accent: accent,
                    onTap: () => _run(widget.onAddToPlaylist),
                  ),
                ],

                // Progressive Disclosure Toggle
                if (_hasSecondary) ...[
                  const SizedBox(height: 6),
                  Divider(color: colors.borderHairline, height: 1),
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.more_horiz_rounded,
                            size: 20,
                            color: _expanded
                                ? accent
                                : colors.textSecondary,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              _expanded
                                  ? l10n.videoLessOptions
                                  : l10n.videoMoreOptions,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _expanded
                                    ? accent
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                          Icon(
                            _expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: _expanded
                                ? accent
                                : colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 200),
                    sizeCurve: Curves.easeOutCubic,
                    crossFadeState: _expanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox(width: double.infinity),
                    secondChild: Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colors.borderHairline),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.onShare != null)
                            _SecondarySheetRow(
                              icon: Icons.share_rounded,
                              label: l10n.actionShare,
                              onTap: () => _run(widget.onShare),
                            ),
                          if (widget.onStartOver != null)
                            _SecondarySheetRow(
                              icon: Icons.replay_rounded,
                              label: l10n.sheetStartOver,
                              onTap: () => _run(widget.onStartOver),
                            ),
                          if (widget.onMarkWatched != null)
                            _SecondarySheetRow(
                              icon: Icons.check_circle_outline_rounded,
                              label: l10n.sheetMarkWatched,
                              onTap: () => _run(widget.onMarkWatched),
                            ),
                          if (widget.onPlayAsAudio != null)
                            _SecondarySheetRow(
                              icon: Icons.headphones_rounded,
                              label: l10n.actionPlayAsAudio,
                              onTap: () => _run(widget.onPlayAsAudio),
                            ),
                          if (widget.onExtractAudio != null)
                            _SecondarySheetRow(
                              icon: Icons.audiotrack_rounded,
                              label: l10n.actionExtractAudio,
                              onTap: () => _run(widget.onExtractAudio),
                            ),
                          if (widget.onShowMediaInfo != null)
                            _SecondarySheetRow(
                              icon: Icons.info_outline_rounded,
                              label: l10n.mediaInfoTitle,
                              onTap: () => _run(widget.onShowMediaInfo),
                            ),
                          if (widget.onRename != null)
                            _SecondarySheetRow(
                              icon: Icons.drive_file_rename_outline_rounded,
                              label: l10n.videoRename,
                              onTap: () => _run(widget.onRename),
                            ),
                          if (widget.onMoveToVault != null)
                            _SecondarySheetRow(
                              icon: Icons.lock_outline_rounded,
                              label: l10n.moveToVault,
                              onTap: () => _run(widget.onMoveToVault),
                            ),
                          if (widget.onCopyToFolder != null)
                            _SecondarySheetRow(
                              icon: Icons.file_copy_outlined,
                              label: l10n.fileOpCopy,
                              onTap: () => _run(widget.onCopyToFolder),
                            ),
                          if (widget.onMoveToFolder != null)
                            _SecondarySheetRow(
                              icon: Icons.drive_file_move_outlined,
                              label: l10n.fileOpMove,
                              onTap: () => _run(widget.onMoveToFolder),
                            ),
                          if (widget.onDelete != null) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              child: Divider(
                                color: colors.borderHairline,
                                height: 1,
                              ),
                            ),
                            _SecondarySheetRow(
                              icon: Icons.delete_outline_rounded,
                              label: l10n.fileOpDelete,
                              color: colors.danger,
                              onTap: () => _run(widget.onDelete),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimarySheetRow extends StatelessWidget {
  const _PrimarySheetRow({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
    this.emphasized = false,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  final bool emphasized;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: emphasized
          ? accent.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (emphasized)
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: OHTheme.contrastSafeOnColor(accent),
                  ),
                )
              else
                SizedBox(
                  width: 30,
                  child: Icon(
                    icon,
                    size: 21,
                    color: iconColor ?? colors.textPrimary,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
                    color: emphasized ? accent : colors.textPrimary,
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

class _SecondarySheetRow extends StatelessWidget {
  const _SecondarySheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.ohColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 19, color: fg.withValues(alpha: 0.9)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unified minimalist OLED bottom sheet replacing the cluttered second filter
/// strip and the unlabeled reload icon button on Home.
class LibraryFilterSortBottomSheet extends StatelessWidget {
  const LibraryFilterSortBottomSheet({
    super.key,
    required this.activeSort,
    required this.activeFilter,
    required this.onSelectSort,
    required this.onSelectFilter,
    required this.onRescan,
  });

  final VideoSortOption activeSort;
  final VideoFilterChip activeFilter;
  final ValueChanged<VideoSortOption> onSelectSort;
  final ValueChanged<VideoFilterChip> onSelectFilter;
  final VoidCallback onRescan;

  static Future<void> show(
    BuildContext context, {
    required VideoSortOption activeSort,
    required VideoFilterChip activeFilter,
    required ValueChanged<VideoSortOption> onSelectSort,
    required ValueChanged<VideoFilterChip> onSelectFilter,
    required VoidCallback onRescan,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => LibraryFilterSortBottomSheet(
        activeSort: activeSort,
        activeFilter: activeFilter,
        onSelectSort: onSelectSort,
        onSelectFilter: onSelectFilter,
        onRescan: onRescan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final maxHeight = MediaQuery.of(context).size.height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: colors.borderHairline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.tune_rounded, color: accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.libraryFilterSortBtn,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Sort section
                Text(
                  l10n.librarySortTitle,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _OptionPill(
                      label: l10n.sortDateDesc,
                      selected: activeSort == VideoSortOption.dateDesc,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectSort(VideoSortOption.dateDesc);
                      },
                    ),
                    _OptionPill(
                      label: l10n.sortRecentlyPlayed,
                      selected: activeSort == VideoSortOption.recentlyPlayed,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectSort(VideoSortOption.recentlyPlayed);
                      },
                    ),
                    _OptionPill(
                      label: l10n.sortNameAsc,
                      selected: activeSort == VideoSortOption.nameAsc,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectSort(VideoSortOption.nameAsc);
                      },
                    ),
                    _OptionPill(
                      label: l10n.sortDurationDesc,
                      selected: activeSort == VideoSortOption.durationDesc,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectSort(VideoSortOption.durationDesc);
                      },
                    ),
                    _OptionPill(
                      label: l10n.sortSizeDesc,
                      selected: activeSort == VideoSortOption.sizeDesc,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectSort(VideoSortOption.sizeDesc);
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // Filter section
                Text(
                  l10n.libraryFilterTitle,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _OptionPill(
                      label: l10n.filterAll,
                      selected: activeFilter == VideoFilterChip.all ||
                          activeFilter == VideoFilterChip.favorites,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectFilter(VideoFilterChip.all);
                      },
                    ),
                    _OptionPill(
                      label: l10n.filterUnwatched,
                      selected: activeFilter == VideoFilterChip.unwatched,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectFilter(VideoFilterChip.unwatched);
                      },
                    ),
                    _OptionPill(
                      label: l10n.filterLong,
                      selected: activeFilter == VideoFilterChip.long20m,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectFilter(VideoFilterChip.long20m);
                      },
                    ),
                    _OptionPill(
                      label: l10n.filterHd4k,
                      selected: activeFilter == VideoFilterChip.hd4k,
                      accent: accent,
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectFilter(VideoFilterChip.hd4k);
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                Divider(color: colors.borderHairline, height: 1),
                const SizedBox(height: 14),

                // Clearly labeled rescan action
                Material(
                  color: colors.surfaceElevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: colors.borderHairline),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.of(context).pop();
                      onRescan();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.sync_rounded,
                              color: accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.libraryRescanTitle,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.libraryRescanHint,
                                  style: TextStyle(
                                    color: colors.textMuted,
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

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: selected ? accent : colors.surfaceElevated,
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: selected ? accent : colors.borderHairline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? OHTheme.contrastSafeOnColor(accent)
                  : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
