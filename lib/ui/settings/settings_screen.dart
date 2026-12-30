import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/backup/offline_backup_service.dart';
import '../../data/db/oh_database.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/stats/audio_stats_store.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/audio_lyrics_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../audio/audio_tabs_customize_sheet.dart';
import '../audio/audio_tune_sheet.dart';
import '../audio/global_audio_mini_bar.dart';
import '../components/app_update_sheet.dart';
import '../components/oh_dialogs.dart';
import '../components/visual_gesture_map_sheet.dart';
import '../components/whats_new_sheet.dart';
import '../library/library_notifier.dart';
import '../stats/watch_stats_screen.dart';
import '../tasks/background_tasks_sheet.dart';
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
    final caps =
        ref.watch(deviceCapabilitiesProvider).value ??
        DeviceCapabilities.fallback();
    const skipChoices = [5, 10, 15, 20, 30, 60];
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    const chevronIcon = Icons.chevron_right_rounded;

    final hasActiveAudio = ref.watch(
      audioPlaybackProvider.select((s) => s.activeTrack != null),
    );

    return ColoredBox(
      color: c.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            GlobalAudioMiniBarLayout.scrollBottomClearance(
              context,
              hasActiveAudio: hasActiveAudio,
            ),
          ),
          children: [
            Text(
              l10n.settingsTitle,
              style: Theme.of(
                context,
              ).textTheme.headlineLarge?.copyWith(color: c.textPrimary),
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
              title: l10n.settingsAppearanceTitle,
              subtitle:
                  '${_themeModeLabel(prefs.themeMode, isRtl)} · ${prefs.defaultLibraryViewGrid ? (isRtl ? 'شبكة' : 'Grid') : (isRtl ? 'قائمة' : 'List')}',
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
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.customSkipPreviewHint,
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium?.copyWith(color: c.textSecondary),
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
                          style: Theme.of(context).textTheme.titleMedium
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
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
                                        ? OHTheme.contrastSafeOnColor(accent)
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
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SwitchRow(
                    title: l10n.audioGaplessTitle,
                    subtitle: l10n.audioGaplessHint,
                    value: prefs.gaplessPlaybackEnabled,
                    onChanged: prefsNotifier.setGaplessPlaybackEnabled,
                  ),
                  Divider(height: 12, color: c.borderHairline),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.audioCrossfadeTitle,
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              l10n.audioCrossfadeHint,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        prefs.crossfadeDurationSec == 0
                            ? l10n.audioCrossfadeOff
                            : Formatters.ltrIsolate(
                                l10n.audioCrossfadeSeconds(
                                  prefs.crossfadeDurationSec,
                                ),
                              ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: prefs.crossfadeDurationSec == 0
                              ? c.textMuted
                              : accent,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('settings_audio_crossfade_slider'),
                      value: prefs.crossfadeDurationSec.clamp(0, 12).toDouble(),
                      min: 0,
                      max: 12,
                      divisions: 12,
                      activeColor: accent,
                      inactiveColor: c.borderHairline,
                      onChanged: (v) =>
                          prefsNotifier.setCrossfadeDurationSec(v.round()),
                    ),
                  ),
                  Divider(height: 12, color: c.borderHairline),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.audioDefaultSpeedTitle,
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              l10n.audioDefaultSpeedHint,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Formatters.ltrIsolate(
                          '${prefs.defaultAudioSpeed.clamp(0.25, 3.0).toStringAsFixed(2)}x',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('settings_audio_default_speed_slider'),
                      value: ((prefs.defaultAudioSpeed.clamp(0.25, 3.0) * 20)
                                  .round() /
                              20.0)
                          .clamp(0.25, 3.0),
                      min: 0.25,
                      max: 3.0,
                      divisions: 55,
                      activeColor: accent,
                      inactiveColor: c.borderHairline,
                      onChanged: (v) => prefsNotifier.setDefaultAudioSpeed(
                        ((v * 20).round() / 20.0).clamp(0.25, 3.0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.audioNormalizationTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.audioNormalizationHint,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AudioNormalizationMode>(
                      key: const ValueKey('settings_audio_norm_mode_control'),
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
                      selected: {prefs.audioNormalizationMode},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          prefsNotifier.setAudioNormalizationMode(sel.first);
                        }
                      },
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith((s) {
                          return s.contains(WidgetState.selected)
                              ? accent
                              : c.surfaceElevated;
                        }),
                        foregroundColor: WidgetStateProperty.resolveWith((s) {
                          return s.contains(WidgetState.selected)
                              ? OHTheme.contrastSafeOnColor(accent)
                              : c.textPrimary;
                        }),
                        side: WidgetStatePropertyAll(
                          BorderSide(color: c.borderHairline),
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
                          style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                        ),
                      ),
                      Text(
                        Formatters.ltrIsolate(
                          AudioTuneSheet.formatDb(prefs.replayGainPreampDb),
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('settings_audio_preamp_slider'),
                      value:
                          prefs.replayGainPreampDb.clamp(-15.0, 15.0).toDouble(),
                      min: -15.0,
                      max: 15.0,
                      divisions: 60,
                      activeColor: accent,
                      inactiveColor: c.borderHairline,
                      onChanged: (v) => prefsNotifier.setReplayGainPreampDb(
                        ((v * 2).round() / 2.0).clamp(-15.0, 15.0),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioReplayGainFallback,
                          style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                        ),
                      ),
                      Text(
                        Formatters.ltrIsolate(
                          AudioTuneSheet.formatDb(prefs.replayGainFallbackDb),
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      key: const ValueKey('settings_audio_fallback_slider'),
                      value:
                          prefs.replayGainFallbackDb.clamp(-15.0, 6.0).toDouble(),
                      min: -15.0,
                      max: 6.0,
                      divisions: 42,
                      activeColor: accent,
                      inactiveColor: c.borderHairline,
                      onChanged: (v) => prefsNotifier.setReplayGainFallbackDb(
                        ((v * 2).round() / 2.0).clamp(-15.0, 6.0),
                      ),
                    ),
                  ),
                  _SwitchRow(
                    title: l10n.audioAutoAnalyzeLoudness,
                    subtitle: l10n.audioAutoAnalyzeLoudnessHint,
                    value: prefs.autoAnalyzeTrackLoudness,
                    onChanged: prefsNotifier.setAutoAnalyzeTrackLoudness,
                  ),
                  _SwitchRow(
                    title: l10n.audioPreventClipping,
                    subtitle: l10n.audioPreventClippingHint,
                    value: prefs.replayGainPreventClipping,
                    onChanged: prefsNotifier.setReplayGainPreventClipping,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('open_audio_customize_tile'),
              icon: Icons.dashboard_customize_rounded,
              title: l10n.settingsAudioCustomizeTitle,
              subtitle: l10n.settingsAudioCustomizeSubtitle,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => AudioTabsCustomizeSheet.show(
                context,
                onNotificationActionsChanged: () => ref
                    .read(audioPlaybackProvider.notifier)
                    .syncNotificationAndWidget(),
              ),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('open_skip_silence_settings_tile'),
              icon: Icons.fast_forward_outlined,
              title: l10n.skipSilenceSettingsTitle,
              subtitle: prefs.skipSilenceEnabled
                  ? '${l10n.skipSilenceEnableTitle} · ${switch (prefs.skipSilenceSensitivity) {
                        SkipSilenceSensitivity.low =>
                          l10n.skipSilenceSensitivityLow,
                        SkipSilenceSensitivity.balanced =>
                          l10n.skipSilenceSensitivityBalanced,
                        SkipSilenceSensitivity.high =>
                          l10n.skipSilenceSensitivityHigh,
                      }}'
                  : (isRtl
                        ? 'متوقف · اضغط لضبط الحساسية والمدة'
                        : 'Off · Tap to configure thresholds'),
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => SkipSilenceSettingsSheet.show(context),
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

            // Backup & Restore (.ohbackup v2)
            _CategoryHeader(
              key: const ValueKey('settings_cat_backup'),
              icon: Icons.backup_rounded,
              title: l10n.backupRestoreSectionTitle,
            ),
            _SettingsNavTile(
              key: const ValueKey('backup_export_tile'),
              icon: Icons.file_upload_outlined,
              title: l10n.backupExportTitle,
              subtitle: l10n.backupExportSubtitle,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => _exportBackup(context, ref),
            ),
            const SizedBox(height: 10),
            _SettingsNavTile(
              key: const ValueKey('backup_restore_tile'),
              icon: Icons.file_download_outlined,
              title: l10n.backupRestoreTitle,
              subtitle: l10n.backupRestoreSubtitle,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => _restoreBackup(context, ref),
            ),

            const SizedBox(height: 22),

            _SettingsNavTile(
              key: const ValueKey('open_background_tasks_tile'),
              icon: Icons.downloading_rounded,
              title: l10n.settingsTasks,
              subtitle: l10n.settingsTasksHint,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => BackgroundTasksSheet.show(context),
            ),

            const SizedBox(height: 22),

            // Stats & Diagnostics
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
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: c.textPrimary),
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
            _CategoryHeader(
              key: const ValueKey('settings_cat_help'),
              icon: Icons.help_outline_rounded,
              title: l10n.settingsHelp,
            ),
            _SettingsNavTile(
              icon: Icons.lightbulb_outline_rounded,
              title: l10n.openQuickGuideBtn,
              subtitle: l10n.settingsGuideHint,
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: onShowQuickTips,
            ),
            const SizedBox(height: 22),
            _CategoryHeader(
              key: const ValueKey('settings_cat_about'),
              icon: Icons.info_outline_rounded,
              title: l10n.settingsSectionAbout,
            ),
            _SettingsNavTile(
              icon: Icons.new_releases_outlined,
              title: l10n.whatsNewBtn,
              subtitle: l10n.nextPhaseCta(AppConstants.currentAppVersion),
              accent: accent,
              chevronIcon: chevronIcon,
              onTap: () => WhatsNewSheet.show(context),
            ),
            const SizedBox(height: 22),
            // Updates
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
                      onPressed:
                          ref.watch(
                            appUpdateProvider.select(
                              (s) => s.phase == AppUpdatePhase.checking,
                            ),
                          )
                          ? null
                          : () async {
                              final notifier = ref.read(
                                appUpdateProvider.notifier,
                              );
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
                                  icon: Icons.error_outline_rounded,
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
          ],
        ),
      ),
    );
  }

  static String _themeModeLabel(AppThemeMode mode, bool ar) => switch (mode) {
    AppThemeMode.light => ar ? 'فاتح' : 'Light',
    AppThemeMode.dark => ar ? 'داكن' : 'Dark',
    AppThemeMode.amoled => ar ? 'أسود AMOLED' : 'AMOLED Black',
    AppThemeMode.system => ar ? 'النظام' : 'System',
  };

  static Map<String, dynamic> _serializePreferences(UserPreferences p) => {
    'skipBackwardSeconds': p.skipBackwardSeconds,
    'skipForwardSeconds': p.skipForwardSeconds,
    'holdSpeed': p.holdSpeed,
    'smartRewindOnResume': p.smartRewindOnResume,
    'hideShortClips': p.hideShortClips,
    'volumeBoostEnabled': p.volumeBoostEnabled,
    'forceSdr': p.forceSdr,
    'accentPreset': p.accentPreset.key,
    'themeMode': p.themeMode.key,
    'customAccentHex': p.customAccentHex,
    'useDynamicColor': p.useDynamicColor,
    'highContrastMode': p.highContrastMode,
    'defaultLibraryViewGrid': p.defaultLibraryViewGrid,
    'gridColumns': p.gridColumns,
    'layoutDensity': p.layoutDensity.key,
    'thumbnailSize': p.thumbnailSize.key,
    'showMetadataDuration': p.showMetadataDuration,
    'showMetadataSize': p.showMetadataSize,
    'showMetadataResolution': p.showMetadataResolution,
    'showMetadataFolder': p.showMetadataFolder,
    'defaultLandingTab': p.defaultLandingTab,
    'navBarStyle': p.navBarStyle.key,
    'language': p.language.tag,
    'skipSilenceEnabled': p.skipSilenceEnabled,
    'skipSilenceSensitivity': p.skipSilenceSensitivity.key,
    'skipSilenceMinDurationMs': p.skipSilenceMinDurationMs,
    'skipSilenceRetainedPauseMs': p.skipSilenceRetainedPauseMs,
    'skipSilenceSpeechPaddingMs': p.skipSilenceSpeechPaddingMs,
    'skipSilenceMusicAware': p.skipSilenceMusicAware,
    'nightVisualFilter': p.nightVisualFilter,
    'autoPlayNext': p.autoPlayNext,
    'audioSectionEnabled': p.audioSectionEnabled,
    'sleepTimerFadeOut': p.sleepTimerFadeOut,
    'widgetMaxItems': p.widgetMaxItems,
    'audioMinDurationSec': p.audioMinDurationSec,
    'autoCheckUpdatesOnStartup': p.autoCheckUpdatesOnStartup,
    'gaplessPlaybackEnabled': p.gaplessPlaybackEnabled,
    'crossfadeDurationSec': p.crossfadeDurationSec,
    'defaultAudioSpeed': p.defaultAudioSpeed,
    'audioPitch': p.audioPitch,
    'audioNormalizationMode': p.audioNormalizationMode.key,
    'replayGainPreampDb': p.replayGainPreampDb,
    'replayGainFallbackDb': p.replayGainFallbackDb,
    'autoAnalyzeTrackLoudness': p.autoAnalyzeTrackLoudness,
    'replayGainPreventClipping': p.replayGainPreventClipping,
  };

  static Future<void> _applyPreferencesFromBackup(
    UserPreferencesNotifier notifier,
    Map<String, dynamic> m,
  ) async {
    if (m.isEmpty) return;
    if (m['skipBackwardSeconds'] is num) {
      await notifier.setSkipBackwardSeconds(
        (m['skipBackwardSeconds'] as num).toInt(),
      );
    }
    if (m['skipForwardSeconds'] is num) {
      await notifier.setSkipForwardSeconds(
        (m['skipForwardSeconds'] as num).toInt(),
      );
    }
    if (m['holdSpeed'] is num) {
      await notifier.setHoldSpeed((m['holdSpeed'] as num).toDouble());
    }
    if (m['smartRewindOnResume'] is bool) {
      await notifier.setSmartRewindOnResume(m['smartRewindOnResume'] as bool);
    }
    if (m['hideShortClips'] is bool) {
      await notifier.setHideShortClips(m['hideShortClips'] as bool);
    }
    if (m['volumeBoostEnabled'] is bool) {
      await notifier.setVolumeBoostEnabled(m['volumeBoostEnabled'] as bool);
    }
    if (m['forceSdr'] is bool) {
      await notifier.setForceSdr(m['forceSdr'] as bool);
    }
    if (m['accentPreset'] is String) {
      await notifier.setAccentPreset(
        AccentPreset.fromKey(m['accentPreset'] as String),
      );
    }
    if (m['themeMode'] is String) {
      await notifier.setThemeMode(
        AppThemeMode.fromKey(m['themeMode'] as String),
      );
    }
    if (m.containsKey('customAccentHex')) {
      final rawHex = m['customAccentHex'];
      await notifier.setCustomAccentHex(rawHex is num ? rawHex.toInt() : null);
    }
    if (m['useDynamicColor'] is bool) {
      await notifier.setUseDynamicColor(m['useDynamicColor'] as bool);
    }
    if (m['highContrastMode'] is bool) {
      await notifier.setHighContrastMode(m['highContrastMode'] as bool);
    }
    if (m['defaultLibraryViewGrid'] is bool) {
      await notifier.setDefaultLibraryViewGrid(
        m['defaultLibraryViewGrid'] as bool,
      );
    }
    if (m['gridColumns'] is num) {
      await notifier.setGridColumns((m['gridColumns'] as num).toInt());
    }
    if (m['layoutDensity'] is String) {
      await notifier.setLayoutDensity(
        LayoutDensity.fromKey(m['layoutDensity'] as String),
      );
    }
    if (m['thumbnailSize'] is String) {
      await notifier.setThumbnailSize(
        ThumbnailSize.fromKey(m['thumbnailSize'] as String),
      );
    }
    if (m['showMetadataDuration'] is bool) {
      await notifier.setShowMetadataDuration(m['showMetadataDuration'] as bool);
    }
    if (m['showMetadataSize'] is bool) {
      await notifier.setShowMetadataSize(m['showMetadataSize'] as bool);
    }
    if (m['showMetadataResolution'] is bool) {
      await notifier.setShowMetadataResolution(
        m['showMetadataResolution'] as bool,
      );
    }
    if (m['showMetadataFolder'] is bool) {
      await notifier.setShowMetadataFolder(m['showMetadataFolder'] as bool);
    }
    if (m['defaultLandingTab'] is String) {
      await notifier.setDefaultLandingTab(m['defaultLandingTab'] as String);
    }
    if (m['navBarStyle'] is String) {
      await notifier.setNavBarStyle(
        NavBarStyle.fromKey(m['navBarStyle'] as String),
      );
    }
    if (m['language'] is String) {
      await notifier.setLanguage(AppLanguage.fromTag(m['language'] as String));
    }
    if (m['skipSilenceEnabled'] is bool) {
      await notifier.setSkipSilenceEnabled(m['skipSilenceEnabled'] as bool);
    }
    if (m['skipSilenceSensitivity'] is String) {
      await notifier.setSkipSilenceSensitivity(
        SkipSilenceSensitivity.fromKey(m['skipSilenceSensitivity'] as String),
      );
    }
    if (m['skipSilenceMinDurationMs'] is num) {
      await notifier.setSkipSilenceMinDurationMs(
        (m['skipSilenceMinDurationMs'] as num).toInt(),
      );
    }
    if (m['skipSilenceRetainedPauseMs'] is num) {
      await notifier.setSkipSilenceRetainedPauseMs(
        (m['skipSilenceRetainedPauseMs'] as num).toInt(),
      );
    }
    if (m['skipSilenceSpeechPaddingMs'] is num) {
      await notifier.setSkipSilenceSpeechPaddingMs(
        (m['skipSilenceSpeechPaddingMs'] as num).toInt(),
      );
    }
    if (m['skipSilenceMusicAware'] is bool) {
      await notifier.setSkipSilenceMusicAware(
        m['skipSilenceMusicAware'] as bool,
      );
    }
    if (m['nightVisualFilter'] is bool) {
      await notifier.setNightVisualFilter(m['nightVisualFilter'] as bool);
    }
    if (m['autoPlayNext'] is bool) {
      await notifier.setAutoPlayNext(m['autoPlayNext'] as bool);
    }
    if (m['audioSectionEnabled'] is bool) {
      await notifier.setAudioSectionEnabled(m['audioSectionEnabled'] as bool);
    }
    if (m['sleepTimerFadeOut'] is bool) {
      await notifier.setSleepTimerFadeOut(m['sleepTimerFadeOut'] as bool);
    }
    if (m['widgetMaxItems'] is num) {
      await notifier.setWidgetMaxItems((m['widgetMaxItems'] as num).toInt());
    }
    if (m['audioMinDurationSec'] is num) {
      await notifier.setAudioMinDurationSec(
        (m['audioMinDurationSec'] as num).toInt(),
      );
    }
    if (m['autoCheckUpdatesOnStartup'] is bool) {
      await notifier.setAutoCheckUpdatesOnStartup(
        m['autoCheckUpdatesOnStartup'] as bool,
      );
    }
    if (m['gaplessPlaybackEnabled'] is bool) {
      await notifier.setGaplessPlaybackEnabled(
        m['gaplessPlaybackEnabled'] as bool,
      );
    }
    if (m['crossfadeDurationSec'] is num) {
      await notifier.setCrossfadeDurationSec(
        (m['crossfadeDurationSec'] as num).toInt(),
      );
    }
    if (m['defaultAudioSpeed'] is num) {
      await notifier.setDefaultAudioSpeed(
        (m['defaultAudioSpeed'] as num).toDouble(),
      );
    }
    if (m['audioPitch'] is num) {
      await notifier.setAudioPitch((m['audioPitch'] as num).toDouble());
    }
    if (m['audioNormalizationMode'] is String) {
      await notifier.setAudioNormalizationMode(
        AudioNormalizationMode.fromKey(m['audioNormalizationMode'] as String),
      );
    }
    if (m['replayGainPreampDb'] is num) {
      await notifier.setReplayGainPreampDb(
        (m['replayGainPreampDb'] as num).toDouble(),
      );
    }
    if (m['replayGainFallbackDb'] is num) {
      await notifier.setReplayGainFallbackDb(
        (m['replayGainFallbackDb'] as num).toDouble(),
      );
    }
    if (m['autoAnalyzeTrackLoudness'] is bool) {
      await notifier.setAutoAnalyzeTrackLoudness(
        m['autoAnalyzeTrackLoudness'] as bool,
      );
    }
    if (m['replayGainPreventClipping'] is bool) {
      await notifier.setReplayGainPreventClipping(
        m['replayGainPreventClipping'] as bool,
      );
    }
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final extState = ref.read(extendedMetadataProvider);
      final prefs =
          ref.read(userPreferencesProvider).value ?? const UserPreferences();
      final store = ref.read(dataStoreProvider);

      final favUris = await store.watchFavoriteUris().first;
      final dbPlaylists = await store.watchPlaylists().first;
      final dbPlaylistItems = await store.watchAllPlaylistItems().first;
      final dbBookmarks = await store.watchAllBookmarks().first;
      final dbAudioFolders = await store.getAllAudioFolderConfigs();

      final itemsByPlaylist = <int, List<PlaylistItem>>{};
      for (final item in dbPlaylistItems) {
        itemsByPlaylist.putIfAbsent(item.playlistId, () => []).add(item);
      }
      final playlistsPayload = <Map<String, dynamic>>[
        for (final pl in dbPlaylists)
          {
            'name': pl.name,
            'mediaType': pl.mediaType,
            'uris': ((itemsByPlaylist[pl.id] ?? const <PlaylistItem>[])
                  ..sort((a, b) => a.position.compareTo(b.position)))
                .map((i) => i.contentUri)
                .toList(),
          },
      ];
      final bookmarksPayload = <Map<String, dynamic>>[
        for (final bm in dbBookmarks)
          {
            'contentUri': bm.contentUri,
            'positionMs': bm.positionMs,
            'label': bm.label,
            'createdAt': bm.createdAt,
          },
      ];
      final audioFoldersPayload = <Map<String, dynamic>>[
        for (final cfg in dbAudioFolders)
          {
            'folderId': cfg.folderId,
            'folderName': cfg.folderName,
            'folderPath': cfg.folderPath,
            'isIncluded': cfg.isIncluded,
            'isExcluded': cfg.isExcluded,
            'customSpeed': cfg.customSpeed,
          },
      ];

      final rawJson = OfflineBackupService.encodeBackup(
        extendedMetadata: extState,
        preferences: _serializePreferences(prefs),
        favoriteUris: favUris.toList(),
        audioQueuesJson:
            ref.read(audioPlaybackProvider.notifier).exportQueuesJson(),
        audioStatsJson:
            ref.read(audioListeningStatsProvider.notifier).exportJson(),
        audioCustomizationJson:
            ref.read(audioCustomizationProvider.notifier).exportJson(),
        audioLyricsJson: ref.read(audioLyricsProvider.notifier).exportJson(),
        playlists: playlistsPayload,
        bookmarks: bookmarksPayload,
        audioFolderConfigs: audioFoldersPayload,
      );

      final bytes = utf8.encode(rawJson);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'oh_player_backup_$stamp.${OfflineBackupService.fileExtension}';

      String? savedPath;
      try {
        savedPath = await FilePicker.platform.saveFile(
          dialogTitle: l10n.backupExportTitle,
          fileName: fileName,
          bytes: bytes,
        );
      } catch (_) {}

      if (savedPath == null || savedPath.trim().isEmpty) {
        final dir = await getTemporaryDirectory();
        final tempFile = File('${dir.path}/$fileName');
        await tempFile.writeAsBytes(bytes, flush: true);
        await ref.read(platformBridgeProvider).shareMedia(
              items: [
                {
                  'contentUri': Uri.file(tempFile.path).toString(),
                  'filePath': tempFile.path,
                  'displayName': fileName,
                  'mimeType': 'application/json',
                },
              ],
              chooserTitle: l10n.backupExportTitle,
            );
      } else {
        final f = File(savedPath);
        if (!await f.exists() || await f.length() == 0) {
          await f.writeAsBytes(bytes, flush: true);
        }
      }

      if (context.mounted) {
        showOhSnackBar(context, l10n.backupExportSuccess);
      }
    } catch (_) {
      if (context.mounted) {
        showOhSnackBar(
          context,
          l10n.backupInvalidError,
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.backupRestoreTitle,
        type: FileType.any,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty || !context.mounted) return;
      final file = picked.files.first;
      String rawJson;
      if (file.bytes != null) {
        rawJson = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null && file.path!.isNotEmpty) {
        rawJson = await File(file.path!).readAsString();
      } else {
        if (context.mounted) {
          showOhSnackBar(
            context,
            l10n.backupInvalidError,
            icon: Icons.error_outline_rounded,
          );
        }
        return;
      }

      final res = OfflineBackupService.decodeBackup(rawJson);
      if (!res.ok) {
        if (context.mounted) {
          final msg = res.errorCode == 'unsupported_version'
              ? l10n.backupUnsupportedVersionError
              : l10n.backupInvalidError;
          showOhSnackBar(context, msg, icon: Icons.error_outline_rounded);
        }
        return;
      }

      if (res.extendedMetadata != null) {
        ref
            .read(extendedMetadataProvider.notifier)
            .restoreFromBackupMap(res.extendedMetadata!.toBackupJson());
      }
      if (res.preferences != null && res.preferences!.isNotEmpty) {
        await _applyPreferencesFromBackup(
          ref.read(userPreferencesProvider.notifier),
          res.preferences!,
        );
      }
      if (res.audioQueuesJson != null) {
        await ref
            .read(audioPlaybackProvider.notifier)
            .importQueuesJson(res.audioQueuesJson!);
      }
      if (res.audioStatsJson != null) {
        await ref
            .read(audioListeningStatsProvider.notifier)
            .importJson(res.audioStatsJson!);
      }
      if (res.audioCustomizationJson != null) {
        await ref
            .read(audioCustomizationProvider.notifier)
            .importJson(res.audioCustomizationJson!);
      }
      if (res.audioLyricsJson != null) {
        await ref
            .read(audioLyricsProvider.notifier)
            .importJson(res.audioLyricsJson!);
      }

      final store = ref.read(dataStoreProvider);
      if (res.favoriteUris.isNotEmpty) {
        final existingFavs = await store.watchFavoriteUris().first;
        for (final uri in res.favoriteUris) {
          if (!existingFavs.contains(uri)) {
            await store.toggleFavorite(uri);
          }
        }
      }
      if (res.playlists.isNotEmpty) {
        final existing = await store.watchPlaylists().first;
        final existingKeys = existing
            .map((p) => '${p.mediaType}:${p.name.toLowerCase()}')
            .toSet();
        for (final plMap in res.playlists) {
          final name = plMap['name']?.toString().trim() ?? '';
          if (name.isEmpty) continue;
          final mediaType = plMap['mediaType']?.toString() ?? 'video';
          final key = '$mediaType:${name.toLowerCase()}';
          final uris = (plMap['uris'] is List)
              ? (plMap['uris'] as List)
                  .map((e) => e.toString())
                  .where((e) => e.isNotEmpty)
                  .toList()
              : const <String>[];
          if (!existingKeys.contains(key)) {
            final newId = await store.createPlaylist(
              name,
              mediaType: mediaType,
            );
            if (uris.isNotEmpty) {
              await store.addVideosToPlaylist(newId, uris);
            }
            existingKeys.add(key);
          }
        }
      }
      if (res.bookmarks.isNotEmpty) {
        final existingBm = await store.watchAllBookmarks().first;
        final existingSet = existingBm
            .map((b) => '${b.contentUri}|${b.positionMs}|${b.label}')
            .toSet();
        for (final bm in res.bookmarks) {
          final uri = bm['contentUri']?.toString() ?? '';
          final pos = (bm['positionMs'] as num?)?.toInt() ?? 0;
          final label = bm['label']?.toString() ?? '';
          if (uri.isEmpty) continue;
          final sig = '$uri|$pos|$label';
          if (!existingSet.contains(sig)) {
            await store.addBookmark(
              contentUri: uri,
              positionMs: pos,
              label: label,
              createdAtMs: (bm['createdAt'] as num?)?.toInt(),
            );
            existingSet.add(sig);
          }
        }
      }
      if (res.audioFolderConfigs.isNotEmpty) {
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final cfg in res.audioFolderConfigs) {
          final fid = cfg['folderId']?.toString() ?? '';
          if (fid.isEmpty) continue;
          await store.upsertAudioFolderConfig(
            AudioFolderConfigsCompanion.insert(
              folderId: fid,
              folderName: cfg['folderName']?.toString() ?? fid,
              folderPath: Value(cfg['folderPath']?.toString() ?? ''),
              isIncluded: Value(cfg['isIncluded'] as bool? ?? true),
              isExcluded: Value(cfg['isExcluded'] as bool? ?? false),
              customSpeed: Value((cfg['customSpeed'] as num?)?.toDouble()),
              updatedAt: now,
            ),
          );
        }
      }

      if (context.mounted) {
        showOhSnackBar(context, l10n.backupRestoreSuccess);
      }
    } catch (_) {
      if (context.mounted) {
        showOhSnackBar(
          context,
          l10n.backupInvalidError,
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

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
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(libraryProvider.notifier).clearWatchHistory();
              if (context.mounted) {
                showOhSnackBar(context, l10n.historyClearedNotice);
              }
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
  const _CategoryHeader({super.key, required this.icon, required this.title});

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
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: c.textSecondary),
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
    final ar = Localizations.localeOf(context).languageCode == 'ar';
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
                          sec == 0
                              ? (ar ? 'إيقاف' : 'Off')
                              : (ar ? '$sec ث' : '${sec}s'),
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
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: TextStyle(fontSize: 14, color: c.textPrimary),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
        value: value,
        activeTrackColor: accent,
        activeThumbColor: OHTheme.contrastSafeOnColor(accent),
        onChanged: onChanged,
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
                      maxLines: 3,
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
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
                          if (i != rows[r].length - 1) const SizedBox(width: 6),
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
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: c.textSecondary),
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
            style: TextStyle(fontSize: 11, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}
