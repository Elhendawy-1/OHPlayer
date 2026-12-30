import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/storage_cleaner_analyzer.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../audio/global_audio_mini_bar.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/file_operations_sheets.dart';
import '../library/home_library_screen.dart';
import '../library/library_notifier.dart';
import '../library/media_action_coordinator.dart';
import '../library/recycle_bin_screen.dart';
import '../library/video_actions_sheet.dart';
import '../study/course_progress_card.dart';
import 'external_storage_browser_screen.dart';
import 'folder_actions_sheet.dart';
import 'folder_settings_sheet.dart';
import 'folder_tree_view.dart';
import 'storage_cleaner_screen.dart';

class FoldersScreen extends ConsumerStatefulWidget {
  const FoldersScreen({
    super.key,
    required this.onOpenVault,
    required this.onOpenPlaylists,
    this.folderTreeSegments,
  });

  final VoidCallback onOpenVault;
  final VoidCallback onOpenPlaylists;
  final ValueNotifier<List<String>>? folderTreeSegments;

  @override
  ConsumerState<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends ConsumerState<FoldersScreen> {
  bool _showHidden = false;
  bool _isTreeView = false;
  int _cachedReclaimableBytes = 0;
  List<VideoItem>? _lastAnalyzedVideosRef;
  int _cleanerGen = 0;

  void _scheduleCleanerReclaimableCompute(List<VideoItem> allVideos) {
    if (identical(_lastAnalyzedVideosRef, allVideos)) return;
    _lastAnalyzedVideosRef = allVideos;
    final gen = ++_cleanerGen;
    unawaited(
      analyzeStorageCleanerInIsolate(allVideos).then((report) {
        if (!mounted || gen != _cleanerGen) return;
        if (_cachedReclaimableBytes != report.totalReclaimableBytes) {
          setState(() => _cachedReclaimableBytes = report.totalReclaimableBytes);
        }
      }),
    );
  }

  FolderSummary _resolveActiveFolderSummary(LibraryState state) {
    final fid = state.selectedFolderId!;
    return state.visibleFolders.where((f) => f.folderId == fid).firstOrNull ??
        state.excludedFolders.where((f) => f.folderId == fid).firstOrNull ??
        FolderSummary(
          folderId: fid,
          folderName: state.selectedFolderName ?? '',
          videoCount: state.folderVideos.length,
          totalDurationMs:
              state.folderVideos.fold<int>(0, (s, v) => s + v.durationMs),
          totalSizeBytes:
              state.folderVideos.fold<int>(0, (s, v) => s + v.sizeBytes),
          coverUri: state.folderVideos.firstOrNull?.contentUri,
          isExcluded: false,
          customSkipIntroSec: state.selectedFolderSkipIntroSec,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);
    final extSlice = ref.watch(extendedLibraryMetadataProvider);
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final hasActiveAudio = ref.watch(
      audioPlaybackProvider.select((s) => s.activeTrack != null),
    );
    _scheduleCleanerReclaimableCompute(state.allUnvaultedVideos);

    if (state.selectedFolderId != null) {
      final activeFolder = _resolveActiveFolderSummary(state);
      return ColoredBox(
        color: colors.background,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (state.isSelectionMode)
                SelectionTopBar(
                  selectedCount: state.selectedUris.length,
                  totalVisibleCount: state.folderVideos.length,
                  onClose: notifier.exitSelectionMode,
                  onSelectAll: notifier.selectAllVisible,
                  onDeselectAll: notifier.deselectAll,
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      tooltip:
                          MaterialLocalizations.of(context).backButtonTooltip,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      onPressed: () => notifier.selectFolder(null),
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: colors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.selectedFolderName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            l10n.videosCountPlural(state.folderVideos.length),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      tooltip: l10n.librarySortTitle,
                      onPressed: () async {
                        final picked = await showMediaSortSheet(
                          context,
                          current: state.videoSortConfig,
                        );
                        if (picked != null) {
                          notifier.setVideoSortConfig(picked);
                        }
                      },
                      icon: Icon(
                        Icons.swap_vert_rounded,
                        color: colors.textPrimary,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      tooltip: l10n.folderInfoTitle,
                      onPressed: () => MediaActionCoordinator.showFolderInfo(
                        context,
                        ref,
                        activeFolder,
                      ),
                      icon: Icon(
                        Icons.info_outline_rounded,
                        color: colors.textPrimary,
                        size: 20,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 2),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: colors.surfaceCard,
                          side: BorderSide(
                            color: colors.borderHairline,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(50),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _openAddVideosSheet(
                          context,
                          notifier,
                          state.selectedFolderId!,
                          state.selectedFolderName ?? '',
                        ),
                        icon: Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: accent,
                        ),
                        label: Text(
                          l10n.folderAddVideos,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      tooltip: l10n.folderSettingsTitle,
                      onPressed: () {
                        _openFolderSettingsSheet(
                          context,
                          notifier,
                          activeFolder,
                        );
                      },
                      icon: Icon(
                        Icons.tune_rounded,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              // Persistent Skip Intro quick presets
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.skipIntroPresetTitle,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    for (final sec in const [0, 30, 60, 85])
                      Material(
                        color: state.selectedFolderSkipIntroSec == sec
                            ? accent
                            : colors.surfaceCard,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => notifier.updateFolderSkipIntro(
                            state.selectedFolderId!,
                            state.selectedFolderName ?? '',
                            sec,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: state.selectedFolderSkipIntroSec == sec
                                    ? accent
                                    : colors.borderHairline,
                              ),
                            ),
                            child: Text(
                              sec == 0
                                  ? l10n.skipIntroOff
                                  : Formatters.ltrIsolate('${sec}s'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    state.selectedFolderSkipIntroSec == sec
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                color: state.selectedFolderSkipIntroSec == sec
                                    ? onAccent
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (state.folderVideos.length >= 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: CourseProgressCard(
                    videos: state.folderVideos,
                    speed: extSlice.folders[state.selectedFolderId!]
                            ?.defaultSpeed ??
                        1.5,
                  ),
                ),
              Expanded(
                child: state.folderVideos.isEmpty
                    ? Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colors.surfaceCard,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: colors.borderHairline),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: colors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: colors.borderHairline,
                                  ),
                                ),
                                child: Icon(
                                  Icons.folder_open_rounded,
                                  size: 26,
                                  color: colors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                l10n.folderEmptyTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.folderEmptyAddHint,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: onAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 11,
                                  ),
                                ),
                                onPressed: () => _openAddVideosSheet(
                                  context,
                                  notifier,
                                  state.selectedFolderId!,
                                  state.selectedFolderName ?? '',
                                ),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: Text(
                                  l10n.folderAddVideos,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                  addAutomaticKeepAlives: false,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    6,
                    20,
                    GlobalAudioMiniBarLayout.scrollBottomClearance(
                      context,
                      hasActiveAudio: hasActiveAudio,
                    ),
                  ),
                  itemCount: state.folderVideos.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) {
                    final video = state.folderVideos[idx];
                    final epBadge = EpisodeGrouper.parseVideo(video)?.badge;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (epBadge != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              Formatters.ltrIsolate(epBadge),
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        VideoListRowCard(
                          video: video,
                          isSelectionMode: state.isSelectionMode,
                          isSelected:
                              state.selectedUris.contains(video.contentUri),
                          isFavorite:
                              state.favoriteUris.contains(video.contentUri),
                          onTap: () => state.isSelectionMode
                              ? notifier.toggleSelectVideo(video.contentUri)
                              : notifier.openVideoPreview(video),
                          onLongPress: () => notifier.enterSelectionWith(video),
                          onToggleFavorite: () =>
                              notifier.toggleFavorite(video.contentUri),
                          onAddToPlaylist: () =>
                              MediaActionCoordinator.openAddToPlaylistSheet(
                            context,
                            [video.contentUri],
                          ),
                          onShare: () => MediaActionCoordinator.shareVideos(
                            context,
                            ref,
                            [video],
                          ),
                          onStartOver: () => notifier.recordProgress(video, 0),
                          onMarkWatched: () => notifier.recordProgress(
                            video,
                            video.durationMs,
                            isCompleted: true,
                          ),
                          onShowMediaInfo: () =>
                              MediaActionCoordinator.showMediaInfo(
                            context,
                            video,
                          ),
                          onRename: () => MediaActionCoordinator.renameVideo(
                            context,
                            ref,
                            video,
                          ),
                          onPlayAsAudio: () =>
                              MediaActionCoordinator.playVideoAsAudio(
                            context,
                            ref,
                            video,
                          ),
                          onExtractAudio: () =>
                              MediaActionCoordinator.extractAudio(
                            context,
                            ref,
                            video,
                          ),
                          onMoveToVault: () =>
                              MediaActionCoordinator.moveToVaultGuarded(
                            context,
                            ref,
                            video,
                            onOpenVault: widget.onOpenVault,
                          ),
                          onCopyToFolder: () =>
                              MediaActionCoordinator.openTransferVideosSheet(
                            context,
                            ref,
                            [video],
                            isCopyMode: true,
                          ),
                          onMoveToFolder: () =>
                              MediaActionCoordinator.openTransferVideosSheet(
                            context,
                            ref,
                            [video],
                            isCopyMode: false,
                          ),
                          onDelete: () => MediaActionCoordinator
                              .confirmDeleteVideosToRecycleBin(
                            context,
                            ref,
                            [video],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bottomScrollPad = GlobalAudioMiniBarLayout.scrollBottomClearance(
      context,
      hasActiveAudio: hasActiveAudio,
    );

    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(600),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.foldersTitle,
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    // Device Folders Section Header + New Folder pill
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.foldersDeviceSection,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.librarySortTitle,
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final picked = await showMediaSortSheet(
                              context,
                              current: state.folderSortConfig,
                            );
                            if (picked != null) {
                              notifier.setFolderSortConfig(picked);
                            }
                          },
                          icon: Icon(
                            Icons.swap_vert_rounded,
                            color: colors.textSecondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 4),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.surfaceCard,
                            side: BorderSide(color: colors.borderHairline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () =>
                              _showCreateFolderDialog(context, notifier),
                          icon: Icon(
                            Icons.create_new_folder_outlined,
                            size: 16,
                            color: accent,
                          ),
                          label: Text(
                            l10n.folderCreateNew,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (state.visibleFolders.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: colors.surfaceCard,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: colors.borderHairline),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.folder_rounded,
                              size: 34,
                              color: colors.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.folderEmptyTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.folderEmptySubtitle,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      )
                    else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: colors.surfaceCard,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: colors.borderHairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _FolderViewSegment(
                                  label: l10n.folderViewFlat,
                                  selected: !_isTreeView,
                                  accent: accent,
                                  onTap: () {
                                    widget.folderTreeSegments?.value = const [];
                                    setState(() => _isTreeView = false);
                                  },
                                ),
                                _FolderViewSegment(
                                  label: l10n.folderViewTree,
                                  selected: _isTreeView,
                                  accent: accent,
                                  onTap: () =>
                                      setState(() => _isTreeView = true),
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
            if (state.visibleFolders.isNotEmpty && _isTreeView)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                sliver: FolderTreeView(
                  asSliver: true,
                  videos: state.allUnvaultedVideos,
                  folders: state.visibleFolders,
                  segmentsNotifier: widget.folderTreeSegments,
                  isSelectionMode: state.isSelectionMode,
                  selectedUris: state.selectedUris,
                  onPlayVideo: (v) => state.isSelectionMode
                      ? notifier.toggleSelectVideo(v.contentUri)
                      : notifier.openVideoPreview(v),
                  onVideoLongPress: (v) => notifier.enterSelectionWith(v),
                  onVideoMenu: (v) => VideoActionsBottomSheet.show(
                    context,
                    video: v,
                    onPlay: () => notifier.openVideoPreview(v),
                    isFavorite: state.favoriteUris.contains(v.contentUri),
                    onToggleFavorite: () =>
                        notifier.toggleFavorite(v.contentUri),
                    onAddToPlaylist: () =>
                        MediaActionCoordinator.openAddToPlaylistSheet(
                      context,
                      [v.contentUri],
                    ),
                    onShare: () =>
                        MediaActionCoordinator.shareVideos(context, ref, [v]),
                    onPlayAsAudio: () =>
                        MediaActionCoordinator.playVideoAsAudio(
                      context,
                      ref,
                      v,
                    ),
                    onExtractAudio: () =>
                        MediaActionCoordinator.extractAudio(context, ref, v),
                    onShowMediaInfo: () =>
                        MediaActionCoordinator.showMediaInfo(context, v),
                    onRename: () =>
                        MediaActionCoordinator.renameVideo(context, ref, v),
                    onMoveToVault: () =>
                        MediaActionCoordinator.moveToVaultGuarded(
                      context,
                      ref,
                      v,
                      onOpenVault: widget.onOpenVault,
                    ),
                    onCopyToFolder: () =>
                        MediaActionCoordinator.openTransferVideosSheet(
                      context,
                      ref,
                      [v],
                      isCopyMode: true,
                    ),
                    onMoveToFolder: () =>
                        MediaActionCoordinator.openTransferVideosSheet(
                      context,
                      ref,
                      [v],
                      isCopyMode: false,
                    ),
                    onDelete: () => MediaActionCoordinator
                        .confirmDeleteVideosToRecycleBin(
                      context,
                      ref,
                      [v],
                    ),
                  ),
                  onCreateSubfolderInPath: (parentPath) =>
                      _showCreateFolderDialog(
                    context,
                    notifier,
                    parentPath: parentPath,
                  ),
                  onFolderLongPress: (node) {
                    final vids = node.allVideosRecursive;
                    final summary = node.folderSummary ??
                        FolderSummary(
                          folderId: vids.firstOrNull?.folderId ?? node.fullPath,
                          folderName: node.name,
                          videoCount: node.totalVideoCount,
                          totalDurationMs: vids.fold<int>(
                            0,
                            (sum, v) => sum + v.durationMs,
                          ),
                          totalSizeBytes: node.totalSizeBytes,
                          coverUri: vids.firstOrNull?.contentUri,
                          isExcluded: false,
                          customSkipIntroSec: 0,
                        );
                    _openFolderActionsSheet(
                      context,
                      notifier,
                      summary,
                      overrideVideos: vids,
                    );
                  },
                ),
              )
            else if (state.visibleFolders.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  addAutomaticKeepAlives: false,
                  itemCount: state.visibleFolders.length,
                  itemBuilder: (ctx, idx) {
                    final folder = state.visibleFolders[idx];
                    final extra = extSlice.folders[folder.folderId] ??
                        FolderExtraConfig(folderId: folder.folderId);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FolderRowCard(
                        folder: folder,
                        isPinned: extra.isPinned,
                        tag: extra.tag,
                        onOpen: () => notifier.selectFolder(folder),
                        onLongPress: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                        onOpenMenu: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (state.excludedFolders.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _showHidden = !_showHidden),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.hiddenFoldersTitle(
                              state.excludedFolders.length,
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(color: colors.textSecondary),
                          ),
                          Icon(
                            _showHidden
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (state.excludedFolders.isNotEmpty && _showHidden)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  addAutomaticKeepAlives: false,
                  itemCount: state.excludedFolders.length,
                  itemBuilder: (ctx, idx) {
                    final folder = state.excludedFolders[idx];
                    final extra = extSlice.folders[folder.folderId] ??
                        FolderExtraConfig(folderId: folder.folderId);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FolderRowCard(
                        folder: folder,
                        isPinned: extra.isPinned,
                        tag: extra.tag,
                        onOpen: () => notifier.selectFolder(folder),
                        onLongPress: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                        onOpenMenu: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                      ),
                    );
                  },
                ),
              ),
            SliverPadding(
              key: const ValueKey('folders_bottom_clearance_sliver'),
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomScrollPad),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    Divider(height: 1, color: colors.borderHairline),
                    const SizedBox(height: 18),
                    // Quick Spaces — compact 2-column grid
                    Text(
                      l10n.foldersQuickSpaces,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 10),
                    // Quick Spaces — 2×2 grid + 1 full-width External Storage card
                    GridView(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 88,
                      ),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _QuickSpaceTile(
                          icon: Icons.queue_music_rounded,
                          iconColor: accent,
                          title: l10n.playlistsTitle,
                          badge: Formatters.ltrIsolate(
                            '${state.playlists.length}',
                          ),
                          onTap: widget.onOpenPlaylists,
                        ),
                        _QuickSpaceTile(
                          icon: Icons.cleaning_services_rounded,
                          iconColor: colors.success,
                          title: l10n.storageCleanerTitle,
                          badge: Formatters.ltrIsolate(
                            Formatters.formatFileSize(_cachedReclaimableBytes),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const StorageCleanerScreen(),
                            ),
                          ),
                        ),
                        _QuickSpaceTile(
                          icon: Icons.delete_outline_rounded,
                          iconColor: colors.warning,
                          title: l10n.foldersRecycleBinTile,
                          badge: Formatters.ltrIsolate('${state.trashCount}'),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const RecycleBinScreen(),
                            ),
                          ),
                        ),
                        _QuickSpaceTile(
                          icon: Icons.lock_outline_rounded,
                          iconColor: colors.textPrimary,
                          title: l10n.vaultTitle,
                          badge: Formatters.ltrIsolate('${state.vaultCount}'),
                          onTap: widget.onOpenVault,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: colors.surfaceCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colors.borderHairline),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const ExternalStorageBrowserScreen(),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: OHPalette.electricCyan
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.usb_rounded,
                                  color: OHPalette.electricCyan,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  l10n.externalStorageTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: colors.textSecondary,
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
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateFolderDialog(
    BuildContext context,
    LibraryNotifier notifier, {
    String parentPath = '',
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _CreateFolderDialog(),
    );
    if (name == null || name.trim().isEmpty) return;
    final created = parentPath.isNotEmpty
        ? await notifier.createFolderInParent(parentPath, name.trim())
        : await notifier.createEmptyFolder(name.trim());
    if (created != null && context.mounted && parentPath.isEmpty) {
      notifier.selectFolder(created);
    }
  }

  Future<void> _openAddVideosSheet(
    BuildContext context,
    LibraryNotifier notifier,
    String folderId,
    String folderName,
  ) async {
    final targetDirPath = await notifier.resolveFolderDirectoryPath(
      folderId,
      folderName,
    );
    if (!context.mounted) return;
    final candidates = notifier.getMovableVideosForFolder(
      folderId,
      targetDirPath,
    );
    final colors = context.ohColors;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AddVideosToFolderSheet(
        folderName: folderName,
        candidates: candidates,
        onAddSelected: targetDirPath == null
            ? null
            : (chosen) => notifier.moveVideosToFolder(chosen, targetDirPath),
      ),
    );
  }

  void _openFolderSettingsSheet(
    BuildContext context,
    LibraryNotifier notifier,
    FolderSummary folder,
  ) {
    final l10n = AppLocalizations.of(context)!;
    FolderSettingsSheet.show(
      context,
      folder: folder,
      onToggleExcluded: () => notifier.toggleFolderExcluded(folder),
      onSkipIntroChanged: (sec) => notifier.updateFolderSkipIntro(
        folder.folderId,
        folder.folderName,
        sec ?? 0,
      ),
      onRenameFolder: (newName) async {
        final res = await notifier.renameFolder(folder, newName);
        if (context.mounted && res.ok) {
          showOhSnackBar(
            context,
            res.usedAlias ? l10n.folderRenamedAlias : l10n.folderRenamedSuccess,
          );
        }
      },
      onDeleteFolder: (deleteDir) async {
        await notifier.deleteFolderWithData(
          folder,
          deleteDirectory: deleteDir,
        );
      },
    );
  }

  void _openFolderActionsSheet(
    BuildContext context,
    LibraryNotifier notifier,
    FolderSummary folder, {
    List<VideoItem>? overrideVideos,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final extra = ref.read(extendedMetadataProvider).folderFor(folder.folderId);
    FolderActionsBottomSheet.show(
      context,
      folder: folder,
      isPinned: extra.isPinned,
      tag: extra.tag,
      onAddToPlaylist: () {
        final videos =
            overrideVideos ?? notifier.folderPlaylistFor(folder.folderId);
        final uris = videos.map((v) => v.contentUri).toList();
        if (uris.isEmpty) return;
        MediaActionCoordinator.openAddToPlaylistSheet(
          context,
          uris,
          suggestedNewName: folder.folderName,
          headerSubtitle:
              '${folder.folderName} · ${l10n.videosCountPlural(uris.length)}',
        );
      },
      onShareFolder: (choice) => MediaActionCoordinator.shareFolder(
        context,
        ref,
        folder,
        choice: choice,
      ),
      onShowFolderInfo: () => MediaActionCoordinator.showFolderInfo(
        context,
        ref,
        folder,
      ),
      onCopyFolder: () async {
        final sourceDirPath = await notifier.resolveFolderDirectoryPath(
          folder.folderId,
          folder.folderName,
        );
        final targetFolders = await notifier.loadTargetFolders();
        final volumes = await ref
            .read(platformBridgeProvider)
            .getExternalStorageVolumesTyped();
        if (!context.mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          useSafeArea: true,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => MoveToFolderBottomSheet(
            title: l10n.fileOpCopyToFolderTitle,
            subtitle: folder.folderName,
            folders: targetFolders,
            isCopyMode: true,
            storageVolumes: volumes,
            excludeSubtreePath: sourceDirPath,
            loadChildren: (dirPath, treeUri) =>
                MediaActionCoordinator.loadSubfoldersForPicker(
              bridge: ref.read(platformBridgeProvider),
              fallbackFolders: targetFolders,
              dirPath: dirPath,
              treeUri: treeUri,
            ),
            onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
              final res = await ref.read(platformBridgeProvider).createFolder(
                    parentPath: parentPath,
                    folderName: name,
                    parentTreeUri: parentTreeUri,
                  );
              final createdPath =
                  res.path.isNotEmpty ? res.path : res.documentUri;
              if (!res.success || createdPath.isEmpty) return null;
              return TargetFolderOption(
                path: createdPath,
                displayName:
                    res.displayName.isNotEmpty ? res.displayName : name,
                relativePath: res.relativePath.isNotEmpty
                    ? res.relativePath
                    : VideoFileOperationMath.formatRelativeDisplayPath(
                        createdPath,
                      ),
                treeUri:
                    res.treeUri.isNotEmpty ? res.treeUri : parentTreeUri,
                isExternal: parentTreeUri != null && parentTreeUri.isNotEmpty,
              );
            },
            onConfirm: (dest) => notifier.copyFolder(
              folder,
              dest.path,
              targetTreeUri: dest.treeUri,
            ),
            onSelectFolder: (dest) => notifier.copyFolder(
              folder,
              dest.path,
              targetTreeUri: dest.treeUri,
            ),
            onCreateFolderAndMove: (parent, name) async {
              final created = await notifier.createFolderInParent(parent, name);
              if (created != null) {
                await notifier.copyFolder(
                  folder,
                  created.dirPath.isNotEmpty
                      ? created.dirPath
                      : created.folderId,
                );
              }
            },
          ),
        );
      },
      onMoveFolder: () async {
        final sourceDirPath = await notifier.resolveFolderDirectoryPath(
          folder.folderId,
          folder.folderName,
        );
        final targetFolders = await notifier.loadTargetFolders();
        final volumes = await ref
            .read(platformBridgeProvider)
            .getExternalStorageVolumesTyped();
        if (!context.mounted) return;
        String? parentDir;
        if (sourceDirPath != null && sourceDirPath.isNotEmpty) {
          final norm = sourceDirPath
              .replaceAll('\\', '/')
              .replaceAll(RegExp(r'/+$'), '');
          final idx = norm.lastIndexOf('/');
          if (idx > 0) {
            parentDir = norm.substring(0, idx);
          }
        }
        await showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          useSafeArea: true,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => MoveToFolderBottomSheet(
            title: l10n.folderMoveToTitle,
            subtitle: folder.folderName,
            folders: targetFolders,
            storageVolumes: volumes,
            excludeSubtreePath: sourceDirPath,
            excludeExactParentPath: parentDir,
            loadChildren: volumes.isNotEmpty
                ? (dirPath, treeUri) =>
                    MediaActionCoordinator.loadSubfoldersForPicker(
                      bridge: ref.read(platformBridgeProvider),
                      fallbackFolders: targetFolders,
                      dirPath: dirPath,
                      treeUri: treeUri,
                    )
                : null,
            onCreateFolderInCurrent: volumes.isNotEmpty
                ? (parentPath, parentTreeUri, name) async {
                    final res =
                        await ref.read(platformBridgeProvider).createFolder(
                              parentPath: parentPath,
                              folderName: name,
                              parentTreeUri: parentTreeUri,
                            );
                    final createdPath =
                        res.path.isNotEmpty ? res.path : res.documentUri;
                    if (!res.success || createdPath.isEmpty) return null;
                    return TargetFolderOption(
                      path: createdPath,
                      displayName: res.displayName.isNotEmpty
                          ? res.displayName
                          : name,
                      relativePath: res.relativePath.isNotEmpty
                          ? res.relativePath
                          : VideoFileOperationMath.formatRelativeDisplayPath(
                              createdPath,
                            ),
                      treeUri: res.treeUri.isNotEmpty
                          ? res.treeUri
                          : parentTreeUri,
                      isExternal:
                          parentTreeUri != null && parentTreeUri.isNotEmpty,
                    );
                  }
                : null,
            onConfirm: (dest) => notifier.moveFolder(
              folder,
              dest.path,
              overrideVideos: overrideVideos,
            ),
            onSelectFolder: (dest) => notifier.moveFolder(
              folder,
              dest.path,
              overrideVideos: overrideVideos,
            ),
            onCreateFolderAndMove: (parent, name) => notifier.moveFolder(
              folder,
              parent,
              createSubfolderName: name,
              overrideVideos: overrideVideos,
            ),
          ),
        );
      },
      onMoveToVault: () {
        final pinHash = ref.read(userPreferencesProvider).value?.vaultPinHash;
        if (pinHash == null || pinHash.isEmpty) {
          showOhSnackBar(
            context,
            l10n.folderVaultPinRequired,
            actionLabel: l10n.vaultSetupBtn,
            onAction: widget.onOpenVault,
          );
          return;
        }
        if (overrideVideos != null && overrideVideos.isNotEmpty) {
          final ids = overrideVideos.map((v) => v.folderId).toSet();
          for (final id in ids) {
            extNotifier.setFolderVaultLocked(id, true);
          }
        } else {
          extNotifier.setFolderVaultLocked(folder.folderId, true);
        }
        if (ref.read(libraryProvider).selectedFolderId == folder.folderId) {
          notifier.selectFolder(null);
        }
        showOhSnackBar(
          context,
          l10n.folderVaultLockedNotice,
          actionLabel: l10n.vaultTitle,
          onAction: widget.onOpenVault,
        );
      },
      onTogglePin: () =>
          extNotifier.setFolderPinned(folder.folderId, !extra.isPinned),
      onToggleHide: () => notifier.toggleFolderExcluded(folder),
      onRename: () async {
        final nextName = await OhTextInputDialog.show(
          context,
          title: l10n.folderRename,
          initialValue: folder.folderName,
          confirmLabel: l10n.applyBtn,
          cancelLabel: l10n.cancelBtn,
        );
        if (nextName == null || nextName.trim().isEmpty) return;
        final res = await notifier.renameFolder(folder, nextName);
        if (context.mounted && res.ok) {
          showOhSnackBar(
            context,
            res.usedAlias ? l10n.folderRenamedAlias : l10n.folderRenamedSuccess,
          );
        }
      },
      onOpenSettings: () => _openFolderSettingsSheet(context, notifier, folder),
      onDelete: () async {
        if (folder.videoCount == 0) {
          final confirmed = await OhConfirmDialog.show(
            context,
            title: l10n.folderDeleteTitle,
            message: l10n.folderDeleteEmptyConfirmMsg(folder.folderName),
            confirmLabel: l10n.folderDelete,
            cancelLabel: l10n.cancelBtn,
            isDanger: true,
          );
          if (!confirmed || !context.mounted) return;
          await notifier.deleteFolderWithData(
            folder,
            deleteDirectory: true,
            overrideVideos: overrideVideos,
          );
          return;
        }
        final sizeLabel = Formatters.formatFileSize(folder.totalSizeBytes);
        final choice = await OhDangerDoubleConfirmDialog.show(
          context,
          title: l10n.folderDeleteTitle,
          summary: l10n.folderDeleteSummary(folder.videoCount, sizeLabel),
          emptyOnlyLabel: l10n.folderDeleteEmptyOnly,
          deleteAllLabel: l10n.folderDeleteAll,
          cancelLabel: l10n.cancelBtn,
          acknowledgeLabel: l10n.folderDeleteAck,
          requireAcknowledge: folder.videoCount >= 3,
        );
        if (choice == FolderDeleteChoice.cancel || !context.mounted) return;
        await notifier.deleteFolderWithData(
          folder,
          deleteDirectory: choice == FolderDeleteChoice.deleteAll,
          overrideVideos: overrideVideos,
        );
      },
    );
  }
}

class _CreateFolderDialog extends StatefulWidget {
  const _CreateFolderDialog();

  @override
  State<_CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends State<_CreateFolderDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return AlertDialog(
      backgroundColor: colors.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        l10n.folderCreateNew,
        style: TextStyle(color: colors.textPrimary),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: TextStyle(color: colors.textPrimary),
        decoration: InputDecoration(
          hintText: l10n.fileOpFolderNameHint,
          hintStyle: TextStyle(color: colors.textMuted),
          filled: true,
          fillColor: colors.surfaceElevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colors.borderHairline),
          ),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l10n.cancelBtn,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submit,
          child: Text(
            l10n.folderCreateNew,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _FolderViewSegment extends StatelessWidget {
  const _FolderViewSegment({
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
    final fg = selected ? OHTheme.contrastSafeOnColor(accent) : colors.textSecondary;
    return Material(
      color: selected ? accent : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickSpaceTile extends StatelessWidget {
  const _QuickSpaceTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.badge,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, color: iconColor, size: 17),
                  ),
                  const Spacer(),
                  if (badge != null && badge!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.borderHairline),
                      ),
                      child: Text(
                        badge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddVideosToFolderSheet extends StatefulWidget {
  const _AddVideosToFolderSheet({
    required this.folderName,
    required this.candidates,
    required this.onAddSelected,
  });

  final String folderName;
  final List<VideoItem> candidates;
  final ValueChanged<List<VideoItem>>? onAddSelected;

  @override
  State<_AddVideosToFolderSheet> createState() =>
      _AddVideosToFolderSheetState();
}

class _AddVideosToFolderSheetState extends State<_AddVideosToFolderSheet> {
  final Set<String> _selectedUris = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final maxH = MediaQuery.of(context).size.height * 0.72;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.folderAddVideosTitle,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.folderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.borderHairline),
            if (widget.candidates.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  l10n.folderNoMovableVideos,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: widget.candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final video = widget.candidates[idx];
                    final selected = _selectedUris.contains(video.contentUri);
                    return Material(
                      color: selected
                          ? accent.withValues(alpha: 0.12)
                          : colors.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected
                              ? accent.withValues(alpha: 0.65)
                              : colors.borderHairline,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            if (!selected) {
                              _selectedUris.add(video.contentUri);
                            } else {
                              _selectedUris.remove(video.contentUri);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 76,
                                  height: 46,
                                  child: VideoThumbnailBox(
                                    contentUri: video.contentUri,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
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
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${video.folderName} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(video.durationMs))}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected ? accent : colors.textMuted,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (widget.candidates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      disabledBackgroundColor: colors.surfaceElevated,
                      disabledForegroundColor: colors.textMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed:
                        _selectedUris.isEmpty || widget.onAddSelected == null
                            ? null
                            : () {
                                final chosen = widget.candidates
                                    .where(
                                      (v) =>
                                          _selectedUris.contains(v.contentUri),
                                    )
                                    .toList();
                                Navigator.pop(context);
                                widget.onAddSelected!(chosen);
                              },
                    child: Text(
                      l10n.folderAddSelectedCount(_selectedUris.length),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FolderRowCard extends StatelessWidget {
  const _FolderRowCard({
    required this.folder,
    required this.onOpen,
    required this.onLongPress,
    required this.onOpenMenu,
    this.isPinned = false,
    this.tag = FolderTag.general,
  });

  final FolderSummary folder;
  final VoidCallback onOpen;
  final VoidCallback onLongPress;
  final VoidCallback onOpenMenu;
  final bool isPinned;
  final FolderTag tag;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onLongPress();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 96,
                  height: 60,
                  child: folder.coverUri == null
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: colors.borderHairline,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              folderTagIcon(tag),
                              size: 26,
                              color: colors.textMuted,
                            ),
                          ),
                        )
                      : VideoThumbnailBox(contentUri: folder.coverUri),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isPinned) ...[
                          Icon(
                            Icons.push_pin_rounded,
                            size: 13,
                            color: accent,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            folder.folderName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      folder.videoCount == 0
                          ? l10n.videosCountPlural(0)
                          : '${l10n.videosCountPlural(folder.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(folder.totalDurationMs))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    if (folder.videoCount > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        Formatters.ltrIsolate(
                          Formatters.formatFileSize(folder.totalSizeBytes),
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenMenu,
                tooltip: l10n.actionMore,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
