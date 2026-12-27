import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/video_models.dart';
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
  bool _dismissedIosPhotosBanner = false;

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
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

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
                isIos: isIos,
                onImportIosFiles: notifier.importIosFiles,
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
                  isIos: isIos,
                  onGrant: notifier.requestPermission,
                  onPickSingleFile: notifier.pickSingleFile,
                  onImportIosFiles: notifier.importIosFiles,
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
                isIos: isIos,
                onImportIosFiles: notifier.importIosFiles,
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
                  isIos: isIos,
                  onImportIosFiles: notifier.importIosFiles,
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
                  style: const TextStyle(color: OHPalette.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    hintStyle: const TextStyle(color: OHPalette.textMuted),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: OHPalette.textSecondary,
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
                          onPressed: () {
                            if (state.searchQuery.isNotEmpty) {
                              _searchCtrl.clear();
                              notifier.setSearchQuery('');
                            } else {
                              _searchCtrl.clear();
                              notifier.toggleSearch(false);
                            }
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: OHPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: OHPalette.surfaceCard,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: OHPalette.borderHairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: OHPalette.borderHairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: OHPalette.pureWhite),
                    ),
                  ),
                  onChanged: notifier.setSearchQuery,
                ),
              ),
              const SizedBox(height: 14),
            ],

            // iOS Photos permission denied recovery banner
            if (isIos &&
                state.iosPhotosPermissionDenied &&
                !_dismissedIosPhotosBanner) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: OHPalette.surfaceCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.photo_library_outlined,
                        color: accent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.iosPhotosDeniedBanner,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: openAppSettings,
                        child: Text(
                          l10n.openSettingsBtn,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: () =>
                            setState(() => _dismissedIosPhotosBanner = true),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: OHPalette.textMuted,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Unified Category Pills (All | Movies | Series | Favorites | More)
            SizedBox(
              height: 36,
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
              child: Row(
                children: [
                  Expanded(
                    child: Column(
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
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: l10n.librarySortTitle,
                    child: Material(
                      color: OHPalette.surfaceCard,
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
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(color: OHPalette.borderHairline),
                          ),
                          child: const Icon(
                            Icons.sort_rounded,
                            size: 16,
                            color: OHPalette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterSortPill(
                    activeFilter: state.activeFilter,
                    onTap: () =>
                        _openFilterSortSheet(context, state, notifier, l10n),
                    onClearFilter: () =>
                        notifier.setFilter(VideoFilterChip.all),
                  ),
                ],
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
                      const Icon(
                        Icons.video_library_rounded,
                        size: 40,
                        color: OHPalette.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.emptyLibraryTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isIos ? l10n.iosFilesHint : l10n.emptyLibrarySubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      if (isIos) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: OHPalette.pureWhite,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onPressed: notifier.importIosFiles,
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: Text(
                            l10n.iosImportFiles,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: OHPalette.borderHairline,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: notifier.pickSingleFile,
                          child: Text(
                            l10n.permissionPickFile,
                            style:
                                const TextStyle(color: OHPalette.textPrimary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else if (state.isGridView)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomScrollPadding),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.08,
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
                        onCopyToFolder: video.contentUri.startsWith('ph://')
                            ? null
                            : () =>
                                MediaActionCoordinator.openTransferVideosSheet(
                                  context,
                                  ref,
                                  [video],
                                  isCopyMode: true,
                                ),
                        onMoveToFolder: video.contentUri.startsWith('ph://')
                            ? null
                            : () =>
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
                        return const Column(
                          children: [
                            SizedBox(height: 10),
                            Divider(color: OHPalette.borderHairline, height: 1),
                            SizedBox(height: 10),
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
                        onCopyToFolder: video.contentUri.startsWith('ph://')
                            ? null
                            : () =>
                                MediaActionCoordinator.openTransferVideosSheet(
                                  context,
                                  ref,
                                  [video],
                                  isCopyMode: true,
                                ),
                        onMoveToFolder: video.contentUri.startsWith('ph://')
                            ? null
                            : () =>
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
      onCopyToFolder: video.contentUri.startsWith('ph://')
          ? null
          : () => MediaActionCoordinator.openTransferVideosSheet(
                context,
                ref,
                [video],
                isCopyMode: true,
              ),
      onMoveToFolder: video.contentUri.startsWith('ph://')
          ? null
          : () => MediaActionCoordinator.openTransferVideosSheet(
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
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: OHPalette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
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
                                      style: const TextStyle(
                                        color: OHPalette.textPrimary,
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
    this.isIos = false,
    this.onImportIosFiles,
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
  final bool isIos;
  final VoidCallback? onImportIosFiles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final badge = video.resolutionBadge;

    return GestureDetector(
      onTap: onPlay,
      onLongPress: onLongPress,
      child: SizedBox(
        height: 296,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoThumbnailBox(contentUri: video.contentUri, iconSize: 48),
            // Top scrim for glass header
            const Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 110,
                width: double.infinity,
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
            ),
            // Bottom cinema fade to OLED #000000
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.38, 0.78, 1.0],
                  colors: [
                    Colors.transparent,
                    Color(0x6B000000),
                    Color(0xEB000000),
                    OHPalette.trueBlack,
                  ],
                ),
              ),
            ),
            // Floating Header
            Align(
              alignment: Alignment.topCenter,
              child: SafeArea(
                bottom: false,
                child: _FloatingCinemaHeader(
                  isSearchActive: isSearchActive,
                  isGridView: isGridView,
                  overHero: true,
                  isIos: isIos,
                  onImportIosFiles: onImportIosFiles,
                  onToggleSearch: onToggleSearch,
                  onToggleGrid: onToggleGrid,
                  onOpenFilterSort: onOpenFilterSort,
                  onToggleLanguage: onToggleLanguage,
                ),
              ),
            ),
            // Hero details
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Padding(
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
                                    ? Colors.black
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
                          backgroundColor: Colors.white.withValues(alpha: 0.25),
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
                              Text(
                                video.isInProgress
                                    ? l10n.actionResumeNow
                                    : l10n.actionPlayNow,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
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
          ],
        ),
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
    this.isIos = false,
    this.onImportIosFiles,
  });

  final bool isSearchActive;
  final bool isGridView;
  final bool overHero;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleGrid;
  final VoidCallback onOpenFilterSort;
  final VoidCallback onToggleLanguage;
  final bool isIos;
  final VoidCallback? onImportIosFiles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pillBg = overHero
        ? Colors.black.withValues(alpha: 0.42)
        : OHPalette.surfaceCard;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          const OhBrandLogoMark(size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OHPalette.pureWhite,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (isIos && onImportIosFiles != null) ...[
            Tooltip(
              message: l10n.iosImportFiles,
              child: _GlassIconBtn(
                icon: Icons.upload_file_rounded,
                bg: pillBg,
                onTap: onImportIosFiles!,
              ),
            ),
            const SizedBox(width: 6),
          ],
          _GlassIconBtn(
            icon: isSearchActive ? Icons.close_rounded : Icons.search_rounded,
            bg: pillBg,
            onTap: onToggleSearch,
          ),
          const SizedBox(width: 6),
          _GlassIconBtn(
            icon: isGridView
                ? Icons.view_list_rounded
                : Icons.grid_view_rounded,
            bg: pillBg,
            onTap: onToggleGrid,
          ),
          const SizedBox(width: 6),
          _GlassIconBtn(
            icon: Icons.tune_rounded,
            bg: pillBg,
            onTap: onOpenFilterSort,
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onToggleLanguage,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(50),
                border: Border.all(color: OHPalette.glassStroke),
              ),
              child: Text(
                l10n.languageSwitchLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: OHPalette.pureWhite,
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
    required this.onTap,
  });

  final IconData icon;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: OHPalette.glassStroke),
        ),
        child: Icon(icon, size: 18, color: OHPalette.pureWhite),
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
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? OHPalette.pureWhite : OHPalette.surfaceCard,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: selected ? OHPalette.pureWhite : OHPalette.borderHairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: selected ? Colors.black : accent,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.black : OHPalette.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              Formatters.ltrIsolate('$count'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.black.withValues(alpha: 0.65)
                    : OHPalette.textMuted,
              ),
            ),
          ],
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
          : OHPalette.surfaceCard,
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: hasAdvancedFilter
                  ? accent.withValues(alpha: 0.65)
                  : OHPalette.borderHairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 15,
                color: hasAdvancedFilter ? accent : OHPalette.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: hasAdvancedFilter ? accent : OHPalette.textPrimary,
                ),
              ),
              if (hasAdvancedFilter) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onClearFilter,
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: accent,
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
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: OHPalette.textPrimary,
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
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: OHPalette.textPrimary,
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
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onCopyToFolder;
  final VoidCallback? onMoveToFolder;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final badge = video.resolutionBadge;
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
                                ? Colors.black
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (video.durationMs > 0)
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
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: OHPalette.textPrimary,
                      ),
                    ),
                    Text(
                      '${video.containerBadge} · ${Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes))}',
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 10,
                        color: OHPalette.textMuted,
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
    final accent = Theme.of(context).colorScheme.primary;
    final badge = video.resolutionBadge;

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
              color: isSelected ? accent : OHPalette.textSecondary,
              size: 22,
            ),
            const SizedBox(width: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 124,
              height: 70,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoThumbnailBox(contentUri: video.contentUri),
                  if (video.durationMs > 0)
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: OHPalette.textPrimary,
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
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: OHPalette.successGreen,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${video.folderName} · ${Formatters.ltrIsolate(Formatters.formatFileSize(video.sizeBytes))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: OHPalette.textMuted,
                  ),
                ),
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
    return IconButton(
      icon: const Icon(
        Icons.more_vert_rounded,
        color: OHPalette.textSecondary,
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
    required this.isIos,
    required this.onGrant,
    required this.onPickSingleFile,
    required this.onImportIosFiles,
  });

  final bool isIos;
  final VoidCallback onGrant;
  final VoidCallback onPickSingleFile;
  final VoidCallback onImportIosFiles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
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
            isIos ? l10n.iosFilesHint : l10n.permissionSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: OHPalette.pureWhite,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: isIos ? onImportIosFiles : onGrant,
              child: Text(
                isIos ? l10n.iosImportFiles : l10n.permissionGrantBtn,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: OHPalette.borderHairline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: onPickSingleFile,
              child: Text(
                l10n.permissionPickFile,
                style: const TextStyle(color: OHPalette.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
