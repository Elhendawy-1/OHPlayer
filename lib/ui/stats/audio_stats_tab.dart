import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/stats/audio_stats_analyzer.dart';
import '../../data/stats/audio_stats_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

class AudioStatsTab extends ConsumerStatefulWidget {
  const AudioStatsTab({
    super.key,
    this.csvExporterOverride,
    this.nowOverride,
  });

  final Future<bool> Function(String csv, String fileName)?
      csvExporterOverride;

  @visibleForTesting
  final DateTime? nowOverride;

  @override
  ConsumerState<AudioStatsTab> createState() => _AudioStatsTabState();
}

class _AudioStatsTabState extends ConsumerState<AudioStatsTab> {
  AudioStatsTimeFilter _filter = AudioStatsTimeFilter.all;
  bool _exporting = false;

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

  String _filterLabel(AudioStatsTimeFilter filter, AppLocalizations l10n) {
    return switch (filter) {
      AudioStatsTimeFilter.week => l10n.audioStatsFilterWeek,
      AudioStatsTimeFilter.month => l10n.audioStatsFilterMonth,
      AudioStatsTimeFilter.year => l10n.audioStatsFilterYear,
      AudioStatsTimeFilter.all => l10n.audioStatsFilterAll,
    };
  }

  Key _filterKey(AudioStatsTimeFilter filter) {
    return switch (filter) {
      AudioStatsTimeFilter.week => const ValueKey('audio_stats_filter_week'),
      AudioStatsTimeFilter.month => const ValueKey('audio_stats_filter_month'),
      AudioStatsTimeFilter.year => const ValueKey('audio_stats_filter_year'),
      AudioStatsTimeFilter.all => const ValueKey('audio_stats_filter_all'),
    };
  }

  Future<void> _handleExportCsv(
    AudioListeningStatsState statsState,
    AppLocalizations l10n,
  ) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final fullSummary = AudioStatsAnalyzer.analyze(
        statsState,
        filter: _filter,
        now: widget.nowOverride,
        topLimit: null,
      );
      final bridge = ref.read(platformBridgeProvider);
      final ok = await AudioStatsCsvExporter.exportCsv(
        summary: fullSummary,
        bridge: bridge,
        now: widget.nowOverride,
        overrideExporter: widget.csvExporterOverride,
      );
      if (!mounted) return;
      showOhSnackBar(
        context,
        ok ? l10n.audioStatsExportSuccess : l10n.audioStatsExportFailed,
        icon: ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final statsState = ref.watch(audioListeningStatsProvider);
    final summary = AudioStatsAnalyzer.analyze(
      statsState,
      filter: _filter,
      now: widget.nowOverride,
    );
    final isEmpty =
        summary.totalListeningSec == 0 && summary.totalPlayCount == 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        // Time-window filter chip strip
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < AudioStatsTimeFilter.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _FilterChipPill(
                  key: _filterKey(AudioStatsTimeFilter.values[i]),
                  label: _filterLabel(AudioStatsTimeFilter.values[i], l10n),
                  selected: _filter == AudioStatsTimeFilter.values[i],
                  accent: accent,
                  onTap: () {
                    setState(() {
                      _filter = AudioStatsTimeFilter.values[i];
                    });
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Hero Listening Time Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: accent.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.audioStatsTotalTime,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      Formatters.ltrIsolate(
                        _formatHoursMinutes(summary.totalListeningSec, l10n),
                      ),
                      style: TextStyle(
                        color: accent,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (summary.totalListeningSec >= 3600)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(OHRadii.pill),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        Formatters.ltrIsolate(
                          l10n.audioStatsHoursSuffix(
                            summary.listeningHours.toStringAsFixed(1),
                          ),
                        ),
                        style: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.audioStatsSubtitle,
                style: TextStyle(
                  color: colors.textMuted,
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
              child: _AudioKpiTile(
                icon: Icons.play_circle_outline_rounded,
                label: l10n.audioStatsPlayCount,
                value: Formatters.ltrIsolate('${summary.totalPlayCount}'),
                color: OHPalette.emeraldMint,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AudioKpiTile(
                icon: Icons.bolt_rounded,
                label: l10n.watchStatsTimeSaved,
                value: Formatters.ltrIsolate(
                  _formatHoursMinutes(summary.totalTimeSavedSec, l10n),
                ),
                color: OHPalette.warmGold,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AudioKpiTile(
                icon: Icons.library_music_rounded,
                label: l10n.audioStatsTracksPlayed,
                value: Formatters.ltrIsolate('${summary.uniqueTracksPlayed}'),
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Export CSV action button
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('audio_stats_export_csv_btn'),
            onPressed:
                _exporting ? null : () => _handleExportCsv(statsState, l10n),
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              backgroundColor: colors.surfaceCard,
              side: BorderSide(color: accent.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: _exporting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  )
                : const Icon(Icons.download_rounded, size: 18),
            label: Text(
              l10n.audioStatsExportCsv,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 18),

        if (isEmpty)
          Container(
            key: const ValueKey('audio_stats_empty_state'),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.borderHairline),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.headphones_rounded,
                  size: 36,
                  color: accent.withValues(alpha: 0.75),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.audioStatsEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else ...[
          // Top Tracks Section
          Text(
            l10n.audioStatsTopTracks,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < summary.topTracks.length; i++)
            _TopTrackTile(
              rank: i + 1,
              track: summary.topTracks[i],
              accent: accent,
              durationLabel: _formatHoursMinutes(
                summary.topTracks[i].listeningSec,
                l10n,
              ),
              timeSavedLabel: summary.topTracks[i].timeSavedSec > 0
                  ? _formatHoursMinutes(
                      summary.topTracks[i].timeSavedSec,
                      l10n,
                    )
                  : null,
              playsLabel: l10n.audioStatsPlaysUnit(
                summary.topTracks[i].playCount,
              ),
            ),
          if (summary.topFolders.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              l10n.audioStatsTopFolders,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < summary.topFolders.length; i++)
              _TopFolderTile(
                rank: i + 1,
                folder: summary.topFolders[i],
                accent: accent,
                durationLabel: _formatHoursMinutes(
                  summary.topFolders[i].listeningSec,
                  l10n,
                ),
                timeSavedLabel: summary.topFolders[i].timeSavedSec > 0
                    ? _formatHoursMinutes(
                        summary.topFolders[i].timeSavedSec,
                        l10n,
                      )
                    : null,
                playsLabel: l10n.audioStatsPlaysUnit(
                  summary.topFolders[i].playCount,
                ),
              ),
          ],
        ],
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? accent.withValues(alpha: 0.16)
            : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OHRadii.pill),
          side: BorderSide(
            color: selected
                ? accent.withValues(alpha: 0.55)
                : colors.borderHairline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(OHRadii.pill),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? accent : colors.textSecondary,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AudioKpiTile extends StatelessWidget {
  const _AudioKpiTile({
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
    final colors = context.ohColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _TopTrackTile extends StatelessWidget {
  const _TopTrackTile({
    required this.rank,
    required this.track,
    required this.accent,
    required this.durationLabel,
    required this.timeSavedLabel,
    required this.playsLabel,
  });

  final int rank;
  final AudioTopTrackStat track;
  final Color accent;
  final String durationLabel;
  final String? timeSavedLabel;
  final String playsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final secondary = track.artist.isNotEmpty
        ? track.artist
        : track.folderName;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.borderHairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    Formatters.ltrIsolate('#$rank'),
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (secondary.isNotEmpty)
                          Text(
                            secondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        Text(
                          playsLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.ltrIsolate(durationLabel),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (timeSavedLabel != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 12,
                          color: OHPalette.warmGold,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          Formatters.ltrIsolate(timeSavedLabel!),
                          style: const TextStyle(
                            color: OHPalette.warmGold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopFolderTile extends StatelessWidget {
  const _TopFolderTile({
    required this.rank,
    required this.folder,
    required this.accent,
    required this.durationLabel,
    required this.timeSavedLabel,
    required this.playsLabel,
  });

  final int rank;
  final AudioTopFolderStat folder;
  final Color accent;
  final String durationLabel;
  final String? timeSavedLabel;
  final String playsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.borderHairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.folder_rounded, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          Formatters.ltrIsolate('#$rank'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            folder.folderName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      playsLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.ltrIsolate(durationLabel),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (timeSavedLabel != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 12,
                          color: OHPalette.warmGold,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          Formatters.ltrIsolate(timeSavedLabel!),
                          style: const TextStyle(
                            color: OHPalette.warmGold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
