import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../components/app_update_banner.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../search/universal_search_screen.dart';
import 'file_operations_sheets.dart';
import 'library_notifier.dart';
import 'media_action_coordinator.dart';
import 'video_actions_sheet.dart';

class HomeLibraryScreen extends ConsumerStatefulWidget {
  const HomeLibraryScreen({
    super.key,
    required this.language,
    required this.onToggleLanguage,
    this.onPlayAt,
    this.onOpenFolderFromSearch,
    this.onOpenPlaylistFromSearch,
  });

  final AppLanguage language;
  final ValueChanged<AppLanguage> onToggleLanguage;
  final void Function(VideoItem, int)? onPlayAt;
  final ValueChanged<FolderSummary>? onOpenFolderFromSearch;
  final ValueChanged<PlaylistSummary>? onOpenPlaylistFromSearch;

  @override
  ConsumerState<HomeLibraryScreen> createState() => _HomeLibraryScreenState();
}

class _HomeLibraryScreenState extends ConsumerState<HomeLibraryScreen> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: ref.read(libraryProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.language;
    final onToggleLanguage = widget.onToggleLanguage;
    final state = ref.watch(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final hasActiveAudioBar = ref.watch(
      audioPlaybackProvider.select((s) => s.activeTrack != null),
    );
    final bottomScrollPadding =
        108.0 +
        (hasActiveAudioBar ? 80.0 : 0.0) +
        MediaQuery.paddingOf(context).bottom;
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final compact = prefs.layoutDensity == LayoutDensity.compact;
    final gridCols = prefs.gridColumns.clamp(2, 3);
    final gridAspectRatio = gridCols >= 3
        ? (compact ? 0.94 : 0.88)
        : (compact ? 1.14 : 1.08);
    final listDividerGap = compact ? 6.0 : 10.0;

    if (_searchCtrl.text != state.searchQuery) {
      _searchCtrl.value = TextEditingValue(
        text: state.searchQuery,
        selection: TextSelection.collapsed(offset: state.searchQuery.length),
      );
    }

    if (!state.hasPermission) {
      return ColoredBox(
        color: colors.background,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _FloatingCinemaHeader(
                isSearchActive: state.isSearchActive,
                isGridView: state.isGridView,
                overHero: false,
                onToggleSearch: () =>
                    notifier.toggleSearch(!state.isSearchActive),
                onToggleGrid: notifier.toggleGridView,
                onOpenFilterSort: () =>
                    _openFilterSortSheet(context, state, notifier, l10n),
                onToggleLanguage: () => onToggleLanguage(
                  language == AppLanguage.arabic
                      ? AppLanguage.english
                      : AppLanguage.arabic,
                ),
              ),
              Expanded(
                child: _PermissionEmptyState(
                  onGrant: notifier.requestPermission,
                  onPickSingleFile: notifier.pickSingleFile,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final heroVideo = !state.isSearchActive
        ? (state.continueWatching.isNotEmpty
            ? state.continueWatching.first
            : (state.videos.isNotEmpty ? state.videos.first : null))
        : null;

    final shelfContinueWatching = state.continueWatching;

    return ColoredBox(
      color: colors.background,
      child: RefreshIndicator(
        color: accent,
        backgroundColor: colors.surfaceCard,
        onRefresh: notifier.refreshLibrary,
        child: CustomScrollView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(600),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            if (state.isSelectionMode)
              SafeArea(
                bottom: false,
                child: SelectionTopBar(
                  selectedCount: state.selectedUris.length,
                  totalVisibleCount: state.videos.length,
                  onClose: notifier.exitSelectionMode,
                  onSelectAll: notifier.selectAllVisible,
                  onDeselectAll: notifier.deselectAll,
                ),
              )
            else if (heroVideo != null)
              _ImmersiveHeroBanner(
                video: heroVideo,
                isSearchActive: state.isSearchActive,
                isGridView: state.isGridView,
                onPlay: () => notifier.openVideoPreview(heroVideo),
                onLongPress: () => _openVideoActionsFor(
                  context,
                  state,
                  notifier,
                  heroVideo,
                ),
                onToggleSearch: () =>
                    notifier.toggleSearch(!state.isSearchActive),
                onToggleGrid: notifier.toggleGridView,
                onOpenFilterSort: () =>
                    _openFilterSortSheet(context, state, notifier, l10n),
                onToggleLanguage: () => onToggleLanguage(
                  language == AppLanguage.arabic
                      ? AppLanguage.english
                      : AppLanguage.arabic,
                ),
              )
            else
              SafeArea(
                bottom: false,
                child: _FloatingCinemaHeader(
                  isSearchActive: state.isSearchActive,
                  isGridView: state.isGridView,
                  overHero: false,
                  onToggleSearch: () =>
                      notifier.toggleSearch(!state.isSearchActive),
                  onToggleGrid: notifier.toggleGridView,
                  onOpenFilterSort: () =>
                      _openFilterSortSheet(context, state, notifier, l10n),
                  onToggleLanguage: () => onToggleLanguage(
                    language == AppLanguage.arabic
                        ? AppLanguage.english
                        : AppLanguage.arabic,
                  ),
                ),
              ),

            const SizedBox(height: 14),

            const AppUpdateBanner(),

            if (state.isSearchActive) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  style: TextStyle(color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    hintStyle: TextStyle(color: colors.textMuted),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: colors.textSecondary,
                    ),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: l10n.universalSearchHint,
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => UniversalSearchScreen(
                                  onPlayVideo: notifier.openVideoPreview,
                                  onPlayAt: widget.onPlayAt,
                                  onSelectFolder: widget.onOpenFolderFromSearch,
                                  onSelectPlaylist:
                                      widget.onOpenPlaylistFromSearch,
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.manage_search_rounded,
                            color: accent,
                          ),
                        ),
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          onPressed: () {
                            if (_searchCtrl.text.isNotEmpty ||
                                state.searchQuery.isNotEmpty) {
                              _searchCtrl.clear();
                              notifier.setSearchQuery('');
                            } else {
                              notifier.toggleSearch(false);
                            }
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: colors.surfaceCard,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colors.borderHairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colors.borderHairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: accent),
                    ),
                  ),
                  onChanged: notifier.setSearchQuery,
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Unified Category Pills (All | Movies | Series | Favorites | More)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _CategoryPill(
                    label: l10n.catAll,
                    count: state.totalCount,
                    selected: state.activeCategory == MediaCategory.all &&
                        state.activeFilter != VideoFilterChip.favorites,
                    onTap: () {
                      notifier.setCategory(MediaCategory.all);
                      if (state.activeFilter == VideoFilterChip.favorites) {
                        notifier.setFilter(VideoFilterChip.all);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _CategoryPill(
                    label: l10n.catMovies,
                    count: state.moviesCount,
                    selected: state.activeCategory == MediaCategory.movies &&
                        state.activeFilter != VideoFilterChip.favorites,
                    onTap: () {
                      notifier.setCategory(MediaCategory.movies);
                      if (state.activeFilter == VideoFilterChip.favorites) {
                        notifier.setFilter(VideoFilterChip.all);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _CategoryPill(
                    label: l10n.catSeries,
                    count: state.seriesCount,
                    selected: state.activeCategory == MediaCategory.series &&
                        state.activeFilter != VideoFilterChip.favorites,
                    onTap: () {
                      notifier.setCategory(MediaCategory.series);
                      if (state.activeFilter == VideoFilterChip.favorites) {
                        notifier.setFilter(VideoFilterChip.all);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _CategoryPill(
                    label: l10n.filterFavorites,
                    count: state.favoritesCount,
                    selected: state.activeFilter == VideoFilterChip.favorites,
                    icon: Icons.favorite_rounded,
                    onTap: () {
                      notifier.setCategory(MediaCategory.all);
                      notifier.setFilter(VideoFilterChip.favorites);
                    },
                  ),
                  const SizedBox(width: 8),
                  _CategoryPill(
                    label: l10n.catMore,
                    count: state.otherCount,
                    selected: state.activeCategory == MediaCategory.other &&
                        state.activeFilter != VideoFilterChip.favorites,
                    onTap: () {
                      notifier.setCategory(MediaCategory.other);
                      if (state.activeFilter == VideoFilterChip.favorites) {
                        notifier.setFilter(VideoFilterChip.all);
                      }
                    },
                  ),
                ],
              ),
            ),

            // Continue Watching shelf (always shows most recently watched video first)
            if (!state.isSearchActive && shelfContinueWatching.isNotEmpty) ...[
              const SizedBox(height: 18),
              SectionHeader(title: l10n.continueWatching),
              const SizedBox(height: 10),
              SizedBox(
                height: 132,
                child: ListView.separated(
                  key: const Key('continue_watching_shelf'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: shelfContinueWatching.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final video = shelfContinueWatching[idx];
                    return _ContinueWatchingCard(
                      key: ValueKey('continue_watching_card_${video.contentUri}'),
                      video: video,
                      onTap: () => notifier.openVideoPreview(video),
                      onLongPress: () => _openVideoActionsFor(
                        context,
                        state,
                        notifier,
                        video,
                      ),
                    );
                  },
                ),
              ),
            ],

            // Grouped Series shelf
            if (!state.isSearchActive &&
                state.seriesGroups.isNotEmpty &&
                state.activeFilter != VideoFilterChip.favorites &&
                (state.activeCategory == MediaCategory.all ||
                    state.activeCategory == MediaCategory.series)) ...[
              const SizedBox(height: 18),
              SectionHeader(
                title: l10n.catSeries,
                countLabel: Formatters.ltrIsolate('${state.seriesGroups.length}'),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 124,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: state.seriesGroups.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final group = state.seriesGroups[idx];
                    return _SeriesGroupCard(
                      group: group,
                      onTap: () => _showSeriesSheet(context, group, notifier),
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Clean Section Header + Minimal Filter & Sort Trigger
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final stackHeader =
                      MediaQuery.textScalerOf(ctx).scale(14.0) > 19.0 ||
                          constraints.maxWidth < 310;
                  final titleColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.activeFilter == VideoFilterChip.favorites
                            ? l10n.filterFavorites
                            : switch (state.activeCategory) {
                                MediaCategory.movies => l10n.catMovies,
                                MediaCategory.series => l10n.catSeries,
                                MediaCategory.other => l10n.catMore,
                                MediaCategory.all => l10n.allVideos,
                              },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        l10n.videosCountPlural(state.videos.length),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  );
                  final sortBtn = Tooltip(
                    message: l10n.librarySortTitle,
                    child: Material(
                      color: colors.surfaceCard,
                      borderRadius: BorderRadius.circular(50),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(50),
                        onTap: () async {
                          final next = await showMediaSortSheet(
                            context,
                            current: state.videoSortConfig,
                          );
                          if (next != null) {
                            notifier.setVideoSortConfig(next);
                          }
                        },
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(color: colors.borderHairline),
                          ),
                          child: Center(
                            widthFactor: 1.0,
                            heightFactor: 1.0,
                            child: Icon(
                              Icons.sort_rounded,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                  final filterPill = _FilterSortPill(
                    activeFilter: state.activeFilter,
                    onTap: () =>
                        _openFilterSortSheet(context, state, notifier, l10n),
                    onClearFilter: () =>
                        notifier.setFilter(VideoFilterChip.all),
                  );

                  if (stackHeader) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        titleColumn,
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            sortBtn,
                            const SizedBox(width: 8),
                            Flexible(child: filterPill),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: titleColumn),
                      const SizedBox(width: 8),
                      sortBtn,
                      const SizedBox(width: 8),
                      Flexible(flex: 0, child: filterPill),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 12),
                ],
              ),
            ),

            if (state.isLoading && state.videos.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(0, 40, 0, bottomScrollPadding),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              )
            else if (state.videos.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 32, 24, bottomScrollPadding),
                  child: Column(
                    children: [
                      Icon(
                        Icons.video_library_rounded,
                        size: 40,
                        color: colors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.emptyLibraryTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.emptyLibrarySubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else if (state.isGridView)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomScrollPadding),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridCols,
                    mainAxisSpacing: compact ? 10 : 14,
                    crossAxisSpacing: compact ? 10 : 12,
                    childAspectRatio: gridAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, idx) {
                      final video = state.videos[idx];
                      final isSelected =
                          state.selectedUris.contains(video.contentUri);
                      return _VideoGridCard(
                        video: video,
                        isSelectionMode: state.isSelectionMode,
                        isSelected: isSelected,
                        isFavorite:
                            state.favoriteUris.contains(video.contentUri),
                        showDuration: prefs.showMetadataDuration,
                        showSize: prefs.showMetadataSize,
                        showResolution: prefs.showMetadataResolution,
                        showFolder: prefs.showMetadataFolder,
                        onTap: () => state.isSelectionMode
                            ? notifier.toggleSelectVideo(video.contentUri)
                            : notifier.openVideoPreview(video),
                        onLongPress: () => notifier.enterSelectionWith(video),
                        onStartOver: () => notifier.recordProgress(video, 0),
                        onMarkWatched: () => notifier.recordProgress(
                          video,
                          video.durationMs,
                          isCompleted: true,
                        ),
                        onToggleFavorite: () =>
                            notifier.toggleFavorite(video.contentUri),
                        onAddToPlaylist: () =>
                            MediaActionCoordinator.openAddToPlaylistSheet(
                          context,
                          [video.contentUri],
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
                        onShare: () => MediaActionCoordinator.shareVideos(
                          context,
                          ref,
                          [video],
                        ),
                        onMoveToVault: () =>
                            MediaActionCoordinator.moveToVaultGuarded(
                          context,
                          ref,
                          video,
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
                      );
                    },
                    childCount: state.videos.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomScrollPadding),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, idx) {
                      if (idx.isOdd) {
                        return Column(
                          children: [
                            SizedBox(height: listDividerGap),
                            Divider(color: colors.borderHairline, height: 1),
                            SizedBox(height: listDividerGap),
                          ],
                        );
                      }
                      final video = state.videos[idx ~/ 2];
                      final isSelected =
                          state.selectedUris.contains(video.contentUri);
                      return VideoListRowCard(
                        video: video,
                        isSelectionMode: state.isSelectionMode,
                        isSelected: isSelected,
                        isFavorite:
                            state.favoriteUris.contains(video.contentUri),
                        thumbnailSize: prefs.thumbnailSize,
                        showDuration: prefs.showMetadataDuration,
                        showSize: prefs.showMetadataSize,
                        showResolution: prefs.showMetadataResolution,
                        showFolder: prefs.showMetadataFolder,
                        onTap: () => state.isSelectionMode
                            ? notifier.toggleSelectVideo(video.contentUri)
                            : notifier.openVideoPreview(video),
                        onLongPress: () => notifier.enterSelectionWith(video),
                        onStartOver: () => notifier.recordProgress(video, 0),
                        onMarkWatched: () => notifier.recordProgress(
                          video,
                          video.durationMs,
                          isCompleted: true,
                        ),
                        onToggleFavorite: () =>
                            notifier.toggleFavorite(video.contentUri),
                        onAddToPlaylist: () =>
                            MediaActionCoordinator.openAddToPlaylistSheet(
                          context,
                          [video.contentUri],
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
                        onShare: () => MediaActionCoordinator.shareVideos(
                          context,
                          ref,
                          [video],
                        ),
                        onMoveToVault: () =>
                            MediaActionCoordinator.moveToVaultGuarded(
                          context,
                          ref,
                          video,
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
                      );
                    },
                    childCount:
                        state.videos.isEmpty ? 0 : state.videos.length * 2 - 1,
                    addAutomaticKeepAlives: false,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openVideoActionsFor(
    BuildContext context,
    LibraryState state,
    LibraryNotifier notifier,
    VideoItem video,
  ) {
    VideoActionsBottomSheet.show(
      context,
      video: video,
      onPlay: () => notifier.openVideoPreview(video),
      isFavorite: state.favoriteUris.contains(video.contentUri),
      onToggleFavorite: () => notifier.toggleFavorite(video.contentUri),
      onAddToPlaylist: () => MediaActionCoordinator.openAddToPlaylistSheet(
        context,
        [video.contentUri],
      ),
      onStartOver: () => notifier.recordProgress(video, 0),
      onMarkWatched: () => notifier.recordProgress(
        video,
        video.durationMs,
        isCompleted: true,
      ),
      onPlayAsAudio: () =>
          MediaActionCoordinator.playVideoAsAudio(context, ref, video),
      onExtractAudio: () =>
          MediaActionCoordinator.extractAudio(context, ref, video),
      onShowMediaInfo: () =>
          MediaActionCoordinator.showMediaInfo(context, video),
      onRename: () => MediaActionCoordinator.renameVideo(context, ref, video),
      onShare: () =>
          MediaActionCoordinator.shareVideos(context, ref, [video]),
      onMoveToVault: () =>
          MediaActionCoordinator.moveToVaultGuarded(context, ref, video),
      onCopyToFolder: () => MediaActionCoordinator.openTransferVideosSheet(
        context,
        ref,
        [video],
        isCopyMode: true,
      ),
      onMoveToFolder: () => MediaActionCoordinator.openTransferVideosSheet(
        context,
        ref,
        [video],
        isCopyMode: false,
      ),
      onDelete: () => MediaActionCoordinator.confirmDeleteVideosToRecycleBin(
        context,
        ref,
        [video],
      ),
    );
  }

  void _openFilterSortSheet(
    BuildContext context,
    LibraryState state,
    LibraryNotifier notifier,
    AppLocalizations l10n,
  ) {
    LibraryFilterSortBottomSheet.show(
      context,
      activeSort: state.activeSort,
      activeFilter: state.activeFilter,
      onSelectSort: notifier.setSort,
      onSelectFilter: notifier.setFilter,
      onRescan: () async {
        await notifier.refreshLibrary();
        if (context.mounted) {
          showOhSnackBar(
            context,
            l10n.libraryRescanDone,
            icon: Icons.sync_rounded,
          );
        }
      },
    );
  }

  void _showSeriesSheet(
    BuildContext context,
    SeriesGroup group,
    LibraryNotifier notifier,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final ctxColors = ctx.ohColors;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.displayTitle,
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: ctxColors.textPrimary,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.episodesCountPlural(group.episodes.length),
                  style: TextStyle(color: accent, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: group.episodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final ep = group.episodes[idx];
                      final badge = EpisodeGrouper.parseVideo(ep)?.badge;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.pop(ctx);
                          notifier.openVideoPreview(ep);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 88,
                                  height: 50,
                                  child: VideoThumbnailBox(
                                    contentUri: ep.contentUri,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (badge != null)
                                      Text(
                                        Formatters.ltrIsolate(badge),
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    Text(
                                      ep.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: ctxColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.play_arrow_rounded,
                                color: accent,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ImmersiveHeroBanner extends StatelessWidget {
  const _ImmersiveHeroBanner({
    required this.video,
    required this.isSearchActive,
    required this.isGridView,
    required this.onPlay,
    required this.onToggleSearch,
    required this.onToggleGrid,
    required this.onOpenFilterSort,
    required this.onToggleLanguage,
    this.onLongPress,
  });

  final VideoItem video;
  final bool isSearchActive;
  final bool isGridView;
  final VoidCallback onPlay;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleGrid;
  final VoidCallback onOpenFilterSort;
  final VoidCallback onToggleLanguage;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final badge = video.resolutionBadge;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final heroMinHeight = isLandscape ? 248.0 : 296.0;

    return GestureDetector(
      onTap: onPlay,
      onLongPress: onLongPress,
      child: Stack(
        children: [
          Positioned.fill(
            child: VideoThumbnailBox(
              contentUri: video.contentUri,
              iconSize: 48,
            ),
          ),
          // Top scrim for glass header
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 110,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xD9000000), Colors.transparent],
                ),
              ),
            ),
          ),
          // Bottom cinema fade to active surface background
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.38, 0.78, 1.0],
                  colors: [
                    Colors.transparent,
                    const Color(0x6B000000),
                    const Color(0xEB000000),
                    colors.background,
                  ],
                ),
              ),
            ),
          ),
          // Single foreground Column drives Stack height so floating header
          // and hero metadata can never collide at large text scales or landscape.
          ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: double.infinity,
              minHeight: heroMinHeight,
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FloatingCinemaHeader(
                    isSearchActive: isSearchActive,
                    isGridView: isGridView,
                    overHero: true,
                    onToggleSearch: onToggleSearch,
                    onToggleGrid: onToggleGrid,
                    onOpenFilterSort: onOpenFilterSort,
                    onToggleLanguage: onToggleLanguage,
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (badge != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (badge == '4K' || badge == '8K')
                                      ? accent
                                      : Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  Formatters.ltrIsolate(badge),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: (badge == '4K' || badge == '8K')
                                        ? onAccent
                                        : Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                '${video.folderName} · ${Formatters.ltrIsolate(video.containerBadge)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(video.durationMs))}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          video.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            height: 1.16,
                            color: OHPalette.pureWhite,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (video.isInProgress) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: video.progressFraction,
                              color: accent,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.25),
                              minHeight: 3,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Material(
                          color: OHPalette.pureWhite,
                          borderRadius: BorderRadius.circular(50),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(50),
                            onTap: onPlay,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.black,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      video.isInProgress
                                          ? l10n.actionResumeNow
                                          : l10n.actionPlayNow,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingCinemaHeader extends StatelessWidget {
  const _FloatingCinemaHeader({
    required this.isSearchActive,
    required this.isGridView,
    required this.overHero,
    required this.onToggleSearch,
    required this.onToggleGrid,
    required this.onOpenFilterSort,
    required this.onToggleLanguage,
  });

  final bool isSearchActive;
  final bool isGridView;
  final bool overHero;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleGrid;
  final VoidCallback onOpenFilterSort;
  final VoidCallback onToggleLanguage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final compact = MediaQuery.sizeOf(context).width < 360;
    final btnSize = compact ? 36.0 : 40.0;
    final pillBg = overHero
        ? Colors.black.withValues(alpha: 0.46)
        : colors.surfaceCard;
    final fg = overHero ? OHPalette.pureWhite : colors.textPrimary;
    final stroke = overHero ? OHPalette.glassStroke : colors.borderHairline;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 20,
        vertical: 8,
      ),
      child: Row(
        children: [
          OhBrandLogoMark(size: compact ? 22 : 24),
          SizedBox(width: compact ? 6 : 8),
          Expanded(
            child: Text(
              l10n.appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: compact ? 14.5 : 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _GlassIconBtn(
            tooltip: isSearchActive
                ? MaterialLocalizations.of(context).closeButtonTooltip
                : l10n.searchHint,
            icon: isSearchActive ? Icons.close_rounded : Icons.search_rounded,
            bg: pillBg,
            fg: fg,
            stroke: stroke,
            size: btnSize,
            onTap: onToggleSearch,
          ),
          const SizedBox(width: 4),
          _GlassIconBtn(
            tooltip: isGridView
                ? l10n.layoutViewModeList
                : l10n.layoutViewModeGrid,
            icon: isGridView
                ? Icons.view_list_rounded
                : Icons.grid_view_rounded,
            bg: pillBg,
            fg: fg,
            stroke: stroke,
            size: btnSize,
            onTap: onToggleGrid,
          ),
          const SizedBox(width: 4),
          _GlassIconBtn(
            tooltip: l10n.libraryFilterSortBtn,
            icon: Icons.tune_rounded,
            bg: pillBg,
            fg: fg,
            stroke: stroke,
            size: btnSize,
            onTap: onOpenFilterSort,
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: l10n.languageSectionTitle,
            child: Material(
              color: pillBg,
              borderRadius: BorderRadius.circular(50),
              child: InkWell(
                borderRadius: BorderRadius.circular(50),
                onTap: onToggleLanguage,
                child: Container(
                  key: const ValueKey('home_hero_lang_pill'),
                  constraints: BoxConstraints(minHeight: btnSize),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 8 : 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(color: stroke),
                  ),
                  child: Center(
                    widthFactor: 1.0,
                    heightFactor: 1.0,
                    child: Text(
                      l10n.languageSwitchLabel,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassIconBtn extends StatelessWidget {
  const _GlassIconBtn({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.stroke,
    required this.tooltip,
    required this.onTap,
    this.size = 40,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final Color stroke;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: CircleBorder(side: BorderSide(color: stroke)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 18, color: fg),
          ),
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final selectedBg = Theme.of(context).brightness == Brightness.dark
        ? OHPalette.pureWhite
        : accent;
    final selectedFg = Theme.of(context).brightness == Brightness.dark
        ? Colors.black
        : onAccent;

    return Material(
      color: selected ? selectedBg : colors.surfaceCard,
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: selected ? selectedBg : colors.borderHairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? selectedFg : accent,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? selectedFg : colors.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                Formatters.ltrIsolate('$count'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? selectedFg.withValues(alpha: 0.72)
                      : colors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterSortPill extends StatelessWidget {
  const _FilterSortPill({
    required this.activeFilter,
    required this.onTap,
    required this.onClearFilter,
  });

  final VideoFilterChip activeFilter;
  final VoidCallback onTap;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final hasAdvancedFilter = activeFilter == VideoFilterChip.unwatched ||
        activeFilter == VideoFilterChip.long20m ||
        activeFilter == VideoFilterChip.hd4k;
    final label = switch (activeFilter) {
      VideoFilterChip.unwatched => l10n.filterUnwatched,
      VideoFilterChip.long20m => l10n.filterLong,
      VideoFilterChip.hd4k => l10n.filterHd4k,
      _ => l10n.libraryFilterSortBtn,
    };

    return Material(
      color: hasAdvancedFilter
          ? accent.withValues(alpha: 0.14)
          : colors.surfaceCard,
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: hasAdvancedFilter
                  ? accent.withValues(alpha: 0.65)
                  : colors.borderHairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 15,
                color: hasAdvancedFilter ? accent : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: hasAdvancedFilter ? accent : colors.textPrimary,
                  ),
                ),
              ),
              if (hasAdvancedFilter) ...[
                const SizedBox(width: 2),
                Tooltip(
                  message: MaterialLocalizations.of(context).closeButtonTooltip,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onClearFilter,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueWatchingCard extends StatelessWidget {
  const _ContinueWatchingCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onLongPress,
  });

  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: 176,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 176,
                height: 99,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoThumbnailBox(contentUri: video.contentUri),
                    Center(
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: LinearProgressIndicator(
                        value: video.progressFraction,
                        color: accent,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        minHeight: 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              video.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeriesGroupCard extends StatelessWidget {
  const _SeriesGroupCard({
    required this.group,
    required this.onTap,
  });

  final SeriesGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 164,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 164,
                height: 92,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoThumbnailBox(contentUri: group.coverUri),
                    PositionedDirectional(
                      end: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          l10n.episodesCountPlural(group.episodes.length),
                          style: TextStyle(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              group.displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoGridCard extends StatelessWidget {
  const _VideoGridCard({
    required this.video,
    required this.onTap,
    required this.onStartOver,
    required this.onMarkWatched,
    required this.onMoveToVault,
    this.onPlayAsAudio,
    this.onExtractAudio,
    this.onShowMediaInfo,
    this.onRename,
    this.onShare,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.isFavorite = false,
    this.showDuration = true,
    this.showSize = true,
    this.showResolution = true,
    this.showFolder = true,
    this.onLongPress,
    this.onToggleFavorite,
    this.onAddToPlaylist,
    this.onCopyToFolder,
    this.onMoveToFolder,
    this.onDelete,
  });

  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback onStartOver;
  final VoidCallback onMarkWatched;
  final VoidCallback onMoveToVault;
  final VoidCallback? onPlayAsAudio;
  final VoidCallback? onExtractAudio;
  final VoidCallback? onShowMediaInfo;
  final VoidCallback? onRename;
  final VoidCallback? onShare;
  final bool isSelectionMode;
  final bool isSelected;
  final bool isFavorite;
  final bool showDuration;
  final bool showSize;
  final bool showResolution;
  final bool showFolder;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onCopyToFolder;
  final VoidCallback? onMoveToFolder;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final badge = showResolution ? video.resolutionBadge : null;
    final metaParts = <String>[
      Formatters.ltrIsolate(video.containerBadge),
      if (showSize)
        Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes)),
      if (showFolder && video.folderName.isNotEmpty) video.folderName,
    ];
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoThumbnailBox(contentUri: video.contentUri),
                  if (isSelectionMode)
                    PositionedDirectional(
                      end: 6,
                      top: 6,
                      child: Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: isSelected ? accent : Colors.white,
                        size: 22,
                      ),
                    ),
                  if (badge != null)
                    PositionedDirectional(
                      start: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (badge == '4K' || badge == '8K')
                              ? accent
                              : Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(badge),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: (badge == '4K' || badge == '8K')
                                ? onAccent
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (showDuration && video.durationMs > 0)
                    PositionedDirectional(
                      end: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(
                            Formatters.formatDurationMs(video.durationMs),
                          ),
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isSelectionMode)
                _VideoOverflowMenu(
                  video: video,
                  onPlay: onTap,
                  isFavorite: isFavorite,
                  onToggleFavorite: onToggleFavorite,
                  onAddToPlaylist: onAddToPlaylist,
                  onStartOver: onStartOver,
                  onMarkWatched: onMarkWatched,
                  onPlayAsAudio: onPlayAsAudio,
                  onExtractAudio: onExtractAudio,
                  onShowMediaInfo: onShowMediaInfo,
                  onRename: onRename,
                  onShare: onShare,
                  onMoveToVault: onMoveToVault,
                  onCopyToFolder: onCopyToFolder,
                  onMoveToFolder: onMoveToFolder,
                  onDelete: onDelete,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class VideoListRowCard extends StatelessWidget {
  const VideoListRowCard({
    super.key,
    required this.video,
    required this.onTap,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.isFavorite = false,
    this.thumbnailSize = ThumbnailSize.medium,
    this.showDuration = true,
    this.showSize = true,
    this.showResolution = true,
    this.showFolder = true,
    this.onLongPress,
    this.onToggleFavorite,
    this.onAddToPlaylist,
    this.onStartOver,
    this.onMarkWatched,
    this.onPlayAsAudio,
    this.onExtractAudio,
    this.onShowMediaInfo,
    this.onRename,
    this.onShare,
    this.onMoveToVault,
    this.onCopyToFolder,
    this.onMoveToFolder,
    this.onDelete,
  });

  final VideoItem video;
  final VoidCallback onTap;
  final bool isSelectionMode;
  final bool isSelected;
  final bool isFavorite;
  final ThumbnailSize thumbnailSize;
  final bool showDuration;
  final bool showSize;
  final bool showResolution;
  final bool showFolder;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onStartOver;
  final VoidCallback? onMarkWatched;
  final VoidCallback? onPlayAsAudio;
  final VoidCallback? onExtractAudio;
  final VoidCallback? onShowMediaInfo;
  final VoidCallback? onRename;
  final VoidCallback? onShare;
  final VoidCallback? onMoveToVault;
  final VoidCallback? onCopyToFolder;
  final VoidCallback? onMoveToFolder;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final badge = showResolution ? video.resolutionBadge : null;
    final (thumbW, thumbH) = switch (thumbnailSize) {
      ThumbnailSize.small => (96.0, 56.0),
      ThumbnailSize.medium => (124.0, 70.0),
      ThumbnailSize.large => (148.0, 84.0),
    };
    final subParts = <String>[
      if (showFolder && video.folderName.isNotEmpty) video.folderName,
      if (showSize)
        Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes)),
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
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
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: thumbW,
              height: thumbH,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoThumbnailBox(contentUri: video.contentUri),
                  if (showDuration && video.durationMs > 0)
                    PositionedDirectional(
                      end: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(
                            Formatters.formatDurationMs(video.durationMs),
                          ),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (video.isInProgress)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: LinearProgressIndicator(
                        value: video.progressFraction,
                        color: accent,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        minHeight: 3,
                      ),
                    ),
                ],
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (badge != null)
                      MiniBadge(
                        text: badge,
                        highlighted: badge == '4K' || badge == '8K',
                      ),
                    MiniBadge(text: video.containerBadge),
                    if (isFavorite)
                      Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: accent,
                      ),
                    if (video.isCompleted)
                      Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: colors.success,
                      ),
                  ],
                ),
                if (subParts.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isSelectionMode &&
              (onToggleFavorite != null ||
                  onAddToPlaylist != null ||
                  onStartOver != null ||
                  onMarkWatched != null ||
                  onShare != null ||
                  onMoveToVault != null ||
                  onCopyToFolder != null ||
                  onMoveToFolder != null ||
                  onDelete != null))
            _VideoOverflowMenu(
              video: video,
              onPlay: onTap,
              isFavorite: isFavorite,
              onToggleFavorite: onToggleFavorite,
              onAddToPlaylist: onAddToPlaylist,
              onStartOver: onStartOver,
              onMarkWatched: onMarkWatched,
              onPlayAsAudio: onPlayAsAudio,
              onExtractAudio: onExtractAudio,
              onShowMediaInfo: onShowMediaInfo,
              onRename: onRename,
              onShare: onShare,
              onMoveToVault: onMoveToVault,
              onCopyToFolder: onCopyToFolder,
              onMoveToFolder: onMoveToFolder,
              onDelete: onDelete,
            ),
        ],
      ),
    );
  }
}

class _VideoOverflowMenu extends StatelessWidget {
  const _VideoOverflowMenu({
    required this.video,
    required this.onPlay,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onAddToPlaylist,
    this.onStartOver,
    this.onMarkWatched,
    this.onPlayAsAudio,
    this.onExtractAudio,
    this.onShowMediaInfo,
    this.onRename,
    this.onShare,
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
  final VoidCallback? onStartOver;
  final VoidCallback? onMarkWatched;
  final VoidCallback? onPlayAsAudio;
  final VoidCallback? onExtractAudio;
  final VoidCallback? onShowMediaInfo;
  final VoidCallback? onRename;
  final VoidCallback? onShare;
  final VoidCallback? onMoveToVault;
  final VoidCallback? onCopyToFolder;
  final VoidCallback? onMoveToFolder;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    return IconButton(
      tooltip: l10n.actionMore,
      icon: Icon(
        Icons.more_vert_rounded,
        color: colors.textSecondary,
        size: 20,
      ),
      onPressed: () => VideoActionsBottomSheet.show(
        context,
        video: video,
        onPlay: onPlay,
        isFavorite: isFavorite,
        onToggleFavorite: onToggleFavorite,
        onAddToPlaylist: onAddToPlaylist,
        onStartOver: onStartOver,
        onMarkWatched: onMarkWatched,
        onPlayAsAudio: onPlayAsAudio,
        onExtractAudio: onExtractAudio,
        onShowMediaInfo: onShowMediaInfo,
        onRename: onRename,
        onShare: onShare,
        onMoveToVault: onMoveToVault,
        onCopyToFolder: onCopyToFolder,
        onMoveToFolder: onMoveToFolder,
        onDelete: onDelete,
      ),
    );
  }
}

class _PermissionEmptyState extends StatelessWidget {
  const _PermissionEmptyState({
    required this.onGrant,
    required this.onPickSingleFile,
  });

  final VoidCallback onGrant;
  final VoidCallback onPickSingleFile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open_rounded, size: 56, color: accent),
          const SizedBox(height: 14),
          Text(
            l10n.permissionTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.permissionSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: onGrant,
              child: Text(
                l10n.permissionGrantBtn,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.borderHairline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: onPickSingleFile,
              child: Text(
                l10n.permissionPickFile,
                style: TextStyle(color: colors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
