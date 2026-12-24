import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/library_notifier.dart';

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({
    super.key,
    required this.onBack,
  });

  final VoidCallback onBack;

  static const int favoritesSentinelId = -1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final state = ref.watch(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);

    final favVideos = state.favoriteVideos;
    final favDurationMs = favVideos.fold<int>(0, (sum, v) => sum + v.durationMs);

    final selectedId = state.selectedPlaylistId;
    if (selectedId != null) {
      final isFavDetail = selectedId == favoritesSentinelId;
      PlaylistSummary? activePlaylist;
      if (!isFavDetail) {
        for (final p in state.playlists) {
          if (p.id == selectedId) {
            activePlaylist = p;
            break;
          }
        }
      }
      final title = isFavDetail
          ? l10n.playlistFavoritesTitle
          : (activePlaylist?.name ?? l10n.playlistsTitle);
      final items = isFavDetail ? favVideos : (activePlaylist?.videos ?? const []);
      final totalDurationMs = items.fold<int>(0, (sum, v) => sum + v.durationMs);

      return ColoredBox(
        color: OHPalette.trueBlack,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Minimal top navigation bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => notifier.selectPlaylist(null),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: OHPalette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (!isFavDetail && activePlaylist != null)
                      PopupMenuButton<String>(
                        color: OHPalette.surfaceElevated,
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: OHPalette.textSecondary,
                        ),
                        onSelected: (action) {
                          if (action == 'rename') {
                            _showRenamePlaylistDialog(
                              context,
                              activePlaylist!,
                              l10n,
                              accent,
                              notifier,
                            );
                          } else if (action == 'delete') {
                            notifier.deletePlaylist(activePlaylist!.id);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text(
                              l10n.playlistRename,
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              l10n.playlistDelete,
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                  children: [
                    // Studio OLED Hero Header Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF141620), Color(0xFF0A0B0F)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isFavDetail
                              ? accent.withValues(alpha: 0.35)
                              : OHPalette.borderHairline,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.30),
                                  ),
                                ),
                                child: isFavDetail || activePlaylist?.coverUri == null
                                    ? Icon(
                                        isFavDetail
                                            ? Icons.star_rounded
                                            : Icons.queue_music_rounded,
                                        color: accent,
                                        size: 28,
                                      )
                                    : ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: VideoThumbnailBox(
                                          contentUri: activePlaylist?.coverUri,
                                          iconSize: 22,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        _StatPill(
                                          text: l10n.videosCountPlural(items.length),
                                        ),
                                        if (items.isNotEmpty && totalDurationMs > 0)
                                          _StatPill(
                                            text: Formatters.ltrIsolate(
                                              Formatters.formatDurationMs(
                                                totalDurationMs,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (items.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.black,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () => notifier.playVideoQueue(items),
                                icon: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  l10n.playlistPlayAll,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (items.isEmpty)
                      _EmptyStateCard(
                        icon: isFavDetail
                            ? Icons.star_outline_rounded
                            : Icons.queue_music_rounded,
                        title: l10n.playlistItemsEmpty,
                        subtitle: isFavDetail
                            ? l10n.favoritesEmptyHint
                            : l10n.playlistEmptyAddHint,
                        accent: accent,
                      )
                    else
                      for (var idx = 0; idx < items.length; idx++) ...[
                        _QueueVideoRow(
                          index: idx + 1,
                          video: items[idx],
                          accent: accent,
                          canReorder: !isFavDetail && activePlaylist != null,
                          canMoveUp: idx > 0,
                          canMoveDown: idx < items.length - 1,
                          onTap: () => notifier.playVideoQueue(
                            items,
                            startIndex: idx,
                          ),
                          onMoveUp: () => notifier.reorderPlaylistItem(
                            activePlaylist!.id,
                            idx,
                            idx - 1,
                          ),
                          onMoveDown: () => notifier.reorderPlaylistItem(
                            activePlaylist!.id,
                            idx,
                            idx + 1,
                          ),
                          onRemove: () {
                            if (isFavDetail) {
                              notifier.toggleFavorite(items[idx].contentUri);
                            } else if (activePlaylist != null) {
                              notifier.removeVideoFromPlaylist(
                                activePlaylist.id,
                                items[idx].contentUri,
                              );
                            }
                          },
                        ),
                        if (idx < items.length - 1) const SizedBox(height: 10),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Playlists Hub View
    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onBack,
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: OHPalette.textPrimary,
                  ),
                ),
                Expanded(
                  child: Text(
                    l10n.playlistsTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: OHPalette.surfaceCard,
                    side: const BorderSide(color: OHPalette.borderHairline),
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
                      _showCreatePlaylistDialog(context, l10n, accent, notifier),
                  icon: Icon(Icons.add_rounded, color: accent, size: 17),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: const TextStyle(
                      color: OHPalette.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Signature Favorites Showcase Banner
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => notifier.selectPlaylist(favoritesSentinelId),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF151824), Color(0xFF0B0C11)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Icon(
                          Icons.star_rounded,
                          color: accent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.playlistFavoritesTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              favVideos.isEmpty
                                  ? l10n.videosCountPlural(0)
                                  : '${l10n.videosCountPlural(favVideos.length)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(favDurationMs))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (favVideos.isNotEmpty)
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 34),
                          ),
                          onPressed: () => notifier.playVideoQueue(favVideos),
                          child: Text(
                            l10n.playlistPlayAll,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: OHPalette.surfaceElevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: OHPalette.borderHairline),
                          ),
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: OHPalette.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 22),

            // Section Header: Your Playlists + Count Badge
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Text(
                    l10n.playlistsYourSection,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(width: 8),
                  _StatPill(text: '${state.playlists.length}'),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (state.playlists.isEmpty)
              _EmptyStateCard(
                icon: Icons.queue_music_rounded,
                title: l10n.playlistEmptyTitle,
                subtitle: l10n.playlistEmptySubtitle,
                accent: accent,
                actionLabel: l10n.playlistCreateNew,
                onAction: () =>
                    _showCreatePlaylistDialog(context, l10n, accent, notifier),
              )
            else
              for (final pl in state.playlists)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: OHPalette.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: OHPalette.borderHairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => notifier.selectPlaylist(pl.id),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 92,
                                    height: 58,
                                    child: pl.coverUri == null
                                        ? DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0B0C10),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: OHPalette.borderHairline,
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.queue_music_rounded,
                                              color: OHPalette.textMuted,
                                              size: 24,
                                            ),
                                          )
                                        : VideoThumbnailBox(
                                            contentUri: pl.coverUri,
                                            iconSize: 22,
                                          ),
                                  ),
                                ),
                                PositionedDirectional(
                                  bottom: 4,
                                  end: 4,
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
                                      '${pl.videoCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pl.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    pl.videoCount == 0
                                        ? l10n.videosCountPlural(0)
                                        : '${l10n.videosCountPlural(pl.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(pl.totalDurationMs))}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (pl.videos.isNotEmpty)
                              IconButton(
                                onPressed: () =>
                                    notifier.playVideoQueue(pl.videos),
                                icon: Icon(
                                  Icons.play_arrow_rounded,
                                  color: accent,
                                ),
                              ),
                            PopupMenuButton<String>(
                              color: OHPalette.surfaceElevated,
                              icon: const Icon(
                                Icons.more_vert_rounded,
                                color: OHPalette.textSecondary,
                                size: 18,
                              ),
                              onSelected: (action) {
                                if (action == 'rename') {
                                  _showRenamePlaylistDialog(
                                    context,
                                    pl,
                                    l10n,
                                    accent,
                                    notifier,
                                  );
                                } else if (action == 'delete') {
                                  notifier.deletePlaylist(pl.id);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text(
                                    l10n.playlistRename,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                    ),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    l10n.playlistDelete,
                                    style: const TextStyle(
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  void _showCreatePlaylistDialog(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    LibraryNotifier notifier,
  ) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          l10n.playlistCreateNew,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: OHPalette.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.playlistNameHint,
            hintStyle: const TextStyle(color: OHPalette.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: OHPalette.pureWhite,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              notifier.createPlaylist(name);
            },
            child: Text(
              l10n.applyBtn,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  void _showRenamePlaylistDialog(
    BuildContext context,
    PlaylistSummary playlist,
    AppLocalizations l10n,
    Color accent,
    LibraryNotifier notifier,
  ) {
    final ctrl = TextEditingController(text: playlist.name);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          l10n.playlistRename,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: OHPalette.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.playlistNameHint,
            hintStyle: const TextStyle(color: OHPalette.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: OHPalette.pureWhite,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              notifier.renamePlaylist(playlist.id, name);
            },
            child: Text(
              l10n.applyBtn,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: OHPalette.surfaceElevated,
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: OHPalette.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: OHPalette.surfaceElevated,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: Icon(icon, size: 26, color: accent),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OHPalette.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: OHPalette.pureWhite,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
              ),
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                actionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QueueVideoRow extends StatelessWidget {
  const _QueueVideoRow({
    required this.index,
    required this.video,
    required this.accent,
    required this.canReorder,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final int index;
  final VideoItem video;
  final Color accent;
  final bool canReorder;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onTap;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final idxLabel = index.toString().padLeft(2, '0');
    return Material(
      color: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  idxLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: OHPalette.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 92,
                      height: 56,
                      child: VideoThumbnailBox(contentUri: video.contentUri),
                    ),
                  ),
                  if (video.durationMs > 0)
                    PositionedDirectional(
                      bottom: 4,
                      end: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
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
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      video.folderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (canReorder) ...[
                IconButton(
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  padding: EdgeInsets.zero,
                  onPressed: canMoveUp ? onMoveUp : null,
                  icon: Icon(
                    Icons.arrow_upward_rounded,
                    size: 16,
                    color: canMoveUp
                        ? OHPalette.textPrimary
                        : OHPalette.textMuted,
                  ),
                ),
                IconButton(
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  padding: EdgeInsets.zero,
                  onPressed: canMoveDown ? onMoveDown : null,
                  icon: Icon(
                    Icons.arrow_downward_rounded,
                    size: 16,
                    color: canMoveDown
                        ? OHPalette.textPrimary
                        : OHPalette.textMuted,
                  ),
                ),
              ],
              IconButton(
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: onRemove,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: OHPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddToPlaylistBottomSheet extends ConsumerStatefulWidget {
  const AddToPlaylistBottomSheet({
    super.key,
    required this.contentUris,
    this.suggestedNewName,
    this.headerSubtitle,
  });

  final List<String> contentUris;
  final String? suggestedNewName;
  final String? headerSubtitle;

  @override
  ConsumerState<AddToPlaylistBottomSheet> createState() =>
      _AddToPlaylistBottomSheetState();
}

class _AddToPlaylistBottomSheetState
    extends ConsumerState<AddToPlaylistBottomSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final suggested = widget.suggestedNewName?.trim();
    if (suggested != null && suggested.isNotEmpty) {
      _nameCtrl.text = suggested;
      if (ref.read(libraryProvider).playlists.isEmpty) {
        _creating = true;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final playlists = ref.watch(libraryProvider).playlists;
    final notifier = ref.read(libraryProvider.notifier);

    return SafeArea(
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
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: OHPalette.borderHairline,
                  borderRadius: BorderRadius.circular(50),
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
                        l10n.playlistAddBtn,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: OHPalette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (widget.headerSubtitle != null &&
                          widget.headerSubtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.headerSubtitle!,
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
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: OHPalette.surfaceElevated,
                    side: const BorderSide(color: OHPalette.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: () => setState(() => _creating = !_creating),
                  icon: Icon(Icons.add_rounded, color: accent, size: 16),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: const TextStyle(
                      color: OHPalette.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
            if (_creating) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      autofocus: true,
                      style: const TextStyle(color: OHPalette.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.playlistNameHint,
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
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final name = _nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final id = await notifier.createPlaylist(name);
                      await notifier.addVideosToPlaylist(id, widget.contentUris);
                      if (context.mounted) {
                        Navigator.pop(context);
                        showOhSnackBar(
                          context,
                          l10n.playlistAddedNotice,
                          icon: Icons.playlist_add_check_rounded,
                        );
                      }
                    },
                    child: Text(
                      l10n.applyBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text(
                    l10n.playlistEmptyTitle,
                    style: const TextStyle(color: OHPalette.textMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final pl = playlists[idx];
                    return Material(
                      color: OHPalette.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: OHPalette.borderHairline),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await notifier.addVideosToPlaylist(
                            pl.id,
                            widget.contentUris,
                          );
                          if (context.mounted) {
                            Navigator.pop(context);
                            showOhSnackBar(
                              context,
                              l10n.playlistAddedNotice,
                              icon: Icons.playlist_add_check_rounded,
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.queue_music_rounded,
                                  color: accent,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  pl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OHPalette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              _StatPill(text: '${pl.videoCount}'),
                            ],
                          ),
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
  }
}
