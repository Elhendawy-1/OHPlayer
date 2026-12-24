import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';

class AppUpdateSheet extends ConsumerWidget {
  const AppUpdateSheet({super.key});

  static const Color _urgentCrimson = Color(0xFFE53935);

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AppUpdateSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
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
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
        ),
      );
    }

    final isUrgent = info.isUrgent;
    final badgeColor = isUrgent ? _urgentCrimson : accent;
    final notes = isAr
        ? (info.notesAr.isNotEmpty ? info.notesAr : info.notesEn)
        : (info.notesEn.isNotEmpty ? info.notesEn : info.notesAr);
    final title = isAr
        ? (info.titleAr.isNotEmpty ? info.titleAr : info.titleEn)
        : (info.titleEn.isNotEmpty ? info.titleEn : info.titleAr);
    final pct = (state.downloadProgress * 100).round().clamp(0, 100);

    return OhBottomSheetContainer(
      title: l10n.updateAvailableTitle,
      subtitle: Formatters.ltrIsolate(
        l10n.updateVersionTransition(currentVersion, info.version),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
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
                    borderRadius: BorderRadius.circular(999),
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
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: OHPalette.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                child: Text(
                  notes,
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (state.phase == AppUpdatePhase.downloading) ...[
              Text(
                '${l10n.updateDownloadingLabel} ${Formatters.ltrIsolate('$pct%')}',
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: state.totalBytes > 0 ? state.downloadProgress : null,
                  minHeight: 7,
                  backgroundColor: OHPalette.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                ),
              ),
              const SizedBox(height: 6),
              if (state.totalBytes > 0)
                Text(
                  Formatters.ltrIsolate(
                    '${Formatters.formatFileSize(state.downloadedBytes)} / ${Formatters.formatFileSize(state.totalBytes)}',
                  ),
                  style: const TextStyle(
                    color: OHPalette.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: notifier.cancelDownload,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: OHPalette.borderHairline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  l10n.updateCancelDownloadBtn,
                  style: const TextStyle(color: OHPalette.textPrimary),
                ),
              ),
            ] else if (state.phase == AppUpdatePhase.needsInstallPermission) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.updatePermissionNeededTitle,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.updatePermissionNeededMsg,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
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
                  foregroundColor: isUrgent ? Colors.white : Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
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
                    borderRadius: BorderRadius.circular(14),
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
              if (state.phase == AppUpdatePhase.error &&
                  state.errorMessage == 'download_failed') ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    l10n.updateDownloadFailedNotice,
                    style: const TextStyle(
                      color: _urgentCrimson,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              ElevatedButton.icon(
                onPressed: state.phase == AppUpdatePhase.readyToInstall
                    ? notifier.installDownloadedApk
                    : notifier.downloadAndInstallUpdate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: badgeColor,
                  foregroundColor: isUrgent ? Colors.white : Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: Icon(
                  state.phase == AppUpdatePhase.readyToInstall
                      ? Icons.install_mobile_rounded
                      : Icons.download_rounded,
                  size: 19,
                ),
                label: Text(
                  state.phase == AppUpdatePhase.readyToInstall
                      ? l10n.updateInstallNowBtn
                      : l10n.updateDownloadInstallBtn,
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
                  style: const TextStyle(color: OHPalette.textSecondary),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              l10n.updatePrivacyNote,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OHPalette.textMuted,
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
