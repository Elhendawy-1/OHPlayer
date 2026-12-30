import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_design_tokens.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import 'app_update_sheet.dart';

/// Non-blocking banner shown on Home when a newer GitHub release exists.
/// Shows compact live download progress when downloading or paused so users can
/// freely navigate and tap back into the update sheet at any time.
class AppUpdateBanner extends ConsumerWidget {
  const AppUpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateProvider);
    final info = state.availableUpdate;
    if (!state.shouldShowBanner || info == null) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final isUrgent = info.isUrgent;
    final badgeColor = isUrgent ? colors.danger : colors.accent;
    final isDownloading = state.phase == AppUpdatePhase.downloading;
    final isPaused = state.phase == AppUpdatePhase.paused || state.isPaused;
    final pct = (state.downloadProgress * 100).round().clamp(0, 100);

    final speedStr = _formatCompactSpeed(state.speedBytesPerSec);
    final subtitle = isDownloading
        ? (speedStr.isNotEmpty
            ? '${l10n.updateDownloadingLabel} ${Formatters.ltrIsolate('$pct% · $speedStr')}'
            : '${l10n.updateDownloadingLabel} ${Formatters.ltrIsolate('$pct%')}')
        : (isPaused
            ? '${l10n.updateDownloadPause} · ${Formatters.ltrIsolate('$pct%')}'
            : (state.phase == AppUpdatePhase.readyToInstall
                ? l10n.updateInstallNowBtn
                : l10n.updateNowBtn));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Material(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(OHRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(OHRadii.md),
          onTap: () => AppUpdateSheet.show(context),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(OHRadii.md),
              border: Border.all(
                color: badgeColor.withValues(alpha: isUrgent ? 0.72 : 0.45),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(OHRadii.sm),
                      ),
                      child: Icon(
                        isDownloading
                            ? Icons.downloading_rounded
                            : (isPaused
                                ? Icons.pause_circle_outline_rounded
                                : (isUrgent
                                    ? Icons.priority_high_rounded
                                    : Icons.system_update_rounded)),
                        color: badgeColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${l10n.updateAvailableTitle} · ${Formatters.ltrIsolate('v${info.version}')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.18),
                                  borderRadius:
                                      BorderRadius.circular(OHRadii.pill),
                                ),
                                child: Text(
                                  isUrgent
                                      ? l10n.updateUrgentBadge
                                      : l10n.updateRoutineBadge,
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!isDownloading && !isPaused) ...[
                            const SizedBox(height: 2),
                            Text(
                              l10n.updatePerformanceRecommendationShort,
                              key: const ValueKey(
                                'update_banner_perf_recommendation',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 11.5,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.updateLaterBtn,
                      onPressed: () => ref
                          .read(appUpdateProvider.notifier)
                          .dismissBannerForSession(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                if (isDownloading || isPaused) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(OHRadii.pill),
                      child: LinearProgressIndicator(
                        value: state.totalBytes > 0
                            ? state.downloadProgress
                            : null,
                        minHeight: 4,
                        semanticsLabel: l10n.updateDownloadingLabel,
                        semanticsValue: state.totalBytes > 0
                            ? '${(state.downloadProgress * 100).clamp(0, 100).round()}%'
                            : null,
                        backgroundColor: colors.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isPaused ? colors.warning : badgeColor,
                        ),
                      ),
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

  String _formatCompactSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '';
    final mbPerSec = bytesPerSec / (1024 * 1024);
    if (mbPerSec >= 1.0) {
      return '${mbPerSec.toStringAsFixed(1)} MB/s';
    }
    return '${Formatters.formatFileSize(bytesPerSec.round())}/s';
  }
}
