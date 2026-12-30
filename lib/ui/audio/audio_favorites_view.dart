import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Shared compact Play All + Shuffle All + Sort action bar reused across Audio
/// Tracks, Audio Folder detail, Audio Favorites, and Audio Playlists.
class AudioQuickPlayBar extends StatelessWidget {
  const AudioQuickPlayBar({
    super.key,
    required this.playAllKey,
    required this.shuffleAllKey,
    required this.enabled,
    required this.onPlayAll,
    required this.onShuffleAll,
    this.onSortTap,
    this.sortTooltip,
    this.sortKey,
    this.sortActive = false,
  });

  final Key playAllKey;
  final Key shuffleAllKey;
  final bool enabled;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffleAll;
  final VoidCallback? onSortTap;
  final String? sortTooltip;
  final Key? sortKey;
  final bool sortActive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: oh.surfaceCard.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: oh.borderHairline),
        ),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: playAllKey,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  disabledBackgroundColor: oh.surfaceElevated,
                  disabledForegroundColor: oh.textMuted,
                  minimumSize: const Size(0, 38),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: enabled ? onPlayAll : null,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(
                  l10n.playlistPlayAll,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                key: shuffleAllKey,
                style: OutlinedButton.styleFrom(
                  backgroundColor: oh.surfaceElevated,
                  foregroundColor: oh.textPrimary,
                  disabledForegroundColor: oh.textMuted,
                  side: BorderSide(
                    color: enabled
                        ? accent.withValues(alpha: 0.35)
                        : oh.borderHairline,
                  ),
                  minimumSize: const Size(0, 38),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: enabled ? onShuffleAll : null,
                icon: Icon(
                  Icons.shuffle_rounded,
                  size: 16,
                  color: enabled ? accent : oh.textMuted,
                ),
                label: Text(
                  l10n.playlistShuffleAll,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (onSortTap != null) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: sortTooltip ?? l10n.librarySortTitle,
                child: Semantics(
                  button: true,
                  label: sortTooltip ?? l10n.librarySortTitle,
                  child: Material(
                    color: sortActive
                        ? accent.withValues(alpha: 0.16)
                        : oh.surfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: sortActive
                            ? accent.withValues(alpha: 0.45)
                            : oh.borderHairline,
                      ),
                    ),
                    child: InkWell(
                      key: sortKey,
                      borderRadius: BorderRadius.circular(10),
                      onTap: onSortTap,
                      child: SizedBox(
                        width: 44,
                        height: 38,
                        child: Icon(
                          Icons.sort_rounded,
                          size: 19,
                          color: sortActive ? accent : oh.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pinned Favorites card rendered at index 0 of the Audio Folders tab.
class AudioPinnedFavoritesCard extends StatelessWidget {
  const AudioPinnedFavoritesCard({
    super.key,
    required this.trackCount,
    required this.categoryCount,
    required this.onTap,
    required this.onPlay,
    required this.onShuffle,
  });

  final int trackCount;
  final int categoryCount;
  final VoidCallback onTap;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final hasTracks = trackCount > 0;

    final subtitle = l10n.audioTracksCountPlural(trackCount);

    return Material(
      key: const ValueKey('audio_pinned_favorites_card'),
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: accent.withValues(alpha: isLight ? 0.38 : 0.48),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: [
              accent.withValues(alpha: isLight ? 0.10 : 0.16),
              oh.surfaceCard,
            ],
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: accent,
                          size: 23,
                        ),
                      ),
                      PositionedDirectional(
                        top: -3,
                        end: -3,
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: oh.surfaceCard,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 10,
                            color: OHTheme.contrastSafeOnColor(accent),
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
                      Text(
                        l10n.playlistFavoritesTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: oh.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: oh.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('audio_pinned_favorites_shuffle_btn'),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: l10n.playlistShuffleAll,
                  onPressed: hasTracks ? onShuffle : null,
                  icon: Icon(
                    Icons.shuffle_rounded,
                    size: 20,
                    color: hasTracks ? accent : oh.textMuted,
                  ),
                ),
                IconButton(
                  key: const ValueKey('audio_pinned_favorites_play_btn'),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: l10n.playlistPlayAll,
                  onPressed: hasTracks ? onPlay : null,
                  icon: Icon(
                    Icons.play_arrow_rounded,
                    size: 24,
                    color: hasTracks ? accent : oh.textMuted,
                  ),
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
      ),
    );
  }
}

/// Complete Audio Favorites list supporting All favorites plus custom favorite
/// categories (filter, create, rename, delete) alongside Play All & Shuffle All.
class AudioFavoritesView extends ConsumerWidget {
  const AudioFavoritesView({
    super.key,
    required this.allFavoriteTracks,
    required this.filteredTracks,
    required this.audioMeta,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.onPlayAll,
    required this.onShuffleAll,
    this.onSortTap,
    this.sortActive = false,
    required this.onRefresh,
    required this.bottomPad,
    required this.trackBuilder,
  });

  final List<AudioItem> allFavoriteTracks;
  final List<AudioItem> filteredTracks;
  final Map<String, AudioExtraMeta> audioMeta;
  final List<AudioFavoriteCategory> categories;
  final String? selectedCategoryId;
  final ValueChanged<String?> onSelectCategory;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffleAll;
  final VoidCallback? onSortTap;
  final bool sortActive;
  final Future<void> Function() onRefresh;
  final double bottomPad;
  final Widget Function(
    BuildContext context,
    AudioItem track,
    List<AudioItem> list,
    int index,
  ) trackBuilder;

  /// Resolves favorite tracks from [visibleTracks] (optionally filtered by
  /// [categoryId]) so header badges, pinned card counts, multi-selection, and
  /// the Favorites list always share one source of truth.
  static List<AudioItem> resolveFavorites(
    List<AudioItem> visibleTracks,
    Map<String, AudioExtraMeta> audioMeta, {
    String? categoryId,
  }) {
    final out = <AudioItem>[];
    for (final track in visibleTracks) {
      final meta = audioMeta[track.contentUri];
      if (meta == null || !meta.isFavorite) continue;
      if (categoryId != null &&
          !meta.favoriteCategoryIds.contains(categoryId)) {
        continue;
      }
      out.add(track);
    }
    return out;
  }

  static int countForCategory(
    List<AudioItem> allFavoriteTracks,
    Map<String, AudioExtraMeta> audioMeta,
    String categoryId,
  ) {
    var count = 0;
    for (final track in allFavoriteTracks) {
      final meta = audioMeta[track.contentUri];
      if (meta != null && meta.favoriteCategoryIds.contains(categoryId)) {
        count++;
      }
    }
    return count;
  }

  Future<void> _createCategory(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.audioFavoritesNewCategory,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      hintText: l10n.playlistNameHint,
    );
    if (!context.mounted || name == null || name.trim().isEmpty) return;
    ref
        .read(extendedMetadataProvider.notifier)
        .createAudioFavoriteCategory(name.trim());
  }

  Future<void> _showCategoryActions(
    BuildContext context,
    WidgetRef ref,
    AudioFavoriteCategory category,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    HapticFeedback.mediumImpact();

    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OhBottomSheetContainer(
        title: category.name,
        subtitle: l10n.audioFavoritesManageCategories,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.drive_file_rename_outline_rounded,
                  color: accent,
                ),
                title: Text(
                  l10n.audioPlaylistRename,
                  style: TextStyle(
                    color: oh.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('rename'),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: oh.danger,
                ),
                title: Text(
                  l10n.audioPlaylistDelete,
                  style: TextStyle(
                    color: oh.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || choice == null) return;

    if (choice == 'rename') {
      final nextName = await OhTextInputDialog.show(
        context,
        title: l10n.audioPlaylistRename,
        confirmLabel: l10n.applyBtn,
        cancelLabel: l10n.cancelBtn,
        initialValue: category.name,
        hintText: l10n.playlistNameHint,
      );
      if (!context.mounted || nextName == null || nextName.trim().isEmpty) {
        return;
      }
      ref
          .read(extendedMetadataProvider.notifier)
          .renameAudioFavoriteCategory(category.id, nextName.trim());
    } else if (choice == 'delete') {
      if (selectedCategoryId == category.id) {
        onSelectCategory(null);
      }
      ref
          .read(extendedMetadataProvider.notifier)
          .deleteAudioFavoriteCategory(category.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final hasCategories = categories.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasCategories)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: SingleChildScrollView(
              key: const ValueKey('audio_fav_categories_bar'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FavoriteCategoryChip(
                    key: const ValueKey('fav_cat_chip_all'),
                    label:
                        '${l10n.audioFavoritesAllChip} (${Formatters.ltrIsolate('${allFavoriteTracks.length}')})',
                    selected: selectedCategoryId == null,
                    color: accent,
                    onTap: () => onSelectCategory(null),
                  ),
                  for (final cat in categories) ...[
                    const SizedBox(width: 8),
                    _FavoriteCategoryChip(
                      key: ValueKey('fav_cat_chip_${cat.id}'),
                      label:
                          '${cat.name} (${Formatters.ltrIsolate('${countForCategory(allFavoriteTracks, audioMeta, cat.id)}')})',
                      selected: selectedCategoryId == cat.id,
                      color: cat.color,
                      showDot: true,
                      onTap: () => onSelectCategory(cat.id),
                      onLongPress: () => _showCategoryActions(context, ref, cat),
                      onMoreTap: selectedCategoryId == cat.id
                          ? () => _showCategoryActions(context, ref, cat)
                          : null,
                      moreTooltip: l10n.audioFavoritesManageCategories,
                    ),
                  ],
                  const SizedBox(width: 8),
                  _NewCategoryChip(
                    key: const ValueKey('fav_cat_new_chip'),
                    label: l10n.audioFavoritesNewCategory,
                    accent: accent,
                    onTap: () => _createCategory(context, ref),
                  ),
                ],
              ),
            ),
          )
        else if (allFavoriteTracks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _NewCategoryChip(
                key: const ValueKey('fav_cat_new_chip'),
                label: l10n.audioFavoritesNewCategory,
                accent: accent,
                onTap: () => _createCategory(context, ref),
              ),
            ),
          ),
        if (filteredTracks.isNotEmpty)
          AudioQuickPlayBar(
            playAllKey: const ValueKey('audio_favorites_play_all_btn'),
            shuffleAllKey: const ValueKey('audio_favorites_shuffle_all_btn'),
            enabled: true,
            onPlayAll: onPlayAll,
            onShuffleAll: onShuffleAll,
            onSortTap: onSortTap,
            sortActive: sortActive,
          ),
        Expanded(
          child: filteredTracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPad),
                    child: Container(
                      key: ValueKey(
                        allFavoriteTracks.isEmpty
                            ? 'audio_favorites_empty_state'
                            : 'audio_favorites_category_empty_state',
                      ),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: oh.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: oh.borderHairline),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              allFavoriteTracks.isEmpty
                                  ? Icons.favorite_border_rounded
                                  : Icons.category_outlined,
                              color: accent,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            allFavoriteTracks.isEmpty
                                ? l10n.audioFavoritesEmpty
                                : l10n.audioFavoritesCategoryEmpty,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                          if (allFavoriteTracks.isNotEmpty &&
                              selectedCategoryId != null) ...[
                            const SizedBox(height: 14),
                            OutlinedButton(
                              onPressed: () => onSelectCategory(null),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accent,
                                side: BorderSide(
                                  color: accent.withValues(alpha: 0.45),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                l10n.audioFavoritesAllChip,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: accent,
                  backgroundColor: oh.surfaceCard,
                  onRefresh: onRefresh,
                  child: ListView.builder(
                    addAutomaticKeepAlives: false,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                    padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
                    itemCount: filteredTracks.length,
                    itemBuilder: (ctx, idx) => Padding(
                      padding: EdgeInsets.only(
                        bottom: idx < filteredTracks.length - 1 ? 8 : 0,
                      ),
                      child: trackBuilder(
                        ctx,
                        filteredTracks[idx],
                        filteredTracks,
                        idx,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _FavoriteCategoryChip extends StatelessWidget {
  const _FavoriteCategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.showDot = false,
    this.onLongPress,
    this.onMoreTap,
    this.moreTooltip,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final bool showDot;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreTap;
  final String? moreTooltip;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? color.withValues(alpha: 0.18) : oh.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OHRadii.pill),
          side: BorderSide(
            color: selected ? color.withValues(alpha: 0.65) : oh.borderHairline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(OHRadii.pill),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showDot) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? color : oh.textSecondary,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                if (onMoreTap != null) ...[
                  const SizedBox(width: 4),
                  Tooltip(
                    message: moreTooltip ?? '',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onMoreTap,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 15,
                          color: color,
                        ),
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

class _NewCategoryChip extends StatelessWidget {
  const _NewCategoryChip({
    super.key,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        side: BorderSide(color: accent.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 15, color: accent),
              const SizedBox(width: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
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
