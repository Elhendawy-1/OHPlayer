import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// 1-tap Quick Profiles (Default / Study / Night Cinema) for Settings.
class QuickProfilesCard extends ConsumerWidget {
  const QuickProfilesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final notifier = ref.read(userPreferencesProvider.notifier);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.quickProfilesTitle,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.quickProfilesSubtitle,
            style: const TextStyle(
              color: OHPalette.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _ProfileTile(
                icon: Icons.tune_rounded,
                label: l10n.quickProfileDefault,
                color: accent,
                onTap: () async {
                  await notifier.setAudioSoundMode(AudioSoundMode.standard);
                  await notifier.setSkipSilenceEnabled(false);
                  await notifier.setNightVisualFilter(false);
                  await notifier.setForceSdr(false);
                  if (context.mounted) {
                    showOhSnackBar(
                      context,
                      l10n.quickProfileAppliedNotice(l10n.quickProfileDefault),
                    );
                  }
                },
              ),
              const SizedBox(width: 8),
              _ProfileTile(
                icon: Icons.school_rounded,
                label: l10n.quickProfileStudy,
                color: OHPalette.emeraldMint,
                onTap: () async {
                  await notifier.setAudioSoundMode(AudioSoundMode.dialogue);
                  await notifier.setSkipSilenceEnabled(true);
                  await notifier.setNightVisualFilter(false);
                  if (context.mounted) {
                    showOhSnackBar(
                      context,
                      l10n.quickProfileAppliedNotice(l10n.quickProfileStudy),
                    );
                  }
                },
              ),
              const SizedBox(width: 8),
              _ProfileTile(
                icon: Icons.nights_stay_rounded,
                label: l10n.quickProfileNight,
                color: OHPalette.warmGold,
                onTap: () async {
                  await notifier.setAudioSoundMode(AudioSoundMode.night);
                  await notifier.setNightVisualFilter(true);
                  await notifier.setForceSdr(true);
                  if (context.mounted) {
                    showOhSnackBar(
                      context,
                      l10n.quickProfileAppliedNotice(l10n.quickProfileNight),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
