import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/video_models.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/audio_lyrics_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../../player/tools/ab_repeat_controller.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../components/oh_dialogs.dart';
import '../player/player_controller.dart';
import '../settings/skip_silence_settings_sheet.dart';
import 'audio_bookmarks_sheet.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_cover_viewer_screen.dart';
import 'audio_cutter_sheet.dart';
import 'audio_favorite_categories_sheet.dart';
import 'audio_lyrics_sheet.dart';
import 'audio_playback_notifier.dart';
import 'audio_queue_sheet.dart';
import 'audio_speed_pitch_sheet.dart';
import 'audio_tag_editor_sheet.dart';
import 'audio_tune_sheet.dart';
import 'global_audio_mini_bar.dart';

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
      useRootNavigator: true,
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
  static final RegExp _rtlCharRegex = RegExp(r'[\u0590-\u08FF]');

  String? _artworkKey;
  Uint8List? _artworkBytes;
  bool _artworkLoaded = false;
  bool _showInlineLyrics = false;
  String? _loadedLyricsUri;
  AudioLyricsNotifier? _lyricsNotifier;

  @override
  void dispose() {
    _lyricsNotifier?.cancelPendingLoad(_loadedLyricsUri);
    _lyricsNotifier = null;
    super.dispose();
  }

  void _ensureLyricsLoaded(AudioItem track) {
    if (_loadedLyricsUri == track.contentUri) return;
    _lyricsNotifier?.cancelPendingLoad(_loadedLyricsUri);
    _loadedLyricsUri = track.contentUri;
    Future.microtask(() {
      if (!mounted) return;
      final lyricsNotifier = ref.read(audioLyricsProvider.notifier);
      _lyricsNotifier = lyricsNotifier;
      lyricsNotifier.loadLyricsForTrack(track);
    });
  }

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

  void _openLyricsSheet(AudioItem track, AudioPlaybackNotifier notifier) {
    final currentTrack = ref.read(audioPlaybackProvider).activeTrack ?? track;
    final ab = ref.read(audioPlaybackProvider).abRepeat;
    AudioLyricsSheet.show(
      context,
      track: currentTrack,
      followActiveTrack: true,
      getPositionMs: () => notifier.positionNotifier.value,
      onSeekMs: notifier.seekTo,
      onSetAbRepeatRange: notifier.setAbRepeatRange,
      onClearAbRepeat: notifier.clearAbRepeat,
      activeAbStartMs: ab.pointAMs,
      activeAbEndMs: ab.pointBMs,
    );
  }

  void _openCoverViewer(AudioItem track, AudioExtraMeta audioMeta) {
    final overrideCover = ref
        .read(audioCustomizationProvider)
        .tagOverrideFor(track.contentUri)
        ?.customCoverPath;
    final resolvedCustom =
        (audioMeta.customCoverPath?.trim().isNotEmpty == true)
            ? audioMeta.customCoverPath!.trim()
            : (overrideCover?.trim().isNotEmpty == true
                ? overrideCover!.trim()
                : null);
    AudioCoverViewerScreen.show(
      context,
      track: track,
      artworkBytes: _artworkLoaded ? _artworkBytes : null,
      customCoverPath: resolvedCustom,
    );
  }

  Future<void> _openTagEditor(
    AudioItem track,
    AudioPlaybackNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final customNotifier = ref.read(audioCustomizationProvider.notifier);
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final artworkCache = ref.read(audioArtworkCacheProvider);
    var wroteToFile = false;

    final saved = await AudioTagEditorSheet.show(
      context,
      tracks: [track],
      initialArtworkBytes: _artworkLoaded ? _artworkBytes : null,
      onSave: (result) async {
        final existing =
            ref.read(audioCustomizationProvider).tagOverrideFor(track.contentUri);
        final prevExtCover = ref
            .read(extendedMetadataProvider)
            .audioFor(track.contentUri)
            .customCoverPath;

        String? permanentCoverPath;
        if (!result.clearCover &&
            result.coverPath != null &&
            result.coverPath!.trim().isNotEmpty) {
          permanentCoverPath = await persistPermanentAudioCover(
                sourcePath: result.coverPath!,
                contentUri: track.contentUri,
                previousCoverPath: prevExtCover ?? existing?.customCoverPath,
              ) ??
              result.coverPath!.trim();
        }

        if (result.writeToFile) {
          final writeRes = await bridge.writeAudioTags(
            uri: track.contentUri,
            filePath: track.filePath,
            title: result.title,
            artist: result.artist,
            album: result.album,
            albumArtist: result.albumArtist,
            genre: result.genre,
            year: result.year,
            trackNumber: result.trackNumber,
            comment: result.comment,
            coverPath: permanentCoverPath,
            clearCover: result.clearCover,
          );
          wroteToFile = writeRes.writtenToFile;
        }

        customNotifier.saveSingleTagOverride(
          AudioTagOverride(
            contentUri: track.contentUri,
            title: result.title,
            artist: result.artist,
            album: result.album,
            albumArtist: result.albumArtist,
            genre: result.genre,
            year: result.year,
            trackNumber: result.trackNumber,
            comment: result.comment,
            customCoverPath: result.clearCover
                ? null
                : (permanentCoverPath ?? existing?.customCoverPath),
          ),
        );
        if (result.clearCover) {
          if (prevExtCover != null && prevExtCover.isNotEmpty) {
            try {
              await FileImage(File(prevExtCover)).evict();
            } catch (_) {}
          }
          extNotifier.setAudioCustomCover(track.contentUri, clear: true);
        } else if (permanentCoverPath != null && permanentCoverPath.isNotEmpty) {
          extNotifier.setAudioCustomCover(
            track.contentUri,
            filePath: permanentCoverPath,
          );
        }
        if (result.clearCover || permanentCoverPath != null || wroteToFile) {
          artworkCache.evictUri(track.contentUri);
          if (mounted) {
            setState(() {
              _artworkKey = null;
              _artworkBytes = null;
              _artworkLoaded = false;
            });
          }
        }
        notifier.applyTagOverridesToActiveAndQueue(
          ref.read(audioCustomizationProvider),
        );
        notifier.syncNotificationAndWidget();
        if (wroteToFile) {
          ref.read(audioLibraryRefreshSignalProvider.notifier).trigger();
        }
        return true;
      },
    );
    if (!mounted || saved != true) return;
    showOhSnackBar(
      context,
      wroteToFile
          ? l10n.audioTagSaveSuccessFile
          : l10n.audioTagSaveSuccessLibrary,
      icon: Icons.check_circle_outline_rounded,
    );
  }

  Future<void> _openAudioCutter(
    AudioItem track,
    AudioPlaybackNotifier notifier,
  ) async {
    final bridge = ref.read(platformBridgeProvider);
    await AudioCutterSheet.show(
      context,
      track: track,
      loadWaveform: (uri) => bridge.extractAudioWaveform(uri, sampleCount: 72),
      onExport: ({
        required int startMs,
        required int endMs,
        required String outputName,
        required String format,
        required int fadeInMs,
        required int fadeOutMs,
      }) async {
        final res = await bridge.cutAudioFile(
          uri: track.contentUri,
          startMs: startMs,
          endMs: endMs,
          outputName: outputName,
          format: format,
          fadeInMs: fadeInMs,
          fadeOutMs: fadeOutMs,
        );
        if (res.success) {
          ref.read(audioLibraryRefreshSignalProvider.notifier).trigger();
        }
        return res;
      },
      onPreviewRange: (startMs, endMs) => notifier.startPreviewSegment(
        track,
        startMs,
        endMs,
        engineFactory: widget.engineFactory,
      ),
      onStopPreview: () => unawaited(notifier.stopPreviewSegment()),
    );
  }

  IconData _rewindIconForSeconds(int sec) => switch (sec) {
        5 => Icons.replay_5_rounded,
        30 => Icons.replay_30_rounded,
        _ => Icons.replay_10_rounded,
      };

  IconData _forwardIconForSeconds(int sec) => switch (sec) {
        5 => Icons.forward_5_rounded,
        30 => Icons.forward_30_rounded,
        _ => Icons.forward_10_rounded,
      };

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toStringAsFixed(0)}x';
    final s = speed.toStringAsFixed(2);
    return '${s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')}x';
  }

  String? _sleepChipLabel(
    AudioSleepTimerMode mode,
    int remainingTracks,
    int remainingSec,
    int totalSec,
    AppLocalizations l10n,
  ) {
    return switch (mode) {
      AudioSleepTimerMode.off => null,
      AudioSleepTimerMode.endOfTrack => l10n.audioSleepEndOfTrack,
      AudioSleepTimerMode.afterTracks =>
        l10n.audioSleepRemainingTracks(remainingTracks),
      AudioSleepTimerMode.minutes15 ||
      AudioSleepTimerMode.minutes30 ||
      AudioSleepTimerMode.minutes45 ||
      AudioSleepTimerMode.minutes60 ||
      AudioSleepTimerMode.customDuration =>
        SleepTimerController.formatRemaining(
          SleepTimerCountdown(
            remainingMs: remainingSec * 1000,
            totalMinutes: (totalSec / 60).ceil(),
          ),
        ),
    };
  }

  Widget _buildActiveStatusStrip({
    required ABRepeatState ab,
    required String? sleepLabel,
    required VoidCallback onClearAb,
    required AppLocalizations l10n,
    required Color accent,
    required OHThemeColors oh,
  }) {
    final hasAb = ab.pointAMs != null || ab.pointBMs != null;
    if (!hasAb && sleepLabel == null) {
      return const SizedBox.shrink();
    }
    final aStr = ab.pointAMs != null
        ? Formatters.formatDurationMs(ab.pointAMs!)
        : '--:--';
    final bStr = ab.pointBMs != null
        ? Formatters.formatDurationMs(ab.pointBMs!)
        : '--:--';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.45,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            if (hasAb)
              Container(
                key: const ValueKey('audio_ab_indicator_badge'),
                padding: const EdgeInsetsDirectional.fromSTEB(10, 3, 4, 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: ab.isActive ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(
                    color: accent.withValues(alpha: ab.isActive ? 0.6 : 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.repeat_rounded, size: 13, color: accent),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        Formatters.ltrIsolate(
                          l10n.audioAbBadgeRange(aStr, bStr),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: l10n.audioAbClear,
                      child: Semantics(
                        button: true,
                        label: l10n.audioAbClear,
                        child: Material(
                          key: const ValueKey('audio_ab_clear_btn'),
                          color: accent.withValues(alpha: 0.18),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onClearAb,
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (sleepLabel != null)
              Container(
                key: const ValueKey('audio_sleep_indicator_badge'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bedtime_rounded, size: 13, color: accent),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        Formatters.ltrIsolate(sleepLabel),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    // Select only coarse fields (excluding high-frequency positionMs) so
    // playback ticks drive only the seekbar ValueListenableBuilder at 120fps
    // without rebuilding the artwork, header, or control deck.
    final audioState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          activeTrack: s.activeTrack,
          isPlaying: s.isPlaying,
          durationMs: s.durationMs,
          abRepeat: s.abRepeat,
          sleepTimerMode: s.sleepTimerMode,
          sleepRemainingTracks: s.sleepRemainingTracks,
          sleepRemainingSec: s.sleepRemainingSec,
          sleepTotalSec: s.sleepTotalSec,
          hasSleepTimer: s.hasSleepTimer,
          normalizationMode: s.normalizationMode,
          activeTrackGainDb: s.activeTrackGainDb,
          repeatMode: s.repeatMode,
          shuffleEnabled: s.shuffleEnabled,
          hasPrevious: s.hasPrevious,
          canRestartViaPrev: s.positionMs > 4000,
          hasNext: s.hasNext,
          skipBackwardSeconds: s.skipBackwardSeconds,
          skipForwardSeconds: s.skipForwardSeconds,
          speed: s.speed,
          pitch: s.pitch,
          activeFolderSpeedSource: s.activeFolderSpeedSource,
          savedSilenceMs: s.savedSilenceMs,
          skipSilenceEnabled: s.skipSilenceEnabled,
          crossfadeDurationSec: s.crossfadeDurationSec,
          queueLength: s.queue.length,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final track = audioState.activeTrack;

    if (track == null) {
      return const SizedBox.shrink();
    }

    _ensureArtwork(track);
    _ensureLyricsLoaded(track);

    final effectiveDurMs =
        audioState.durationMs > 0 ? audioState.durationMs : track.durationMs;
    final artistLabel = track.artist.trim().isEmpty ||
            track.artist.trim().toLowerCase() == 'unknown artist' ||
            track.artist.trim() == '<unknown>'
        ? l10n.unknownArtistLabel
        : track.artist.trim();
    final ab = audioState.abRepeat;
    final hasAbAny = ab.pointAMs != null || ab.pointBMs != null;
    final sleepLabel = _sleepChipLabel(
      audioState.sleepTimerMode,
      audioState.sleepRemainingTracks,
      audioState.sleepRemainingSec,
      audioState.sleepTotalSec,
      l10n,
    );
    final hasNormActive =
        audioState.normalizationMode != AudioNormalizationMode.off;
    final repeatLabel = switch (audioState.repeatMode) {
      AudioRepeatMode.off => l10n.audioRepeatOff,
      AudioRepeatMode.all => l10n.audioRepeatAll,
      AudioRepeatMode.one => l10n.audioRepeatOne,
    };
    final shuffleActive = audioState.shuffleEnabled;
    final repeatActive = audioState.repeatMode != AudioRepeatMode.off;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget buildArtwork(double maxSize) {
      return RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxSize, maxHeight: maxSize),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _showInlineLyrics
                  ? _InlineLiveLyricsCard(
                      key: const ValueKey('inline_lyrics_stage'),
                      track: track,
                      positionNotifier: notifier.positionNotifier,
                      effectiveDurMs: effectiveDurMs,
                      accent: accent,
                      oh: oh,
                      isDark: isDark,
                      onSeekMs: notifier.seekTo,
                      onBackToArtwork: () =>
                          setState(() => _showInlineLyrics = false),
                      onHideCoverLyrics: () {
                        setState(() => _showInlineLyrics = false);
                        ref
                            .read(audioCustomizationProvider.notifier)
                            .setShowCoverLiveLyrics(false);
                      },
                      onExpandFullLyrics: () =>
                          _openLyricsSheet(track, notifier),
                    )
                  : Consumer(
                      key: const ValueKey('artwork_stage'),
                      builder: (ctx, ref, _) {
                        final audioMeta = ref.watch(
                          extendedMetadataProvider
                              .select((s) => s.audioFor(track.contentUri)),
                        );
                        final hasLyrics = ref.watch(
                          audioLyricsProvider.select(
                            (s) =>
                                s.documentFor(track.contentUri)?.isNotEmpty ==
                                true,
                          ),
                        );
                        final showCoverLiveLyrics = ref.watch(
                          audioCustomizationProvider
                              .select((s) => s.showCoverLiveLyrics),
                        );
                        final showMiniLyricsOverlay =
                            hasLyrics && showCoverLiveLyrics;
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: Semantics(
                                button: true,
                                label: showCoverLiveLyrics
                                    ? l10n.audioLyricsTitle
                                    : l10n.mediaActionViewCover,
                                child: Material(
                                  key: const ValueKey(
                                    'audio_player_artwork_tap',
                                  ),
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(24),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(24),
                                    onTap: () {
                                      if (showCoverLiveLyrics) {
                                        setState(
                                            () => _showInlineLyrics = true);
                                        _loadedLyricsUri = track.contentUri;
                                        ref
                                            .read(audioLyricsProvider.notifier)
                                            .loadLyricsForTrack(track);
                                      } else {
                                        _openCoverViewer(track, audioMeta);
                                      }
                                    },
                                    onLongPress: () =>
                                        _openCoverViewer(track, audioMeta),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: oh.surfaceCard,
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.08)
                                              : oh.borderHairline,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.42 : 0.12,
                                            ),
                                            blurRadius: isDark ? 20 : 14,
                                            offset: const Offset(0, 10),
                                          ),
                                        ],
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: AudioArtworkWidget(
                                        contentUri: track.contentUri,
                                        embeddedBytes: _artworkLoaded
                                            ? _artworkBytes
                                            : null,
                                        audioMeta: audioMeta,
                                        size: maxSize,
                                        borderRadius: 24,
                                        accentColor: accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (showMiniLyricsOverlay)
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 8,
                                child: _OuterLiveLyricsMiniBox(
                                  track: track,
                                  positionNotifier: notifier.positionNotifier,
                                  effectiveDurMs: effectiveDurMs,
                                  accent: accent,
                                  compact: maxSize < 190,
                                  onFlipInline: () {
                                    setState(() => _showInlineLyrics = true);
                                    _loadedLyricsUri = track.contentUri;
                                    ref
                                        .read(audioLyricsProvider.notifier)
                                        .loadLyricsForTrack(track);
                                  },
                                  onHideCoverLyrics: () => ref
                                      .read(audioCustomizationProvider.notifier)
                                      .setShowCoverLiveLyrics(false),
                                  onExpandFullLyrics: () =>
                                      _openLyricsSheet(track, notifier),
                                ),
                              )
                            else if (hasLyrics)
                              PositionedDirectional(
                                bottom: 10,
                                start: 10,
                                child: Tooltip(
                                  message: l10n.audioLyricsShowTooltip,
                                  child: Semantics(
                                    button: true,
                                    label: l10n.audioLyricsShowTooltip,
                                    child: Material(
                                      color:
                                          Colors.black.withValues(alpha: 0.62),
                                      borderRadius: BorderRadius.circular(50),
                                      child: InkWell(
                                        key: const ValueKey(
                                          'audio_mini_lyrics_show_btn',
                                        ),
                                        borderRadius: BorderRadius.circular(50),
                                        onTap: () => ref
                                            .read(
                                              audioCustomizationProvider
                                                  .notifier,
                                            )
                                            .setShowCoverLiveLyrics(true),
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 36,
                                            minWidth: 44,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(50),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.26),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.visibility_rounded,
                                                color: Colors.white,
                                                size: 13,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                l10n.audioLyricsShowBadge,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              PositionedDirectional(
                                bottom: 10,
                                start: 10,
                                child: IgnorePointer(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.54),
                                      borderRadius: BorderRadius.circular(50),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.lyrics_rounded,
                                          color: Colors.white,
                                          size: 13,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          l10n.audioLyricsTitle,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            PositionedDirectional(
                              top: showMiniLyricsOverlay ? 6 : null,
                              bottom: showMiniLyricsOverlay ? null : 6,
                              end: 6,
                              child: Tooltip(
                                message: l10n.audioSetCustomCover,
                                child: Material(
                                  color: Colors.transparent,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => AudioCoverPickerSheet.show(
                                      context,
                                      contentUri: track.contentUri,
                                      title: track.title,
                                    ),
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Center(
                                        child: Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.56),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.24),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.edit_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                        ),
                                      ),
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
      );
    }

    Widget buildLowerControls() {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Title & artist + active normalization/folder badge
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  textDirection: !_rtlCharRegex.hasMatch(track.title)
                      ? TextDirection.ltr
                      : null,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: oh.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        artistLabel,
                        textDirection: !_rtlCharRegex.hasMatch(artistLabel)
                            ? TextDirection.ltr
                            : null,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: oh.textSecondary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (track.formatBadge.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: oh.surfaceElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: oh.borderHairline),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(track.formatBadge.trim()),
                          style: TextStyle(
                            color: oh.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                    if (hasNormActive &&
                        audioState.activeTrackGainDb != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        key: const ValueKey('full_audio_norm_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(
                            l10n.audioNormBadgeReplayGain(
                              AudioTuneSheet.formatDb(
                                audioState.activeTrackGainDb!,
                              ),
                            ),
                          ),
                          style: TextStyle(
                            color: accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          _buildActiveStatusStrip(
            ab: ab,
            sleepLabel: sleepLabel,
            onClearAb: notifier.clearAbRepeat,
            l10n: l10n,
            accent: accent,
            oh: oh,
          ),

          // High-frequency seekbar isolated in its own StatefulWidget +
          // RepaintBoundary so 10-30Hz playback ticks and 120Hz thumb scrubs
          // never rebuild or repaint the hero artwork, radial glow, or console.
          RepaintBoundary(
            child: _FullPlayerSeekBar(
              positionNotifier: notifier.positionNotifier,
              effectiveDurMs: effectiveDurMs,
              accent: accent,
              oh: oh,
              onSeekTo: notifier.seekTo,
            ),
          ),

          const SizedBox(height: 10),

          // Geometrically centered [Shuffle, Prev, -10s, Play/Pause, +10s, Next, Repeat]
          Directionality(
            textDirection: TextDirection.ltr,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_shuffle_btn'),
                    icon: Icons.shuffle_rounded,
                    size: 44,
                    iconSize: 21,
                    color: shuffleActive ? accent : oh.textSecondary,
                    tooltip: shuffleActive
                        ? l10n.audioShuffleOn
                        : l10n.audioShuffleOff,
                    activeDot: shuffleActive,
                    dotKey: const ValueKey('full_audio_shuffle_active_dot'),
                    dotColor: accent,
                    onTap: notifier.toggleShuffle,
                  ),
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_prev'),
                    icon: Icons.skip_previous_rounded,
                    size: 44,
                    iconSize: 27,
                    color: oh.textPrimary,
                    tooltip: l10n.audioPreviousTooltip,
                    onTap: (audioState.hasPrevious ||
                            audioState.canRestartViaPrev)
                        ? () => notifier.skipToPrevious(
                              engineFactory: widget.engineFactory,
                            )
                        : null,
                  ),
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_rew'),
                    icon: _rewindIconForSeconds(audioState.skipBackwardSeconds),
                    size: 44,
                    iconSize: 25,
                    color: oh.textPrimary,
                    tooltip: l10n.a11yRewindSeconds(
                      audioState.skipBackwardSeconds,
                    ),
                    onTap: () => notifier.seekRelative(
                      -audioState.skipBackwardSeconds * 1000,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message:
                        audioState.isPlaying ? l10n.a11yPause : l10n.a11yPlay,
                    child: Material(
                      key: const ValueKey('full_audio_play_pause'),
                      color: accent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: notifier.togglePlayPause,
                        child: SizedBox(
                          width: 64,
                          height: 64,
                          child: Icon(
                            audioState.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: OHTheme.contrastSafeOnColor(accent),
                            size: 34,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_fwd'),
                    icon: _forwardIconForSeconds(audioState.skipForwardSeconds),
                    size: 44,
                    iconSize: 25,
                    color: oh.textPrimary,
                    tooltip: l10n.a11yForwardSeconds(
                      audioState.skipForwardSeconds,
                    ),
                    onTap: () => notifier.seekRelative(
                      audioState.skipForwardSeconds * 1000,
                    ),
                  ),
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_next'),
                    icon: Icons.skip_next_rounded,
                    size: 44,
                    iconSize: 27,
                    color: oh.textPrimary,
                    tooltip: l10n.audioNextTooltip,
                    onTap: audioState.hasNext
                        ? () => notifier.skipToNext(
                              engineFactory: widget.engineFactory,
                            )
                        : null,
                  ),
                  _FullTransportBtn(
                    key: const ValueKey('full_audio_repeat_btn'),
                    icon: audioState.repeatMode == AudioRepeatMode.one
                        ? Icons.repeat_one_rounded
                        : Icons.repeat_rounded,
                    size: 44,
                    iconSize: 21,
                    color: repeatActive ? accent : oh.textSecondary,
                    tooltip: repeatLabel,
                    activeDot: repeatActive,
                    dotKey: const ValueKey('full_audio_repeat_active_dot'),
                    dotColor: accent,
                    onTap: notifier.cycleRepeatMode,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Tier 1: Primary 4-Column Glass Action Dock (Lyrics, Speed, Skip Silence, Queue)
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: oh.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: oh.borderHairline),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _PrimaryDeckTile(
                          key: const ValueKey('audio_player_lyrics_btn'),
                          icon: Icons.lyrics_rounded,
                          label: l10n.audioLyricsTitle,
                          tooltip: l10n.audioLyricsTitle,
                          accent: accent,
                          oh: oh,
                          onTap: () => _openLyricsSheet(track, notifier),
                        ),
                      ),
                      Expanded(
                        child: _PrimaryDeckTile(
                          key: const ValueKey('full_audio_speed_btn'),
                          icon: Icons.speed_rounded,
                          label: _formatSpeed(audioState.speed),
                          labelTextDirection: TextDirection.ltr,
                          tooltip: l10n.audioSpeedPitchTitle,
                          active: (audioState.speed - 1.0).abs() > 0.01 ||
                              audioState.activeFolderSpeedSource,
                          accent: accent,
                          oh: oh,
                          onTap: notifier.cycleSpeed,
                          onLongPress: () => AudioSpeedPitchSheet.show(context),
                        ),
                      ),
                      Expanded(
                        child: _PrimaryDeckTile(
                          key: const ValueKey('full_audio_skip_silence_btn'),
                          icon: Icons.graphic_eq_rounded,
                          label: audioState.savedSilenceMs >= 1000
                              ? Formatters.ltrIsolate(
                                  Formatters.formatDurationMs(
                                    audioState.savedSilenceMs,
                                  ),
                                )
                              : l10n.audioSkipSilence,
                          tooltip: l10n.audioSkipSilence,
                          active: audioState.skipSilenceEnabled,
                          accent: accent,
                          oh: oh,
                          onTap: notifier.toggleSkipSilence,
                          onLongPress: () =>
                              SkipSilenceSettingsSheet.show(context),
                        ),
                      ),
                      Expanded(
                        child: _PrimaryDeckTile(
                          key: const ValueKey('full_audio_queue_btn'),
                          icon: Icons.queue_music_rounded,
                          label: '${audioState.queueLength}',
                          labelTextDirection: TextDirection.ltr,
                          tooltip: l10n.audioQueueTitle,
                          accent: accent,
                          oh: oh,
                          onTap: () => AudioQueueSheet.show(
                            context,
                            engineFactory: widget.engineFactory,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Tier 2: Uniform 2×4 Pro Tools Console — every tool gets a
                // comfortable >=44dp touch target + clear icon & label with
                // zero cramped 30dp slots and zero jagged wrapping.
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: oh.surfaceCard.withValues(alpha: isDark ? 0.72 : 0.9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: oh.borderHairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('full_audio_tune_btn'),
                              icon: Icons.tune_rounded,
                              label: audioState.crossfadeDurationSec > 0
                                  ? Formatters.ltrIsolate(
                                      '${audioState.crossfadeDurationSec}s',
                                    )
                                  : (hasNormActive &&
                                          audioState.activeTrackGainDb != null
                                      ? Formatters.ltrIsolate(
                                          AudioTuneSheet.formatDb(
                                            audioState.activeTrackGainDb!,
                                          ),
                                        )
                                      : l10n.audioConsoleTune),
                              tooltip: l10n.audioTuneTitle,
                              active: audioState.crossfadeDurationSec > 0 ||
                                  hasNormActive,
                              accent: accent,
                              oh: oh,
                              onTap: () => AudioTuneSheet.show(context),
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('full_audio_speed_pitch_btn'),
                              icon: Icons.music_note_rounded,
                              label: (audioState.pitch - 1.0).abs() >= 0.01
                                  ? Formatters.ltrIsolate(
                                      '${AudioSpeedPitchSheet.formatSemitones(audioState.pitch)} st',
                                    )
                                  : l10n.audioConsolePitch,
                              tooltip: l10n.audioPitchLabel,
                              active: (audioState.pitch - 1.0).abs() >= 0.01 ||
                                  audioState.activeFolderSpeedSource,
                              accent: accent,
                              oh: oh,
                              onTap: () => AudioSpeedPitchSheet.show(context),
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('full_audio_sleep_btn'),
                              icon: Icons.bedtime_rounded,
                              label: sleepLabel ?? l10n.audioConsoleSleep,
                              tooltip: sleepLabel != null
                                  ? '${l10n.audioSleepTimerTitle} · $sleepLabel'
                                  : l10n.audioSleepTimerTitle,
                              active: audioState.hasSleepTimer,
                              accent: accent,
                              oh: oh,
                              onTap: widget.onOpenSleepTimer ??
                                  () => showAudioSleepTimerSheet(context),
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('full_audio_bookmarks_btn'),
                              icon: Icons.bookmark_add_rounded,
                              label: l10n.toolsTabBookmarks,
                              tooltip: l10n.audioBookmarksTitle,
                              accent: accent,
                              oh: oh,
                              onTap: () => AudioBookmarksSheet.show(
                                context,
                                track: track,
                                followActiveTrack: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 10,
                        endIndent: 10,
                        color: oh.borderHairline.withValues(alpha: 0.7),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('audio_player_tags_btn'),
                              icon: Icons.label_outline_rounded,
                              label: l10n.audioConsoleTags,
                              tooltip: l10n.mediaActionEditTags,
                              accent: accent,
                              oh: oh,
                              onTap: () => _openTagEditor(track, notifier),
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('audio_player_cut_btn'),
                              icon: Icons.content_cut_rounded,
                              label: l10n.audioConsoleCut,
                              tooltip: l10n.mediaActionCutAudio,
                              accent: accent,
                              oh: oh,
                              onTap: () => _openAudioCutter(track, notifier),
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('audio_ab_set_a_btn'),
                              icon: Icons.looks_one_outlined,
                              label: l10n.audioAbSetA,
                              tooltip: l10n.audioAbSetA,
                              active: ab.pointAMs != null,
                              accent: accent,
                              oh: oh,
                              onTap: notifier.setAbPointA,
                            ),
                          ),
                          Expanded(
                            child: _UtilityRailBtn(
                              key: const ValueKey('audio_ab_set_b_btn'),
                              icon: Icons.looks_two_outlined,
                              label: l10n.audioAbSetB,
                              tooltip: l10n.audioAbSetB,
                              active: ab.pointBMs != null,
                              accent: accent,
                              oh: oh,
                              onTap: notifier.setAbPointB,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      key: const ValueKey('full_audio_player_sheet_root'),
      height: MediaQuery.sizeOf(context).height * 0.94,
      decoration: BoxDecoration(
        color: oh.background,
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.68),
          radius: 0.95,
          colors: [
            Color.alphaBlend(
              accent.withValues(alpha: isDark ? 0.18 : 0.09),
              oh.background,
            ),
            oh.background,
          ],
          stops: const [0.0, 0.72],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: oh.borderHairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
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
                        Builder(
                          builder: (_) {
                            final albumHeader = track.album.trim().isNotEmpty
                                ? track.album.trim()
                                : l10n.audioLocalAlbumDefault;
                            return Text(
                              albumHeader,
                              textDirection: !_rtlCharRegex.hasMatch(albumHeader)
                                  ? TextDirection.ltr
                                  : null,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: oh.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.3,
                              ),
                            );
                          },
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
                        tooltip: isFav
                            ? l10n.audioRemoveFavorite
                            : l10n.audioAddFavorite,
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
                      if (val == 'view_cover') {
                        final meta = ref
                            .read(extendedMetadataProvider)
                            .audioFor(track.contentUri);
                        _openCoverViewer(track, meta);
                      } else if (val == 'edit_tags') {
                        unawaited(_openTagEditor(track, notifier));
                      } else if (val == 'cut_audio') {
                        unawaited(_openAudioCutter(track, notifier));
                      } else if (val == 'cover') {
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
                      }
                    },
                    itemBuilder: (ctx) {
                      return [
                        PopupMenuItem(
                          value: 'view_cover',
                          child: Row(
                            children: [
                              Icon(Icons.zoom_in_rounded,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.mediaActionViewCover,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: oh.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit_tags',
                          child: Row(
                            children: [
                              Icon(Icons.label_outline_rounded,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.mediaActionEditTags,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: oh.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'cut_audio',
                          child: Row(
                            children: [
                              Icon(Icons.content_cut_rounded,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.mediaActionCutAudio,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: oh.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'cover',
                          child: Row(
                            children: [
                              Icon(Icons.image_outlined,
                                  size: 18, color: accent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.audioSetCustomCover,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: oh.textPrimary),
                                ),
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
                              Expanded(
                                child: Text(
                                  l10n.audioFavoriteCategoriesTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: oh.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ];
                    },
                  ),
                ],
              ),

              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWideLandscape = constraints.maxWidth >= 560 &&
                        constraints.maxWidth > constraints.maxHeight;
                    if (isWideLandscape) {
                      final maxLandscapeArt = math.min(
                        300.0,
                        math.max(56.0, constraints.maxHeight - 8.0),
                      );
                      final minLandscapeArt = math.min(140.0, maxLandscapeArt);
                      final artSide = math.min(
                        constraints.maxHeight * 0.82,
                        constraints.maxWidth * 0.38,
                      ).clamp(minLandscapeArt, maxLandscapeArt);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 20),
                            child: SizedBox(
                              width: artSide,
                              height: artSide,
                              child: buildArtwork(artSide),
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: buildLowerControls(),
                            ),
                          ),
                        ],
                      );
                    }

                    // Portrait flagship layout: dynamically reserves exact
                    // lower control height (including active status pills and
                    // 2x4 Pro Tools Console) so Album Art stays commanding
                    // while every control remains 100% visible with zero dead
                    // void or clipped bottom rail.
                    final textScale =
                        (MediaQuery.textScalerOf(context).scale(14.0) / 14.0)
                            .clamp(1.0, 2.2);
                    final hasStatusStrip = hasAbAny || sleepLabel != null;
                    final likelyTwoLineTitle = track.title.trim().length > 28;
                    final reservedLower = (likelyTwoLineTitle ? 426.0 : 398.0) +
                        (hasStatusStrip ? 38.0 : 0.0) +
                        ((textScale - 1.0) * 76.0);
                    final maxByHeight = constraints.maxHeight - reservedLower;
                    final maxByWidth =
                        (constraints.maxWidth - 20.0).clamp(140.0, 320.0);
                    final minArt =
                        constraints.maxHeight < 540 ? 84.0 : 144.0;
                    final artSize =
                        math.min(maxByHeight, maxByWidth).clamp(minArt, 320.0);

                    return CustomScrollView(
                      physics: const ClampingScrollPhysics(),
                      slivers: [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Spacer(),
                              Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: SizedBox(
                                    width: artSize,
                                    height: artSize,
                                    child: buildArtwork(artSize),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              buildLowerControls(),
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullPlayerSeekBar extends StatefulWidget {
  const _FullPlayerSeekBar({
    required this.positionNotifier,
    required this.effectiveDurMs,
    required this.accent,
    required this.oh,
    required this.onSeekTo,
  });

  final ValueNotifier<int> positionNotifier;
  final int effectiveDurMs;
  final Color accent;
  final OHThemeColors oh;
  final ValueChanged<int> onSeekTo;

  @override
  State<_FullPlayerSeekBar> createState() => _FullPlayerSeekBarState();
}

class _FullPlayerSeekBarState extends State<_FullPlayerSeekBar> {
  static const int _quantizeSteps = 500;
  bool _isScrubbing = false;
  double _scrubFraction = 0.0;
  bool _showRemaining = false;
  int _quantizedPosMs = 0;
  int _lastSec = -1;
  int _lastStep = -1;

  @override
  void initState() {
    super.initState();
    _quantizedPosMs = widget.positionNotifier.value;
    _syncBuckets(_quantizedPosMs);
    widget.positionNotifier.addListener(_onPosTick);
  }

  @override
  void didUpdateWidget(covariant _FullPlayerSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onPosTick);
      widget.positionNotifier.addListener(_onPosTick);
    }
    _quantizedPosMs = widget.positionNotifier.value;
    _syncBuckets(_quantizedPosMs);
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onPosTick);
    super.dispose();
  }

  void _syncBuckets(int ms) {
    final safeDur = widget.effectiveDurMs > 0 ? widget.effectiveDurMs : 1;
    _lastSec = ms ~/ 1000;
    _lastStep = ((ms * _quantizeSteps) ~/ safeDur).clamp(0, _quantizeSteps);
  }

  void _onPosTick() {
    if (_isScrubbing || !mounted) return;
    final ms = widget.positionNotifier.value;
    final safeDur = widget.effectiveDurMs > 0 ? widget.effectiveDurMs : 1;
    final sec = ms ~/ 1000;
    final step = ((ms * _quantizeSteps) ~/ safeDur).clamp(0, _quantizeSteps);
    if (sec != _lastSec || step != _lastStep) {
      _lastSec = sec;
      _lastStep = step;
      setState(() => _quantizedPosMs = ms);
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveDurMs = widget.effectiveDurMs;
    final posMs = _quantizedPosMs;
    final safeDur = effectiveDurMs > 0 ? effectiveDurMs : 1;
    final currentFrac = (posMs / safeDur).clamp(0.0, 1.0);
    final displayFrac = _isScrubbing ? _scrubFraction : currentFrac;
    final displayPosMs =
        _isScrubbing ? (displayFrac * effectiveDurMs).round() : posMs;
    final remainingMs =
        (effectiveDurMs - displayPosMs).clamp(0, effectiveDurMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              thumbColor: widget.oh.textPrimary,
              activeTrackColor: widget.accent,
              inactiveTrackColor: widget.oh.borderHairline,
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
                final target = (frac * effectiveDurMs).round();
                setState(() {
                  _isScrubbing = false;
                  _quantizedPosMs = target;
                  _syncBuckets(target);
                });
                widget.onSeekTo(target);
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
                    color: widget.oh.textMuted,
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
                            : Formatters.formatDurationMs(effectiveDurMs),
                      ),
                      style: TextStyle(
                        color: widget.oh.textMuted,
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
    this.tooltip,
    this.activeDot = false,
    this.dotKey,
    this.dotColor,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color color;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool activeDot;
  final Key? dotKey;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final button = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: iconSize,
                color: enabled ? color : color.withValues(alpha: 0.35),
              ),
              if (activeDot)
                Positioned(
                  bottom: 3,
                  child: Container(
                    key: dotKey,
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dotColor ?? color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

class _PrimaryDeckTile extends StatelessWidget {
  const _PrimaryDeckTile({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    this.labelTextDirection,
    this.active = false,
    required this.accent,
    required this.oh,
    required this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final TextDirection? labelTextDirection;
  final bool active;
  final Color accent;
  final OHThemeColors oh;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fg = active ? accent : oh.textPrimary;
    final subFg = active ? accent : oh.textSecondary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? accent.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textDirection: labelTextDirection,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: subFg,
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UtilityRailBtn extends StatelessWidget {
  const _UtilityRailBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    this.active = false,
    required this.accent,
    required this.oh,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool active;
  final Color accent;
  final OHThemeColors oh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? accent : oh.textSecondary;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: active ? accent.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: fg,
                        fontSize: 10,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive Spotify-style inline Live Lyrics card that swaps directly into
/// the Hero Artwork stage when the user taps the album cover.
class _InlineLiveLyricsCard extends ConsumerStatefulWidget {
  const _InlineLiveLyricsCard({
    super.key,
    required this.track,
    required this.positionNotifier,
    required this.effectiveDurMs,
    required this.accent,
    required this.oh,
    required this.isDark,
    required this.onSeekMs,
    required this.onBackToArtwork,
    required this.onHideCoverLyrics,
    required this.onExpandFullLyrics,
  });

  final AudioItem track;
  final ValueNotifier<int> positionNotifier;
  final int effectiveDurMs;
  final Color accent;
  final OHThemeColors oh;
  final bool isDark;
  final ValueChanged<int> onSeekMs;
  final VoidCallback onBackToArtwork;
  final VoidCallback onHideCoverLyrics;
  final VoidCallback onExpandFullLyrics;

  @override
  ConsumerState<_InlineLiveLyricsCard> createState() =>
      _InlineLiveLyricsCardState();
}

class _InlineLiveLyricsCardState extends ConsumerState<_InlineLiveLyricsCard> {
  static final RegExp _rtlCharRegex = RegExp(r'[\u0590-\u08FF]');

  final ScrollController _scrollCtrl = ScrollController();
  final GlobalKey _activeInlineLineKey = GlobalKey();
  Timer? _cooldownTimer;
  bool _pauseAutoScroll = false;
  int _lastScrolledIdx = -1;
  int _scrollRetryCount = 0;
  int _activeLineIdx = -1;
  int _activeWordIdx = -1;
  String? _cachedPlainText;
  int _cachedPlainDurMs = -1;
  List<String> _cachedPlainLines = const [];
  List<int> _cachedPlainEstTs = const [];

  ({List<String> lines, List<int> estTs}) _plainTimelineFor(
    AudioLyricsDocument doc,
  ) {
    if (doc.isSynced || doc.isEmpty) {
      return const (lines: <String>[], estTs: <int>[]);
    }
    if (_cachedPlainText != doc.plainText ||
        _cachedPlainDurMs != widget.effectiveDurMs) {
      _cachedPlainText = doc.plainText;
      _cachedPlainDurMs = widget.effectiveDurMs;
      _cachedPlainLines = doc.editableTextLines;
      _cachedPlainEstTs = LrcParser.estimatePlainLineTimestamps(
        _cachedPlainLines,
        widget.effectiveDurMs,
      );
    }
    return (lines: _cachedPlainLines, estTs: _cachedPlainEstTs);
  }

  @override
  void initState() {
    super.initState();
    widget.positionNotifier.addListener(_onPositionTick);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(audioLyricsProvider.notifier).loadLyricsForTrack(widget.track);
    });
  }

  @override
  void didUpdateWidget(covariant _InlineLiveLyricsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onPositionTick);
      widget.positionNotifier.addListener(_onPositionTick);
    }
    if (oldWidget.track.contentUri != widget.track.contentUri) {
      _cooldownTimer?.cancel();
      _lastScrolledIdx = -1;
      _scrollRetryCount = 0;
      _activeLineIdx = -1;
      _activeWordIdx = -1;
      _pauseAutoScroll = false;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0.0);
      }
      unawaited(
        ref.read(audioLyricsProvider.notifier).loadLyricsForTrack(widget.track),
      );
    }
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onPositionTick);
    _cooldownTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onPositionTick() {
    if (!mounted) return;
    final doc = ref
            .read(audioLyricsProvider)
            .documentFor(widget.track.contentUri) ??
        AudioLyricsDocument.empty;
    if (doc.isEmpty) return;
    final posMs = widget.positionNotifier.value;
    if (doc.isSynced) {
      final nextIdx = LrcParser.activeLineIndex(doc, posMs);
      final nextWordIdx = (nextIdx >= 0 &&
              nextIdx < doc.lines.length &&
              doc.lines[nextIdx].hasWordTimings)
          ? LrcParser.activeWordIndex(
              doc.lines[nextIdx],
              posMs,
              offsetMs: doc.offsetMs,
            )
          : -1;
      if (nextIdx != _activeLineIdx || nextWordIdx != _activeWordIdx) {
        setState(() {
          _activeLineIdx = nextIdx;
          _activeWordIdx = nextWordIdx;
        });
      }
      return;
    }

    final plain = _plainTimelineFor(doc);
    if (plain.estTs.isEmpty) return;
    final nextIdx = LrcParser.activePlainLineIndex(plain.estTs, posMs);
    if (nextIdx != _activeLineIdx) {
      setState(() {
        _activeLineIdx = nextIdx;
        _activeWordIdx = -1;
      });
    }
  }

  void _pauseAutoScrollTemporarily() {
    _pauseAutoScroll = true;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      _pauseAutoScroll = false;
      _lastScrolledIdx = -1;
      _scrollRetryCount = 0;
      if (_activeLineIdx >= 0) {
        _autoScrollTo(_activeLineIdx, force: true);
      }
    });
  }

  void _autoScrollTo(int activeIdx, {bool force = false}) {
    if (_pauseAutoScroll || activeIdx < 0) return;
    if (!force && activeIdx == _lastScrolledIdx) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pauseAutoScroll) return;
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      final activeCtx = _activeInlineLineKey.currentContext;
      if (activeCtx != null) {
        _lastScrolledIdx = activeIdx;
        _scrollRetryCount = 0;
        Scrollable.ensureVisible(
          activeCtx,
          alignment: 0.34,
          duration:
              disableAnim ? Duration.zero : const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      if (_scrollCtrl.hasClients && _scrollCtrl.position.maxScrollExtent > 0) {
        _lastScrolledIdx = activeIdx;
        _scrollRetryCount = 0;
        final maxExtent = _scrollCtrl.position.maxScrollExtent;
        final viewport = _scrollCtrl.position.viewportDimension;
        const estRowHeight = 48.0;
        final target =
            (activeIdx * estRowHeight - viewport * 0.34).clamp(0.0, maxExtent);
        if (disableAnim) {
          _scrollCtrl.jumpTo(target);
        } else {
          _scrollCtrl.animateTo(
            target,
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
          );
        }
        return;
      }
      if (_scrollRetryCount < 3) {
        _scrollRetryCount++;
        _autoScrollTo(activeIdx, force: true);
      }
    });
  }

  Widget _buildInlineWordText({
    required AudioLyricsDocument doc,
    required int lineIndex,
    required LyricLine line,
    required bool isActive,
    required bool isRtlLine,
    required bool isDark,
    required OHThemeColors oh,
    required Color accent,
    required Color fallbackColor,
    required int posMs,
  }) {
    final activeWordIdx = isActive
        ? LrcParser.activeWordIndex(line, posMs, offsetMs: doc.offsetMs)
        : -1;
    final brightColor = isDark ? Colors.white : oh.textPrimary;
    final pendingColor = oh.textPrimary.withValues(alpha: isDark ? 0.48 : 0.52);

    return Directionality(
      textDirection: isRtlLine ? TextDirection.rtl : TextDirection.ltr,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (var w = 0; w < line.words.length; w++)
            Builder(
              builder: (_) {
                final isCurrentWord = isActive && w == activeWordIdx;
                final isSungWord = isActive && w <= activeWordIdx;
                return InkWell(
                  key: ValueKey('inline_lyric_line_${lineIndex}_word_$w'),
                  borderRadius: BorderRadius.circular(5),
                  onTap: () {
                    final word = line.words[w];
                    final maxSeek = widget.effectiveDurMs > 0
                        ? widget.effectiveDurMs
                        : math.max(word.timestampMs, 0);
                    final seekMs =
                        (word.timestampMs - doc.offsetMs).clamp(0, maxSeek);
                    _cooldownTimer?.cancel();
                    _pauseAutoScroll = false;
                    _activeLineIdx = lineIndex;
                    _activeWordIdx = w;
                    _lastScrolledIdx = -1;
                    _scrollRetryCount = 0;
                    widget.onSeekMs(seekMs);
                    setState(() {});
                    _autoScrollTo(lineIndex, force: true);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isCurrentWord
                          ? accent.withValues(alpha: isDark ? 0.28 : 0.18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      line.words[w].text,
                      textDirection:
                          isRtlLine ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(
                        color: !isActive
                            ? fallbackColor
                            : (isSungWord ? brightColor : pendingColor),
                        fontSize: isActive ? 17.5 : 15.5,
                        fontWeight: (isActive && isSungWord)
                            ? FontWeight.w800
                            : FontWeight.w700,
                        height: 1.38,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = widget.oh;
    final accent = widget.accent;
    final isDark = widget.isDark;
    final bgColor = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.14 : 0.08),
      oh.surfaceCard,
    );
    final lyricsState = ref.watch(audioLyricsProvider);
    final doc = lyricsState.documentFor(widget.track.contentUri) ??
        AudioLyricsDocument.empty;
    final isLoading = lyricsState.isLoading(widget.track.contentUri);
    final posMs = widget.positionNotifier.value;
    final plain = _plainTimelineFor(doc);
    final plainLines = plain.lines;
    final plainEstTs = plain.estTs;
    final activeIdx = doc.isSynced
        ? LrcParser.activeLineIndex(doc, posMs)
        : LrcParser.activePlainLineIndex(plainEstTs, posMs);
    _activeLineIdx = activeIdx;
    if (activeIdx >= 0) {
      _autoScrollTo(activeIdx);
    }

    return Container(
      key: const ValueKey('audio_player_inline_lyrics_card'),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: oh.borderHairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Compact floating top bar: back-to-cover + expand to full Spotify view
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
            child: Row(
              children: [
                Material(
                  color: oh.textPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(50),
                  child: InkWell(
                    key: const ValueKey('audio_inline_lyrics_back_cover_btn'),
                    borderRadius: BorderRadius.circular(50),
                    onTap: widget.onBackToArtwork,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 40,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.album_rounded,
                              size: 15,
                              color: oh.textPrimary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.audioLyricsTitle,
                              style: TextStyle(
                                color: oh.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Tooltip(
                  message: l10n.audioLyricsHideTooltip,
                  child: Semantics(
                    button: true,
                    label: l10n.audioLyricsHideTooltip,
                    child: Material(
                      color: oh.textPrimary.withValues(alpha: 0.09),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const ValueKey('audio_inline_lyrics_hide_btn'),
                        customBorder: const CircleBorder(),
                        onTap: widget.onHideCoverLyrics,
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.visibility_off_rounded,
                            size: 16,
                            color: oh.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: l10n.audioLyricsExpandTooltip,
                  child: Material(
                    color: oh.textPrimary.withValues(alpha: 0.09),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const ValueKey('audio_inline_lyrics_expand_btn'),
                      customBorder: const CircleBorder(),
                      onTap: widget.onExpandFullLyrics,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.open_in_full_rounded,
                          size: 16,
                          color: oh.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Synced / Plain / Empty Lyrics Stage
          Expanded(
            child: isLoading && doc.isEmpty
                ? Center(child: CircularProgressIndicator(color: accent))
                : doc.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lyrics_outlined,
                                size: 30,
                                color: oh.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.audioLyricsEmpty,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: oh.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor:
                                      OHTheme.contrastSafeOnColor(accent),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                ),
                                onPressed: widget.onExpandFullLyrics,
                                icon: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  l10n.audioLyricsEditAction,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (_, constraints) {
                          final vh = constraints.maxHeight;
                          final topPad = (vh * 0.16).clamp(12.0, 56.0);
                          final bottomPad = (vh * 0.34).clamp(24.0, 110.0);
                          final lineCount = doc.isSynced
                              ? doc.lines.length
                              : plainLines.length;

                          Widget buildInlineLine(int idx) {
                            final isActive = idx == activeIdx;
                            final isPast = activeIdx >= 0 && idx < activeIdx;
                            final textColor = isActive
                                ? (isDark ? Colors.white : oh.textPrimary)
                                : isPast
                                    ? oh.textPrimary.withValues(
                                        alpha: isDark ? 0.34 : 0.42,
                                      )
                                    : oh.textPrimary.withValues(
                                        alpha: isDark ? 0.70 : 0.74,
                                      );

                            if (doc.isSynced) {
                              final line = doc.lines[idx];
                              final isRtlLine =
                                  _rtlCharRegex.hasMatch(line.text);
                              final displayMs = math.max(
                                0,
                                line.timestampMs - doc.offsetMs,
                              );
                              return InkWell(
                                key: isActive ? _activeInlineLineKey : null,
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  final maxSeek = widget.effectiveDurMs > 0
                                      ? widget.effectiveDurMs
                                      : math.max(line.timestampMs, 0);
                                  final seekMs =
                                      (line.timestampMs - doc.offsetMs)
                                          .clamp(0, maxSeek);
                                  _cooldownTimer?.cancel();
                                  _pauseAutoScroll = false;
                                  _activeLineIdx = idx;
                                  _lastScrolledIdx = -1;
                                  _scrollRetryCount = 0;
                                  setState(() {});
                                  _autoScrollTo(idx, force: true);
                                  widget.onSeekMs(seekMs);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                    horizontal: 8,
                                  ),
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  decoration: isActive
                                      ? BoxDecoration(
                                          color: accent.withValues(
                                            alpha: isDark ? 0.16 : 0.10,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        )
                                      : null,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      if (isActive)
                                        Container(
                                          width: 3,
                                          height: 18,
                                          margin:
                                              const EdgeInsetsDirectional.only(
                                            end: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent,
                                            borderRadius:
                                                BorderRadius.circular(3),
                                          ),
                                        ),
                                      Expanded(
                                        child: line.hasWordTimings
                                            ? _buildInlineWordText(
                                                doc: doc,
                                                lineIndex: idx,
                                                line: line,
                                                isActive: isActive,
                                                isRtlLine: isRtlLine,
                                                isDark: isDark,
                                                oh: oh,
                                                accent: accent,
                                                fallbackColor: textColor,
                                                posMs: posMs,
                                              )
                                            : AnimatedDefaultTextStyle(
                                                duration: const Duration(
                                                  milliseconds: 180,
                                                ),
                                                curve: Curves.easeOutCubic,
                                                style: TextStyle(
                                                  color: textColor,
                                                  fontSize:
                                                      isActive ? 17.5 : 15.5,
                                                  fontWeight: isActive
                                                      ? FontWeight.w800
                                                      : FontWeight.w700,
                                                  height: 1.38,
                                                ),
                                                child: Text(
                                                  line.text.isEmpty
                                                      ? '• • •'
                                                      : line.text,
                                                  textDirection: isRtlLine
                                                      ? TextDirection.rtl
                                                      : TextDirection.ltr,
                                                  textAlign: TextAlign.start,
                                                ),
                                              ),
                                      ),
                                      if (isActive)
                                        Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                            start: 6,
                                          ),
                                          child: Text(
                                            Formatters.ltrIsolate(
                                              Formatters.formatDurationMs(
                                                displayMs,
                                              ),
                                            ),
                                            style: TextStyle(
                                              color: accent,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            // Plain unsynced lyrics with live estimated sync + tap-to-seek
                            final text = plainLines[idx];
                            final hasEst = idx < plainEstTs.length;
                            final isRtlLine = _rtlCharRegex.hasMatch(text);
                            return InkWell(
                              key: isActive ? _activeInlineLineKey : null,
                              borderRadius: BorderRadius.circular(10),
                              onTap: hasEst
                                  ? () {
                                      final seekMs = widget.effectiveDurMs > 0
                                          ? plainEstTs[idx]
                                              .clamp(0, widget.effectiveDurMs)
                                          : plainEstTs[idx];
                                      _cooldownTimer?.cancel();
                                      _pauseAutoScroll = false;
                                      _activeLineIdx = idx;
                                      _lastScrolledIdx = -1;
                                      _scrollRetryCount = 0;
                                      setState(() {});
                                      _autoScrollTo(idx, force: true);
                                      widget.onSeekMs(seekMs);
                                    }
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 8,
                                ),
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                decoration: isActive
                                    ? BoxDecoration(
                                        color: accent.withValues(
                                          alpha: isDark ? 0.16 : 0.10,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      )
                                    : null,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    if (isActive)
                                      Container(
                                        width: 3,
                                        height: 18,
                                        margin:
                                            const EdgeInsetsDirectional.only(
                                          end: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent,
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                      ),
                                    Expanded(
                                      child: AnimatedDefaultTextStyle(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: isActive ? 17.0 : 15.0,
                                          fontWeight: isActive
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                          height: 1.4,
                                        ),
                                        child: Text(
                                          text,
                                          textDirection: isRtlLine
                                              ? TextDirection.rtl
                                              : TextDirection.ltr,
                                          textAlign: TextAlign.start,
                                        ),
                                      ),
                                    ),
                                    if (isActive && hasEst)
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                          start: 6,
                                        ),
                                        child: Text(
                                          Formatters.ltrIsolate(
                                            '~${Formatters.formatDurationMs(plainEstTs[idx])}',
                                          ),
                                          style: TextStyle(
                                            color: accent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }

                          return Stack(
                            children: [
                              NotificationListener<ScrollNotification>(
                                onNotification: (n) {
                                  if ((n is ScrollStartNotification &&
                                          n.dragDetails != null) ||
                                      (n is ScrollUpdateNotification &&
                                          n.dragDetails != null)) {
                                    _pauseAutoScrollTemporarily();
                                  }
                                  return false;
                                },
                                child: lineCount <= 320
                                    ? SingleChildScrollView(
                                        controller: _scrollCtrl,
                                        padding: EdgeInsets.fromLTRB(
                                          12,
                                          topPad,
                                          12,
                                          bottomPad,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            for (var i = 0; i < lineCount; i++)
                                              buildInlineLine(i),
                                          ],
                                        ),
                                      )
                                    : ListView.builder(
                                        controller: _scrollCtrl,
                                        addAutomaticKeepAlives: false,
                                        padding: EdgeInsets.fromLTRB(
                                          12,
                                          topPad,
                                          12,
                                          bottomPad,
                                        ),
                                        itemCount: lineCount,
                                        itemBuilder: (_, idx) =>
                                            buildInlineLine(idx),
                                      ),
                              ),
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 18,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          bgColor,
                                          bgColor.withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 24,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          bgColor,
                                          bgColor.withValues(alpha: 0),
                                        ],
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
        ],
      ),
    );
  }
}

/// Always-visible compact frosted Live Lyrics Mini-Box anchored on the lower
/// portion of the Hero Artwork inside `FullAudioPlayerSheet` so users see
/// live rising, highlighted lyrics immediately while playing without opening
/// the full-screen lyrics sheet.
class _OuterLiveLyricsMiniBox extends ConsumerStatefulWidget {
  const _OuterLiveLyricsMiniBox({
    required this.track,
    required this.positionNotifier,
    required this.effectiveDurMs,
    required this.accent,
    required this.compact,
    required this.onFlipInline,
    required this.onHideCoverLyrics,
    required this.onExpandFullLyrics,
  });

  final AudioItem track;
  final ValueNotifier<int> positionNotifier;
  final int effectiveDurMs;
  final Color accent;
  final bool compact;
  final VoidCallback onFlipInline;
  final VoidCallback onHideCoverLyrics;
  final VoidCallback onExpandFullLyrics;

  @override
  ConsumerState<_OuterLiveLyricsMiniBox> createState() =>
      _OuterLiveLyricsMiniBoxState();
}

class _OuterLiveLyricsMiniBoxState
    extends ConsumerState<_OuterLiveLyricsMiniBox> {
  static final RegExp _rtlCharRegex = RegExp(r'[\u0590-\u08FF]');

  int _activeLineIdx = -1;
  int _activeWordIdx = -1;
  String? _cachedPlainText;
  int _cachedPlainDurMs = -1;
  List<String> _cachedPlainLines = const [];
  List<int> _cachedPlainEstTs = const [];

  ({List<String> lines, List<int> estTs}) _plainTimelineFor(
    AudioLyricsDocument doc,
  ) {
    if (doc.isSynced || doc.isEmpty) {
      return const (lines: <String>[], estTs: <int>[]);
    }
    if (_cachedPlainText != doc.plainText ||
        _cachedPlainDurMs != widget.effectiveDurMs) {
      _cachedPlainText = doc.plainText;
      _cachedPlainDurMs = widget.effectiveDurMs;
      _cachedPlainLines = doc.editableTextLines;
      _cachedPlainEstTs = LrcParser.estimatePlainLineTimestamps(
        _cachedPlainLines,
        widget.effectiveDurMs,
      );
    }
    return (lines: _cachedPlainLines, estTs: _cachedPlainEstTs);
  }

  @override
  void initState() {
    super.initState();
    widget.positionNotifier.addListener(_onPositionTick);
  }

  @override
  void didUpdateWidget(covariant _OuterLiveLyricsMiniBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onPositionTick);
      widget.positionNotifier.addListener(_onPositionTick);
    }
    if (oldWidget.track.contentUri != widget.track.contentUri) {
      _activeLineIdx = -1;
      _activeWordIdx = -1;
      _cachedPlainText = null;
      _cachedPlainDurMs = -1;
    }
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onPositionTick);
    super.dispose();
  }

  void _onPositionTick() {
    if (!mounted) return;
    final doc = ref
            .read(audioLyricsProvider)
            .documentFor(widget.track.contentUri) ??
        AudioLyricsDocument.empty;
    if (doc.isEmpty) return;
    final posMs = widget.positionNotifier.value;
    if (doc.isSynced) {
      final nextIdx = LrcParser.activeLineIndex(doc, posMs);
      final nextWordIdx = (nextIdx >= 0 &&
              nextIdx < doc.lines.length &&
              doc.lines[nextIdx].hasWordTimings)
          ? LrcParser.activeWordIndex(
              doc.lines[nextIdx],
              posMs,
              offsetMs: doc.offsetMs,
            )
          : -1;
      if (nextIdx != _activeLineIdx || nextWordIdx != _activeWordIdx) {
        setState(() {
          _activeLineIdx = nextIdx;
          _activeWordIdx = nextWordIdx;
        });
      }
      return;
    }

    final plain = _plainTimelineFor(doc);
    if (plain.estTs.isEmpty) return;
    final nextIdx = LrcParser.activePlainLineIndex(plain.estTs, posMs);
    if (nextIdx != _activeLineIdx) {
      setState(() {
        _activeLineIdx = nextIdx;
        _activeWordIdx = -1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final doc = ref.watch(
          audioLyricsProvider.select(
            (s) => s.documentFor(widget.track.contentUri),
          ),
        ) ??
        AudioLyricsDocument.empty;
    if (doc.isEmpty) return const SizedBox.shrink();

    final posMs = widget.positionNotifier.value;
    final plain = _plainTimelineFor(doc);
    final lines = doc.isSynced
        ? doc.lines.map((l) => l.text).toList(growable: false)
        : plain.lines;
    if (lines.isEmpty) return const SizedBox.shrink();

    final activeIdx = doc.isSynced
        ? LrcParser.activeLineIndex(doc, posMs)
        : LrcParser.activePlainLineIndex(plain.estTs, posMs);
    _activeLineIdx = activeIdx;

    final isIntro = activeIdx < 0;
    final primaryIdx = isIntro ? 0 : activeIdx.clamp(0, lines.length - 1);
    final primaryText =
        lines[primaryIdx].trim().isEmpty ? '• • •' : lines[primaryIdx].trim();
    final nextText = (primaryIdx + 1 < lines.length &&
            lines[primaryIdx + 1].trim().isNotEmpty)
        ? lines[primaryIdx + 1].trim()
        : null;
    final isRtlPrimary = _rtlCharRegex.hasMatch(primaryText);
    final isRtlNext = nextText != null && _rtlCharRegex.hasMatch(nextText);
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final activeSyncedLine =
        (!isIntro && doc.isSynced && primaryIdx < doc.lines.length)
            ? doc.lines[primaryIdx]
            : null;
    final activeWordIdx =
        (activeSyncedLine != null && activeSyncedLine.hasWordTimings)
            ? LrcParser.activeWordIndex(
                activeSyncedLine,
                posMs,
                offsetMs: doc.offsetMs,
              )
            : -1;
    _activeWordIdx = activeWordIdx;

    final slotKey = ValueKey('mini_lyrics_slot_$activeIdx');

    Widget buildActiveLineContent() {
      if (activeSyncedLine != null && activeSyncedLine.hasWordTimings) {
        return Directionality(
          textDirection: isRtlPrimary ? TextDirection.rtl : TextDirection.ltr,
          child: Text.rich(
            TextSpan(
              children: [
                for (var w = 0; w < activeSyncedLine.words.length; w++)
                  TextSpan(
                    text: w == 0
                        ? activeSyncedLine.words[w].text
                        : ' ${activeSyncedLine.words[w].text}',
                    style: TextStyle(
                      color: w <= activeWordIdx
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.48),
                      fontWeight: w <= activeWordIdx
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
              ],
            ),
            key: ValueKey('mini_lyrics_active_text_$primaryIdx'),
            maxLines: widget.compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: widget.compact ? 11.5 : 13.0,
              height: 1.28,
            ),
          ),
        );
      }

      return Text(
        primaryText,
        key: ValueKey('mini_lyrics_active_text_$primaryIdx'),
        textDirection: isRtlPrimary ? TextDirection.rtl : TextDirection.ltr,
        textAlign: TextAlign.start,
        maxLines: widget.compact ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isIntro
              ? Colors.white.withValues(alpha: 0.72)
              : Colors.white,
          fontSize: widget.compact ? 11.5 : 13.0,
          fontWeight: isIntro ? FontWeight.w600 : FontWeight.w800,
          height: 1.28,
        ),
      );
    }

    Widget buildHideButton({required bool compactBtn}) {
      final size = compactBtn ? 30.0 : 34.0;
      return Tooltip(
        message: l10n.audioLyricsHideTooltip,
        child: Semantics(
          button: true,
          label: l10n.audioLyricsHideTooltip,
          child: Material(
            color: Colors.white.withValues(alpha: 0.14),
            shape: const CircleBorder(),
            child: InkWell(
              key: const ValueKey('audio_mini_lyrics_hide_btn'),
              customBorder: const CircleBorder(),
              onTap: widget.onHideCoverLyrics,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  Icons.visibility_off_rounded,
                  color: Colors.white,
                  size: compactBtn ? 13 : 14,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget buildExpandButton({required bool compactBtn}) {
      final size = compactBtn ? 30.0 : 34.0;
      return Tooltip(
        message: l10n.audioLyricsExpandTooltip,
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          child: InkWell(
            key: const ValueKey('audio_mini_lyrics_expand_btn'),
            customBorder: const CircleBorder(),
            onTap: widget.onExpandFullLyrics,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                Icons.open_in_full_rounded,
                color: Colors.white,
                size: compactBtn ? 13 : 14,
              ),
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Material(
        key: const ValueKey('audio_player_live_lyrics_mini_box'),
        color: Colors.black.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onFlipInline,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              10,
              widget.compact ? 5 : 6,
              6,
              widget.compact ? 5 : 7,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: widget.accent.withValues(alpha: 0.45),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    widget.accent.withValues(alpha: 0.18),
                    const Color(0xCC0A0C12),
                  ),
                  const Color(0xDD080A10),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.compact) ...[
                  LayoutBuilder(
                    builder: (_, headerBox) {
                      final showLivePill = headerBox.maxWidth >= 200;
                      return Row(
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lyrics_rounded,
                                  color: widget.accent,
                                  size: 13,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    l10n.audioLyricsTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (showLivePill) ...[
                                  const SizedBox(width: 5),
                                  Flexible(
                                    flex: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: widget.accent
                                            .withValues(alpha: 0.24),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                      child: Text(
                                        l10n.audioLyricsLiveBadge,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: widget.accent,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          buildHideButton(compactBtn: false),
                          const SizedBox(width: 4),
                          buildExpandButton(compactBtn: false),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                ],
                AnimatedSwitcher(
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  ),
                  transitionBuilder: (child, anim) {
                    if (disableAnim) return child;
                    // Incoming child rises UP from below (+0.42 -> 0);
                    // Outgoing child reverses (1 -> 0), so begin=-0.42 glides
                    // UPWARD out the top (0 -> -0.42) without colliding!
                    final isIncoming = child.key == slotKey;
                    final slide = Tween<Offset>(
                      begin: Offset(0, isIncoming ? 0.42 : -0.42),
                      end: Offset.zero,
                    ).animate(anim);
                    return ClipRect(
                      child: FadeTransition(
                        opacity: anim,
                        child: SlideTransition(position: slide, child: child),
                      ),
                    );
                  },
                  child: Column(
                    key: slotKey,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: widget.compact ? 4 : 6,
                                vertical: widget.compact ? 2 : 4,
                              ),
                              decoration: isIntro
                                  ? null
                                  : BoxDecoration(
                                      color: widget.accent
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 3,
                                    height: widget.compact ? 13 : 16,
                                    margin: const EdgeInsetsDirectional.only(
                                      end: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isIntro
                                          ? Colors.white.withValues(alpha: 0.35)
                                          : widget.accent,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  Expanded(child: buildActiveLineContent()),
                                ],
                              ),
                            ),
                          ),
                          if (widget.compact) ...[
                            const SizedBox(width: 4),
                            buildHideButton(compactBtn: true),
                            const SizedBox(width: 4),
                            buildExpandButton(compactBtn: true),
                          ],
                        ],
                      ),
                      if (!widget.compact && nextText != null) ...[
                        const SizedBox(height: 3),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 14,
                            end: 4,
                          ),
                          child: Text(
                            nextText,
                            textDirection: isRtlNext
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            textAlign: TextAlign.start,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.56),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!widget.compact && !isIntro) ...[
                  const SizedBox(height: 5),
                  RepaintBoundary(
                    child: _MiniLyricsLineProgressBar(
                      positionNotifier: widget.positionNotifier,
                      doc: doc,
                      plainEstTs: plain.estTs,
                      activeIdx: activeIdx,
                      effectiveDurMs: widget.effectiveDurMs,
                      accent: widget.accent,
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

/// Lightweight quantized live progress bar tracking progress across the
/// currently spoken lyric line inside [_OuterLiveLyricsMiniBox].
class _MiniLyricsLineProgressBar extends StatefulWidget {
  const _MiniLyricsLineProgressBar({
    required this.positionNotifier,
    required this.doc,
    required this.plainEstTs,
    required this.activeIdx,
    required this.effectiveDurMs,
    required this.accent,
  });

  final ValueNotifier<int> positionNotifier;
  final AudioLyricsDocument doc;
  final List<int> plainEstTs;
  final int activeIdx;
  final int effectiveDurMs;
  final Color accent;

  @override
  State<_MiniLyricsLineProgressBar> createState() =>
      _MiniLyricsLineProgressBarState();
}

class _MiniLyricsLineProgressBarState
    extends State<_MiniLyricsLineProgressBar> {
  static const int _buckets = 25;
  int _bucket = 0;

  double _computeProgress(int posMs) {
    if (widget.doc.isSynced) {
      return LrcParser.computeLineProgress(
        widget.doc,
        widget.activeIdx,
        posMs,
        trackDurationMs: widget.effectiveDurMs,
      );
    }
    return LrcParser.computePlainLineProgress(
      widget.plainEstTs,
      widget.activeIdx,
      posMs,
      trackDurationMs: widget.effectiveDurMs,
    );
  }

  int _bucketFor(int posMs) =>
      (_computeProgress(posMs) * _buckets).round().clamp(0, _buckets);

  @override
  void initState() {
    super.initState();
    _bucket = _bucketFor(widget.positionNotifier.value);
    widget.positionNotifier.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _MiniLyricsLineProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onTick);
      widget.positionNotifier.addListener(_onTick);
    }
    _bucket = _bucketFor(widget.positionNotifier.value);
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final next = _bucketFor(widget.positionNotifier.value);
    if (next != _bucket) {
      setState(() => _bucket = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_bucket / _buckets).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(50),
      child: SizedBox(
        height: 2.5,
        child: LinearProgressIndicator(
          key: const ValueKey('audio_mini_lyrics_line_progress'),
          value: progress,
          backgroundColor: Colors.white.withValues(alpha: 0.14),
          valueColor: AlwaysStoppedAnimation<Color>(widget.accent),
        ),
      ),
    );
  }
}
