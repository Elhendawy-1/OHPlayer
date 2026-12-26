import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_models.dart';
import '../../data/search/universal_search_engine.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../library/library_notifier.dart';

class UniversalSearchScreen extends ConsumerStatefulWidget {
  const UniversalSearchScreen({
    super.key,
    required this.onPlayVideo,
    this.onPlayAudio,
    this.onSelectFolder,
    this.onSelectPlaylist,
    this.bookmarks = const [],
    this.audioTracks,
  });

  final ValueChanged<VideoItem> onPlayVideo;
  final ValueChanged<AudioItem>? onPlayAudio;
  final ValueChanged<FolderSummary>? onSelectFolder;
  final ValueChanged<PlaylistSummary>? onSelectPlaylist;
  final List<VideoBookmark> bookmarks;
  final List<AudioItem>? audioTracks;

  @override
  ConsumerState<UniversalSearchScreen> createState() =>
      _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends ConsumerState<UniversalSearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';
  List<VideoBookmark> _loadedBookmarks = const [];
  List<AudioItem> _loadedAudioTracks = const [];
  Set<String> _vaultUris = const {};
  Set<String> _excludedAudioFolderIds = const {};

  String? _loadedBookmarkUrisKey;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrivacyFilters());
    unawaited(_loadOfflineAudio());
  }

  Future<void> _loadPrivacyFilters() async {
    try {
      final store = ref.read(dataStoreProvider);
      final vaultEntries = await store.watchVaultEntries().first;
      final audioConfigs = await store.getAllAudioFolderConfigs();
      if (!mounted) return;
      setState(() {
        _vaultUris = vaultEntries.map((e) => e.contentUri).toSet();
        _excludedAudioFolderIds = audioConfigs
            .where((c) => c.isExcluded || !c.isIncluded)
            .map((c) => c.folderId)
            .toSet();
      });
    } catch (_) {}
  }

  Future<void> _loadOfflineAudio() async {
    if (widget.audioTracks != null) return;
    try {
      final mediaService = ref.read(mediaSourceServiceProvider);
      if (await mediaService.hasAudioAccess()) {
        final audio = await mediaService.scanLocalAudio();
        if (mounted) {
          setState(() => _loadedAudioTracks = audio);
        }
      }
    } catch (_) {}
  }

  void _ensureBookmarksLoaded(List<VideoItem> allVideos) {
    if (widget.bookmarks.isNotEmpty || allVideos.isEmpty) return;
    final key = '${allVideos.length}:${allVideos.first.contentUri}';
    if (_loadedBookmarkUrisKey == key) return;
    _loadedBookmarkUrisKey = key;
    unawaited(_loadBookmarksFor(allVideos));
  }

  Future<void> _loadBookmarksFor(List<VideoItem> videos) async {
    final store = ref.read(dataStoreProvider);
    final bookmarks = <VideoBookmark>[];
    final seenIds = <int>{};
    for (final v in videos) {
      try {
        final rows = await store.getBookmarksByUri(v.contentUri);
        for (final b in rows) {
          if (seenIds.add(b.id)) bookmarks.add(b);
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _loadedBookmarks = bookmarks);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  IconData _iconFor(SearchHitKind kind) => switch (kind) {
        SearchHitKind.video => Icons.play_circle_outline_rounded,
        SearchHitKind.audio => Icons.audiotrack_rounded,
        SearchHitKind.folder => Icons.folder_outlined,
        SearchHitKind.playlist => Icons.playlist_play_rounded,
        SearchHitKind.bookmark => Icons.bookmark_outline_rounded,
        SearchHitKind.subtitleCue => Icons.subtitles_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final lib = ref.watch(libraryProvider);
    final subtitleIndex = ref.watch(
      extendedMetadataProvider.select((s) => s.subtitleIndex),
    );
    final extSlice = ref.watch(extendedLibraryMetadataProvider);
    final lockedFolderIds = extSlice.folders.entries
        .where((e) => e.value.isVaultLocked)
        .map((e) => e.key)
        .toSet();
    final allVideos = lib.allUnvaultedVideos.isNotEmpty
        ? lib.allUnvaultedVideos
        : lib.videos;
    _ensureBookmarksLoaded(allVideos);
    final excludedFolderIds = {
      ...lib.excludedFolders.map((f) => f.folderId),
      ...lockedFolderIds,
    };
    final effectiveBookmarks =
        _loadedBookmarks.isNotEmpty ? _loadedBookmarks : widget.bookmarks;
    final effectiveAudio = widget.audioTracks ?? _loadedAudioTracks;

    final hits = UniversalSearchEngine.search(
      query: _query,
      videos: allVideos,
      audioTracks: effectiveAudio,
      folders: lib.visibleFolders,
      playlists: lib.playlists,
      bookmarks: effectiveBookmarks,
      subtitleIndex: subtitleIndex,
      excludedFolderIds: excludedFolderIds,
      excludedUris: _vaultUris,
      excludedAudioFolderIds: _excludedAudioFolderIds,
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
            hintText: l10n.universalSearchHint,
            hintStyle: const TextStyle(
              color: OHPalette.textMuted,
              fontSize: 14,
            ),
            border: InputBorder.none,
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: OHPalette.textSecondary,
                    ),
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
                      l10n.universalSearchPrompt,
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
                    l10n.universalSearchNoResults,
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
                        leading: Icon(_iconFor(hit.kind), color: accent),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                hit.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (hit.kind == SearchHitKind.audio) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  l10n.universalSearchAudioBadge,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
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
                          final audio = hit.audio;
                          if (audio != null) {
                            if (widget.onPlayAudio != null) {
                              widget.onPlayAudio!(audio);
                            } else {
                              unawaited(
                                ref
                                    .read(audioPlaybackProvider.notifier)
                                    .playTrack(
                                      audio,
                                      queue: effectiveAudio.isNotEmpty
                                          ? effectiveAudio
                                          : [audio],
                                    ),
                              );
                            }
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            return;
                          }
                          final v = hit.video;
                          if (v != null) {
                            widget.onPlayVideo(v);
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            return;
                          }
                          if (hit.folder != null) {
                            widget.onSelectFolder?.call(hit.folder!);
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            return;
                          }
                          if (hit.playlist != null) {
                            widget.onSelectPlaylist?.call(hit.playlist!);
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            return;
                          }
                          if (hit.contentUri != null) {
                            for (final candidate in allVideos) {
                              if (candidate.contentUri == hit.contentUri) {
                                final target = hit.timestampMs != null
                                    ? candidate.copyWith(
                                        lastPositionMs: hit.timestampMs,
                                      )
                                    : candidate;
                                widget.onPlayVideo(target);
                                if (Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                }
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
