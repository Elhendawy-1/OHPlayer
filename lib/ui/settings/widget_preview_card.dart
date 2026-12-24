import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/library_notifier.dart';

class ContinueWatchingWidgetPreviewCard extends ConsumerWidget {
  const ContinueWatchingWidgetPreviewCard({super.key});

  String _formatRemainingLabel(VideoItem video, AppLocalizations l10n) {
    if (video.durationMs <= 0) return '';
    final remMs = (video.durationMs - video.lastPositionMs).clamp(0, 1 << 31);
    if (remMs < 5000) return l10n.widgetAlmostDone;
    final totalSec = remMs ~/ 1000;
    final hours = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    if (hours > 0) return l10n.widgetRemainingHours(hours, mins);
    if (mins > 0) return l10n.widgetRemainingMins(mins);
    return l10n.widgetRemainingSecs(totalSec < 1 ? 1 : totalSec);
  }

  Future<void> _syncWidget(
    WidgetRef ref,
    VideoItem? video,
    Color accent,
  ) async {
    final bridge = ref.read(platformBridgeProvider);
    await bridge.setWidgetAccentColor(accent.toARGB32());
    if (video != null) {
      await bridge.updateContinueWatchingWidget(
        uri: video.contentUri,
        title: video.title,
        positionMs: video.lastPositionMs,
        durationMs: video.durationMs,
        folderName: video.folderName,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final lib = ref.watch(libraryProvider);
    final video = lib.continueWatching.firstOrNull ?? lib.videos.firstOrNull;
    final hasVideo = video != null;
    final progress = (video?.progressFraction ?? 0.0).clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final remaining = hasVideo ? _formatRemainingLabel(video, l10n) : '';
    final metaLine = hasVideo
        ? [
            if (video.folderName.trim().isNotEmpty) video.folderName.trim(),
            if (remaining.isNotEmpty) remaining,
          ].join(' · ')
        : l10n.widgetPreviewEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.28)),
                ),
                child: Icon(Icons.widgets_rounded, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.widgetPreviewTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      l10n.widgetPreviewSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Pixel-Faithful Pure OLED Home Widget Live Preview
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0D1018),
                  Color(0xFF050609),
                  OHPalette.trueBlack,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x2BFFFFFF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 16:9 Rounded Cinema Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 106,
                    height: 82,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasVideo)
                          VideoThumbnailBox(
                            contentUri: video.contentUri,
                            iconSize: 24,
                          )
                        else
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF1B2438),
                                  Color(0xFF090B10),
                                ],
                              ),
                            ),
                          ),
                        // Bottom cinema vignette scrim
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.35, 1.0],
                              colors: [
                                Colors.transparent,
                                Color(0x9E000000),
                              ],
                            ),
                          ),
                        ),
                        // Subtle hairline border around thumbnail
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0x2EFFFFFF),
                              width: 0.75,
                            ),
                          ),
                        ),
                        // Centered Glass Play Badge
                        Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                        // Elapsed Position Chip
                        if (hasVideo && video.lastPositionMs > 0)
                          PositionedDirectional(
                            bottom: 5,
                            end: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                Formatters.ltrIsolate(
                                  Formatters.formatDurationMs(
                                    video.lastPositionMs,
                                  ),
                                ),
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Right Info & Action Pills Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Brand Mark + Label + Percent Chip
                      Row(
                        children: [
                          const OhBrandLogoMark(size: 14),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              l10n.continueWatching,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (hasVideo && video.durationMs > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF161A26),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x24FFFFFF),
                                  width: 0.75,
                                ),
                              ),
                              child: Text(
                                Formatters.ltrIsolate('$pct%'),
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 5),

                      // Video Title
                      Text(
                        hasVideo ? video.title : l10n.widgetEmptyTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),

                      const SizedBox(height: 2),

                      // Folder & Remaining Time
                      Text(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 11,
                        ),
                      ),

                      // Progress Bar
                      if (hasVideo) ...[
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            color: accent,
                            backgroundColor: const Color(0xFF1E2433),
                          ),
                        ),
                      ],

                      const SizedBox(height: 8),

                      // Mockup CTA Pill & Library Icon
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              height: 26,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: OHPalette.textPrimary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasVideo) ...[
                                    const Icon(
                                      Icons.play_arrow_rounded,
                                      color: OHPalette.trueBlack,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Flexible(
                                    child: Text(
                                      hasVideo
                                          ? l10n.widgetResumeCta
                                          : l10n.widgetOpenLibraryCta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OHPalette.trueBlack,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: const Color(0xFF161A26),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0x26FFFFFF),
                                width: 0.75,
                              ),
                            ),
                            child: const Icon(
                              Icons.video_library_rounded,
                              color: OHPalette.iceTitanium,
                              size: 13,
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

          const SizedBox(height: 12),

          // Action Buttons Row: Add to Home Screen + Sync Widget
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: OHPalette.pureWhite,
                    foregroundColor: OHPalette.trueBlack,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    await _syncWidget(ref, video, accent);
                    final pinned = await ref
                        .read(platformBridgeProvider)
                        .pinContinueWatchingWidget();
                    if (context.mounted) {
                      showOhSnackBar(
                        context,
                        pinned
                            ? l10n.widgetPinnedNotice
                            : l10n.widgetPinFallbackNotice,
                        icon: pinned
                            ? Icons.add_to_home_screen_rounded
                            : Icons.widgets_rounded,
                      );
                    }
                  },
                  icon: const Icon(Icons.add_to_home_screen_rounded, size: 16),
                  label: Text(
                    l10n.widgetAddToHome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
              if (hasVideo) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(color: accent.withValues(alpha: 0.4)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    await _syncWidget(ref, video, accent);
                    if (context.mounted) {
                      showOhSnackBar(
                        context,
                        l10n.widgetSyncedNotice,
                        icon: Icons.sync_rounded,
                      );
                    }
                  },
                  icon: const Icon(Icons.sync_rounded, size: 15),
                  label: Text(
                    l10n.widgetSyncNow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
