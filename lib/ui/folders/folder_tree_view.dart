import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/folder_tree_builder.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_shared_widgets.dart';

/// Nested folder hierarchy explorer with interactive Breadcrumb navigation.
class FolderTreeView extends StatefulWidget {
  const FolderTreeView({
    super.key,
    required this.videos,
    required this.folders,
    required this.onPlayVideo,
    this.onFolderLongPress,
    this.segmentsNotifier,
  });

  final List<VideoItem> videos;
  final List<FolderSummary> folders;
  final ValueChanged<VideoItem> onPlayVideo;
  final ValueChanged<FolderTreeNode>? onFolderLongPress;
  final ValueNotifier<List<String>>? segmentsNotifier;

  @override
  State<FolderTreeView> createState() => _FolderTreeViewState();
}

class _FolderTreeViewState extends State<FolderTreeView> {
  ValueNotifier<List<String>>? _ownedNotifier;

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

  @override
  void initState() {
    super.initState();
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
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSegmentsChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final root = FolderTreeBuilder.build(
      widget.videos,
      folders: widget.folders,
    );
    final current = FolderTreeBuilder.findNodeByPath(root, _segments);
    final children = current.children;
    final directVideos = current.directVideos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Breadcrumb bar
        SizedBox(
          height: 40,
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
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: OHPalette.textMuted,
                  ),
                ),
                _BreadcrumbChip(
                  label: current.segments[i],
                  active: i == current.segments.length - 1,
                  accent: accent,
                  onTap: () => _setSegments(current.segments.sublist(0, i + 1)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (children.isEmpty && directVideos.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                l10n.folderEmptyTitle,
                style: const TextStyle(color: OHPalette.textSecondary),
              ),
            ),
          )
        else ...[
          for (final child in children)
            Padding(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: OHPalette.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: OHPalette.borderHairline),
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
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${child.totalVideoCount} · ${Formatters.formatFileSize(child.totalSizeBytes)}',
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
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
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: OHPalette.textSecondary,
                            size: 20,
                          ),
                        )
                      else
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: OHPalette.textMuted,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          for (final video in directVideos)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onPlayVideo(video),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: OHPalette.surfaceCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OHPalette.borderHairline),
                  ),
                  child: Row(
                    children: [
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
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${Formatters.formatDurationMs(video.durationMs)} · ${Formatters.formatFileSize(video.sizeBytes)}',
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.play_arrow_rounded, color: accent),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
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
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
