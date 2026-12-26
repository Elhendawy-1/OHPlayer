import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../components/app_update_sheet.dart';
import '../components/oh_dialogs.dart';
import '../components/visual_gesture_map_sheet.dart';
import '../components/whats_new_sheet.dart';
import '../library/library_notifier.dart';
import '../stats/watch_stats_screen.dart';
import '../tasks/background_tasks_sheet.dart';
import '../transcription/stt_models_sheet.dart';
import 'appearance_customization_screen.dart';
import 'quick_profiles_card.dart';
import 'skip_silence_settings_sheet.dart';
import 'widget_preview_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    required this.onOpenActionBarCustomizer,
    required this.onShowQuickTips,
  });

  final VoidCallback onOpenActionBarCustomizer;
  final VoidCallback onShowQuickTips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ohColors;
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final prefsNotifier = ref.read(userPreferencesProvider.notifier);
    final caps = ref.watch(deviceCapabilitiesProvider).value ??
        DeviceCapabilities.fallback();
    const skipChoices = [5, 10, 15, 20, 30, 60];
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final chevronIcon =
        isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded;

    return ColoredBox(
      color: c.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 108),
          children: [
            Text(
              l10n.settingsTitle,
              style: Theme.of(context)
                  .textTheme
                  .headlineLarge
                  ?.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 18),

            // 1. Appearance & Layout
            _CategoryHeader(
              key: const ValueKey('settings_cat_appearance'),
              icon: Icons.palette_outlined,
              title: l10n.settingsSectionAppearanceLayout,
            ),
            _SettingsNavTile(
              icon: Icons.color_lens_outlined,
              title: 'Theme, Accent & Layout',
              subtitle:
                  '${_themeModeLabel(prefs.themeMode)} · ${prefs.defaultLibraryViewGrid ? 'Grid' : 'List'}',
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppearanceCustomizationScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _SettingsCard(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => prefsNotifier.setLanguage(
                  prefs.language == AppLanguage.arabic
                      ? AppLanguage.english
                      : AppLanguage.arabic,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderHairline),
                        ),
                        child: Icon(
                          Icons.language_rounded,
                          color: accent,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.languageSectionTitle,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          l10n.languageSwitchLabel,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 22),

            // 2. Playback & Video
            _CategoryHeader(
              key: const ValueKey('settings_cat_playback'),
              icon: Icons.play_circle_outline_rounded,
              title: l10n.settingsSectionPlaybackVideo,
            ),
            const QuickProfilesCard(),
            const SizedBox(height: 12),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.customSkipPreviewTitle,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.customSkipPreviewHint,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  _SkipDirectionRow(
                    icon: Icons.replay_10_rounded,
                    label: l10n.skipBackwardLabel,
                    selected: prefs.skipBackwardSeconds,
                    prefix: '-',
                    choices: skipChoices,
                    onSelect: prefsNotifier.setSkipBackwardSeconds,
                  ),
                  const SizedBox(height: 12),
                  _SkipDirectionRow(
                    icon: Icons.forward_10_rounded,
                    label: l10n.skipForwardLabel,
                    selected: prefs.skipForwardSeconds,
                    prefix: '+',
                    choices: skipChoices,
                    onSelect: prefsNotifier.setSkipForwardSeconds,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.fast_forward_rounded, color: accent, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.holdSpeedTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        for (final speed in const [1.5, 2.0, 2.5, 3.0]) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () => prefsNotifier.setHoldSpeed(speed),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: (prefs.holdSpeed - speed).abs() < 0.01
                                      ? accent
                                      : c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color:
                                        (prefs.holdSpeed - speed).abs() < 0.01
                                            ? accent
                                            : c.borderHairline,
                                  ),
                                ),
                                child: Text(
                                  Formatters.ltrIsolate('${speed}x'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        (prefs.holdSpeed - speed).abs() < 0.01
                                            ? OHTheme.contrastSafeOnColor(
                                                accent,
                                              )
                                            : c.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (speed != 3.0) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SwitchRow(
                    title: l10n.volumeBoostTitle,
                    subtitle: l10n.volumeBoostHint,
                    value: prefs.volumeBoostEnabled,
                    onChanged: prefsNotifier.setVolumeBoostEnabled,
                  ),
                  _SwitchRow(
                    title: l10n.smartRewindTitle,
                    subtitle: l10n.smartRewindHint,
                    value: prefs.smartRewindOnResume,
                    onChanged: prefsNotifier.setSmartRewindOnResume,
                  ),
                  _SwitchRow(
                    title: l10n.autoPlayNextTitle,
                    value: prefs.autoPlayNext,
                    onChanged: prefsNotifier.setAutoPlayNext,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SettingsNavTile(
              icon: Icons.tune_rounded,
              title: l10n.actionBarCustomizerTitle,
              subtitle: l10n.customizeBarHint,
              accent: accent,
              chevronIcon: chevronIcon,
              borderColor: accent.withValues(alpha: 0.35),
              onTap: onOpenActionBarCustomizer,
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              icon: Icons.swipe_vertical_rounded,
              title: l10n.gestureCustomizerTitle,
              subtitle:
                  '${l10n.gestureSideLeft}: ${gestureVerticalLabel(prefs.leftVerticalSwipe, l10n)} · ${l10n.gestureSideRight}: ${gestureVerticalLabel(prefs.rightVerticalSwipe, l10n)}',
              accent: accent,
              chevronIcon: chevronIcon,
              borderColor: accent.withValues(alpha: 0.35),
              onTap: () => VisualGestureMapSheet.show(context),
            ),

            const SizedBox(height: 22),

            // 3. Audio & Skip Silence
            _CategoryHeader(
              key: const ValueKey('settings_cat_audio'),
              icon: Icons.graphic_eq_rounded,
              title: l10n.settingsSectionAudioSkipSilence,
            ),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SwitchRow(
                    title: l10n.audioSectionToggle,
                    subtitle: l10n.audioSectionHint,
                    value: prefs.audioSectionEnabled,
                    onChanged: prefsNotifier.setAudioSectionEnabled,
                  ),
                  _AudioMinDurationRow(
                    title: l10n.audioMinDurationTitle,
                    selectedSec: prefs.audioMinDurationSec,
                    valueLabel: l10n.audioMinDurationValue(
                      prefs.audioMinDurationSec,
                    ),
                    onSelect: prefsNotifier.setAudioMinDurationSec,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('open_skip_silence_settings_tile'),
              icon: Icons.fast_forward_outlined,
              title: l10n.skipSilenceSettingsTitle,
              subtitle: prefs.skipSilenceEnabled
                  ? 'On · ${prefs.skipSilenceSensitivity.name}'
                  : 'Off · Tap to configure thresholds',
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => SkipSilenceSettingsSheet.show(context),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('open_stt_models_tile'),
              icon: Icons.subtitles_outlined,
              title: l10n.sttModelsAndLanguageTitle,
              subtitle:
                  'Offline Whisper · ${prefs.selectedWhisperModelId} (${prefs.defaultTranscriptionLang.toUpperCase()})',
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => SttModelsSheet.show(
                context,
                selectedModelId: prefs.selectedWhisperModelId,
                onModelSelected: prefsNotifier.setSelectedWhisperModelId,
              ),
            ),

            const SizedBox(height: 22),

            // 4. Media Library & Storage
            _CategoryHeader(
              key: const ValueKey('settings_cat_library'),
              icon: Icons.video_library_outlined,
              title: l10n.settingsSectionMediaLibraryStorage,
            ),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SwitchRow(
                    title: l10n.hideShortClipsTitle,
                    subtitle: l10n.hideShortClipsHint,
                    value: prefs.hideShortClips,
                    onChanged: prefsNotifier.setHideShortClips,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.borderHairline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _confirmClearHistory(context, ref),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: accent,
                        size: 18,
                      ),
                      label: Text(
                        l10n.clearHistoryBtn,
                        style: TextStyle(color: c.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const ContinueWatchingWidgetPreviewCard(),

            const SizedBox(height: 22),

            // 5. Updates
            _CategoryHeader(
              key: const ValueKey('settings_cat_updates'),
              icon: Icons.system_update_rounded,
              title: l10n.settingsSectionSystemUpdates,
            ),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SwitchRow(
                    title: l10n.autoCheckUpdatesTitle,
                    subtitle: l10n.autoCheckUpdatesHint,
                    value: prefs.autoCheckUpdatesOnStartup,
                    onChanged: prefsNotifier.setAutoCheckUpdatesOnStartup,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: accent.withValues(alpha: 0.45)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        final notifier = ref.read(appUpdateProvider.notifier);
                        await notifier.checkForUpdate(manual: true);
                        if (!context.mounted) return;
                        final updateState = ref.read(appUpdateProvider);
                        if (updateState.availableUpdate != null) {
                          await AppUpdateSheet.show(context);
                        } else if (updateState.phase ==
                            AppUpdatePhase.upToDate) {
                          showOhSnackBar(
                            context,
                            l10n.updateUpToDateNotice(
                              ref.read(appUpdateCurrentVersionProvider),
                            ),
                          );
                        } else {
                          showOhSnackBar(
                            context,
                            l10n.updateCheckFailedNotice,
                          );
                        }
                      },
                      icon: Icon(
                        Icons.system_update_rounded,
                        color: accent,
                        size: 18,
                      ),
                      label: Text(
                        l10n.updateCheckBtn,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('open_background_tasks_tile'),
              icon: Icons.downloading_rounded,
              title: 'Background Tasks',
              subtitle: 'Manage exports, model downloads & updates',
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => BackgroundTasksSheet.show(context),
            ),

            const SizedBox(height: 22),

            // 6. Stats & Diagnostics
            _CategoryHeader(
              key: const ValueKey('settings_cat_stats'),
              icon: Icons.bar_chart_rounded,
              title: l10n.settingsSectionStatsDiagnostics,
            ),
            _SettingsNavTile(
              icon: Icons.bar_chart_rounded,
              title: l10n.watchStatsTitle,
              subtitle: l10n.watchStatsSubtitle,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WatchStatsScreen(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.deviceProfileTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _CapabilityCard(
                    icon: Icons.smartphone_rounded,
                    label: l10n.displayMetric,
                    value: Formatters.ltrIsolate(caps.resolutionLabel),
                    subValue: Formatters.ltrIsolate(caps.refreshRateLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CapabilityCard(
                    icon: Icons.hdr_on_rounded,
                    label: l10n.hdrMetric,
                    value: caps.supportsHdr10Plus
                        ? Formatters.ltrIsolate('HDR10+')
                        : (caps.supportsHdr
                            ? Formatters.ltrIsolate('HDR10 / HLG')
                            : l10n.statusSdrFallback),
                    subValue: Formatters.ltrIsolate(
                      DecoderMode.hardware.mpvHwdec,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _CapabilityCard(
                    icon: Icons.graphic_eq_rounded,
                    label: l10n.audioMetric,
                    value: Formatters.ltrIsolate('lavfi DSP'),
                    subValue: Formatters.ltrIsolate('FFmpeg + DTS/AC3'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CapabilityCard(
                    icon: Icons.memory_rounded,
                    label: l10n.inputMetric,
                    value: Formatters.ltrIsolate(caps.osLabel),
                    subValue: Formatters.ltrIsolate(caps.deviceModel),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => VisualGestureMapSheet.show(context),
              icon: Icon(Icons.touch_app_rounded, color: accent, size: 18),
              label: Text(
                l10n.gestureMapTitle,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),

            const SizedBox(height: 22),

            // 7. About
            _CategoryHeader(
              key: const ValueKey('settings_cat_about'),
              icon: Icons.info_outline_rounded,
              title: l10n.settingsSectionAbout,
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => WhatsNewSheet.show(context),
              icon: Icon(Icons.new_releases_outlined, color: accent, size: 18),
              label: Text(
                l10n.whatsNewBtn,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: onShowQuickTips,
              child: Text(
                l10n.openQuickGuideBtn,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.borderHairline),
              ),
              child: Text(
                Formatters.ltrIsolate(
                  l10n.nextPhaseCta(AppConstants.currentAppVersion),
                ),
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _themeModeLabel(AppThemeMode mode) => switch (mode) {
        AppThemeMode.light => 'Light',
        AppThemeMode.dark => 'Dark',
        AppThemeMode.amoled => 'AMOLED Black',
        AppThemeMode.system => 'System',
      };

  void _confirmClearHistory(BuildContext context, WidgetRef ref) {
    final c = context.ohColors;
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        title: Text(
          l10n.clearHistoryConfirmTitle,
          style: TextStyle(color: c.textPrimary),
        ),
        content: Text(
          l10n.clearHistoryConfirmMsg,
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: TextStyle(color: c.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(libraryProvider.notifier).clearWatchHistory();
            },
            child: Text(
              l10n.clearHistoryBtn,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({
    super.key,
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                color: c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.chevronIcon,
    required this.onTap,
    this.borderColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final IconData chevronIcon;
  final VoidCallback onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Material(
      color: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor ?? c.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(chevronIcon, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioMinDurationRow extends StatelessWidget {
  const _AudioMinDurationRow({
    required this.title,
    required this.selectedSec,
    required this.valueLabel,
    required this.onSelect,
  });

  final String title;
  final int selectedSec;
  final String valueLabel;
  final ValueChanged<int> onSelect;

  static const List<int> _choices = [0, 15, 30, 60];

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 14, color: c.textPrimary),
                ),
              ),
              Text(
                valueLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                for (final sec in _choices) ...[
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onSelect(sec),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selectedSec == sec
                              ? accent
                              : c.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selectedSec == sec
                                ? accent
                                : c.borderHairline,
                          ),
                        ),
                        child: Text(
                          sec == 0 ? 'Off' : '${sec}s',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selectedSec == sec
                                ? OHTheme.contrastSafeOnColor(accent)
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (sec != _choices.last) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.borderHairline),
      ),
      child: child,
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 14, color: c.textPrimary),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: accent,
            activeThumbColor: OHTheme.contrastSafeOnColor(accent),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SkipDirectionRow extends StatelessWidget {
  const _SkipDirectionRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.prefix,
    required this.choices,
    required this.onSelect,
  });

  final IconData icon;
  final String label;
  final int selected;
  final String prefix;
  final List<int> choices;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(icon, color: accent, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: c.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              Formatters.ltrIsolate('$prefix${selected}s'),
              style: TextStyle(
                color: accent,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rows = constraints.maxWidth >= 360
                  ? [choices]
                  : [choices.sublist(0, 3), choices.sublist(3)];
              return Column(
                children: [
                  for (var r = 0; r < rows.length; r++) ...[
                    Row(
                      children: [
                        for (var i = 0; i < rows[r].length; i++) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () => onSelect(rows[r][i]),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: rows[r][i] == selected
                                      ? accent
                                      : c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: rows[r][i] == selected
                                        ? accent
                                        : c.borderHairline,
                                  ),
                                ),
                                child: Text(
                                  Formatters.ltrIsolate(
                                    '$prefix${rows[r][i]}s',
                                  ),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: rows[r][i] == selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: rows[r][i] == selected
                                        ? OHTheme.contrastSafeOnColor(accent)
                                        : c.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (i != rows[r].length - 1)
                            const SizedBox(width: 6),
                        ],
                      ],
                    ),
                    if (r != rows.length - 1) const SizedBox(height: 6),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subValue,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subValue;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: c.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
