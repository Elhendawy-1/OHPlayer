import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Bottom sheet for configuring Skip Silence DSP preferences.
class SkipSilenceSettingsSheet extends ConsumerWidget {
  const SkipSilenceSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SkipSilenceSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ohColors;
    final l10n = AppLocalizations.of(context)!;
    final ar = l10n.localeName.startsWith('ar');
    final seconds = ar ? ' ث' : 's';
    final milliseconds = ar ? ' ملّي ثانية' : 'ms';
    final accent = Theme.of(context).colorScheme.primary;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final notifier = ref.read(userPreferencesProvider.notifier);

    final minDurationSec = (prefs.skipSilenceMinDurationMs / 1000.0).clamp(0.3, 2.0);
    final retainedPauseSec =
        (prefs.skipSilenceRetainedPauseMs / 1000.0).clamp(0.1, 0.6);
    final speechPaddingMs = prefs.skipSilenceSpeechPaddingMs.clamp(80, 300).toDouble();

    return Container(
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: c.borderHairline),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.skipSilenceSettingsTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: c.textPrimary),
                        ),
                        Text(
                          ar
                              ? 'تسريع فترات الصمت تلقائيًا أثناء التشغيل'
                              : 'Automatically fast-forward quiet gaps during playback',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: c.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Enable / Disable toggle
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.borderHairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.skipSilenceEnableTitle,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            l10n.skipSilenceHint,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const ValueKey('skip_silence_enable_switch'),
                      value: prefs.skipSilenceEnabled,
                      activeTrackColor: accent,
                      activeThumbColor: OHTheme.contrastSafeOnColor(accent),
                      onChanged: notifier.setSkipSilenceEnabled,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Sensitivity segmented control
              Text(
                l10n.skipSilenceSensitivityLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<SkipSilenceSensitivity>(
                  key: const ValueKey('skip_silence_sensitivity_control'),
                  segments: [
                    ButtonSegment(
                      value: SkipSilenceSensitivity.low,
                      label: Text(l10n.skipSilenceSensitivityLow),
                    ),
                    ButtonSegment(
                      value: SkipSilenceSensitivity.balanced,
                      label: Text(l10n.skipSilenceSensitivityBalanced),
                    ),
                    ButtonSegment(
                      value: SkipSilenceSensitivity.high,
                      label: Text(l10n.skipSilenceSensitivityHigh),
                    ),
                  ],
                  selected: {prefs.skipSilenceSensitivity},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) {
                      notifier.setSkipSilenceSensitivity(sel.first);
                    }
                  },
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return accent;
                      }
                      return c.surfaceElevated;
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return OHTheme.contrastSafeOnColor(accent);
                      }
                      return c.textPrimary;
                    }),
                    side: WidgetStatePropertyAll(
                      BorderSide(color: c.borderHairline),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Min Silence Duration slider (0.3s - 2.0s)
              _SliderRow(
                sliderKey: const ValueKey('skip_silence_min_duration_slider'),
                label: l10n.skipSilenceMinDurationLabel,
                valueText: Formatters.ltrIsolate(
                  '${minDurationSec.toStringAsFixed(1)}$seconds',
                ),
                value: minDurationSec,
                min: 0.3,
                max: 2.0,
                divisions: 17,
                accent: accent,
                onChanged: (v) =>
                    notifier.setSkipSilenceMinDurationMs((v * 1000).round()),
              ),
              const SizedBox(height: 10),

              // Min Retained Pause slider (0.1s - 0.6s)
              _SliderRow(
                sliderKey: const ValueKey('skip_silence_retained_pause_slider'),
                label: l10n.skipSilenceRetainedPauseLabel,
                valueText: Formatters.ltrIsolate(
                  '${retainedPauseSec.toStringAsFixed(1)}$seconds',
                ),
                value: retainedPauseSec,
                min: 0.1,
                max: 0.6,
                divisions: 5,
                accent: accent,
                onChanged: (v) =>
                    notifier.setSkipSilenceRetainedPauseMs((v * 1000).round()),
              ),
              const SizedBox(height: 10),

              // Speech Padding slider (80ms - 300ms)
              _SliderRow(
                sliderKey: const ValueKey('skip_silence_speech_padding_slider'),
                label: l10n.skipSilenceSpeechPreservationPadding,
                valueText: Formatters.ltrIsolate(
                  '${speechPaddingMs.round()}$milliseconds',
                ),
                value: speechPaddingMs,
                min: 80,
                max: 300,
                divisions: 22,
                accent: accent,
                onChanged: (v) =>
                    notifier.setSkipSilenceSpeechPaddingMs(v.round()),
              ),
              const SizedBox(height: 12),

              // Music-Aware toggle
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.borderHairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.skipSilenceMusicAwareTitle,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            l10n.skipSilenceMusicAwareHint,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const ValueKey('skip_silence_music_aware_switch'),
                      value: prefs.skipSilenceMusicAware,
                      activeTrackColor: accent,
                      activeThumbColor: OHTheme.contrastSafeOnColor(accent),
                      onChanged: notifier.setSkipSilenceMusicAware,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Restore Defaults
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('skip_silence_restore_defaults_btn'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    await notifier.resetSkipSilenceDefaults();
                    if (context.mounted) {
                      showOhSnackBar(context, l10n.skipSilenceResetNotice);
                    }
                  },
                  icon: Icon(Icons.restore_rounded, color: accent, size: 18),
                  label: Text(
                    l10n.skipSilenceRestoreDefaultsBtn,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.accent,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final Color accent;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Text(
                valueText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              inactiveTrackColor: c.surfaceElevated,
              thumbColor: accent,
              overlayColor: accent.withValues(alpha: 0.15),
            ),
            child: Slider(
              key: sliderKey,
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
