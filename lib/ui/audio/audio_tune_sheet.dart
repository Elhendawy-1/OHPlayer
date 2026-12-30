import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../settings/skip_silence_settings_sheet.dart';
import 'audio_playback_notifier.dart';

/// Bottom sheet for Gapless Playback, Crossfade Duration, and Volume
/// Normalization / ReplayGain controls.
class AudioTuneSheet extends ConsumerWidget {
  const AudioTuneSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioTuneSheet(),
    );
  }

  static String formatDb(double db) {
    final rounded = (db * 10).round() / 10.0;
    if (rounded.abs() < 0.05) return '0.0 dB';
    return rounded > 0
        ? '+${rounded.toStringAsFixed(1)} dB'
        : '${rounded.toStringAsFixed(1)} dB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final audioState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          normalizationMode: s.normalizationMode,
          crossfadeDurationSec: s.crossfadeDurationSec,
          isAnalyzingLoudness: s.isAnalyzingLoudness,
          activeTrackGainDb: s.activeTrackGainDb,
          gaplessPlaybackEnabled: s.gaplessPlaybackEnabled,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final prefs =
        ref.watch(userPreferencesProvider).asData?.value ??
        const UserPreferences();
    final prefsNotifier = ref.read(userPreferencesProvider.notifier);

    final normMode = audioState.normalizationMode;
    final preampDb = prefs.replayGainPreampDb.clamp(-15.0, 15.0).toDouble();
    final fallbackDb = prefs.replayGainFallbackDb.clamp(-15.0, 6.0).toDouble();
    final crossfadeSec = audioState.crossfadeDurationSec.clamp(0, 12);

    final String normBadgeLabel;
    final bool normBadgeActive;
    if (normMode == AudioNormalizationMode.off) {
      normBadgeLabel = l10n.audioNormBadgeOff;
      normBadgeActive = false;
    } else if (audioState.isAnalyzingLoudness) {
      normBadgeLabel = l10n.audioNormBadgeAnalyzing;
      normBadgeActive = true;
    } else if (audioState.activeTrackGainDb != null) {
      normBadgeLabel = l10n.audioNormBadgeReplayGain(
        Formatters.ltrIsolate(formatDb(audioState.activeTrackGainDb!)),
      );
      normBadgeActive = true;
    } else {
      normBadgeLabel = l10n.audioNormBadgeReplayGain(
        Formatters.ltrIsolate(formatDb(fallbackDb)),
      );
      normBadgeActive = true;
    }

    return OhBottomSheetContainer(
      title: l10n.audioTuneTitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Gapless & Crossfade ---
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.waves_rounded, color: accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.audioTransitionSectionTitle,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const ValueKey('audio_tune_gapless_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.audioGaplessTitle,
                        style: TextStyle(
                          color: oh.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.audioGaplessHint,
                        style:
                            TextStyle(color: oh.textSecondary, fontSize: 11.5),
                      ),
                      value: audioState.gaplessPlaybackEnabled,
                      activeTrackColor: accent,
                      activeThumbColor: onAccent,
                      onChanged: (v) => notifier.setGaplessPlaybackEnabled(v),
                    ),
                  ),
                  Divider(height: 12, color: oh.borderHairline),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.audioCrossfadeTitle,
                              style: TextStyle(
                                color: oh.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.audioCrossfadeHint,
                              style: TextStyle(
                                color: oh.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        crossfadeSec == 0
                            ? l10n.audioCrossfadeOff
                            : Formatters.ltrIsolate(
                                l10n.audioCrossfadeSeconds(crossfadeSec),
                              ),
                        key: const ValueKey('audio_tune_crossfade_value'),
                        style: TextStyle(
                          color: crossfadeSec == 0 ? oh.textMuted : accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('audio_tune_crossfade_slider'),
                      value: crossfadeSec.toDouble(),
                      min: 0,
                      max: 12,
                      divisions: 12,
                      activeColor: accent,
                      inactiveColor: oh.borderHairline,
                      onChanged: (v) =>
                          notifier.setCrossfadeDurationSec(v.round()),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // --- Volume Normalization / ReplayGain ---
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.equalizer_rounded, color: accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.audioNormalizationTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          key: const ValueKey('audio_tune_norm_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: normBadgeActive
                                ? accent.withValues(alpha: 0.16)
                                : oh.surfaceCard,
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: normBadgeActive
                                  ? accent.withValues(alpha: 0.5)
                                  : oh.borderHairline,
                            ),
                          ),
                          child: Text(
                            normBadgeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: normBadgeActive ? accent : oh.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.audioNormalizationHint,
                    style: TextStyle(color: oh.textSecondary, fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AudioNormalizationMode>(
                      key: const ValueKey('audio_tune_norm_mode_control'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: AudioNormalizationMode.off,
                          label: Text(l10n.audioNormModeOff),
                        ),
                        ButtonSegment(
                          value: AudioNormalizationMode.track,
                          label: Text(l10n.audioNormModeTrack),
                        ),
                        ButtonSegment(
                          value: AudioNormalizationMode.album,
                          label: Text(l10n.audioNormModeAlbum),
                        ),
                      ],
                      selected: {normMode},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          final next = sel.first;
                          prefsNotifier.setAudioNormalizationMode(next);
                          notifier.setNormalizationMode(next, persistPref: false);
                        }
                      },
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith((s) {
                          return s.contains(WidgetState.selected)
                              ? accent
                              : oh.surfaceCard;
                        }),
                        foregroundColor: WidgetStateProperty.resolveWith((s) {
                          return s.contains(WidgetState.selected)
                              ? onAccent
                              : oh.textPrimary;
                        }),
                        side: WidgetStatePropertyAll(
                          BorderSide(color: oh.borderHairline),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioReplayGainPreamp,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        Formatters.ltrIsolate(formatDb(preampDb)),
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('audio_tune_preamp_slider'),
                      value: preampDb,
                      min: -15.0,
                      max: 15.0,
                      divisions: 60,
                      activeColor: accent,
                      inactiveColor: oh.borderHairline,
                      onChanged: (v) {
                        final rounded =
                            ((v * 2).round() / 2.0).clamp(-15.0, 15.0);
                        prefsNotifier.setReplayGainPreampDb(rounded);
                        notifier.setReplayGainPreampDb(
                          rounded,
                          persistPref: false,
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioReplayGainFallback,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        Formatters.ltrIsolate(formatDb(fallbackDb)),
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('audio_tune_fallback_slider'),
                      value: fallbackDb,
                      min: -15.0,
                      max: 6.0,
                      divisions: 42,
                      activeColor: accent,
                      inactiveColor: oh.borderHairline,
                      onChanged: (v) {
                        final rounded =
                            ((v * 2).round() / 2.0).clamp(-15.0, 6.0);
                        prefsNotifier.setReplayGainFallbackDb(rounded);
                        notifier.setReplayGainFallbackDb(
                          rounded,
                          persistPref: false,
                        );
                      },
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const ValueKey('audio_tune_auto_analyze_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.audioAutoAnalyzeLoudness,
                        style: TextStyle(
                          color: oh.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.audioAutoAnalyzeLoudnessHint,
                        style:
                            TextStyle(color: oh.textSecondary, fontSize: 11.5),
                      ),
                      value: prefs.autoAnalyzeTrackLoudness,
                      activeTrackColor: accent,
                      activeThumbColor: onAccent,
                      onChanged: (v) {
                        prefsNotifier.setAutoAnalyzeTrackLoudness(v);
                        notifier.setAutoAnalyzeTrackLoudness(
                          v,
                          persistPref: false,
                        );
                      },
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const ValueKey('audio_tune_prevent_clipping_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.audioPreventClipping,
                        style: TextStyle(
                          color: oh.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.audioPreventClippingHint,
                        style:
                            TextStyle(color: oh.textSecondary, fontSize: 11.5),
                      ),
                      value: prefs.replayGainPreventClipping,
                      activeTrackColor: accent,
                      activeThumbColor: onAccent,
                      onChanged: (v) {
                        prefsNotifier.setReplayGainPreventClipping(v);
                        notifier.setReplayGainPreventClipping(
                          v,
                          persistPref: false,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Quick link to Skip Silence Settings
            OutlinedButton.icon(
              key: const ValueKey('audio_tune_skip_silence_btn'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                side: BorderSide(color: oh.borderHairline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                SkipSilenceSettingsSheet.show(context);
              },
              icon: Icon(Icons.graphic_eq_rounded, color: accent, size: 18),
              label: Text(
                l10n.skipSilenceSettingsTitle,
                style: TextStyle(
                  color: oh.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
