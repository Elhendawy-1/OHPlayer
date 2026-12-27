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
import '../../data/search/speech_index.dart';
import '../../core/util/formatters.dart';
import 'speech_files_sheet.dart';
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
    this.onPlayVideo,
    this.audioOnly = false,
    this.onPlayAudio,
    this.onPlayAt,
    this.onSelectFolder,
    this.onSelectPlaylist,
    this.bookmarks = const [],
    this.audioTracks,
  }) : assert(audioOnly || onPlayVideo != null);

  final bool audioOnly;
  final ValueChanged<VideoItem>? onPlayVideo;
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
  SpeechScope _scope = SpeechScope.all;
  List<AudioItem> _loadedAudioTracks = const [];
  Set<String> _vaultUris = const {};
  Set<String> _excludedAudioFolderIds = const {};

  @override
  void initState() {
    super.initState();
    if (widget.audioOnly) _scope = SpeechScope.audio;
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
    final index = ref.watch(speechIndexProvider);
    final hits = <UniversalSearchHit>[
      ...searchSpeech(
        index.value ?? const [],
        _query,
        visibleVideos,
        visibleAudio,
        _scope,
      ),
    ];
    if (_scope == SpeechScope.all && _privacyReady) {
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
    void chooseFiles() {
      FocusScope.of(context).unfocus();
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => SpeechFilesSheet(
          files: [
            if (_scope != SpeechScope.audio)
              for (final v in visibleVideos.values)
                (
                  contentUri: v.contentUri,
                  title: v.title,
                  folderId: v.folderId,
                  folderName: v.folderName,
                  durationMs: v.durationMs,
                ),
            if (_scope != SpeechScope.video)
              for (final t in visibleAudio.values)
                (
                  contentUri: t.contentUri,
                  title: t.title,
                  folderId: t.folderId,
                  folderName: t.folderName,
                  durationMs: t.durationMs,
                ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        titleSpacing: 0,
        actions: [
          IconButton(
            tooltip: l10n.speechChoose,
            onPressed: _privacyReady ? chooseFiles : null,
            icon: const Icon(Icons.playlist_add_rounded),
          ),
        ],
        bottom: widget.audioOnly
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final (filter, label) in [
                        (
                          SpeechScope.all,
                          Directionality.of(context) == TextDirection.rtl
                              ? 'الكل'
                              : 'All',
                        ),
                        (SpeechScope.video, l10n.widgetVideoBadge),
                        (SpeechScope.audio, l10n.audioSectionTitle),
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            selected: _scope == filter,
                            label: Text(label),
                            onSelected: (_) => setState(() => _scope = filter),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          style: TextStyle(color: colors.textPrimary),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: _scope == SpeechScope.all
                ? l10n.universalSearchHint
                : l10n.speechSearch,
            hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
            border: InputBorder.none,
            suffixIcon: _query.isNotEmpty
                ? IconButton(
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
                      _scope == SpeechScope.all
                          ? l10n.universalSearchPrompt
                          : l10n.speechSearchHelp,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _privacyReady ? chooseFiles : null,
                      icon: const Icon(Icons.transcribe),
                      label: Text(l10n.speechChoose),
                    ),
                  ],
                ),
              ),
            )
          : index.hasError && hits.isEmpty
          ? Center(
              child: TextButton.icon(
                onPressed: () => ref.invalidate(speechIndexProvider),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.taskActionRetry),
              ),
            )
          : index.isLoading && hits.isEmpty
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
                        if (hit.timestampMs != null) {
                          unawaited(
                            ref
                                .read(audioPlaybackProvider.notifier)
                                .playTrack(
                                  audio,
                                  queue: [audio],
                                  searchPositionMs: hit.timestampMs,
                                ),
                          );
                        } else if (widget.onPlayAudio != null) {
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
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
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
                        widget.onPlayVideo?.call(v);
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
                            widget.onPlayVideo?.call(target);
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
