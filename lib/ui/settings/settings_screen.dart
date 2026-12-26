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
import 'quick_profiles_card.dart';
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
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final prefsNotifier = ref.read(userPreferencesProvider.notifier);
    final caps = ref.watch(deviceCapabilitiesProvider).value ??
        DeviceCapabilities.fallback();
    const skipChoices = [5, 10, 15, 20, 30, 60];

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 108),
          children: [
            Text(
              l10n.settingsTitle,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 16),

            // Custom Skip Defaults
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.customSkipPreviewTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.customSkipPreviewHint,
                    style: Theme.of(context).textTheme.labelMedium,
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

            const SizedBox(height: 14),

            // 1-Tap Quick Profiles (Default / Study / Night)
            const QuickProfilesCard(),

            const SizedBox(height: 14),

            // Local Watch Stats Tile
            Material(
              color: OHPalette.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: OHPalette.borderHairline),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const WatchStatsScreen(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(Icons.bar_chart_rounded, color: accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.watchStatsTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              l10n.watchStatsSubtitle,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: OHPalette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Continue Watching Home Widget Preview
            const ContinueWatchingWidgetPreviewCard(),

            const SizedBox(height: 14),

            // Action Bar Customizer Tile
            Material(
              color: OHPalette.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: accent.withValues(alpha: 0.4)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onOpenActionBarCustomizer,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(Icons.tune_rounded, color: accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.actionBarCustomizerTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              l10n.customizeBarHint,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Customize Player Gestures Card
            Material(
              color: OHPalette.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: accent.withValues(alpha: 0.4)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => VisualGestureMapSheet.show(context),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(Icons.swipe_vertical_rounded, color: accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.gestureCustomizerTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${l10n.gestureSideLeft}: ${gestureVerticalLabel(prefs.leftVerticalSwipe, l10n)} · ${l10n.gestureSideRight}: ${gestureVerticalLabel(prefs.rightVerticalSwipe, l10n)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Hold-to-Fast-Forward & Volume Boost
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
                          style: Theme.of(context).textTheme.titleMedium,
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
                                      : OHPalette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color:
                                        (prefs.holdSpeed - speed).abs() < 0.01
                                            ? accent
                                            : OHPalette.borderHairline,
                                  ),
                                ),
                                child: Text(
                                  Formatters.ltrIsolate('${speed}x'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        (prefs.holdSpeed - speed).abs() < 0.01
                                            ? Colors.black
                                            : OHPalette.textPrimary,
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
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Library Preferences
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.libraryPrefsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  _SwitchRow(
                    title: l10n.hideShortClipsTitle,
                    subtitle: l10n.hideShortClipsHint,
                    value: prefs.hideShortClips,
                    onChanged: prefsNotifier.setHideShortClips,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: OHPalette.borderHairline),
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
                        style: const TextStyle(color: OHPalette.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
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
                  _SwitchRow(
                    title: l10n.autoCheckUpdatesTitle,
                    subtitle: l10n.autoCheckUpdatesHint,
                    value: prefs.autoCheckUpdatesOnStartup,
                    onChanged: prefsNotifier.setAutoCheckUpdatesOnStartup,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Studio OLED 3×3 Accent Theme Showcase & Language
            _SettingsCard(
              child: Builder(
                builder: (context) {
                  final presets = <(AccentPreset, String)>[
                    (AccentPreset.galaxyBlue, l10n.accentGalaxy),
                    (AccentPreset.cinemaRed, l10n.accentCinema),
                    (AccentPreset.warmGold, l10n.accentGold),
                    (AccentPreset.emeraldMint, l10n.accentEmerald),
                    (AccentPreset.electricCyan, l10n.accentCyan),
                    (AccentPreset.royalViolet, l10n.accentViolet),
                    (AccentPreset.sunsetOrange, l10n.accentOrange),
                    (AccentPreset.neonRose, l10n.accentRose),
                    (AccentPreset.iceTitanium, l10n.accentTitanium),
                  ];
                  final activeLabel = presets
                      .firstWhere(
                        (e) => e.$1 == prefs.accentPreset,
                        orElse: () => presets.first,
                      )
                      .$2;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.30),
                              ),
                            ),
                            child: Icon(
                              Icons.palette_outlined,
                              color: accent,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.accentThemeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.6),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  activeLabel,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Luminous OLED accent preview strip
                      Container(
                        height: 3,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(50),
                          gradient: LinearGradient(
                            colors: [
                              accent,
                              accent.withValues(alpha: 0.35),
                              Colors.transparent,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 8,
                              spreadRadius: 0.5,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Symmetrical 3×3 OLED Swatch Grid
                      for (var row = 0; row < 3; row++) ...[
                        Row(
                          children: [
                            for (var col = 0; col < 3; col++) ...[
                              Expanded(
                                child: _AccentSwatchTile(
                                  preset: presets[row * 3 + col].$1,
                                  label: presets[row * 3 + col].$2,
                                  selected: prefs.accentPreset ==
                                      presets[row * 3 + col].$1,
                                  onTap: () {
                                    final chosen = presets[row * 3 + col].$1;
                                    prefsNotifier.setAccentPreset(chosen);
                                    ref
                                        .read(platformBridgeProvider)
                                        .setWidgetAccentColor(
                                          chosen.color.toARGB32(),
                                        );
                                  },
                                ),
                              ),
                              if (col < 2) const SizedBox(width: 8),
                            ],
                          ],
                        ),
                        if (row < 2) const SizedBox(height: 8),
                      ],
                      const Divider(
                        height: 28,
                        color: OHPalette.borderHairline,
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => prefsNotifier.setLanguage(
                          prefs.language == AppLanguage.arabic
                              ? AppLanguage.english
                              : AppLanguage.arabic,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: OHPalette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                                child: Icon(
                                  Icons.language_rounded,
                                  color: accent,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.languageSectionTitle,
                                  style: const TextStyle(
                                    color: OHPalette.textPrimary,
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
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // Device Capability Profile (2x2 grid)
            Text(
              l10n.deviceProfileTitle,
              style: Theme.of(context).textTheme.titleMedium,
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

            const SizedBox(height: 14),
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
            const SizedBox(height: 10),
            OutlinedButton.icon(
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
                } else if (updateState.phase == AppUpdatePhase.upToDate) {
                  showOhSnackBar(
                    context,
                    l10n.updateUpToDateNotice(
                      ref.read(appUpdateCurrentVersionProvider),
                    ),
                  );
                } else {
                  showOhSnackBar(context, l10n.updateCheckFailedNotice);
                }
              },
              icon: Icon(Icons.system_update_rounded, color: accent, size: 18),
              label: Text(
                l10n.updateCheckBtn,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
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
                color: OHPalette.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: OHPalette.borderHairline),
              ),
              child: Text(
                Formatters.ltrIsolate(
                  l10n.nextPhaseCta(AppConstants.currentAppVersion),
                ),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmClearHistory(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          l10n.clearHistoryConfirmTitle,
          style: const TextStyle(color: OHPalette.textPrimary),
        ),
        content: Text(
          l10n.clearHistoryConfirmMsg,
          style: const TextStyle(color: OHPalette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: const TextStyle(color: OHPalette.textSecondary),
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
                  style: const TextStyle(
                    fontSize: 14,
                    color: OHPalette.textPrimary,
                  ),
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
                              : OHPalette.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selectedSec == sec
                                ? accent
                                : OHPalette.borderHairline,
                          ),
                        ),
                        child: Text(
                          sec == 0 ? 'Off' : '${sec}s',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selectedSec == sec
                                ? Colors.black
                                : OHPalette.textPrimary,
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OHPalette.borderHairline),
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
                  style: const TextStyle(
                    fontSize: 14,
                    color: OHPalette.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: OHPalette.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: accent,
            activeThumbColor: Colors.black,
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
                      style: const TextStyle(
                        fontSize: 14,
                        color: OHPalette.textPrimary,
                      ),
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
                                      : OHPalette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: rows[r][i] == selected
                                        ? accent
                                        : OHPalette.borderHairline,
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
                                        ? Colors.black
                                        : OHPalette.textPrimary,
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

class _AccentSwatchTile extends StatelessWidget {
  const _AccentSwatchTile({
    required this.preset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AccentPreset preset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatch = preset.color;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? swatch.withValues(alpha: 0.14)
              : const Color(0xFF08090D),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? swatch : OHPalette.borderHairline,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: selected ? 26 : 22,
              height: selected ? 26 : 22,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: swatch.withValues(alpha: 0.45),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: Colors.black,
                    )
                  : null,
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : OHPalette.textSecondary,
              ),
            ),
          ],
        ),
      ),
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
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OHPalette.borderHairline),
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
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: OHPalette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: OHPalette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
