import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../player/player_controller.dart';
import '../settings/skip_silence_settings_sheet.dart';
import '../transcription/transcription_sheet.dart';
import 'audio_bookmarks_sheet.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_favorite_categories_sheet.dart';
import 'audio_playback_notifier.dart';
import 'audio_queue_sheet.dart';

/// Minimal studio-grade full-screen audio player sheet opened by tapping the
/// Audio Mini Bar.
class FullAudioPlayerSheet extends ConsumerStatefulWidget {
  const FullAudioPlayerSheet({
    super.key,
    this.engineFactory,
    this.onOpenSleepTimer,
  });

  final PlayerEngineFactory? engineFactory;
  final VoidCallback? onOpenSleepTimer;

  static Future<void> show(
    BuildContext context, {
    PlayerEngineFactory? engineFactory,
    VoidCallback? onOpenSleepTimer,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FullAudioPlayerSheet(
        engineFactory: engineFactory,
        onOpenSleepTimer: onOpenSleepTimer,
      ),
    );
  }

  @override
  ConsumerState<FullAudioPlayerSheet> createState() =>
      _FullAudioPlayerSheetState();
}

class _FullAudioPlayerSheetState extends ConsumerState<FullAudioPlayerSheet> {
  bool _isScrubbing = false;
  double _scrubFraction = 0.0;
  bool _showRemaining = false;

  String? _artworkKey;
  Uint8List? _artworkBytes;
  bool _artworkLoaded = false;

  void _ensureArtwork(AudioItem track) {
    final key = '${track.contentUri}::${track.albumId}';
    if (_artworkKey == key) return;
    _artworkKey = key;
    final cache = ref.read(audioArtworkCacheProvider);
    final cached = cache.getCached(track.contentUri, albumId: track.albumId);
    if (cache.contains(track.contentUri, albumId: track.albumId)) {
      _artworkBytes = cached;
      _artworkLoaded = true;
      return;
    }
    _artworkBytes = null;
    _artworkLoaded = false;
    cache.getArtwork(track.contentUri, albumId: track.albumId).then((bytes) {
      if (!mounted || _artworkKey != key) return;
      setState(() {
        _artworkBytes = bytes;
        _artworkLoaded = true;
      });
    });
  }

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toStringAsFixed(0)}x';
    final s = speed.toStringAsFixed(2);
    return '${s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')}x';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final track = audioState.activeTrack;

    if (track == null) {
      return const SizedBox.shrink();
    }

    _ensureArtwork(track);

    final effectiveDurMs =
        audioState.durationMs > 0 ? audioState.durationMs : track.durationMs;
    final artistLabel = track.artist.trim().isEmpty ||
            track.artist.trim().toLowerCase() == 'unknown artist' ||
            track.artist.trim() == '<unknown>'
        ? l10n.unknownArtistLabel
        : track.artist.trim();

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.94,
      decoration: BoxDecoration(
        color: oh.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: oh.borderHairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            children: [
              // Drag handle + header row
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: oh.borderHairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: oh.textPrimary,
                      size: 28,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          track.album.trim().isNotEmpty
                              ? track.album.trim()
                              : l10n.audioLocalAlbumDefault,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Favorite Heart button (tap toggles, long-press picks category)
                  Builder(builder: (ctx) {
                    final audioMeta = ref.watch(
                      extendedMetadataProvider
                          .select((s) => s.audioFor(track.contentUri)),
                    );
                    final isFav = audioMeta.isFavorite;
                    return GestureDetector(
                      onLongPress: () => AudioFavoriteCategoriesSheet.show(
                        context,
                        contentUris: [track.contentUri],
                        title: track.title,
                      ),
                      child: IconButton(
                        tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
                        icon: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav ? accent : oh.textSecondary,
                        ),
                        onPressed: () => ref
                            .read(extendedMetadataProvider.notifier)
                            .toggleAudioFavorite(track.contentUri),
                      ),
                    );
                  }),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: oh.textSecondary),
                    color: oh.surfaceCard,
                    onSelected: (val) {
                      if (val == 'cover') {
                        AudioCoverPickerSheet.show(
                          context,
                          contentUri: track.contentUri,
                          title: track.title,
                        );
                      } else if (val == 'fav_cats') {
                        AudioFavoriteCategoriesSheet.show(
                          context,
                          contentUris: [track.contentUri],
                          title: track.title,
                        );
                      } else if (val == 'transcribe') {
                        TranscriptionSheet.show(
                          context,
                          contentUri: track.contentUri,
                          title: track.title,
                          durationMs: effectiveDurMs,
                          onSeekToMs: (ms) => notifier.seekTo(ms),
                        );
                      }
                    },
                    itemBuilder: (ctx) {
                      final isRtl =
                          Directionality.of(ctx) == TextDirection.rtl;
                      return [
                        PopupMenuItem(
                          value: 'cover',
                          child: Row(
                            children: [
                              Icon(Icons.image_outlined,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Text(
                                isRtl
                                    ? 'تعيين خلفية/غلاف للأوديو'
                                    : 'Set Custom Cover',
                                style: TextStyle(color: oh.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'fav_cats',
                          child: Row(
                            children: [
                              Icon(Icons.category_outlined,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Text(
                                isRtl
                                    ? 'تصنيفات المفضلة'
                                    : 'Favorite Categories',
                                style: TextStyle(color: oh.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'transcribe',
                          child: Row(
                            children: [
                              Icon(Icons.subtitles_outlined,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Text(
                                isRtl
                                    ? 'تحويل الصوت لنص'
                                    : 'Transcribe Audio',
                                style: TextStyle(color: oh.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ];
                    },
                  ),
                ],
              ),

              const Spacer(flex: 2),

              // Album artwork with custom cover / gradient / edit button
              Flexible(
                flex: 6,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Consumer(
                      builder: (ctx, ref, _) {
                        final audioMeta = ref.watch(
                          extendedMetadataProvider
                              .select((s) => s.audioFor(track.contentUri)),
                        );
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: oh.surfaceCard,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: oh.borderHairline),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.35),
                                      blurRadius: 28,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: AudioArtworkWidget(
                                  contentUri: track.contentUri,
                                  embeddedBytes:
                                      _artworkLoaded ? _artworkBytes : null,
                                  audioMeta: audioMeta,
                                  size: 320,
                                  borderRadius: 24,
                                  accentColor: accent,
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              bottom: 12,
                              end: 12,
                              child: Material(
                                color: Colors.black.withValues(alpha: 0.62),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => AudioCoverPickerSheet.show(
                                    context,
                                    contentUri: track.contentUri,
                                    title: track.title,
                                  ),
                                  child: const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: Icon(
                                      Icons.edit_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),

              const Spacer(flex: 2),

              // Title & artist
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      artistLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // High-frequency seekbar driven solely by positionNotifier
              ValueListenableBuilder<int>(
                valueListenable: notifier.positionNotifier,
                builder: (context, posMs, _) {
                  final safeDur = effectiveDurMs > 0 ? effectiveDurMs : 1;
                  final currentFrac =
                      (posMs / safeDur).clamp(0.0, 1.0);
                  final displayFrac =
                      _isScrubbing ? _scrubFraction : currentFrac;
                  final displayPosMs = _isScrubbing
                      ? (displayFrac * effectiveDurMs).round()
                      : posMs;
                  final remainingMs =
                      (effectiveDurMs - displayPosMs).clamp(0, effectiveDurMs);

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            thumbColor: oh.textPrimary,
                            activeTrackColor: accent,
                            inactiveTrackColor: oh.borderHairline,
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 16,
                            ),
                          ),
                          child: Slider(
                            value: displayFrac,
                            onChangeStart: (frac) {
                              setState(() {
                                _isScrubbing = true;
                                _scrubFraction = frac;
                              });
                            },
                            onChanged: (frac) {
                              setState(() => _scrubFraction = frac);
                            },
                            onChangeEnd: (frac) {
                              final target =
                                  (frac * effectiveDurMs).round();
                              setState(() => _isScrubbing = false);
                              notifier.seekTo(target);
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                Formatters.ltrIsolate(
                                  Formatters.formatDurationMs(displayPosMs),
                                ),
                                style: TextStyle(
                                  color: oh.textMuted,
                                  fontSize: 12,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => setState(
                                  () => _showRemaining = !_showRemaining,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    Formatters.ltrIsolate(
                                      _showRemaining
                                          ? '-${Formatters.formatDurationMs(remainingMs)}'
                                          : Formatters.formatDurationMs(
                                              effectiveDurMs,
                                            ),
                                    ),
                                    style: TextStyle(
                                      color: oh.textMuted,
                                      fontSize: 12,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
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
                  );
                },
              ),

              const SizedBox(height: 18),

              // Geometrically centered [Prev, -10s, Play/Pause, +10s, Next]
              Directionality(
                textDirection: TextDirection.ltr,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _FullTransportBtn(
                        key: const ValueKey('full_audio_prev'),
                        icon: Icons.skip_previous_rounded,
                        size: 48,
                        iconSize: 28,
                        color: oh.textPrimary,
                        onTap: (audioState.hasPrevious ||
                                audioState.positionMs > 4000)
                            ? () => notifier.skipToPrevious(
                                  engineFactory: widget.engineFactory,
                                )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      _FullTransportBtn(
                        key: const ValueKey('full_audio_rew'),
                        icon: Icons.replay_10_rounded,
                        size: 48,
                        iconSize: 26,
                        color: oh.textPrimary,
                        onTap: () => notifier.seekRelative(
                          -audioState.skipBackwardSeconds * 1000,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Material(
                        key: const ValueKey('full_audio_play_pause'),
                        color: accent,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: notifier.togglePlayPause,
                          child: SizedBox(
                            width: 68,
                            height: 68,
                            child: Icon(
                              audioState.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: OHTheme.contrastSafeOnColor(accent),
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      _FullTransportBtn(
                        key: const ValueKey('full_audio_fwd'),
                        icon: Icons.forward_10_rounded,
                        size: 48,
                        iconSize: 26,
                        color: oh.textPrimary,
                        onTap: () => notifier.seekRelative(
                          audioState.skipForwardSeconds * 1000,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _FullTransportBtn(
                        key: const ValueKey('full_audio_next'),
                        icon: Icons.skip_next_rounded,
                        size: 48,
                        iconSize: 28,
                        color: oh.textPrimary,
                        onTap: audioState.hasNext
                            ? () => notifier.skipToNext(
                                  engineFactory: widget.engineFactory,
                                )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Secondary tool cluster: responsive Wrap so zero buttons ever clip!
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _FullToolChip(
                    icon: Icons.speed_rounded,
                    label: _formatSpeed(audioState.speed),
                    active: (audioState.speed - 1.0).abs() > 0.01,
                    accent: accent,
                    oh: oh,
                    onTap: notifier.cycleSpeed,
                  ),
                  _FullToolChip(
                    icon: Icons.graphic_eq_rounded,
                    label: audioState.savedSilenceMs >= 1000
                        ? '${l10n.audioSkipSilence} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(audioState.savedSilenceMs))}'
                        : l10n.audioSkipSilence,
                    active: audioState.skipSilenceEnabled,
                    accent: accent,
                    oh: oh,
                    onTap: notifier.toggleSkipSilence,
                    onLongPress: () => SkipSilenceSettingsSheet.show(context),
                  ),
                  _FullToolChip(
                    icon: Icons.tune_rounded,
                    accent: accent,
                    oh: oh,
                    onTap: () => SkipSilenceSettingsSheet.show(context),
                  ),
                  _FullToolChip(
                    icon: Icons.subtitles_rounded,
                    label: l10n.sttTranscribeAudioTitle,
                    accent: accent,
                    oh: oh,
                    onTap: () => TranscriptionSheet.show(
                      context,
                      contentUri: track.contentUri,
                      title: track.title,
                      durationMs: effectiveDurMs,
                      onSeekToMs: (ms) => notifier.seekTo(ms),
                    ),
                  ),
                  _FullToolChip(
                    icon: Icons.bedtime_rounded,
                    active: audioState.hasSleepTimer,
                    accent: accent,
                    oh: oh,
                    onTap: widget.onOpenSleepTimer ?? () {},
                  ),
                  _FullToolChip(
                    icon: Icons.bookmark_add_rounded,
                    accent: accent,
                    oh: oh,
                    onTap: () => AudioBookmarksSheet.show(
                      context,
                      track: track,
                    ),
                  ),
                  _FullToolChip(
                    icon: Icons.queue_music_rounded,
                    label: Formatters.ltrIsolate(
                      '${audioState.queue.length}',
                    ),
                    accent: accent,
                    oh: oh,
                    onTap: () => AudioQueueSheet.show(
                      context,
                      engineFactory: widget.engineFactory,
                    ),
                  ),
                ],
              ),

              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullTransportBtn extends StatelessWidget {
  const _FullTransportBtn({
    super.key,
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: enabled ? color : color.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _FullToolChip extends StatelessWidget {
  const _FullToolChip({
    required this.icon,
    this.label,
    this.active = false,
    required this.accent,
    required this.oh,
    required this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final Color accent;
  final OHThemeColors oh;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fg = active ? accent : oh.textSecondary;
    return Material(
      color: active ? accent.withValues(alpha: 0.14) : oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: active ? accent.withValues(alpha: 0.55) : oh.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              if (label != null) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? accent : oh.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
