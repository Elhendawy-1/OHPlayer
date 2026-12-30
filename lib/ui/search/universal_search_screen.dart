import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_models.dart';
import '../../data/search/universal_search_engine.dart';
import '../../core/util/formatters.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../library/library_notifier.dart';

final _allBookmarks = StreamProvider.autoDispose<List<VideoBookmark>>(
  (ref) => ref.watch(dataStoreProvider).watchAllBookmarks(),
);

class UniversalSearchScreen extends ConsumerStatefulWidget {
  const UniversalSearchScreen({
    super.key,
    required this.onPlayVideo,
    this.onPlayAudio,
    this.onPlayAt,
    this.onSelectFolder,
    this.onSelectPlaylist,
    this.bookmarks = const [],
    this.audioTracks,
  });

  final ValueChanged<VideoItem> onPlayVideo;
  final ValueChanged<AudioItem>? onPlayAudio;
  final void Function(VideoItem, int)? onPlayAt;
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
  bool _privacyReady = false;
  List<AudioItem> _loadedAudioTracks = const [];
  Set<String> _vaultUris = const {};
  Set<String> _excludedAudioFolderIds = const {};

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
        _privacyReady = true;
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
    final excludedFolderIds = {
      ...lib.excludedFolders.map((f) => f.folderId),
      ...lockedFolderIds,
    };
    final effectiveAudio = widget.audioTracks ?? _loadedAudioTracks;

    final visibleVideos = {
      for (final v in allVideos)
        if (_privacyReady &&
            !_vaultUris.contains(v.contentUri) &&
            !excludedFolderIds.contains(v.folderId))
          v.contentUri: v,
    };
    final visibleAudio = {
      for (final t in effectiveAudio)
        if (_privacyReady &&
            !_vaultUris.contains(t.contentUri) &&
            !excludedFolderIds.contains(t.folderId) &&
            !_excludedAudioFolderIds.contains(t.folderId))
          t.contentUri: t,
    };
    final hits = <UniversalSearchHit>[];
    if (_privacyReady) {
      hits.addAll(
        UniversalSearchEngine.search(
          query: _query,
          videos: allVideos,
          audioTracks: effectiveAudio,
          folders: lib.visibleFolders,
          playlists: lib.playlists,
          bookmarks:
              (widget.bookmarks.isNotEmpty
                      ? widget.bookmarks
                      : ref.watch(_allBookmarks).value ??
                            const <VideoBookmark>[])
                  .where((b) => visibleVideos.containsKey(b.contentUri))
                  .toList(),
          subtitleIndex: subtitleIndex,
          excludedFolderIds: excludedFolderIds,
          excludedUris: _vaultUris,
          excludedAudioFolderIds: _excludedAudioFolderIds,
        ),
      );
    }
    final colors = context.ohColors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          style: TextStyle(color: colors.textPrimary),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: l10n.universalSearchHint,
            hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
            border: InputBorder.none,
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.manage_search_rounded,
                      size: 46,
                      color: colors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.universalSearchPrompt,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : !_privacyReady
          ? const Center(child: CircularProgressIndicator())
          : hits.isEmpty
          ? Center(
              child: Text(
                l10n.universalSearchNoResults,
                style: TextStyle(color: colors.textSecondary),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: hits.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final hit = hits[index];
                return Material(
                  color: colors.surfaceCard,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.borderHairline),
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
                            style: TextStyle(
                              color: colors.textPrimary,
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
                    trailing: hit.timestampMs == null
                        ? null
                        : Text(
                            Formatters.ltrIsolate(
                              Formatters.formatDurationMs(hit.timestampMs!),
                            ),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                    subtitle: Text(
                      hit.subtitle,
                      textDirection: hit.timestampMs == null
                          ? null
                          : Bidi.detectRtlDirectionality(hit.subtitle)
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                      maxLines: hit.timestampMs == null ? 1 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () {
                      final audio = hit.audio;
                      if (audio != null) {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        if (widget.onPlayAudio != null) {
                          widget.onPlayAudio!(audio);
                        } else {
                          unawaited(
                            ref
                                .read(audioPlaybackProvider.notifier)
                                .playTrack(
                                  audio,
                                  queue: visibleAudio.isNotEmpty
                                      ? visibleAudio.values.toList()
                                      : [audio],
                                ),
                          );
                        }
                        return;
                      }
                      final timedVideo = visibleVideos[hit.contentUri];
                      if (hit.timestampMs != null &&
                          timedVideo != null &&
                          widget.onPlayAt != null) {
                        final play = widget.onPlayAt!;
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        play(timedVideo, hit.timestampMs!);
                        return;
                      }
                      final v = hit.video;
                      if (v != null) {
                        final play = widget.onPlayVideo;
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        play(v);
                        return;
                      }
                      if (hit.folder != null) {
                        final selectFolder = widget.onSelectFolder;
                        final folder = hit.folder!;
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        selectFolder?.call(folder);
                        return;
                      }
                      if (hit.playlist != null) {
                        final selectPlaylist = widget.onSelectPlaylist;
                        final playlist = hit.playlist!;
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        selectPlaylist?.call(playlist);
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
                            final play = widget.onPlayVideo;
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            play(target);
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
