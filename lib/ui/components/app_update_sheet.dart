import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';

/// Non-blocking update bottom sheet supporting live progress, speed, ETA,
/// pause/resume, cancel, retry, insufficient storage warnings, and install.
class AppUpdateSheet extends ConsumerWidget {
  const AppUpdateSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AppUpdateSheet(),
    );
  }

  String _formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '';
    final mbPerSec = bytesPerSec / (1024 * 1024);
    if (mbPerSec >= 1.0) {
      return '${mbPerSec.toStringAsFixed(1)} MB/s';
    }
    return '${Formatters.formatFileSize(bytesPerSec.round())}/s';
  }

  String _formatEta(int etaMs) {
    if (etaMs <= 0) return '';
    final seconds = (etaMs / 1000).ceil();
    if (seconds < 60) return '${seconds}s left';
    final minutes = seconds ~/ 60;
    final rem = seconds % 60;
    return '${minutes}m ${rem}s left';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final state = ref.watch(appUpdateProvider);
    final notifier = ref.read(appUpdateProvider.notifier);
    final currentVersion = ref.watch(appUpdateCurrentVersionProvider);
    final info = state.availableUpdate;

    if (info == null) {
      return OhBottomSheetContainer(
        title: l10n.updateAvailableTitle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Text(
            l10n.updateUpToDateNotice(currentVersion),
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
      );
    }

    final isUrgent = info.isUrgent;
    final badgeColor = isUrgent ? colors.danger : colors.accent;
    final onBadgeColor = OHTheme.contrastSafeOnColor(badgeColor);
    final notes = isAr
        ? (info.notesAr.isNotEmpty ? info.notesAr : info.notesEn)
        : (info.notesEn.isNotEmpty ? info.notesEn : info.notesAr);
    final title = isAr
        ? (info.titleAr.isNotEmpty ? info.titleAr : info.titleEn)
        : (info.titleEn.isNotEmpty ? info.titleEn : info.titleAr);
    final pct = (state.downloadProgress * 100).round().clamp(0, 100);
    final isDownloading = state.phase == AppUpdatePhase.downloading;
    final isPaused = state.phase == AppUpdatePhase.paused || state.isPaused;
    final speedText = _formatSpeed(state.speedBytesPerSec);
    final etaText = _formatEta(state.etaMs);
    final statsParts = [
      if (state.totalBytes > 0)
        '${Formatters.formatFileSize(state.downloadedBytes)} / ${Formatters.formatFileSize(state.totalBytes)}',
      if (speedText.isNotEmpty) speedText,
      if (etaText.isNotEmpty) etaText,
    ];

    return OhBottomSheetContainer(
      title: l10n.updateAvailableTitle,
      subtitle: Formatters.ltrIsolate(
        l10n.updateVersionTransition(currentVersion, info.version),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(OHRadii.pill),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    isUrgent
                        ? l10n.updateUrgentBadge
                        : l10n.updateRoutineBadge,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.updateApkVariantLabel(state.selectedVariant),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(OHRadii.md),
                  border: Border.all(color: colors.borderHairline),
                ),
                child: Text(
                  notes,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (isDownloading || isPaused) ...[
              Text(
                isPaused
                    ? '${l10n.a11yPause} · ${Formatters.ltrIsolate('$pct%')}'
                    : '${l10n.updateDownloadingLabel} ${Formatters.ltrIsolate('$pct%')}',
                style: TextStyle(
                  color: isPaused ? colors.warning : badgeColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(OHRadii.pill),
                child: LinearProgressIndicator(
                  value: state.totalBytes > 0 ? state.downloadProgress : null,
                  minHeight: 7,
                  backgroundColor: colors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isPaused ? colors.warning : badgeColor,
                  ),
                ),
              ),
              if (statsParts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  Formatters.ltrIsolate(statsParts.join(' · ')),
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isPaused
                          ? notifier.resumeDownload
                          : notifier.pauseDownload,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: badgeColor,
                        foregroundColor: onBadgeColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(OHRadii.md),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: Icon(
                        isPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isPaused ? l10n.actionResumeNow : l10n.a11yPause,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: notifier.cancelDownload,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.borderHairline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(OHRadii.md),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n.updateCancelDownloadBtn,
                        style: TextStyle(color: colors.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (state.phase ==
                AppUpdatePhase.needsInstallPermission) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(OHRadii.md),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.updatePermissionNeededTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.updatePermissionNeededMsg,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: notifier.openInstallPermissionSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: badgeColor,
                  foregroundColor: onBadgeColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(OHRadii.md),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: Text(
                  l10n.updateOpenPermissionSettingsBtn,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: notifier.installDownloadedApk,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: badgeColor.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(OHRadii.md),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  l10n.updateInstallNowBtn,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ] else ...[
              if (state.insufficientStorage ||
                  state.errorMessage == 'insufficient_storage') ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(OHRadii.sm),
                    border: Border.all(
                      color: colors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.storage_rounded,
                        color: colors.warning,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Not enough storage space to download this update.',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (state.phase == AppUpdatePhase.error &&
                  state.errorMessage == 'download_failed') ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    l10n.updateDownloadFailedNotice,
                    style: TextStyle(
                      color: colors.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              ElevatedButton.icon(
                onPressed: state.phase == AppUpdatePhase.readyToInstall
                    ? notifier.installDownloadedApk
                    : (state.phase == AppUpdatePhase.error
                        ? notifier.retryDownload
                        : notifier.downloadAndInstallUpdate),
                style: ElevatedButton.styleFrom(
                  backgroundColor: badgeColor,
                  foregroundColor: onBadgeColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(OHRadii.md),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: Icon(
                  state.phase == AppUpdatePhase.readyToInstall
                      ? Icons.install_mobile_rounded
                      : (state.phase == AppUpdatePhase.error
                          ? Icons.refresh_rounded
                          : Icons.download_rounded),
                  size: 19,
                ),
                label: Text(
                  state.phase == AppUpdatePhase.readyToInstall
                      ? l10n.updateInstallNowBtn
                      : (state.phase == AppUpdatePhase.error
                          ? l10n.retryBtn
                          : l10n.updateDownloadInstallBtn),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  notifier.dismissBannerForSession();
                  Navigator.of(context).pop();
                },
                child: Text(
                  l10n.updateLaterBtn,
                  style: TextStyle(color: colors.textSecondary),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              l10n.updatePrivacyNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
