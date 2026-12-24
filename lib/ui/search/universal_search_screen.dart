import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/search/universal_search_engine.dart';
import '../../data/store/extended_metadata_store.dart';
import '../library/library_notifier.dart';

class UniversalSearchScreen extends ConsumerStatefulWidget {
  const UniversalSearchScreen({
    super.key,
    required this.onPlayVideo,
    this.onSelectFolder,
    this.onSelectPlaylist,
    this.bookmarks = const [],
  });

  final ValueChanged<VideoItem> onPlayVideo;
  final ValueChanged<FolderSummary>? onSelectFolder;
  final ValueChanged<PlaylistSummary>? onSelectPlaylist;
  final List<VideoBookmark> bookmarks;

  @override
  ConsumerState<UniversalSearchScreen> createState() =>
      _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends ConsumerState<UniversalSearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  IconData _iconFor(SearchResultType type) => switch (type) {
        SearchResultType.video => Icons.play_circle_outline_rounded,
        SearchResultType.folder => Icons.folder_outlined,
        SearchResultType.playlist => Icons.playlist_play_rounded,
        SearchResultType.bookmark => Icons.bookmark_outline_rounded,
        SearchResultType.subtitleCue => Icons.subtitles_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final accent = Theme.of(context).colorScheme.primary;
    final lib = ref.watch(libraryProvider);
    final ext = ref.watch(extendedMetadataProvider);
    final allVideos = lib.allUnvaultedVideos.isNotEmpty
        ? lib.allUnvaultedVideos
        : lib.videos;

    final hits = UniversalSearchEngine.search(
      query: _query,
      videos: allVideos,
      folders: lib.visibleFolders,
      playlists: lib.playlists,
      bookmarks: widget.bookmarks,
      subtitleIndex: ext.subtitleIndex,
    );

    return Scaffold(
      backgroundColor: OHPalette.trueBlack,
      appBar: AppBar(
        backgroundColor: OHPalette.trueBlack,
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          style: const TextStyle(color: OHPalette.textPrimary),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: isAr
                ? 'ابحث في الفيديوهات، المجلدات، القوائم أو الترجمة...'
                : 'Search videos, folders, playlists, subtitles...',
            hintStyle: const TextStyle(
              color: OHPalette.textMuted,
              fontSize: 14,
            ),
            border: InputBorder.none,
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: OHPalette.textSecondary),
                    onPressed: () {
                      _ctrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
        ),
      ),
      body: _query.trim().isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.manage_search_rounded,
                      size: 46,
                      color: OHPalette.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAr
                          ? 'بحث فوري أوفلاين في كامل مكتبتك\nبما في ذلك نصوص الترجمة والـ Bookmarks'
                          : 'Instant offline search across your library,\nincluding bookmarks & subtitle text',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : hits.isEmpty
              ? Center(
                  child: Text(
                    isAr ? 'لا توجد نتائج مطابقة' : 'No matching results',
                    style: const TextStyle(color: OHPalette.textSecondary),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: hits.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final hit = hits[index];
                    return Material(
                      color: OHPalette.surfaceCard,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: OHPalette.borderHairline),
                      ),
                      child: ListTile(
                        leading: Icon(_iconFor(hit.type), color: accent),
                        title: Text(
                          hit.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          hit.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        onTap: () {
                          final v = hit.video;
                          if (v != null) {
                            widget.onPlayVideo(v);
                            Navigator.of(context).pop();
                            return;
                          }
                          if (hit.folder != null) {
                            widget.onSelectFolder?.call(hit.folder!);
                            Navigator.of(context).pop();
                            return;
                          }
                          if (hit.playlist != null) {
                            widget.onSelectPlaylist?.call(hit.playlist!);
                            Navigator.of(context).pop();
                            return;
                          }
                          if (hit.contentUri != null) {
                            for (final candidate in allVideos) {
                              if (candidate.contentUri == hit.contentUri) {
                                widget.onPlayVideo(candidate);
                                Navigator.of(context).pop();
                                return;
                              }
                            }
                          }
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
