import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/audio_tag_indexer.dart';
import '../../data/media/video_models.dart';
import '../../data/playlists/audio_smart_playlists_builder.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_favorites_view.dart';
import 'audio_tabs_customize_sheet.dart';

typedef AudioBrowseTrackBuilder = Widget Function(
  BuildContext context,
  AudioItem track,
  List<AudioItem> list,
  int index,
);

String _localizeArtistLabel(String raw, AppLocalizations l10n) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed == AudioTagIndexer.unknownArtistFallback ||
      trimmed.toLowerCase() == 'unknown artist' ||
      trimmed == '<unknown>') {
    return l10n.unknownArtistLabel;
  }
  return trimmed;
}

String _localizeAlbumLabel(String raw, AppLocalizations l10n) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed == AudioTagIndexer.unknownAlbumFallback ||
      trimmed.toLowerCase() == 'unknown album' ||
      trimmed == '<unknown>') {
    return l10n.unknownAlbumLabel;
  }
  return trimmed;
}

String _localizeGenreLabel(String raw, AppLocalizations l10n) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed == AudioTagIndexer.unknownGenreFallback ||
      trimmed.toLowerCase() == 'unknown genre' ||
      trimmed == '<unknown>') {
    return l10n.unknownGenreLabel;
  }
  return trimmed;
}

AudioExtraMeta? _effectiveAudioMeta(
  String contentUri,
  AudioExtraMeta? extraMeta,
  AudioCustomizationState customization,
) {
  final overridePath =
      customization.tagOverrides[contentUri]?.customCoverPath?.trim();
  if (overridePath == null || overridePath.isEmpty) {
    return extraMeta;
  }
  if (extraMeta != null &&
      extraMeta.customCoverPath != null &&
      extraMeta.customCoverPath!.trim().isNotEmpty) {
    return extraMeta;
  }
  return (extraMeta ?? AudioExtraMeta(contentUri: contentUri))
      .copyWith(customCoverPath: overridePath, clearCustomGradientId: true);
}

/// Shared artwork loader that resolves (1) custom cover from `extendedMetadata`
/// or `audioCustomizationProvider.tagOverrides`, (2) custom gradient preset,
/// (3) cached embedded artwork from [audioArtworkCacheProvider], and (4) clean
/// fallback icon. Safe to use inside or outside a [ProviderScope].
class AudioCachedArtwork extends StatefulWidget {
  const AudioCachedArtwork({
    super.key,
    required this.track,
    this.audioMeta,
    this.size = 44,
    this.borderRadius = 11,
    this.iconSize,
    this.accentColor,
    this.playingOverlay = false,
    this.fallbackIcon,
  });

  final AudioItem track;
  final AudioExtraMeta? audioMeta;
  final double size;
  final double borderRadius;
  final double? iconSize;
  final Color? accentColor;
  final bool playingOverlay;
  final IconData? fallbackIcon;

  @override
  State<AudioCachedArtwork> createState() => _AudioCachedArtworkState();
}

class _AudioCachedArtworkState extends State<AudioCachedArtwork> {
  Uint8List? _embeddedBytes;
  String _loadedKey = '';
  int _loadToken = 0;
  ValueNotifier<bool>? _scrollNotifier;
  bool _deferredPending = false;

  int get _targetMaxDim =>
      widget.size <= 56 ? 128 : (widget.size <= 96 ? 192 : 512);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncEmbeddedArt();
  }

  @override
  void didUpdateWidget(covariant AudioCachedArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.contentUri != widget.track.contentUri ||
        oldWidget.track.albumId != widget.track.albumId ||
        oldWidget.size != widget.size ||
        oldWidget.audioMeta?.customCoverPath !=
            widget.audioMeta?.customCoverPath ||
        oldWidget.audioMeta?.customGradientId !=
            widget.audioMeta?.customGradientId) {
      _detachScrollListener();
      _syncEmbeddedArt();
    }
  }

  @override
  void dispose() {
    _detachScrollListener();
    super.dispose();
  }

  void _detachScrollListener() {
    _scrollNotifier?.removeListener(_onScrollStateChanged);
    _scrollNotifier = null;
    _deferredPending = false;
  }

  void _onScrollStateChanged() {
    if (!mounted || !_deferredPending) return;
    if (_scrollNotifier?.value == false ||
        !Scrollable.recommendDeferredLoadingForContext(context)) {
      _detachScrollListener();
      _syncEmbeddedArt(allowDeferred: false);
    }
  }

  void _syncEmbeddedArt({bool allowDeferred = true}) {
    final uri = widget.track.contentUri;
    final albumId = widget.track.albumId;
    final maxDim = _targetMaxDim;
    final key = '$uri::$albumId::$maxDim';

    if (uri.trim().isEmpty) {
      _loadedKey = key;
      _embeddedBytes = null;
      return;
    }

    ProviderContainer? container;
    try {
      container = ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return;
    }

    final custom = container.read(audioCustomizationProvider);
    final resolvedMeta = _effectiveAudioMeta(uri, widget.audioMeta, custom);
    if (resolvedMeta?.hasCustomCover == true) {
      _loadedKey = key;
      return;
    }

    final cache = container.read(audioArtworkCacheProvider);
    if (cache.contains(uri, albumId: albumId, maxDim: maxDim)) {
      _loadedKey = key;
      final cached = cache.getCached(uri, albumId: albumId, maxDim: maxDim);
      if (!identical(_embeddedBytes, cached)) {
        _embeddedBytes = cached;
      }
      return;
    }

    if (_loadedKey == key) return;

    // Defer uncached disk/platform artwork loads during high-velocity flings so
    // scrolling 2,000+ audio tracks stays locked at 120fps, then load the
    // moment scrolling slows or settles.
    if (allowDeferred &&
        Scrollable.recommendDeferredLoadingForContext(context)) {
      _embeddedBytes = null;
      final notifier = Scrollable.maybeOf(context)?.position.isScrollingNotifier;
      if (notifier != null) {
        if (!identical(_scrollNotifier, notifier)) {
          _detachScrollListener();
          _scrollNotifier = notifier;
          notifier.addListener(_onScrollStateChanged);
        }
        _deferredPending = true;
        return;
      }
    }

    _loadedKey = key;
    _embeddedBytes = null;
    final token = ++_loadToken;
    unawaited(
      cache.getArtwork(uri, albumId: albumId, maxDim: maxDim).then((bytes) {
        if (!mounted || token != _loadToken) return;
        if (bytes != null && bytes.isNotEmpty) {
          setState(() => _embeddedBytes = bytes);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor ?? Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);

    AudioExtraMeta? resolvedMeta = widget.audioMeta;
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final custom = container.read(audioCustomizationProvider);
      resolvedMeta =
          _effectiveAudioMeta(widget.track.contentUri, widget.audioMeta, custom);
    } catch (_) {}

    final hasArtwork = resolvedMeta?.hasCustomCover == true ||
        (_embeddedBytes != null && _embeddedBytes!.isNotEmpty);

    Widget artwork;
    if (!hasArtwork && widget.fallbackIcon != null) {
      final effectiveIconSize =
          widget.iconSize ?? (widget.size * 0.46).clamp(16.0, 96.0);
      artwork = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        alignment: Alignment.center,
        child: Icon(
          widget.fallbackIcon,
          color: accent,
          size: effectiveIconSize,
        ),
      );
    } else {
      artwork = AudioArtworkWidget(
        contentUri: widget.track.contentUri,
        embeddedBytes: _embeddedBytes,
        audioMeta: resolvedMeta,
        size: widget.size,
        borderRadius: widget.borderRadius,
        iconSize: widget.iconSize,
        accentColor: accent,
        resolveOverridesFromProvider: false,
      );
    }

    if (!widget.playingOverlay) return artwork;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          artwork,
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(color: accent.withValues(alpha: 0.8), width: 1.2),
            ),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.pause_rounded,
                  color: onAccent,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Artists browse tab with multi-artist splitting indicator, metadata chips,
/// quick play, and drill-down detail view.
class AudioArtistsView extends StatefulWidget {
  const AudioArtistsView({
    super.key,
    required this.groups,
    required this.splitConfig,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.onOpenTagSettings,
    this.onSelectedGroupChanged,
    this.initialSelectedGroupName,
    this.selectedGroupNotifier,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.onRefresh,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final List<AudioArtistGroup> groups;
  final AudioTagSplitConfig splitConfig;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final VoidCallback? onOpenTagSettings;
  final ValueChanged<AudioArtistGroup?>? onSelectedGroupChanged;
  final String? initialSelectedGroupName;
  final ValueNotifier<String?>? selectedGroupNotifier;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final Future<void> Function()? onRefresh;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  @override
  State<AudioArtistsView> createState() => _AudioArtistsViewState();
}

class _AudioArtistsViewState extends State<AudioArtistsView> {
  ValueNotifier<String?>? _ownedNotifier;

  ValueNotifier<String?> get _notifier =>
      widget.selectedGroupNotifier ??
      (_ownedNotifier ??= ValueNotifier<String?>(
        widget.initialSelectedGroupName,
      ));

  String? get _selectedName => _notifier.value;

  void _onSelectedChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedGroupNotifier != null &&
        widget.initialSelectedGroupName != null &&
        widget.selectedGroupNotifier!.value == null) {
      widget.selectedGroupNotifier!.value = widget.initialSelectedGroupName;
    }
    _notifier.addListener(_onSelectedChanged);
  }

  @override
  void didUpdateWidget(covariant AudioArtistsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedGroupNotifier != widget.selectedGroupNotifier) {
      (oldWidget.selectedGroupNotifier ?? _ownedNotifier)
          ?.removeListener(_onSelectedChanged);
      _notifier.addListener(_onSelectedChanged);
    }
    if (widget.initialSelectedGroupName != oldWidget.initialSelectedGroupName &&
        widget.initialSelectedGroupName != null) {
      _notifier.value = widget.initialSelectedGroupName;
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSelectedChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  AudioArtistGroup? get _selectedGroup {
    final target = _selectedName;
    if (target == null) return null;
    for (final g in widget.groups) {
      if (g.name.toLowerCase() == target.toLowerCase()) return g;
    }
    return null;
  }

  void _selectGroup(AudioArtistGroup? group) {
    _notifier.value = group?.name;
    widget.onSelectedGroupChanged?.call(group);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final selected = _selectedGroup;

    if (selected != null) {
      final subtitle = [
        l10n.audioTracksCountPlural(selected.trackCount),
        l10n.audioAlbumsCount(selected.albumCount),
        Formatters.ltrIsolate(
          Formatters.formatDurationMs(selected.totalDurationMs),
        ),
      ].join(' · ');

      return _AudioGroupDetailScaffold(
        title: _localizeArtistLabel(selected.name, l10n),
        subtitle: subtitle,
        icon: Icons.person_rounded,
        coverTrack: selected.coverTrack,
        audioMeta: widget.audioMeta,
        tracks: selected.tracks,
        playAllKey: const ValueKey('audio_artist_detail_play_all'),
        shuffleAllKey: const ValueKey('audio_artist_detail_shuffle_all'),
        onBack: () => _selectGroup(null),
        onPlayTracks: widget.onPlayTracks,
        onShuffleTracks: widget.onShuffleTracks,
        activeTrackUri: widget.activeTrackUri,
        isPlaying: widget.isPlaying,
        onToggleFavorite: widget.onToggleFavorite,
        onTrackMenu: widget.onTrackMenu,
        isSelectionMode: widget.isSelectionMode,
        selectedUris: widget.selectedUris,
        onTrackLongPress: widget.onTrackLongPress,
        onTrackSelectionToggle: widget.onTrackSelectionToggle,
        onRefresh: widget.onRefresh,
        bottomPad: widget.bottomPad,
        trackBuilder: widget.trackBuilder,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TagBrowseHeaderBar(
          countLabel: l10n.audioArtistsCount(widget.groups.length),
          splitConfig: widget.splitConfig,
          onOpenSettings: widget.onOpenTagSettings ??
              () => AudioTabsCustomizeSheet.show(context),
        ),
        Expanded(
          child: widget.groups.isEmpty
              ? _TagBrowseEmptyState(bottomPad: widget.bottomPad)
              : _maybeRefreshable(
                  onRefresh: widget.onRefresh,
                  accent: accent,
                  surface: oh.surfaceCard,
                  child: ListView.separated(
                    addAutomaticKeepAlives: false,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPad),
                    itemCount: widget.groups.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, idx) {
                      final group = widget.groups[idx];
                      final coverTrack = group.coverTrack;
                      final coverMeta = coverTrack == null
                          ? null
                          : widget.audioMeta[coverTrack.contentUri];
                      return Material(
                        key: ValueKey('audio_artist_card_${group.name}'),
                        color: oh.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: oh.borderHairline),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _selectGroup(group),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              10,
                              6,
                              10,
                            ),
                            child: Row(
                              children: [
                                if (coverTrack != null)
                                  AudioCachedArtwork(
                                    track: coverTrack,
                                    audioMeta: coverMeta,
                                    size: 46,
                                    borderRadius: 23,
                                    accentColor: accent,
                                    fallbackIcon: Icons.person_rounded,
                                  )
                                else
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.30),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: accent,
                                      size: 22,
                                    ),
                                  ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _localizeArtistLabel(group.name, l10n),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: oh.textPrimary,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _MetaPill(
                                            label: l10n.audioTracksCountSimple(
                                              group.trackCount,
                                            ),
                                          ),
                                          _MetaPill(
                                            label: l10n.audioAlbumsCount(
                                              group.albumCount,
                                            ),
                                          ),
                                          if (group.totalDurationMs > 0)
                                            _MetaPill(
                                              label: Formatters.ltrIsolate(
                                                Formatters.formatDurationMs(
                                                  group.totalDurationMs,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.playlistPlayAll,
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: group.tracks.isEmpty
                                      ? null
                                      : () =>
                                          widget.onPlayTracks(group.tracks, 0),
                                  icon: Icon(
                                    Icons.play_arrow_rounded,
                                    color: accent,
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
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

/// Albums browse tab rendered as a responsive OLED album artwork grid with
/// metadata badges and drill-down track listing (ordered by track number).
class AudioAlbumsView extends StatefulWidget {
  const AudioAlbumsView({
    super.key,
    required this.groups,
    required this.splitConfig,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.onOpenTagSettings,
    this.onSelectedGroupChanged,
    this.initialSelectedGroupName,
    this.selectedGroupNotifier,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.onRefresh,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final List<AudioAlbumGroup> groups;
  final AudioTagSplitConfig splitConfig;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final VoidCallback? onOpenTagSettings;
  final ValueChanged<AudioAlbumGroup?>? onSelectedGroupChanged;
  final String? initialSelectedGroupName;
  final ValueNotifier<String?>? selectedGroupNotifier;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final Future<void> Function()? onRefresh;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  @override
  State<AudioAlbumsView> createState() => _AudioAlbumsViewState();
}

class _AudioAlbumsViewState extends State<AudioAlbumsView> {
  ValueNotifier<String?>? _ownedNotifier;

  ValueNotifier<String?> get _notifier =>
      widget.selectedGroupNotifier ??
      (_ownedNotifier ??= ValueNotifier<String?>(
        widget.initialSelectedGroupName,
      ));

  String? get _selectedName => _notifier.value;

  void _onSelectedChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedGroupNotifier != null &&
        widget.initialSelectedGroupName != null &&
        widget.selectedGroupNotifier!.value == null) {
      widget.selectedGroupNotifier!.value = widget.initialSelectedGroupName;
    }
    _notifier.addListener(_onSelectedChanged);
  }

  @override
  void didUpdateWidget(covariant AudioAlbumsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedGroupNotifier != widget.selectedGroupNotifier) {
      (oldWidget.selectedGroupNotifier ?? _ownedNotifier)
          ?.removeListener(_onSelectedChanged);
      _notifier.addListener(_onSelectedChanged);
    }
    if (widget.initialSelectedGroupName != oldWidget.initialSelectedGroupName &&
        widget.initialSelectedGroupName != null) {
      _notifier.value = widget.initialSelectedGroupName;
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSelectedChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  AudioAlbumGroup? get _selectedGroup {
    final target = _selectedName;
    if (target == null) return null;
    for (final g in widget.groups) {
      if (g.name.toLowerCase() == target.toLowerCase()) return g;
    }
    return null;
  }

  void _selectGroup(AudioAlbumGroup? group) {
    _notifier.value = group?.name;
    widget.onSelectedGroupChanged?.call(group);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final selected = _selectedGroup;

    if (selected != null) {
      final subtitle = [
        _localizeArtistLabel(selected.artist, l10n),
        if (selected.year > 0) Formatters.ltrIsolate('${selected.year}'),
        l10n.audioTracksCountPlural(selected.trackCount),
        Formatters.ltrIsolate(
          Formatters.formatDurationMs(selected.totalDurationMs),
        ),
      ].join(' · ');

      return _AudioGroupDetailScaffold(
        title: _localizeAlbumLabel(selected.name, l10n),
        subtitle: subtitle,
        icon: Icons.album_rounded,
        coverTrack: selected.coverTrack,
        audioMeta: widget.audioMeta,
        tracks: selected.tracks,
        showTrackNumber: true,
        playAllKey: const ValueKey('audio_album_detail_play_all'),
        shuffleAllKey: const ValueKey('audio_album_detail_shuffle_all'),
        onBack: () => _selectGroup(null),
        onPlayTracks: widget.onPlayTracks,
        onShuffleTracks: widget.onShuffleTracks,
        activeTrackUri: widget.activeTrackUri,
        isPlaying: widget.isPlaying,
        onToggleFavorite: widget.onToggleFavorite,
        onTrackMenu: widget.onTrackMenu,
        isSelectionMode: widget.isSelectionMode,
        selectedUris: widget.selectedUris,
        onTrackLongPress: widget.onTrackLongPress,
        onTrackSelectionToggle: widget.onTrackSelectionToggle,
        onRefresh: widget.onRefresh,
        bottomPad: widget.bottomPad,
        trackBuilder: widget.trackBuilder,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TagBrowseHeaderBar(
          countLabel: l10n.audioAlbumsCount(widget.groups.length),
          splitConfig: widget.splitConfig,
          onOpenSettings: widget.onOpenTagSettings ??
              () => AudioTabsCustomizeSheet.show(context),
        ),
        Expanded(
          child: widget.groups.isEmpty
              ? _TagBrowseEmptyState(bottomPad: widget.bottomPad)
              : LayoutBuilder(
                  builder: (ctx, constraints) {
                    final crossAxisCount = constraints.maxWidth >= 720
                        ? 4
                        : (constraints.maxWidth >= 520 ? 3 : 2);
                    return _maybeRefreshable(
                      onRefresh: widget.onRefresh,
                      accent: accent,
                      surface: oh.surfaceCard,
                      child: GridView.builder(
                        addAutomaticKeepAlives: false,
                        scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                        padding:
                            EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPad),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                        itemCount: widget.groups.length,
                        itemBuilder: (ctx, idx) {
                          final group = widget.groups[idx];
                          final coverTrack = group.coverTrack;
                          final coverMeta = coverTrack == null
                              ? null
                              : widget.audioMeta[coverTrack.contentUri];
                          return Material(
                            key: ValueKey('audio_album_card_${group.name}'),
                            color: oh.surfaceCard,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: oh.borderHairline),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _selectGroup(group),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (coverTrack != null)
                                          LayoutBuilder(
                                            builder: (_, box) =>
                                                AudioCachedArtwork(
                                              track: coverTrack,
                                              audioMeta: coverMeta,
                                              size: box.maxWidth,
                                              borderRadius: 0,
                                              iconSize: 36,
                                              accentColor: accent,
                                              fallbackIcon: Icons.album_rounded,
                                            ),
                                          )
                                        else
                                          Container(
                                            color: oh.surfaceElevated,
                                            alignment: Alignment.center,
                                            child: Icon(
                                              Icons.album_rounded,
                                              color: accent,
                                              size: 36,
                                            ),
                                          ),
                                        if (group.year > 0)
                                          PositionedDirectional(
                                            top: 8,
                                            start: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.68),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                Formatters.ltrIsolate(
                                                  '${group.year}',
                                                ),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        PositionedDirectional(
                                          bottom: 4,
                                          end: 4,
                                          child: Tooltip(
                                            message: l10n.playlistPlayAll,
                                            child: Semantics(
                                              button: true,
                                              label: l10n.playlistPlayAll,
                                              child: InkWell(
                                                customBorder:
                                                    const CircleBorder(),
                                                onTap: group.tracks.isEmpty
                                                    ? null
                                                    : () => widget.onPlayTracks(
                                                          group.tracks,
                                                          0,
                                                        ),
                                                child: SizedBox(
                                                  width: 44,
                                                  height: 44,
                                                  child: Center(
                                                    child: Container(
                                                      width: 36,
                                                      height: 36,
                                                      decoration: BoxDecoration(
                                                        color: accent,
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                              alpha: 0.3,
                                                            ),
                                                            blurRadius: 6,
                                                          ),
                                                        ],
                                                      ),
                                                      child: Icon(
                                                        Icons
                                                            .play_arrow_rounded,
                                                        color: onAccent,
                                                        size: 20,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      9,
                                      10,
                                      10,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _localizeAlbumLabel(group.name, l10n),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: oh.textPrimary,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _localizeArtistLabel(
                                            group.artist,
                                            l10n,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: oh.textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${l10n.audioTracksCountSimple(group.trackCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(group.totalDurationMs))}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: oh.textMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Genres browse tab with semantic OLED genre badges, metadata chips, and
/// drill-down detail view.
class AudioGenresView extends StatefulWidget {
  const AudioGenresView({
    super.key,
    required this.groups,
    required this.splitConfig,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.onOpenTagSettings,
    this.onSelectedGroupChanged,
    this.initialSelectedGroupName,
    this.selectedGroupNotifier,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.onRefresh,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final List<AudioGenreGroup> groups;
  final AudioTagSplitConfig splitConfig;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final VoidCallback? onOpenTagSettings;
  final ValueChanged<AudioGenreGroup?>? onSelectedGroupChanged;
  final String? initialSelectedGroupName;
  final ValueNotifier<String?>? selectedGroupNotifier;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final Future<void> Function()? onRefresh;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  @override
  State<AudioGenresView> createState() => _AudioGenresViewState();
}

class _AudioGenresViewState extends State<AudioGenresView> {
  static const List<Color> _genreAccents = [
    OHPalette.galaxyBlue,
    OHPalette.emeraldMint,
    OHPalette.warmGold,
    OHPalette.electricCyan,
    OHPalette.sunsetOrange,
    OHPalette.cinemaRed,
    OHPalette.neonRose,
  ];

  ValueNotifier<String?>? _ownedNotifier;

  ValueNotifier<String?> get _notifier =>
      widget.selectedGroupNotifier ??
      (_ownedNotifier ??= ValueNotifier<String?>(
        widget.initialSelectedGroupName,
      ));

  String? get _selectedName => _notifier.value;

  void _onSelectedChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedGroupNotifier != null &&
        widget.initialSelectedGroupName != null &&
        widget.selectedGroupNotifier!.value == null) {
      widget.selectedGroupNotifier!.value = widget.initialSelectedGroupName;
    }
    _notifier.addListener(_onSelectedChanged);
  }

  @override
  void didUpdateWidget(covariant AudioGenresView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedGroupNotifier != widget.selectedGroupNotifier) {
      (oldWidget.selectedGroupNotifier ?? _ownedNotifier)
          ?.removeListener(_onSelectedChanged);
      _notifier.addListener(_onSelectedChanged);
    }
    if (widget.initialSelectedGroupName != oldWidget.initialSelectedGroupName &&
        widget.initialSelectedGroupName != null) {
      _notifier.value = widget.initialSelectedGroupName;
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSelectedChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  AudioGenreGroup? get _selectedGroup {
    final target = _selectedName;
    if (target == null) return null;
    for (final g in widget.groups) {
      if (g.name.toLowerCase() == target.toLowerCase()) return g;
    }
    return null;
  }

  void _selectGroup(AudioGenreGroup? group) {
    _notifier.value = group?.name;
    widget.onSelectedGroupChanged?.call(group);
  }

  Color _colorForGenre(String name) =>
      _genreAccents[name.toLowerCase().hashCode.abs() % _genreAccents.length];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final selected = _selectedGroup;

    if (selected != null) {
      final subtitle = [
        l10n.audioTracksCountPlural(selected.trackCount),
        l10n.audioAlbumsCount(selected.albumCount),
        Formatters.ltrIsolate(
          Formatters.formatDurationMs(selected.totalDurationMs),
        ),
      ].join(' · ');

      return _AudioGroupDetailScaffold(
        title: _localizeGenreLabel(selected.name, l10n),
        subtitle: subtitle,
        icon: Icons.category_rounded,
        coverTrack: selected.coverTrack,
        audioMeta: widget.audioMeta,
        tracks: selected.tracks,
        playAllKey: const ValueKey('audio_genre_detail_play_all'),
        shuffleAllKey: const ValueKey('audio_genre_detail_shuffle_all'),
        onBack: () => _selectGroup(null),
        onPlayTracks: widget.onPlayTracks,
        onShuffleTracks: widget.onShuffleTracks,
        activeTrackUri: widget.activeTrackUri,
        isPlaying: widget.isPlaying,
        onToggleFavorite: widget.onToggleFavorite,
        onTrackMenu: widget.onTrackMenu,
        isSelectionMode: widget.isSelectionMode,
        selectedUris: widget.selectedUris,
        onTrackLongPress: widget.onTrackLongPress,
        onTrackSelectionToggle: widget.onTrackSelectionToggle,
        onRefresh: widget.onRefresh,
        bottomPad: widget.bottomPad,
        trackBuilder: widget.trackBuilder,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TagBrowseHeaderBar(
          countLabel: l10n.audioGenresCount(widget.groups.length),
          splitConfig: widget.splitConfig,
          onOpenSettings: widget.onOpenTagSettings ??
              () => AudioTabsCustomizeSheet.show(context),
        ),
        Expanded(
          child: widget.groups.isEmpty
              ? _TagBrowseEmptyState(bottomPad: widget.bottomPad)
              : _maybeRefreshable(
                  onRefresh: widget.onRefresh,
                  accent: accent,
                  surface: oh.surfaceCard,
                  child: ListView.separated(
                    addAutomaticKeepAlives: false,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPad),
                    itemCount: widget.groups.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, idx) {
                      final group = widget.groups[idx];
                      final badgeColor = _colorForGenre(group.name);
                      return Material(
                        key: ValueKey('audio_genre_card_${group.name}'),
                        color: oh.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: oh.borderHairline),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _selectGroup(group),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              10,
                              6,
                              10,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: badgeColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.category_rounded,
                                    color: badgeColor,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _localizeGenreLabel(group.name, l10n),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: oh.textPrimary,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _MetaPill(
                                            label: l10n.audioTracksCountSimple(
                                              group.trackCount,
                                            ),
                                          ),
                                          _MetaPill(
                                            label: l10n.audioAlbumsCount(
                                              group.albumCount,
                                            ),
                                          ),
                                          if (group.totalDurationMs > 0)
                                            _MetaPill(
                                              label: Formatters.ltrIsolate(
                                                Formatters.formatDurationMs(
                                                  group.totalDurationMs,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.playlistPlayAll,
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: group.tracks.isEmpty
                                      ? null
                                      : () =>
                                          widget.onPlayTracks(group.tracks, 0),
                                  icon: Icon(
                                    Icons.play_arrow_rounded,
                                    color: badgeColor,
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
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

/// Auto Smart Playlists section showing the 4 dynamic audio smart playlists
/// (Most Played, Recently Played, Recently Added, Never Played) as OLED
/// gradient/accent cards + drill-down detail view with Play All, Shuffle All,
/// Add to Queue, Save as Regular Playlist, and Pin Shortcut actions.
class AudioSmartPlaylistsSection extends StatefulWidget {
  const AudioSmartPlaylistsSection({
    super.key,
    required this.playlists,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.onAddAllToQueue,
    this.onSaveAsPlaylist,
    this.onPinShortcut,
    this.onSelectPlaylist,
    this.onSelectedPlaylistChanged,
    this.initialSelectedKind,
    this.selectedKindNotifier,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.shrinkWrapCards = false,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final List<AudioSmartPlaylist> playlists;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final ValueChanged<List<AudioItem>>? onAddAllToQueue;
  final Future<void> Function(AudioSmartPlaylist playlist)? onSaveAsPlaylist;
  final Future<void> Function(AudioSmartPlaylist playlist)? onPinShortcut;

  /// Optional external drill-down hook (e.g., when embedded inside a scrollable
  /// Playlists tab that replaces the whole screen body on selection). If null,
  /// [AudioSmartPlaylistsSection] handles drill-down inline.
  final ValueChanged<AudioSmartPlaylist>? onSelectPlaylist;
  final ValueChanged<AudioSmartPlaylist?>? onSelectedPlaylistChanged;
  final AudioSmartPlaylistKind? initialSelectedKind;
  final ValueNotifier<AudioSmartPlaylistKind?>? selectedKindNotifier;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final bool shrinkWrapCards;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  static String titleForKind(
    AudioSmartPlaylistKind kind,
    AppLocalizations l10n,
  ) {
    return switch (kind) {
      AudioSmartPlaylistKind.mostPlayed => l10n.audioSmartMostPlayed,
      AudioSmartPlaylistKind.recentlyPlayed => l10n.audioSmartRecentlyPlayed,
      AudioSmartPlaylistKind.recentlyAdded => l10n.audioSmartRecentlyAdded,
      AudioSmartPlaylistKind.neverPlayed => l10n.audioSmartNeverPlayed,
    };
  }

  static IconData iconForKind(AudioSmartPlaylistKind kind) {
    return switch (kind) {
      AudioSmartPlaylistKind.mostPlayed => Icons.local_fire_department_rounded,
      AudioSmartPlaylistKind.recentlyPlayed => Icons.history_rounded,
      AudioSmartPlaylistKind.recentlyAdded => Icons.new_releases_rounded,
      AudioSmartPlaylistKind.neverPlayed => Icons.explore_rounded,
    };
  }

  static Color accentForKind(AudioSmartPlaylistKind kind) {
    return switch (kind) {
      AudioSmartPlaylistKind.mostPlayed => OHPalette.warmGold,
      AudioSmartPlaylistKind.recentlyPlayed => OHPalette.galaxyBlue,
      AudioSmartPlaylistKind.recentlyAdded => OHPalette.emeraldMint,
      AudioSmartPlaylistKind.neverPlayed => OHPalette.electricCyan,
    };
  }

  @override
  State<AudioSmartPlaylistsSection> createState() =>
      _AudioSmartPlaylistsSectionState();
}

class _AudioSmartPlaylistsSectionState
    extends State<AudioSmartPlaylistsSection> {
  ValueNotifier<AudioSmartPlaylistKind?>? _ownedNotifier;

  ValueNotifier<AudioSmartPlaylistKind?> get _notifier =>
      widget.selectedKindNotifier ??
      (_ownedNotifier ??= ValueNotifier<AudioSmartPlaylistKind?>(
        widget.initialSelectedKind,
      ));

  AudioSmartPlaylistKind? get _selectedKind => _notifier.value;

  void _onSelectedChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedKindNotifier != null &&
        widget.initialSelectedKind != null &&
        widget.selectedKindNotifier!.value == null) {
      widget.selectedKindNotifier!.value = widget.initialSelectedKind;
    }
    _notifier.addListener(_onSelectedChanged);
  }

  @override
  void didUpdateWidget(covariant AudioSmartPlaylistsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedKindNotifier != widget.selectedKindNotifier) {
      (oldWidget.selectedKindNotifier ?? _ownedNotifier)
          ?.removeListener(_onSelectedChanged);
      _notifier.addListener(_onSelectedChanged);
    }
    if (widget.initialSelectedKind != oldWidget.initialSelectedKind &&
        widget.initialSelectedKind != null) {
      _notifier.value = widget.initialSelectedKind;
    }
  }

  @override
  void dispose() {
    _notifier.removeListener(_onSelectedChanged);
    _ownedNotifier?.dispose();
    super.dispose();
  }

  AudioSmartPlaylist? get _selectedPlaylist {
    final kind = _selectedKind;
    if (kind == null) return null;
    return AudioSmartPlaylistsBuilder.findByKind(widget.playlists, kind);
  }

  void _openPlaylist(AudioSmartPlaylist playlist) {
    if (widget.onSelectPlaylist != null) {
      widget.onSelectPlaylist!(playlist);
      return;
    }
    _notifier.value = playlist.kind;
    widget.onSelectedPlaylistChanged?.call(playlist);
  }

  void _closePlaylist() {
    _notifier.value = null;
    widget.onSelectedPlaylistChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final selected = _selectedPlaylist;

    if (selected != null && !widget.shrinkWrapCards) {
      return AudioSmartPlaylistDetailView(
        playlist: selected,
        onBack: _closePlaylist,
        onPlayTracks: widget.onPlayTracks,
        onShuffleTracks: widget.onShuffleTracks,
        onAddAllToQueue: widget.onAddAllToQueue,
        onSaveAsPlaylist: widget.onSaveAsPlaylist,
        onPinShortcut: widget.onPinShortcut,
        activeTrackUri: widget.activeTrackUri,
        isPlaying: widget.isPlaying,
        audioMeta: widget.audioMeta,
        onToggleFavorite: widget.onToggleFavorite,
        onTrackMenu: widget.onTrackMenu,
        isSelectionMode: widget.isSelectionMode,
        selectedUris: widget.selectedUris,
        onTrackLongPress: widget.onTrackLongPress,
        onTrackSelectionToggle: widget.onTrackSelectionToggle,
        bottomPad: widget.bottomPad,
        trackBuilder: widget.trackBuilder,
      );
    }

    final cards = LayoutBuilder(
      builder: (ctx, constraints) {
        final crossAxisCount = constraints.maxWidth >= 680 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: widget.shrinkWrapCards
              ? const NeverScrollableScrollPhysics()
              : const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            widget.shrinkWrapCards ? 12 : widget.bottomPad,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.48,
          ),
          itemCount: widget.playlists.length,
          itemBuilder: (ctx, idx) {
            final pl = widget.playlists[idx];
            final cardAccent = AudioSmartPlaylistsSection.accentForKind(
              pl.kind,
            );
            final title = AudioSmartPlaylistsSection.titleForKind(
              pl.kind,
              l10n,
            );
            final icon = AudioSmartPlaylistsSection.iconForKind(pl.kind);

            return Material(
              key: ValueKey('audio_smart_playlist_card_${pl.kind.key}'),
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: cardAccent.withValues(alpha: isLight ? 0.32 : 0.36),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      cardAccent.withValues(alpha: isLight ? 0.14 : 0.20),
                      oh.surfaceCard,
                    ],
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openPlaylist(pl),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: cardAccent.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: cardAccent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Icon(icon, color: cardAccent, size: 19),
                            ),
                            Tooltip(
                              message: l10n.playlistPlayAll,
                              child: Semantics(
                                button: true,
                                label: l10n.playlistPlayAll,
                                child: InkWell(
                                  key: ValueKey(
                                    'audio_smart_play_${pl.kind.key}',
                                  ),
                                  customBorder: const CircleBorder(),
                                  onTap: pl.isEmpty
                                      ? null
                                      : () => widget.onPlayTracks(pl.tracks, 0),
                                  child: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Center(
                                      child: Icon(
                                        Icons.play_circle_fill_rounded,
                                        color: pl.isEmpty
                                            ? oh.textMuted
                                            : cardAccent,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: oh.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pl.isEmpty
                                  ? l10n.audioTracksCountSimple(0)
                                  : '${l10n.audioTracksCountSimple(pl.trackCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(pl.totalDurationMs))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: oh.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    return Column(
      mainAxisSize:
          widget.shrinkWrapCards ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
          child: Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.audioAutoPlaylistsSection,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: oh.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.shrinkWrapCards) cards else Expanded(child: cards),
      ],
    );
  }
}

/// Reusable drill-down detail view for a single [AudioSmartPlaylist].
class AudioSmartPlaylistDetailView extends StatelessWidget {
  const AudioSmartPlaylistDetailView({
    super.key,
    required this.playlist,
    required this.onBack,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.onAddAllToQueue,
    this.onSaveAsPlaylist,
    this.onPinShortcut,
    this.activeTrackUri,
    this.isPlaying = false,
    this.audioMeta = const {},
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.bottomPad = 116.0,
    this.trackBuilder,
  });

  final AudioSmartPlaylist playlist;
  final VoidCallback onBack;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final ValueChanged<List<AudioItem>>? onAddAllToQueue;
  final Future<void> Function(AudioSmartPlaylist playlist)? onSaveAsPlaylist;
  final Future<void> Function(AudioSmartPlaylist playlist)? onPinShortcut;
  final String? activeTrackUri;
  final bool isPlaying;
  final Map<String, AudioExtraMeta> audioMeta;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final kindAccent = AudioSmartPlaylistsSection.accentForKind(playlist.kind);
    final title = AudioSmartPlaylistsSection.titleForKind(playlist.kind, l10n);
    final icon = AudioSmartPlaylistsSection.iconForKind(playlist.kind);

    final subtitle = playlist.isEmpty
        ? l10n.audioTracksCountPlural(0)
        : '${l10n.audioTracksCountPlural(playlist.trackCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(playlist.totalDurationMs))}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 20, 10),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('audio_smart_detail_back_btn'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onBack,
                icon: Icon(Icons.arrow_back_rounded, color: oh.textPrimary),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: kindAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: kindAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(icon, color: kindAccent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 16,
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
            ],
          ),
        ),
        AudioQuickPlayBar(
          playAllKey: const ValueKey('audio_smart_detail_play_all'),
          shuffleAllKey: const ValueKey('audio_smart_detail_shuffle_all'),
          enabled: playlist.isNotEmpty,
          onPlayAll: () => onPlayTracks(playlist.tracks, 0),
          onShuffleAll: () => onShuffleTracks(playlist.tracks),
        ),
        if (onAddAllToQueue != null ||
            onSaveAsPlaylist != null ||
            onPinShortcut != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onAddAllToQueue != null)
                  _DetailActionPill(
                    key: const ValueKey('audio_smart_add_queue_btn'),
                    icon: Icons.queue_music_rounded,
                    label: l10n.audioAddToQueue,
                    enabled: playlist.isNotEmpty,
                    onTap: () => onAddAllToQueue!(playlist.tracks),
                  ),
                if (onSaveAsPlaylist != null)
                  _DetailActionPill(
                    key: const ValueKey('audio_smart_save_playlist_btn'),
                    icon: Icons.playlist_add_rounded,
                    label: l10n.audioSmartSaveAsPlaylist,
                    enabled: playlist.isNotEmpty,
                    onTap: () => onSaveAsPlaylist!(playlist),
                  ),
                if (onPinShortcut != null)
                  _DetailActionPill(
                    key: const ValueKey('audio_smart_pin_shortcut_btn'),
                    icon: Icons.push_pin_outlined,
                    label: l10n.mediaActionPinShortcut,
                    enabled: true,
                    onTap: () => onPinShortcut!(playlist),
                  ),
              ],
            ),
          ),
        Expanded(
          child: playlist.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPad),
                    child: Container(
                      key: const ValueKey('audio_smart_empty_state'),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: oh.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: oh.borderHairline),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: kindAccent, size: 32),
                          const SizedBox(height: 10),
                          Text(
                            l10n.audioSmartEmptyState,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  addAutomaticKeepAlives: false,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                  padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                  itemCount: playlist.tracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final track = playlist.tracks[idx];
                    if (trackBuilder != null) {
                      return trackBuilder!(ctx, track, playlist.tracks, idx);
                    }
                    return _AudioBrowseTrackRow(
                      track: track,
                      tracks: playlist.tracks,
                      index: idx,
                      isCurrent: activeTrackUri == track.contentUri,
                      isPlaying: isPlaying,
                      isFavorite:
                          audioMeta[track.contentUri]?.isFavorite == true,
                      audioMeta: audioMeta[track.contentUri],
                      isSelectionMode: isSelectionMode,
                      isSelected: selectedUris.contains(track.contentUri),
                      onPlay: () => onPlayTracks(playlist.tracks, idx),
                      onToggleFavorite: onToggleFavorite == null
                          ? null
                          : () => onToggleFavorite!(track),
                      onMenu: onTrackMenu == null
                          ? null
                          : () => onTrackMenu!(track, playlist.tracks, idx),
                      onLongPress: onTrackLongPress == null
                          ? null
                          : () => onTrackLongPress!(track),
                      onSelectionToggle: onTrackSelectionToggle == null
                          ? null
                          : () => onTrackSelectionToggle!(track),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _TagBrowseHeaderBar extends StatelessWidget {
  const _TagBrowseHeaderBar({
    required this.countLabel,
    required this.splitConfig,
    required this.onOpenSettings,
  });

  final String countLabel;
  final AudioTagSplitConfig splitConfig;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final activeParsing =
        splitConfig.splitMultiArtists || splitConfig.ignoreLeadingArticles;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        children: [
          Flexible(
            child: Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: oh.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Tooltip(
                message: l10n.audioCustomizeTabsTitle,
                child: Semantics(
                  button: true,
                  label: l10n.audioCustomizeTabsTitle,
                  child: Material(
                    key: const ValueKey('audio_tag_quick_settings_chip'),
                    color: activeParsing
                        ? accent.withValues(alpha: 0.14)
                        : oh.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(OHRadii.pill),
                      side: BorderSide(
                        color: activeParsing
                            ? accent.withValues(alpha: 0.45)
                            : oh.borderHairline,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(OHRadii.pill),
                      onTap: onOpenSettings,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 14,
                              color: activeParsing ? accent : oh.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                splitConfig.splitMultiArtists
                                    ? l10n.audioSplitArtistsTitle
                                    : l10n.audioIgnoreArticlesTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color:
                                      activeParsing ? accent : oh.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _TagBrowseEmptyState extends StatelessWidget {
  const _TagBrowseEmptyState({required this.bottomPad});

  final double bottomPad;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.library_music_outlined, color: oh.textMuted, size: 40),
            const SizedBox(height: 10),
            Text(
              l10n.audioTagBrowseEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: oh.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioGroupDetailScaffold extends StatelessWidget {
  const _AudioGroupDetailScaffold({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.coverTrack,
    required this.audioMeta,
    required this.tracks,
    required this.playAllKey,
    required this.shuffleAllKey,
    required this.onBack,
    required this.onPlayTracks,
    required this.onShuffleTracks,
    this.showTrackNumber = false,
    this.activeTrackUri,
    this.isPlaying = false,
    this.onToggleFavorite,
    this.onTrackMenu,
    this.isSelectionMode = false,
    this.selectedUris = const {},
    this.onTrackLongPress,
    this.onTrackSelectionToggle,
    this.onRefresh,
    required this.bottomPad,
    this.trackBuilder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final AudioItem? coverTrack;
  final Map<String, AudioExtraMeta> audioMeta;
  final List<AudioItem> tracks;
  final Key playAllKey;
  final Key shuffleAllKey;
  final VoidCallback onBack;
  final void Function(List<AudioItem> tracks, int startIndex) onPlayTracks;
  final ValueChanged<List<AudioItem>> onShuffleTracks;
  final bool showTrackNumber;
  final String? activeTrackUri;
  final bool isPlaying;
  final ValueChanged<AudioItem>? onToggleFavorite;
  final void Function(AudioItem track, List<AudioItem> list, int index)?
      onTrackMenu;
  final bool isSelectionMode;
  final Set<String> selectedUris;
  final ValueChanged<AudioItem>? onTrackLongPress;
  final ValueChanged<AudioItem>? onTrackSelectionToggle;
  final Future<void> Function()? onRefresh;
  final double bottomPad;
  final AudioBrowseTrackBuilder? trackBuilder;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final coverMeta =
        coverTrack == null ? null : audioMeta[coverTrack!.contentUri];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 20, 10),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('audio_tag_detail_back_btn'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onBack,
                icon: Icon(Icons.arrow_back_rounded, color: oh.textPrimary),
              ),
              if (coverTrack != null)
                AudioCachedArtwork(
                  track: coverTrack!,
                  audioMeta: coverMeta,
                  size: 42,
                  borderRadius: 11,
                  accentColor: accent,
                  fallbackIcon: icon,
                )
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 16,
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
            ],
          ),
        ),
        if (tracks.isNotEmpty)
          AudioQuickPlayBar(
            playAllKey: playAllKey,
            shuffleAllKey: shuffleAllKey,
            enabled: true,
            onPlayAll: () => onPlayTracks(tracks, 0),
            onShuffleAll: () => onShuffleTracks(tracks),
          ),
        Expanded(
          child: tracks.isEmpty
              ? _TagBrowseEmptyState(bottomPad: bottomPad)
              : _maybeRefreshable(
                  onRefresh: onRefresh,
                  accent: accent,
                  surface: oh.surfaceCard,
                  child: ListView.separated(
                    addAutomaticKeepAlives: false,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, idx) {
                      final track = tracks[idx];
                      if (trackBuilder != null) {
                        return trackBuilder!(ctx, track, tracks, idx);
                      }
                      return _AudioBrowseTrackRow(
                        track: track,
                        tracks: tracks,
                        index: idx,
                        showTrackNumber: showTrackNumber,
                        isCurrent: activeTrackUri == track.contentUri,
                        isPlaying: isPlaying,
                        isFavorite:
                            audioMeta[track.contentUri]?.isFavorite == true,
                        audioMeta: audioMeta[track.contentUri],
                        isSelectionMode: isSelectionMode,
                        isSelected: selectedUris.contains(track.contentUri),
                        onPlay: () => onPlayTracks(tracks, idx),
                        onToggleFavorite: onToggleFavorite == null
                            ? null
                            : () => onToggleFavorite!(track),
                        onMenu: onTrackMenu == null
                            ? null
                            : () => onTrackMenu!(track, tracks, idx),
                        onLongPress: onTrackLongPress == null
                            ? null
                            : () => onTrackLongPress!(track),
                        onSelectionToggle: onTrackSelectionToggle == null
                            ? null
                            : () => onTrackSelectionToggle!(track),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _AudioBrowseTrackRow extends StatelessWidget {
  const _AudioBrowseTrackRow({
    required this.track,
    required this.tracks,
    required this.index,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFavorite,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onPlay,
    this.showTrackNumber = false,
    this.audioMeta,
    this.onToggleFavorite,
    this.onMenu,
    this.onLongPress,
    this.onSelectionToggle,
  });

  final AudioItem track;
  final List<AudioItem> tracks;
  final int index;
  final bool showTrackNumber;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFavorite;
  final AudioExtraMeta? audioMeta;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onPlay;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onMenu;
  final VoidCallback? onLongPress;
  final VoidCallback? onSelectionToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;

    final artistLabel = _localizeArtistLabel(track.artist, l10n);

    final metaLine = [
      artistLabel,
      if (track.formatBadge.isNotEmpty)
        Formatters.ltrIsolate(track.formatBadge),
      Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs)),
    ].join(' · ');

    return Material(
      color: isSelected
          ? accent.withValues(alpha: 0.20)
          : (isCurrent ? accent.withValues(alpha: 0.14) : oh.surfaceCard),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected || isCurrent
              ? accent.withValues(alpha: 0.65)
              : oh.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (isSelectionMode) {
            onSelectionToggle?.call();
            return;
          }
          onPlay();
        },
        onLongPress: onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onLongPress!();
              },
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          child: Row(
            children: [
              if (isSelectionMode)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? accent : oh.textMuted,
                    size: 22,
                  ),
                ),
              if (showTrackNumber && track.trackNumber > 0) ...[
                SizedBox(
                  width: 24,
                  child: Text(
                    Formatters.ltrIsolate('${track.trackNumber}'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isCurrent ? accent : oh.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              AudioCachedArtwork(
                track: track,
                audioMeta: audioMeta,
                size: 42,
                borderRadius: 10,
                accentColor: accent,
                playingOverlay: isCurrent && isPlaying,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent ? accent : oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isSelectionMode && onToggleFavorite != null)
                IconButton(
                  tooltip: isFavorite
                      ? l10n.audioFavoriteRemove
                      : l10n.audioFavoriteAdd,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite ? accent : oh.textSecondary,
                    size: 19,
                  ),
                ),
              if (!isSelectionMode && onMenu != null)
                IconButton(
                  tooltip: l10n.actionMore,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onMenu,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: oh.textSecondary,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: oh.surfaceElevated,
        borderRadius: BorderRadius.circular(OHRadii.pill),
        border: Border.all(color: oh.borderHairline),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: oh.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _DetailActionPill extends StatelessWidget {
  const _DetailActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        side: BorderSide(
          color: enabled ? accent.withValues(alpha: 0.35) : oh.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(OHRadii.pill),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: enabled ? accent : oh.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: enabled ? oh.textPrimary : oh.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _maybeRefreshable({
  required Future<void> Function()? onRefresh,
  required Color accent,
  required Color surface,
  required Widget child,
}) {
  if (onRefresh == null) return child;
  return RefreshIndicator(
    color: accent,
    backgroundColor: surface,
    onRefresh: onRefresh,
    child: child,
  );
}
