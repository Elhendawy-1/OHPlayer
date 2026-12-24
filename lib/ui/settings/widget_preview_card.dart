import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../library/library_notifier.dart';

class ContinueWatchingWidgetPreviewCard extends ConsumerWidget {
  const ContinueWatchingWidgetPreviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final lib = ref.watch(libraryProvider);
    final video = lib.continueWatching.firstOrNull ?? lib.videos.firstOrNull;
    final progress = video?.progressFraction ?? 0.0;
    final pct = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.widgets_outlined, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.widgetPreviewTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (video != null)
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(platformBridgeProvider)
                        .updateContinueWatchingWidget(
                          uri: video.contentUri,
                          title: video.title,
                          positionMs: video.lastPositionMs,
                          durationMs: video.durationMs,
                          folderName: video.folderName,
                        );
                    if (context.mounted) {
                      showOhSnackBar(context, l10n.widgetSyncedNotice);
                    }
                  },
                  child: Text(
                    l10n.widgetSyncNow,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          Text(
            l10n.widgetPreviewSubtitle,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 12),
          // Pure OLED Widget Mockup
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: OHPalette.trueBlack,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OH PLAYER',
                  style: TextStyle(
                    color: accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  video?.title ?? l10n.widgetPreviewEmpty,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OHPalette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (video != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${video.folderName} · ${Formatters.ltrIsolate('$pct%')}',
                    style: const TextStyle(
                      color: OHPalette.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 4,
                    color: accent,
                    backgroundColor: const Color(0xFF1F2937),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
