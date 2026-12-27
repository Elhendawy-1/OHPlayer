import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/player_action_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../../player/gestures/gesture_math.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../../player/tools/video_chapter.dart';
import 'custom_skip_controls.dart';
import 'player_controller.dart';

class HoldSpeedBanner extends StatefulWidget {
  const HoldSpeedBanner({
    super.key,
    required this.holdSpeed,
    required this.accent,
  });

  final double holdSpeed;
  final Color accent;

  @override
  State<HoldSpeedBanner> createState() => _HoldSpeedBannerState();
}

class _HoldSpeedBannerState extends State<HoldSpeedBanner> {
  late final Timer _dismiss;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    // The player owns the speed. Only dismiss the hint for this hold.
    _dismiss = Timer(const Duration(milliseconds: 1500), () {
      setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _dismiss.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final accent = widget.accent;
    final holdSpeed = widget.holdSpeed;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fast_forward_rounded, color: accent, size: 18),
          const SizedBox(width: 6),
          Text(
            l10n.holdSpeedBanner(
              Formatters.ltrIsolate(formatPlaybackSpeed(holdSpeed)),
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class GestureHudCard extends StatelessWidget {
  const GestureHudCard({
    super.key,
    required this.hud,
    required this.accent,
  });

  final GestureHudState hud;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: switch (hud) {
        BrightnessHud(:final level) => _BrightnessHudBody(
            level: level,
            accent: accent,
            extraDimLabel: l10n.hudExtraDim,
          ),
        VolumeHud(:final percent, :final isMuted) => _VolumeHudBody(
            percent: percent,
            isMuted: isMuted,
            accent: accent,
            boostLabel: l10n.hudBoost,
          ),
        SeekHud(:final targetMs, :final deltaMs) => Text(
            Formatters.ltrIsolate(
              '${Formatters.formatDurationMs(targetMs)}  '
              '(${deltaMs >= 0 ? '+' : '-'}${Formatters.formatDurationMs(deltaMs.abs())})',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ZoomHud(:final scale) => _ZoomHudBody(
            scale: scale,
            accent: accent,
          ),
        SpeedHud(:final speed) => _SpeedHudBody(
            speed: speed,
            accent: accent,
          ),
      },
    );
  }
}

class _ZoomHudBody extends StatelessWidget {
  const _ZoomHudBody({
    required this.scale,
    required this.accent,
  });

  final double scale;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final value =
        ((scale - 1.0) / (GestureMath.maxZoom - 1.0)).clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.zoom_in_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Text(
              Formatters.ltrIsolate('${(scale * 100).round()}%'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              minHeight: 4,
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeedHudBody extends StatelessWidget {
  const _SpeedHudBody({
    required this.speed,
    required this.accent,
  });

  final double speed;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final value = ((speed - 0.25) / 2.75).clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.speed_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Text(
              Formatters.ltrIsolate(formatPlaybackSpeed(speed)),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              minHeight: 4,
            ),
          ),
        ),
      ],
    );
  }
}

class _BrightnessHudBody extends StatelessWidget {
  const _BrightnessHudBody({
    required this.level,
    required this.accent,
    required this.extraDimLabel,
  });

  final double level;
  final Color accent;
  final String extraDimLabel;

  @override
  Widget build(BuildContext context) {
    final pct = (((level - GestureMath.minBrightness) /
                (GestureMath.maxBrightness - GestureMath.minBrightness)) *
            100.0)
        .round()
        .clamp(0, 100);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.brightness_6_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Text(
              level < 0
                  ? '$extraDimLabel ${Formatters.ltrIsolate('$pct%')}'
                  : Formatters.ltrIsolate('$pct%'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100.0,
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              minHeight: 4,
            ),
          ),
        ),
      ],
    );
  }
}

class _VolumeHudBody extends StatelessWidget {
  const _VolumeHudBody({
    required this.percent,
    required this.isMuted,
    required this.accent,
    required this.boostLabel,
  });

  final int percent;
  final bool isMuted;
  final Color accent;
  final String boostLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              (isMuted || percent == 0)
                  ? Icons.volume_off_rounded
                  : Icons.volume_up_rounded,
              color: accent,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              percent > 100
                  ? '${Formatters.ltrIsolate('$percent%')} $boostLabel'
                  : Formatters.ltrIsolate('$percent%'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (percent / 200.0).clamp(0.0, 1.0),
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              minHeight: 4,
            ),
          ),
        ),
      ],
    );
  }
}

class LockOverlayBadge extends StatelessWidget {
  const LockOverlayBadge({
    super.key,
    required this.lockMode,
    required this.accent,
    required this.onUnlock,
    required this.onToggleKidsLock,
  });

  final LockMode lockMode;
  final Color accent;
  final VoidCallback onUnlock;
  final VoidCallback onToggleKidsLock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isKids = lockMode == LockMode.kidsLock;
    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        onUnlock();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_open_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isKids ? l10n.kidsLockActive : l10n.screenLockActive,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.holdToUnlock,
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: isKids ? null : onToggleKidsLock,
              onLongPress: isKids
                  ? () {
                      HapticFeedback.mediumImpact();
                      onToggleKidsLock();
                    }
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isKids
                      ? accent.withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isKids ? Icons.child_care_rounded : Icons.touch_app_rounded,
                  size: 16,
                  color: isKids ? accent : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData playerActionIcon(PlayerActionButton btn, PlayerUiState state) =>
    switch (btn) {
      PlayerActionButton.lock => Icons.lock_rounded,
      PlayerActionButton.subtitles => Icons.closed_caption_rounded,
      PlayerActionButton.audioFx => Icons.graphic_eq_rounded,
      PlayerActionButton.speed => Icons.speed_rounded,
      PlayerActionButton.resize => Icons.aspect_ratio_rounded,
      PlayerActionButton.mute =>
        state.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
      PlayerActionButton.rotate => Icons.screen_rotation_rounded,
      PlayerActionButton.pip => Icons.picture_in_picture_alt_rounded,
      PlayerActionButton.backgroundAudio => Icons.headphones_rounded,
      PlayerActionButton.decoder => Icons.memory_rounded,
      PlayerActionButton.nightFilter => Icons.nightlight_round,
      PlayerActionButton.stats => Icons.query_stats_rounded,
      PlayerActionButton.tools => Icons.build_rounded,
    };

String playerActionLabel(
  PlayerActionButton btn,
  PlayerUiState state,
  AppLocalizations l10n,
) =>
    switch (btn) {
      PlayerActionButton.lock => l10n.actionLock,
      PlayerActionButton.subtitles => l10n.actionSubtitles,
      PlayerActionButton.audioFx => l10n.actionAudioFx,
      PlayerActionButton.speed =>
        Formatters.ltrIsolate(formatPlaybackSpeed(state.playbackSpeed)),
      PlayerActionButton.resize => switch (state.resizeMode.key) {
          'crop' => l10n.resizeCrop,
          'stretch' => l10n.resizeStretch,
          _ => l10n.resizeFit,
        },
      PlayerActionButton.mute => l10n.actionMute,
      PlayerActionButton.rotate => l10n.actionRotate,
      PlayerActionButton.pip => l10n.actionPip,
      PlayerActionButton.backgroundAudio => l10n.actionAudioBg,
      PlayerActionButton.decoder =>
        Formatters.ltrIsolate(state.decoderMode.shortLabel),
      PlayerActionButton.nightFilter => l10n.actionNightFilter,
      PlayerActionButton.stats => l10n.actionStats,
      PlayerActionButton.tools => l10n.actionTools,
    };

bool isPlayerActionHighlighted(PlayerActionButton btn, PlayerUiState state) =>
    switch (btn) {
      PlayerActionButton.speed => (state.playbackSpeed - 1.0).abs() > 0.01,
      PlayerActionButton.subtitles => state.externalSubtitleLabel != null ||
          state.secondarySubtitleLabel != null ||
          state.embeddedSubtitleTracks.any((t) => t.isSelected),
      PlayerActionButton.audioFx =>
        state.audioSoundMode.key != 'standard' || state.skipSilenceEnabled,
      PlayerActionButton.resize => state.resizeMode.key != 'fit',
      PlayerActionButton.mute => state.isMuted,
      PlayerActionButton.backgroundAudio => state.isBackgroundAudioActive,
      PlayerActionButton.decoder => state.decoderMode.key != 'auto_hw_plus',
      PlayerActionButton.nightFilter => state.nightVisualFilter,
      PlayerActionButton.stats => state.showStatsSheet,
      PlayerActionButton.tools => state.powerToolsTab != null ||
          state.abRepeat.isActive ||
          state.sleepTimerMode is! SleepTimerOff ||
          state.flipMode.key != 'none',
      PlayerActionButton.lock => state.isLocked,
      _ => false,
    };

String playerActionDescription(
  PlayerActionButton btn,
  AppLocalizations l10n,
) =>
    switch (btn) {
      PlayerActionButton.lock => l10n.descBtnLock,
      PlayerActionButton.subtitles => l10n.descBtnSubtitles,
      PlayerActionButton.audioFx => l10n.descBtnAudioFx,
      PlayerActionButton.speed => l10n.descBtnSpeed,
      PlayerActionButton.resize => l10n.descBtnResize,
      PlayerActionButton.mute => l10n.descBtnMute,
      PlayerActionButton.rotate => l10n.descBtnRotate,
      PlayerActionButton.pip => l10n.descBtnPip,
      PlayerActionButton.backgroundAudio => l10n.descBtnBackgroundAudio,
      PlayerActionButton.decoder => l10n.descBtnDecoder,
      PlayerActionButton.nightFilter => l10n.descBtnNightFilter,
      PlayerActionButton.stats => l10n.descBtnStats,
      PlayerActionButton.tools => l10n.descBtnTools,
    };

void showActionButtonTooltipDialog(
  BuildContext context,
  PlayerActionButton btn,
  AppLocalizations l10n,
  Color accent,
) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: OHPalette.surfaceCard,
      icon: Icon(
        playerActionIcon(btn, const PlayerUiState(title: '', contentUri: '')),
        color: accent,
      ),
      title: Text(
        playerActionLabel(
          btn,
          const PlayerUiState(title: '', contentUri: ''),
          l10n,
        ),
        style: const TextStyle(
          color: OHPalette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        playerActionDescription(btn, l10n),
        style: const TextStyle(color: OHPalette.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            l10n.tipsGotIt,
            style: TextStyle(color: accent, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class SeekbarThumbnailPreviewCard extends StatelessWidget {
  const SeekbarThumbnailPreviewCard({
    super.key,
    required this.thumbnailBytes,
    required this.positionMs,
    required this.chapters,
    required this.accent,
  });

  static const double cardWidth = 160;
  static const double frameHeight = 90;

  final Uint8List? thumbnailBytes;
  final int positionMs;
  final List<VideoChapter> chapters;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final chapterIdx =
        ChapterExtractor.findCurrentChapterIndex(chapters, positionMs);
    final rawChapterTitle =
        (chapterIdx >= 0 && chapterIdx < chapters.length)
            ? chapters[chapterIdx].title
            : null;
    final chapterMatch = rawChapterTitle == null
        ? null
        : RegExp(r'^Chapter\s+(\d+)$').firstMatch(rawChapterTitle.trim());
    final chapterTitle = chapterMatch != null
        ? l10n.chapterNumber(int.parse(chapterMatch.group(1)!))
        : rawChapterTitle;

    return Container(
      width: cardWidth,
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: cardWidth,
            height: frameHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumbnailBytes != null && thumbnailBytes!.isNotEmpty)
                  Image.memory(
                    thumbnailBytes!,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                else
                  const ColoredBox(
                    color: OHPalette.surfaceElevated,
                    child: Center(
                      child: Icon(
                        Icons.movie_rounded,
                        color: OHPalette.textMuted,
                        size: 28,
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      Formatters.ltrIsolate(
                        Formatters.formatDurationMs(positionMs),
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (chapterTitle != null && chapterTitle.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                chapterTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OHPalette.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
