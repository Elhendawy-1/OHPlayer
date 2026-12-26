import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/stats/watch_stats_analyzer.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../library/library_notifier.dart';

class WatchStatsScreen extends ConsumerWidget {
  const WatchStatsScreen({super.key});

  String _formatHoursMinutes(int totalSeconds, AppLocalizations l10n) {
    if (totalSeconds <= 0) return l10n.watchStatsUnitSecs(0);
    final hours = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    if (hours > 0) {
      return '${l10n.watchStatsUnitHours(hours)} ${l10n.watchStatsUnitMins(mins)}';
    }
    if (mins > 0) {
      return secs > 0
          ? '${l10n.watchStatsUnitMins(mins)} ${l10n.watchStatsUnitSecs(secs)}'
          : l10n.watchStatsUnitMins(mins);
    }
    return l10n.watchStatsUnitSecs(secs);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final lib = ref.watch(libraryProvider);
    final ext = ref.watch(watchStatsMetadataProvider);
    final stats = WatchStatsAnalyzer.analyze(
      lib.allUnvaultedVideos,
      actualWatchedSec: ext.actualWatchedSec,
      folderActualWatchedSec: ext.folderActualWatchedSec,
      extraTimeSavedSec: ext.totalTimeSavedSec,
    );

    final totalWatchedSec = stats.totalWatchedMs ~/ 1000;

    return Scaffold(
      backgroundColor: OHPalette.trueBlack,
      appBar: AppBar(
        backgroundColor: OHPalette.trueBlack,
        title: Text(
          l10n.watchStatsTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Hero Watch Time Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: OHPalette.surfaceCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.watchStatsTotalTime,
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  Formatters.ltrIsolate(
                    _formatHoursMinutes(totalWatchedSec, l10n),
                  ),
                  style: TextStyle(
                    color: accent,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.watchStatsSubtitle,
                  style: const TextStyle(
                    color: OHPalette.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 3 KPI Cards
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: l10n.watchStatsCompleted,
                  value: Formatters.ltrIsolate('${stats.completedCount}'),
                  color: OHPalette.emeraldMint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  icon: Icons.bolt_rounded,
                  label: l10n.watchStatsTimeSaved,
                  value: Formatters.ltrIsolate(
                    _formatHoursMinutes(stats.timeSavedSec, l10n),
                  ),
                  color: OHPalette.warmGold,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiTile(
                  icon: Icons.video_library_rounded,
                  label: l10n.watchStatsLibraryCount,
                  value: Formatters.ltrIsolate('${stats.totalLibraryCount}'),
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Category Breakdown Bar
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: OHPalette.surfaceCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.watchStatsBreakdown,
                  style: const TextStyle(
                    color: OHPalette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 10,
                    color: OHPalette.surfaceElevated,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (stats.moviesCount > 0)
                          Expanded(
                            flex: stats.moviesCount,
                            child: ColoredBox(
                              color: accent,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        if (stats.seriesCount > 0)
                          Expanded(
                            flex: stats.seriesCount,
                            child: const ColoredBox(
                              color: OHPalette.emeraldMint,
                              child: SizedBox.expand(),
                            ),
                          ),
                        if (stats.otherCount > 0)
                          Expanded(
                            flex: stats.otherCount,
                            child: const ColoredBox(
                              color: OHPalette.warmGold,
                              child: SizedBox.expand(),
                            ),
                          ),
                        if (stats.totalLibraryCount == 0)
                          const Expanded(
                            child: ColoredBox(
                              color: OHPalette.surfaceElevated,
                              child: SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _LegendDot(
                      color: accent,
                      label:
                          '${l10n.catMovies}: ${Formatters.ltrIsolate('${stats.moviesCount}')}',
                    ),
                    _LegendDot(
                      color: OHPalette.emeraldMint,
                      label:
                          '${l10n.catSeries}: ${Formatters.ltrIsolate('${stats.seriesCount}')}',
                    ),
                    _LegendDot(
                      color: OHPalette.warmGold,
                      label:
                          '${l10n.catMore}: ${Formatters.ltrIsolate('${stats.otherCount}')}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.watchStatsTopFolders,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (stats.topFolders.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: OHPalette.surfaceCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: OHPalette.borderHairline),
              ),
              child: Text(
                l10n.watchStatsEmpty,
                textAlign: TextAlign.center,
                style: const TextStyle(color: OHPalette.textSecondary),
              ),
            )
          else
            for (final folder in stats.topFolders)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: OHPalette.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: OHPalette.borderHairline),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.folder_rounded, color: accent),
                    title: Text(
                      folder.folderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l10n.videosCountPlural(folder.videoCount),
                      style: const TextStyle(
                        color: OHPalette.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    trailing: Text(
                      Formatters.ltrIsolate(
                        _formatHoursMinutes(folder.watchedMs ~/ 1000, l10n),
                      ),
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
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

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OHPalette.textMuted,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: OHPalette.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
