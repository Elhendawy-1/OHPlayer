import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/folder_tree_builder.dart';
import '../../data/media/video_models.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import 'audio_browse_tag_views.dart';
import 'audio_favorites_view.dart';

typedef AudioTreeTrackBuilder = Widget Function(
  BuildContext context,
  AudioItem track,
  List<AudioItem> list,
  int index,
);

/// Hierarchical audio folder browser built on [FolderTreeBuilder], featuring
/// RTL-safe breadcrumb navigation, optional root-level pinned header, custom
/// folder display names, recursive track/subfolder counts, folder context
/// actions (Play All, Shuffle All, Rename, Pin Shortcut), and direct audio
/// track rows with multi-select and favorite heart support.
class AudioFolderTreeView extends StatefulWidget {
  const AudioFolderTreeView({
    super.key,
    required this.tracks,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.pinnedHeader,
    this.folderDisplayNameOverrides = const {},
    this.onRenameFolder,
    this.onPinFolderShortcut,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.segmentsNotifier,
    this.onNavigateFolder,
    this.onRefresh,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final List<AudioItem> tracks;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final Widget? pinnedHeader;
  final Map<String, String> folderDisplayNameOverrides;
  final ValueChanged<FolderTreeNode>? onRenameFolder;
  final ValueChanged<FolderTreeNode>? onPinFolderShortcut;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final ValueNotifier<List<String>>? segmentsNotifier;
  final VoidCallback? onNavigateFolder;
  final Future<void> Function()? onRefresh;
  final double bottomPad;
  final AudioTreeTrackBuilder? trackBuilder;

  @override
  State<AudioFolderTreeView> createState() => _AudioFolderTreeViewState();
}

class _AudioFolderTreeViewState extends State<AudioFolderTreeView> {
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
    widget.onNavigateFolder?.call();
  }

  void _rebuildTree() {
    _cachedRoot = FolderTreeBuilder.build(
      const [],
      audioTracks: widget.tracks,
    );
  }

  @override
  void initState() {
    super.initState();
    _rebuildTree();
    _notifier.addListener(_onSegmentsChanged);
  }

  @override
  void didUpdateWidget(covariant AudioFolderTreeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segmentsNotifier != widget.segmentsNotifier) {
      (oldWidget.segmentsNotifier ?? _ownedNotifier)
          ?.removeListener(_onSegmentsChanged);
      _notifier.addListener(_onSegmentsChanged);
    }
    if (!identical(oldWidget.tracks, widget.tracks)) {
      _rebuildTree();
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSegmentsChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  String _displayNameFor(FolderTreeNode node) {
    if (widget.folderDisplayNameOverrides.isEmpty) return node.name;

    final pathKey = AudioCustomizationNotifier.normalizeFolderKey(
      node.fullPath,
    );
    final byPath = widget.folderDisplayNameOverrides[pathKey];
    if (byPath != null && byPath.trim().isNotEmpty) return byPath.trim();

    final summaryId = node.folderSummary?.folderId ?? '';
    if (summaryId.isNotEmpty) {
      final bySummary = widget.folderDisplayNameOverrides[
          AudioCustomizationNotifier.normalizeFolderKey(summaryId)];
      if (bySummary != null && bySummary.trim().isNotEmpty) {
        return bySummary.trim();
      }
    }

    if (node.directAudios.isNotEmpty) {
      final fid = node.directAudios.first.folderId;
      if (fid.isNotEmpty) {
        final byTrackFolder = widget.folderDisplayNameOverrides[
            AudioCustomizationNotifier.normalizeFolderKey(fid)];
        if (byTrackFolder != null && byTrackFolder.trim().isNotEmpty) {
          return byTrackFolder.trim();
        }
      }
    }

    return node.name;
  }

  String _segmentLabel(List<String> segments, int index) {
    final targetNode = FolderTreeBuilder.findNodeByPath(
      _cachedRoot,
      segments.sublist(0, index + 1),
    );
    return _displayNameFor(targetNode);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;

    final current = FolderTreeBuilder.findNodeByPath(_cachedRoot, _segments);
    final children = current.children;
    final directAudios = current.directAudios;
    final isRoot = current.segments.isEmpty;
    final showPinnedHeader = isRoot && widget.pinnedHeader != null;
    final recursiveAudios = current.allAudiosRecursive;

    final headerCount = showPinnedHeader ? 1 : 0;
    final folderCount = children.length;
    final audioCount = directAudios.length;
    final isEmptyDir = folderCount == 0 && audioCount == 0;
    final totalItemCount =
        headerCount + (isEmptyDir ? 1 : folderCount + audioCount);

    Widget scrollBody = ListView.builder(
      addAutomaticKeepAlives: false,
      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
      padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPad),
      itemCount: totalItemCount,
      itemBuilder: (ctx, rawIndex) {
        var idx = rawIndex;
        if (showPinnedHeader) {
          if (idx == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: widget.pinnedHeader!,
            );
          }
          idx--;
        }
        if (isEmptyDir) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.folder_open_rounded,
                    color: oh.textMuted,
                    size: 38,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.folderEmptyTitle,
                    style: TextStyle(color: oh.textSecondary, fontSize: 13.5),
                  ),
                ],
              ),
            ),
          );
        }
        if (idx < folderCount) {
          final child = children[idx];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _AudioFolderTreeRow(
              key: ValueKey('audio_folder_tree_node_${child.fullPath}'),
              node: child,
              displayName: _displayNameFor(child),
              onOpen: () => _setSegments(child.segments),
              onPlayAll: () {
                final tracks = child.allAudiosRecursive;
                if (tracks.isNotEmpty) widget.onPlayTracks(tracks, 0);
              },
              onShuffleAll: () {
                final tracks = child.allAudiosRecursive;
                if (tracks.isNotEmpty) widget.onShuffleTracks(tracks);
              },
              onRename: widget.onRenameFolder == null
                  ? null
                  : () => widget.onRenameFolder!(child),
              onPinShortcut: widget.onPinFolderShortcut == null
                  ? null
                  : () => widget.onPinFolderShortcut!(child),
            ),
          );
        }
        final audioIdx = idx - folderCount;
        final track = directAudios[audioIdx];
        final row = widget.trackBuilder != null
            ? widget.trackBuilder!(ctx, track, directAudios, audioIdx)
            : _AudioTreeDirectTrackRow(
                track: track,
                audioMeta: widget.audioMeta[track.contentUri],
                isCurrent: widget.activeTrackUri == track.contentUri,
                isPlaying: widget.isPlaying,
                isFavorite: widget.audioMeta[track.contentUri]?.isFavorite ==
                    true,
                isSelectionMode: widget.isSelectionMode,
                isSelected: widget.selectedUris.contains(track.contentUri),
                onTap: () {
                  if (widget.isSelectionMode) {
                    widget.onTrackSelectionToggle?.call(track);
                    return;
                  }
                  widget.onPlayTracks(directAudios, audioIdx);
                },
                onLongPress: widget.onTrackLongPress == null
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        widget.onTrackLongPress!(track);
                      },
                onToggleFavorite: widget.onToggleFavorite == null
                    ? null
                    : () => widget.onToggleFavorite!(track),
                onMenu: widget.onTrackMenu == null
                    ? null
                    : () => widget.onTrackMenu!(track, directAudios, audioIdx),
              );
        return Padding(
          padding: EdgeInsets.only(
            bottom: audioIdx < audioCount - 1 ? 8 : 0,
          ),
          child: row,
        );
      },
    );
    if (widget.onRefresh != null) {
      scrollBody = RefreshIndicator(
        color: accent,
        backgroundColor: oh.surfaceCard,
        onRefresh: widget.onRefresh!,
        child: scrollBody,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Breadcrumb bar (Icons.chevron_right_rounded automatically mirrors in RTL!)
        SizedBox(
          height: 40,
          child: ListView(
            key: const ValueKey('audio_folder_tree_breadcrumbs'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _TreeBreadcrumbChip(
                key: const ValueKey('audio_folder_tree_breadcrumb_root'),
                label: l10n.folderTreeAll,
                active: isRoot,
                accent: accent,
                onTap: () => _setSegments(const []),
              ),
              for (var i = 0; i < current.segments.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: oh.textMuted,
                  ),
                ),
                _TreeBreadcrumbChip(
                  key: ValueKey('audio_folder_tree_breadcrumb_$i'),
                  label: _segmentLabel(current.segments, i),
                  active: i == current.segments.length - 1,
                  accent: accent,
                  onTap: () =>
                      _setSegments(current.segments.sublist(0, i + 1)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (!isRoot && recursiveAudios.isNotEmpty)
          AudioQuickPlayBar(
            playAllKey: const ValueKey('audio_tree_folder_play_all_btn'),
            shuffleAllKey:
                const ValueKey('audio_tree_folder_shuffle_all_btn'),
            enabled: true,
            onPlayAll: () => widget.onPlayTracks(recursiveAudios, 0),
            onShuffleAll: () => widget.onShuffleTracks(recursiveAudios),
          ),
        Expanded(child: scrollBody),
      ],
    );
  }
}

class _AudioFolderTreeRow extends StatelessWidget {
  const _AudioFolderTreeRow({
    super.key,
    required this.node,
    required this.displayName,
    required this.onOpen,
    required this.onPlayAll,
    required this.onShuffleAll,
    this.onRename,
    this.onPinShortcut,
  });

  final FolderTreeNode node;
  final String displayName;
  final VoidCallback onOpen;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffleAll;
  final VoidCallback? onRename;
  final VoidCallback? onPinShortcut;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final hasTracks = node.totalAudioCount > 0;

    final subtitleParts = <String>[
      if (node.children.isNotEmpty)
        l10n.audioFolderSubfoldersCount(node.children.length),
      l10n.audioTracksCountPlural(node.totalAudioCount),
      if (node.totalDurationMs > 0)
        Formatters.ltrIsolate(
          Formatters.formatDurationMs(node.totalDurationMs),
        ),
    ];

    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: oh.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.28),
                  ),
                ),
                child: Icon(
                  node.children.isNotEmpty
                      ? Icons.folder_copy_rounded
                      : Icons.folder_rounded,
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
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                key: ValueKey('audio_folder_tree_menu_${node.fullPath}'),
                tooltip: l10n.actionMore,
                color: oh.surfaceElevated,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: oh.textSecondary,
                  size: 20,
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'play':
                      onPlayAll();
                    case 'shuffle':
                      onShuffleAll();
                    case 'rename':
                      onRename?.call();
                    case 'pin':
                      onPinShortcut?.call();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'play',
                    enabled: hasTracks,
                    child: Row(
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 18,
                          color: hasTracks ? accent : oh.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.playlistPlayAll,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: oh.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'shuffle',
                    enabled: hasTracks,
                    child: Row(
                      children: [
                        Icon(
                          Icons.shuffle_rounded,
                          size: 18,
                          color: hasTracks ? accent : oh.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.playlistShuffleAll,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: oh.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRename != null)
                    PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          Icon(
                            Icons.drive_file_rename_outline_rounded,
                            size: 18,
                            color: oh.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.audioFolderRenameTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: oh.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (onPinShortcut != null)
                    PopupMenuItem(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            Icons.push_pin_outlined,
                            size: 18,
                            color: oh.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.mediaActionPinShortcut,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: oh.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: oh.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioTreeDirectTrackRow extends StatelessWidget {
  const _AudioTreeDirectTrackRow({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFavorite,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    this.audioMeta,
    this.onLongPress,
    this.onToggleFavorite,
    this.onMenu,
  });

  final AudioItem track;
  final AudioExtraMeta? audioMeta;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFavorite;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;

    final artistLabel = track.artist.trim().isEmpty ||
            track.artist.trim().toLowerCase() == 'unknown artist' ||
            track.artist.trim() == '<unknown>'
        ? l10n.unknownArtistLabel
        : track.artist.trim();

    final metaLine = [
      artistLabel,
      if (track.formatBadge.isNotEmpty)
        Formatters.ltrIsolate(track.formatBadge),
      Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs)),
    ].join(' · ');

    return Material(
      color: isSelected
          ? accent.withValues(alpha: 0.20)
          : (isCurrent ? accent.withValues(alpha: 0.14) : oh.surfaceCard),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected || isCurrent
              ? accent.withValues(alpha: 0.65)
              : oh.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          child: Row(
            children: [
              if (isSelectionMode)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? accent : oh.textMuted,
                    size: 22,
                  ),
                ),
              AudioCachedArtwork(
                track: track,
                audioMeta: audioMeta,
                size: 42,
                borderRadius: 10,
                accentColor: accent,
                playingOverlay: isCurrent && isPlaying,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent ? accent : oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isSelectionMode && onToggleFavorite != null)
                IconButton(
                  key: ValueKey('audio_tree_track_fav_${track.contentUri}'),
                  tooltip: isFavorite
                      ? l10n.audioFavoriteRemove
                      : l10n.audioFavoriteAdd,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite ? accent : oh.textSecondary,
                    size: 19,
                  ),
                ),
              if (!isSelectionMode && onMenu != null)
                IconButton(
                  tooltip: l10n.actionMore,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onMenu,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: oh.textSecondary,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TreeBreadcrumbChip extends StatelessWidget {
  const _TreeBreadcrumbChip({
    super.key,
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
    final oh = context.ohColors;
    return Material(
      color: active ? accent.withValues(alpha: 0.16) : oh.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        side: BorderSide(
          color: active ? accent.withValues(alpha: 0.50) : oh.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? accent : oh.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
