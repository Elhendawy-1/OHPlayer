import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import 'player_controller.dart';

class PlaybackStatsSheet extends StatelessWidget {
  const PlaybackStatsSheet({
    super.key,
    required this.telemetry,
    required this.forceSdr,
    required this.nightVisualFilter,
    required this.onToggleForceSdr,
    required this.onToggleNightFilter,
    required this.onDismiss,
  });

  final PlaybackTelemetry telemetry;
  final bool forceSdr;
  final bool nightVisualFilter;
  final ValueChanged<bool> onToggleForceSdr;
  final ValueChanged<bool> onToggleNightFilter;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;

    return Positioned.fill(
      child: GestureDetector(
        onTap: onDismiss,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.5),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xF50B0B0D),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  border: Border(
                    top: BorderSide(color: OHPalette.borderHairline),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.query_stats_rounded,
                              color: accent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.statsSheetTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).closeButtonTooltip,
                              visualDensity: VisualDensity.compact,
                              onPressed: onDismiss,
                              icon: const Icon(
                                Icons.close_rounded,
                                color: OHPalette.textSecondary,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsResolution,
                                value:
                                    Formatters.ltrIsolate(telemetry.resolution),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsDecoder,
                                value: Formatters.ltrIsolate(
                                  telemetry.decoderName,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsVideoCodec,
                                value:
                                    Formatters.ltrIsolate(telemetry.videoCodec),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsAudioCodec,
                                value:
                                    Formatters.ltrIsolate(telemetry.audioCodec),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsRefreshDropped,
                                value:
                                    '${Formatters.ltrIsolate(telemetry.videoFps > 0 ? '${telemetry.videoFps} fps · ${telemetry.refreshRateHz} Hz' : '${telemetry.refreshRateHz} Hz')} · ${l10n.statsDroppedShort(telemetry.droppedFrames)}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _StatCell(
                                label: l10n.statsHdrCache,
                                value: Formatters.ltrIsolate(
                                  '${telemetry.hdrMode} · ${telemetry.cacheSizeKb} KB',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: OHPalette.surfaceCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: OHPalette.borderHairline),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.tune_rounded,
                                    size: 18,
                                    color: OHPalette.textSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.forceSdrTitle,
                                          style: const TextStyle(
                                            color: OHPalette.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          l10n.forceSdrHint,
                                          style: const TextStyle(
                                            color: OHPalette.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: forceSdr,
                                    activeTrackColor: accent,
                                    activeThumbColor:
                                        OHTheme.contrastSafeOnColor(accent),
                                    onChanged: onToggleForceSdr,
                                  ),
                                ],
                              ),
                              const Divider(
                                height: 14,
                                color: OHPalette.borderHairline,
                              ),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.nightlight_round,
                                    size: 18,
                                    color: Color(0xFFFFB45A),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.nightFilterTitle,
                                          style: const TextStyle(
                                            color: OHPalette.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          l10n.nightFilterHint,
                                          style: const TextStyle(
                                            color: OHPalette.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: nightVisualFilter,
                                    activeTrackColor: accent,
                                    activeThumbColor:
                                        OHTheme.contrastSafeOnColor(accent),
                                    onChanged: onToggleNightFilter,
                                  ),
                                ],
                              ),
                            ],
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
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: OHPalette.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
