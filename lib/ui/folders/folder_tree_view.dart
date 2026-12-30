import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/folder_tree_builder.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_shared_widgets.dart';

/// Nested folder hierarchy explorer with interactive Breadcrumb navigation,
/// memoized tree building, RTL-mirrored chevrons, video context menus,
/// multi-selection, and nested subfolder creation.
class FolderTreeView extends StatefulWidget {
  const FolderTreeView({
    super.key,
    required this.videos,
    required this.folders,
    required this.onPlayVideo,
    this.audioTracks = const [],
    this.onFolderLongPress,
    this.onVideoLongPress,
    this.onVideoMenu,
    this.onCreateSubfolderInPath,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.segmentsNotifier,
    this.asSliver = false,
  });

  final List<VideoItem> videos;
  final List<FolderSummary> folders;
  final List<AudioItem> audioTracks;
  final ValueChanged<VideoItem> onPlayVideo;
  final ValueChanged<FolderTreeNode>? onFolderLongPress;
  final ValueChanged<VideoItem>? onVideoLongPress;
  final ValueChanged<VideoItem>? onVideoMenu;
  final ValueChanged<String>? onCreateSubfolderInPath;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueNotifier<List<String>>? segmentsNotifier;

  /// When true, renders lazily as a [SliverMainAxisGroup] + [SliverList.builder]
  /// for direct inclusion inside a parent [CustomScrollView] so folders with
  /// hundreds or thousands of videos stay locked at 120fps.
  final bool asSliver;

  @override
  State<FolderTreeView> createState() => _FolderTreeViewState();
}

class _FolderTreeViewState extends State<FolderTreeView> {
  ValueNotifier<List<String>>? _ownedNotifier;
  late FolderTreeNode _cachedRoot;

  ValueNotifier<List<String>> get _notifier =>
      widget.segmentsNotifier ??
      (_ownedNotifier ??= ValueNotifier<List<String>>(const []));

  List<String> get _segments => _notifier.value;

  void _onSegmentsChanged() {
    if (mounted) setState(() {});
  }

  void _setSegments(List<String> next) {
    _notifier.value = List<String>.unmodifiable(next);
  }

  void _rebuildTree() {
    _cachedRoot = FolderTreeBuilder.build(
      widget.videos,
      folders: widget.folders,
      audioTracks: widget.audioTracks,
    );
  }

  @override
  void initState() {
    super.initState();
    _rebuildTree();
    _notifier.addListener(_onSegmentsChanged);
  }

  @override
  void didUpdateWidget(covariant FolderTreeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segmentsNotifier != widget.segmentsNotifier) {
      (oldWidget.segmentsNotifier ?? _ownedNotifier)
          ?.removeListener(_onSegmentsChanged);
      _notifier.addListener(_onSegmentsChanged);
    }
    if (!identical(oldWidget.videos, widget.videos) ||
        !identical(oldWidget.folders, widget.folders) ||
        !identical(oldWidget.audioTracks, widget.audioTracks)) {
      _rebuildTree();
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSegmentsChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  Widget _buildFolderRow({
    required BuildContext context,
    required FolderTreeNode child,
    required AppLocalizations l10n,
    required OHThemeColors colors,
    required Color accent,
  }) {
    const chevronIcon = Icons.chevron_right_rounded;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _setSegments(child.segments),
        onLongPress: widget.onFolderLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onFolderLongPress!(child);
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.borderHairline),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.folder_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Formatters.ltrIsolate('${child.totalVideoCount + child.totalAudioCount}')} · ${Formatters.ltrIsolate(Formatters.formatFileSize(child.totalSizeBytes))}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onFolderLongPress != null)
                IconButton(
                  tooltip: l10n.actionMore,
                  onPressed: () => widget.onFolderLongPress!(child),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: colors.textSecondary,
                    size: 20,
                  ),
                )
              else
                Icon(
                  chevronIcon,
                  color: colors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoRow({
    required VideoItem video,
    required Color accent,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: _TreeVideoRow(
        video: video,
        accent: accent,
        isSelectionMode: widget.isSelectionMode,
        isSelected: widget.selectedUris.contains(video.contentUri),
        onTap: () => widget.onPlayVideo(video),
        onLongPress: widget.onVideoLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onVideoLongPress!(video);
              },
        onMenu: widget.onVideoMenu == null
            ? null
            : () => widget.onVideoMenu!(video),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    const chevronIcon = Icons.chevron_right_rounded;

    final current = FolderTreeBuilder.findNodeByPath(_cachedRoot, _segments);
    final children = current.children;
    final directVideos = current.directVideos;

    final breadcrumbBar = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Breadcrumb bar + optional nested New Folder button
        SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _BreadcrumbChip(
                      label: l10n.folderTreeAll,
                      active: _segments.isEmpty,
                      accent: accent,
                      onTap: () => _setSegments(const []),
                    ),
                    for (var i = 0; i < current.segments.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(
                          chevronIcon,
                          size: 16,
                          color: colors.textMuted,
                        ),
                      ),
                      _BreadcrumbChip(
                        label: current.segments[i],
                        active: i == current.segments.length - 1,
                        accent: accent,
                        onTap: () =>
                            _setSegments(current.segments.sublist(0, i + 1)),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.onCreateSubfolderInPath != null &&
                  current.fullPath.isNotEmpty)
                IconButton(
                  tooltip: l10n.fileOpCreateHere,
                  onPressed: () =>
                      widget.onCreateSubfolderInPath!(current.fullPath),
                  icon: Icon(
                    Icons.create_new_folder_outlined,
                    color: accent,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );

    final emptyPlaceholder = Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          l10n.folderEmptyTitle,
          style: TextStyle(color: colors.textSecondary),
        ),
      ),
    );

    if (widget.asSliver) {
      final totalItems = children.length + directVideos.length;
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: breadcrumbBar),
          if (totalItems == 0)
            SliverToBoxAdapter(child: emptyPlaceholder)
          else
            SliverList.builder(
              addAutomaticKeepAlives: false,
              itemCount: totalItems,
              itemBuilder: (ctx, idx) {
                if (idx < children.length) {
                  return _buildFolderRow(
                    context: ctx,
                    child: children[idx],
                    l10n: l10n,
                    colors: colors,
                    accent: accent,
                  );
                }
                return _buildVideoRow(
                  video: directVideos[idx - children.length],
                  accent: accent,
                );
              },
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        breadcrumbBar,
        if (children.isEmpty && directVideos.isEmpty)
          emptyPlaceholder
        else ...[
          for (final child in children)
            _buildFolderRow(
              context: context,
              child: child,
              l10n: l10n,
              colors: colors,
              accent: accent,
            ),
          for (final video in directVideos)
            _buildVideoRow(
              video: video,
              accent: accent,
            ),
        ],
      ],
    );
  }
}

class _TreeVideoRow extends StatelessWidget {
  const _TreeVideoRow({
    required this.video,
    required this.accent,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    this.onLongPress,
    this.onMenu,
  });

  final VideoItem video;
  final Color accent;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.12)
              : colors.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? accent.withValues(alpha: 0.6)
                : colors.borderHairline,
          ),
        ),
        child: Row(
          children: [
            if (isSelectionMode) ...[
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isSelected ? accent : colors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 8),
            ],
            SizedBox(
              width: 72,
              height: 44,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: VideoThumbnailBox(
                  contentUri: video.contentUri,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Formatters.ltrIsolate(Formatters.formatDurationMs(video.durationMs))} · ${Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes))}',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (!isSelectionMode && onMenu != null)
              IconButton(
                tooltip: l10n.actionMore,
                onPressed: onMenu,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
              )
            else if (!isSelectionMode)
              Icon(Icons.play_arrow_rounded, color: accent),
          ],
        ),
      ),
    );
  }
}

class _BreadcrumbChip extends StatelessWidget {
  const _BreadcrumbChip({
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
    final colors = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.16)
              : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.5)
                : colors.borderHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : colors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
