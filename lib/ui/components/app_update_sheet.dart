import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';
import 'oh_top_toast.dart';

/// Non-blocking update bottom sheet supporting parallel multi-stream progress,
/// smoothed speed & ETA, pause/resume, cancel, retry, storage & SHA-256
/// error notices, install, and one-tap "Download in Browser" fallback.
class AppUpdateSheet extends ConsumerWidget {
  const AppUpdateSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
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

  String _formatEta(int etaMs, {required bool isAr}) {
    if (etaMs <= 0) return '';
    final seconds = (etaMs / 1000).ceil();
    if (seconds < 60) {
      return isAr ? '$seconds ث' : '${seconds}s left';
    }
    final minutes = seconds ~/ 60;
    final rem = seconds % 60;
    return isAr ? '$minutes د $rem ث' : '${minutes}m ${rem}s left';
  }

  Future<void> _handleOpenInBrowser(
    BuildContext context,
    AppUpdateNotifier notifier,
    AppLocalizations l10n,
  ) async {
    final opened = await notifier.openDownloadInBrowser();
    if (!opened && context.mounted) {
      showOhTopToast(
        context,
        l10n.updateBrowserOpenFailedNotice,
        icon: Icons.error_outline_rounded,
      );
    }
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
    final etaText = _formatEta(state.etaMs, isAr: isAr);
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
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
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
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('update_performance_recommendation_card'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(OHRadii.md),
                border: Border.all(
                  color: badgeColor.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: badgeColor,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l10n.updatePerformanceRecommendation,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (isDownloading || isPaused) ...[
              Text(
                isPaused
                    ? '${l10n.updateDownloadPause} · ${Formatters.ltrIsolate('$pct%')}'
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
                  semanticsLabel: l10n.updateDownloadingLabel,
                  semanticsValue: state.totalBytes > 0 ? '$pct%' : null,
                  backgroundColor: colors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isPaused ? colors.warning : badgeColor,
                  ),
                ),
              ),
              if (statsParts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? statsParts.join(' · ')
                      : Formatters.ltrIsolate(statsParts.join(' · ')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
              if (isDownloading) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.updateDownloadBackgroundHint,
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11,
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
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                      ),
                      icon: Icon(
                        isPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isPaused
                            ? l10n.updateDownloadResume
                            : l10n.updateDownloadPause,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                      ),
                      child: Text(
                        l10n.updateCancelDownloadBtn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                key: const ValueKey('update_download_in_browser_btn'),
                onPressed: () => _handleOpenInBrowser(context, notifier, l10n),
                icon: Icon(
                  Icons.open_in_browser_rounded,
                  size: 17,
                  color: colors.textSecondary,
                ),
                label: Text(
                  l10n.updateDownloadInBrowserBtn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
                          l10n.updateInsufficientStorageNotice,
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
                  state.errorMessage == 'sha256_mismatch') ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(OHRadii.sm),
                    border: Border.all(
                      color: colors.danger.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: colors.danger,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.updateVerificationFailedNotice,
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
              ] else if (state.phase == AppUpdatePhase.error) ...[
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (state.phase != AppUpdatePhase.readyToInstall) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('update_download_in_browser_btn'),
                  onPressed: () =>
                      _handleOpenInBrowser(context, notifier, l10n),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(OHRadii.md),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 14,
                    ),
                  ),
                  icon: Icon(
                    Icons.open_in_browser_rounded,
                    size: 18,
                    color: badgeColor,
                  ),
                  label: Text(
                    l10n.updateDownloadInBrowserBtn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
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
