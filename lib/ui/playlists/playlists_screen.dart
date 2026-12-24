import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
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

    final favVideos = state.videos
        .where((v) => state.favoriteUris.contains(v.contentUri))
        .toList();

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

      return ColoredBox(
        color: OHPalette.trueBlack,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => notifier.selectPlaylist(null),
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            l10n.videosCountPlural(items.length),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    if (items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () => notifier.playVideoQueue(items),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(
                            l10n.playlistPlayAll,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          l10n.playlistItemsEmpty,
                          style: const TextStyle(color: OHPalette.textMuted),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final video = items[idx];
                          return Material(
                            color: OHPalette.surfaceCard,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(
                                color: OHPalette.borderHairline,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => notifier.playVideoQueue(
                                items,
                                startIndex: idx,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: SizedBox(
                                        width: 84,
                                        height: 48,
                                        child: VideoThumbnailBox(
                                          contentUri: video.contentUri,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            video.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: OHPalette.textPrimary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            Formatters.ltrIsolate(
                                              Formatters.formatDurationMs(
                                                video.durationMs,
                                              ),
                                            ),
                                            style: const TextStyle(
                                              color: OHPalette.textMuted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!isFavDetail &&
                                        activePlaylist != null) ...[
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: idx > 0
                                            ? () =>
                                                notifier.reorderPlaylistItem(
                                                  activePlaylist!.id,
                                                  idx,
                                                  idx - 1,
                                                )
                                            : null,
                                        icon: Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 16,
                                          color: idx > 0
                                              ? OHPalette.textPrimary
                                              : OHPalette.textMuted,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: idx < items.length - 1
                                            ? () =>
                                                notifier.reorderPlaylistItem(
                                                  activePlaylist!.id,
                                                  idx,
                                                  idx + 1,
                                                )
                                            : null,
                                        icon: Icon(
                                          Icons.arrow_downward_rounded,
                                          size: 16,
                                          color: idx < items.length - 1
                                              ? OHPalette.textPrimary
                                              : OHPalette.textMuted,
                                        ),
                                      ),
                                    ],
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                        minWidth: 30,
                                        minHeight: 30,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: () {
                                        if (isFavDetail) {
                                          notifier
                                              .toggleFavorite(video.contentUri);
                                        } else if (activePlaylist != null) {
                                          notifier.removeVideoFromPlaylist(
                                            activePlaylist.id,
                                            video.contentUri,
                                          );
                                        }
                                      },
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
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 110),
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
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _showCreatePlaylistDialog(context, l10n, accent, notifier),
                  icon: Icon(Icons.add_rounded, color: accent, size: 18),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Pinned Favorites Card
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Material(
                color: OHPalette.surfaceCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: accent.withValues(alpha: 0.45)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => notifier.selectPlaylist(favoritesSentinelId),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.favorite_rounded, color: accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.playlistFavoritesTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                l10n.videosCountPlural(favVideos.length),
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ],
                          ),
                        ),
                        if (favVideos.isNotEmpty)
                          IconButton(
                            onPressed: () =>
                                notifier.playVideoQueue(favVideos),
                            icon: Icon(
                              Icons.play_circle_fill_rounded,
                              color: accent,
                              size: 30,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            if (state.playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: OHPalette.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: OHPalette.borderHairline),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.queue_music_rounded,
                        size: 38,
                        color: OHPalette.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.playlistEmptyTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.playlistEmptySubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final pl in state.playlists)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Material(
                    color: OHPalette.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: OHPalette.borderHairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => notifier.selectPlaylist(pl.id),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 72,
                                height: 48,
                                child: VideoThumbnailBox(
                                  contentUri: pl.coverUri,
                                  iconSize: 20,
                                ),
                              ),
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
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${l10n.videosCountPlural(pl.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(pl.totalDurationMs))}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textMuted,
                                      fontSize: 11,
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
          style: const TextStyle(color: OHPalette.textPrimary),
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
          TextButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              notifier.createPlaylist(name);
            },
            child: Text(
              l10n.applyBtn,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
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
          style: const TextStyle(color: OHPalette.textPrimary),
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
          TextButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              notifier.renamePlaylist(playlist.id, name);
            },
            child: Text(
              l10n.applyBtn,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }
}

class AddToPlaylistBottomSheet extends ConsumerStatefulWidget {
  const AddToPlaylistBottomSheet({
    super.key,
    required this.contentUris,
  });

  final List<String> contentUris;

  @override
  ConsumerState<AddToPlaylistBottomSheet> createState() =>
      _AddToPlaylistBottomSheetState();
}

class _AddToPlaylistBottomSheetState
    extends ConsumerState<AddToPlaylistBottomSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  bool _creating = false;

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
          18,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.playlistAddBtn,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: OHPalette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _creating = !_creating),
                  icon: Icon(Icons.add_rounded, color: accent, size: 18),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (_creating) ...[
              const SizedBox(height: 8),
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
                    ),
                    onPressed: () async {
                      final name = _nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final id = await notifier.createPlaylist(name);
                      await notifier.addVideosToPlaylist(id, widget.contentUris);
                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: OHPalette.surfaceElevated,
                            content: Text(
                              l10n.playlistAddedNotice,
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                              ),
                            ),
                          ),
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
            const SizedBox(height: 10),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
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
                  separatorBuilder: (_, _) =>
                      const Divider(color: OHPalette.borderHairline, height: 1),
                  itemBuilder: (ctx, idx) {
                    final pl = playlists[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.queue_music_rounded, color: accent),
                      title: Text(
                        pl.name,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Text(
                        '${pl.videoCount}',
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () async {
                        await notifier.addVideosToPlaylist(
                          pl.id,
                          widget.contentUris,
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              backgroundColor: OHPalette.surfaceElevated,
                              content: Text(
                                l10n.playlistAddedNotice,
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                ),
                              ),
                            ),
                          );
                        }
                      },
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
