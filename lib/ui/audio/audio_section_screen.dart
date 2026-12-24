import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../player/player_controller.dart';
import 'audio_bookmarks_sheet.dart';
import 'audio_playback_notifier.dart';
import 'audio_queue_sheet.dart';

export 'audio_playback_notifier.dart';

class AudioSectionScreen extends ConsumerStatefulWidget {
  const AudioSectionScreen({
    super.key,
    required this.skipBackwardSeconds,
    required this.skipForwardSeconds,
    this.engineFactory,
  });

  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final PlayerEngineFactory? engineFactory;

  @override
  ConsumerState<AudioSectionScreen> createState() => _AudioSectionScreenState();
}

class _AudioSectionScreenState extends ConsumerState<AudioSectionScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _hasPermission = false;
  bool _isLoading = true;
  List<AudioItem> _tracks = const [];
  String _query = '';
  bool _isScrubbing = false;
  double _scrubFraction = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
            widget.skipBackwardSeconds,
            widget.skipForwardSeconds,
          );
    });
    _checkAndLoad();
  }

  @override
  void didUpdateWidget(covariant AudioSectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.skipBackwardSeconds != widget.skipBackwardSeconds ||
        oldWidget.skipForwardSeconds != widget.skipForwardSeconds) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
              widget.skipBackwardSeconds,
              widget.skipForwardSeconds,
            );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lifecycle pause/resume is handled centrally by OHMainShell to avoid
    // duplicate concurrent onAppPaused() calls.
  }

  Future<void> _checkAndLoad() async {
    try {
      final service = ref.read(mediaSourceServiceProvider);
      final granted = await service.hasAudioAccess();
      if (!mounted) return;
      if (!granted) {
        setState(() {
          _hasPermission = false;
          _isLoading = false;
        });
        return;
      }
      final list = await service.scanLocalAudio();
      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _tracks = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _requestPermission() async {
    try {
      final service = ref.read(mediaSourceServiceProvider);
      final granted = await service.requestAudioAccess();
      if (!mounted) return;
      if (granted) {
        final list = await service.scanLocalAudio();
        if (!mounted) return;
        setState(() {
          _hasPermission = true;
          _tracks = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _showAudioSleepTimerSheet(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    AudioPlaybackState audioState,
    AudioPlaybackNotifier notifier,
  ) async {
    final options = <(AudioSleepTimerMode, String)>[
      (AudioSleepTimerMode.off, l10n.audioSleepOff),
      (AudioSleepTimerMode.minutes15, Formatters.ltrIsolate('15m')),
      (AudioSleepTimerMode.minutes30, Formatters.ltrIsolate('30m')),
      (AudioSleepTimerMode.minutes45, Formatters.ltrIsolate('45m')),
      (AudioSleepTimerMode.minutes60, Formatters.ltrIsolate('60m')),
      (AudioSleepTimerMode.endOfTrack, l10n.audioSleepEndOfTrack),
    ];

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OhBottomSheetContainer(
        title: l10n.audioSleepTimerTitle,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            for (final (mode, label) in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: audioState.sleepTimerMode == mode
                      ? accent.withValues(alpha: 0.16)
                      : OHPalette.surfaceElevated,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: audioState.sleepTimerMode == mode
                          ? accent
                          : OHPalette.borderHairline,
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      label,
                      style: TextStyle(
                        color: audioState.sleepTimerMode == mode
                            ? accent
                            : OHPalette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: audioState.sleepTimerMode == mode
                        ? Icon(Icons.check_rounded, color: accent, size: 18)
                        : null,
                    onTap: () {
                      notifier.setSleepTimer(mode);
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatSleepLabel(AudioPlaybackState audioState, AppLocalizations l10n) {
    if (audioState.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
      return l10n.audioSleepEndOfTrack;
    }
    if (audioState.sleepRemainingSec > 0) {
      final m = audioState.sleepRemainingSec ~/ 60;
      final s = audioState.sleepRemainingSec % 60;
      return Formatters.ltrIsolate(
        '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
      );
    }
    return l10n.audioSleepTimerTitle;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);
    final activeTrack = audioState.activeTrack;
    final isPlaying = audioState.isPlaying;
    final positionMs = audioState.positionMs;
    final durationMs = audioState.durationMs;
    final speed = audioState.speed;

    ref.listen<int>(audioLibraryRefreshSignalProvider, (_, _) {
      if (mounted) {
        unawaited(_checkAndLoad());
      }
    });

    final filtered = _query.trim().isEmpty
        ? _tracks
        : _tracks.where((t) {
            final q = _query.toLowerCase();
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q);
          }).toList();

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioSectionTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.iOS)
                        IconButton(
                          tooltip: l10n.iosImportFiles,
                          onPressed: () async {
                            final count = await ref
                                .read(mediaSourceServiceProvider)
                                .importFilesToIosDocuments();
                            if (count > 0 && mounted) {
                              await _checkAndLoad();
                            }
                          },
                          icon: Icon(
                            Icons.upload_file_rounded,
                            color: accent,
                          ),
                        ),
                      if (activeTrack == null && audioState.queue.isNotEmpty)
                        IconButton(
                          tooltip: l10n.audioQueueTitle,
                          onPressed: () => AudioQueueSheet.show(
                            context,
                            engineFactory: widget.engineFactory,
                          ),
                          icon: Badge(
                            label: Text('${audioState.queue.length}'),
                            backgroundColor: accent,
                            textColor: Colors.black,
                            child: const Icon(
                              Icons.queue_music_rounded,
                              color: OHPalette.textPrimary,
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: _checkAndLoad,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: OHPalette.textSecondary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Text(
                          Formatters.ltrIsolate('${filtered.length}'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (_isLoading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (!_hasPermission)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.headphones_rounded,
                            color: accent,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.audioPermissionTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.audioPermissionSubtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: OHPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _requestPermission,
                            child: Text(
                              l10n.permissionGrantBtn,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(color: OHPalette.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.audioSearchHint,
                        hintStyle: const TextStyle(color: OHPalette.textMuted),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: OHPalette.textSecondary,
                        ),
                        filled: true,
                        fillColor: OHPalette.surfaceCard,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: OHPalette.borderHairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: OHPalette.borderHairline),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.music_note_rounded,
                                    color: OHPalette.textMuted,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    (!kIsWeb &&
                                            defaultTargetPlatform ==
                                                TargetPlatform.iOS)
                                        ? l10n.iosAudioEmptyHint
                                        : l10n.audioEmpty,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: OHPalette.textSecondary,
                                    ),
                                  ),
                                  if (!kIsWeb &&
                                      defaultTargetPlatform ==
                                          TargetPlatform.iOS) ...[
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: OHPalette.pureWhite,
                                        foregroundColor: Colors.black,
                                      ),
                                      onPressed: () async {
                                        final count = await ref
                                            .read(mediaSourceServiceProvider)
                                            .importFilesToIosDocuments();
                                        if (count > 0 && mounted) {
                                          await _checkAndLoad();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.upload_file_rounded,
                                        size: 18,
                                      ),
                                      label: Text(l10n.iosImportFiles),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: accent,
                            backgroundColor: OHPalette.surfaceCard,
                            onRefresh: _checkAndLoad,
                            child: ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                20,
                                0,
                                20,
                                activeTrack != null
                                    ? 290 + MediaQuery.paddingOf(context).bottom
                                    : 116 + MediaQuery.paddingOf(context).bottom,
                              ),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final track = filtered[idx];
                                final isCurrent =
                                    activeTrack?.contentUri == track.contentUri;
                                return Material(
                                  color: isCurrent
                                      ? accent.withValues(alpha: 0.14)
                                      : OHPalette.surfaceCard,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: isCurrent
                                          ? accent.withValues(alpha: 0.65)
                                          : OHPalette.borderHairline,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => audioNotifier.playTrack(
                                      track,
                                      engineFactory: widget.engineFactory,
                                      queue: filtered,
                                      startIndex: idx,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        12,
                                        4,
                                        12,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: isCurrent
                                                  ? accent
                                                  : OHPalette.surfaceElevated,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              isCurrent && isPlaying
                                                  ? Icons.pause_rounded
                                                  : Icons.music_note_rounded,
                                              color: isCurrent
                                                  ? Colors.black
                                                  : accent,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  track.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: isCurrent
                                                        ? accent
                                                        : OHPalette.textPrimary,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${track.artist == 'Unknown Artist' ? l10n.unknownArtistLabel : track.artist} · ${Formatters.ltrIsolate(track.formatBadge)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs))}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color:
                                                        OHPalette.textSecondary,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            icon: const Icon(
                                              Icons.more_vert_rounded,
                                              color: OHPalette.textSecondary,
                                              size: 20,
                                            ),
                                            color: OHPalette.surfaceElevated,
                                            onSelected: (value) {
                                              if (value == 'play_next') {
                                                audioNotifier.playNext(track);
                                                showOhSnackBar(
                                                  context,
                                                  l10n.audioAddedToQueue,
                                                );
                                              } else if (value == 'add_queue') {
                                                audioNotifier.addToQueue(track);
                                                showOhSnackBar(
                                                  context,
                                                  l10n.audioAddedToQueue,
                                                );
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              PopupMenuItem(
                                                value: 'play_next',
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .playlist_play_rounded,
                                                      size: 18,
                                                      color: OHPalette
                                                          .textPrimary,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      l10n.audioPlayNext,
                                                      style: const TextStyle(
                                                        color: OHPalette
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'add_queue',
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.queue_music_rounded,
                                                      size: 18,
                                                      color: OHPalette
                                                          .textPrimary,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      l10n.audioAddToQueue,
                                                      style: const TextStyle(
                                                        color: OHPalette
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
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
              ],
            ),

            // Floating Mini Audio Player (positioned cleanly above Floating Glass Dock)
            if (activeTrack != null)
              Builder(
                builder: (context) {
                  final bottomInset = MediaQuery.paddingOf(context).bottom;
                  final effectiveDurationMs = durationMs > 0
                      ? durationMs
                      : activeTrack.durationMs;
                  final displayFrac = _isScrubbing
                      ? _scrubFraction.clamp(0.0, 1.0)
                      : (effectiveDurationMs > 0
                          ? (positionMs / effectiveDurationMs).clamp(0.0, 1.0)
                          : 0.0);
                  final displayPosMs = _isScrubbing && effectiveDurationMs > 0
                      ? (_scrubFraction * effectiveDurationMs).round()
                      : positionMs;
                  return Positioned(
                    left: 16,
                    right: 16,
                    bottom: 96 + bottomInset,
                    child: Material(
                      color: OHPalette.surfaceElevated,
                      elevation: 16,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        decoration: BoxDecoration(
                          color: OHPalette.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Row 1: Track Info + Speed + Close
                            Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.graphic_eq_rounded,
                                    color: accent,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activeTrack.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: OHPalette.textPrimary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        Formatters.ltrIsolate(
                                          '${Formatters.formatDurationMs(displayPosMs)} / ${Formatters.formatDurationMs(effectiveDurationMs)}',
                                        ),
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Material(
                                  color: speed > 1.01
                                      ? accent.withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(50),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(50),
                                    onTap: audioNotifier.cycleSpeed,
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 34),
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate(
                                          speed % 1 == 0
                                              ? '${speed.toInt()}.0x'
                                              : '${speed}x',
                                        ),
                                        style: TextStyle(
                                          color: speed > 1.01
                                              ? accent
                                              : Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  tooltip: l10n.audioCloseTooltip,
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                  onPressed: audioNotifier.stopAndClear,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: OHPalette.textSecondary,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            if (effectiveDurationMs > 0)
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    thumbColor: Colors.white,
                                    activeTrackColor: accent,
                                    inactiveTrackColor:
                                        Colors.white.withValues(alpha: 0.22),
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 6,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 12,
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
                                          (frac * effectiveDurationMs).round();
                                      setState(() => _isScrubbing = false);
                                      audioNotifier.seekTo(target);
                                    },
                                  ),
                                ),
                              ),
                            const SizedBox(height: 2),
                            // Row 3: Centered, Spacious Transport Bar (Prev · -10s · Play/Pause · +10s · Next)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _AudioCircleBtn(
                                    icon: Icons.skip_previous_rounded,
                                    tooltip: l10n.audioPreviousTooltip,
                                    size: 38,
                                    iconSize: 21,
                                    onTap: (audioState.hasPrevious ||
                                            positionMs > 4000)
                                        ? () => audioNotifier.skipToPrevious(
                                              engineFactory:
                                                  widget.engineFactory,
                                            )
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Material(
                                    color:
                                        Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(50),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(50),
                                      onTap: () => audioNotifier.seekRelative(
                                        -widget.skipBackwardSeconds * 1000,
                                      ),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 38,
                                          minWidth: 50,
                                        ),
                                        alignment: Alignment.center,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          Formatters.ltrIsolate(
                                            '-${widget.skipBackwardSeconds}s',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _AudioCircleBtn(
                                    icon: isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    tooltip: isPlaying
                                        ? l10n.a11yPause
                                        : l10n.a11yPlay,
                                    size: 44,
                                    iconSize: 26,
                                    primary: true,
                                    onTap: audioNotifier.togglePlayPause,
                                  ),
                                  const SizedBox(width: 12),
                                  Material(
                                    color:
                                        Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(50),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(50),
                                      onTap: () => audioNotifier.seekRelative(
                                        widget.skipForwardSeconds * 1000,
                                      ),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 38,
                                          minWidth: 50,
                                        ),
                                        alignment: Alignment.center,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          Formatters.ltrIsolate(
                                            '+${widget.skipForwardSeconds}s',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  _AudioCircleBtn(
                                    icon: Icons.skip_next_rounded,
                                    tooltip: l10n.audioNextTooltip,
                                    size: 38,
                                    iconSize: 21,
                                    onTap: audioState.hasNext
                                        ? () => audioNotifier.skipToNext(
                                              engineFactory:
                                                  widget.engineFactory,
                                            )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Row 4: Podcast & Queue Utility Chips
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _MiniToolChip(
                                    icon: Icons.queue_music_rounded,
                                    label: Formatters.ltrIsolate(
                                      '${audioState.queue.length}',
                                    ),
                                    onTap: () => AudioQueueSheet.show(
                                      context,
                                      engineFactory: widget.engineFactory,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _MiniToolChip(
                                    icon: Icons.bedtime_rounded,
                                    label: audioState.hasSleepTimer
                                        ? _formatSleepLabel(audioState, l10n)
                                        : null,
                                    active: audioState.hasSleepTimer,
                                    onTap: () => _showAudioSleepTimerSheet(
                                      context,
                                      l10n,
                                      accent,
                                      audioState,
                                      audioNotifier,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _MiniToolChip(
                                    icon: Icons.bookmark_add_rounded,
                                    onTap: () => AudioBookmarksSheet.show(
                                      context,
                                      track: activeTrack,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _MiniToolChip(
                                    icon: Icons.graphic_eq_rounded,
                                    label: l10n.audioSkipSilence,
                                    active: audioState.skipSilenceEnabled,
                                    onTap: audioNotifier.toggleSkipSilence,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _AudioCircleBtn extends StatelessWidget {
  const _AudioCircleBtn({
    required this.icon,
    required this.size,
    required this.iconSize,
    this.tooltip,
    this.primary = false,
    this.onTap,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final String? tooltip;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final enabled = onTap != null;
    final bg = primary
        ? accent
        : Colors.white.withValues(alpha: enabled ? 0.12 : 0.05);
    final fg = primary
        ? Colors.black
        : (enabled ? OHPalette.textPrimary : OHPalette.textMuted);
    final button = Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: fg),
        ),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

class _MiniToolChip extends StatelessWidget {
  const _MiniToolChip({
    required this.icon,
    this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final enabled = onTap != null;
    final fg = !enabled
        ? OHPalette.textMuted
        : (active ? accent : OHPalette.textPrimary);
    return Material(
      color: active
          ? accent.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              if (label != null && label!.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(
                  label!,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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
