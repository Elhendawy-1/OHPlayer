import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/player_action_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';

class ActionBarCustomizerScreen extends ConsumerWidget {
  const ActionBarCustomizerScreen({
    super.key,
    required this.onBack,
  });

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final notifier = ref.read(userPreferencesProvider.notifier);
    final enabledButtons = prefs.actionBarButtons;
    final disabledButtons = PlayerActionButton.values
        .where((b) => !enabledButtons.contains(b))
        .toList();
    final allOrdered = [...enabledButtons, ...disabledButtons];

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: OHPalette.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.actionBarCustomizerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.resetDefault,
                    onPressed: () => notifier.setActionBarButtons(
                      List.of(PlayerActionButton.defaultOrder),
                    ),
                    icon: Icon(Icons.restart_alt_rounded, color: accent),
                  ),
                ],
              ),
            ),

            // Live Preview Card
            Container(
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: OHPalette.surfaceCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.actionBarPreviewLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final btn in enabledButtons.take(5))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: OHPalette.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: OHPalette.borderHairline),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _iconFor(btn),
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _labelFor(btn, l10n),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.customizerTipBanner,
                    style: const TextStyle(
                      fontSize: 11,
                      color: OHPalette.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  if (enabledButtons.length > 5) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.customizerMaxHint,
                      style: TextStyle(
                        fontSize: 11,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Reorderable items list
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 108),
                itemCount: allOrdered.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  if (idx == allOrdered.length) {
                    return OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: OHPalette.borderHairline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => notifier.setActionBarButtons(
                        List.of(PlayerActionButton.defaultOrder),
                      ),
                      icon: Icon(
                        Icons.restart_alt_rounded,
                        color: accent,
                        size: 18,
                      ),
                      label: Text(
                        l10n.resetDefault,
                        style: const TextStyle(color: OHPalette.textPrimary),
                      ),
                    );
                  }

                  final btn = allOrdered[idx];
                  final isEnabled = enabledButtons.contains(btn);
                  final enabledIdx = enabledButtons.indexOf(btn);

                  return Material(
                    color: OHPalette.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isEnabled
                            ? OHPalette.borderHairline
                            : OHPalette.surfaceElevated,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        _showButtonInfo(context, btn, l10n, accent);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _iconFor(btn),
                              size: 18,
                              color: isEnabled ? accent : OHPalette.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _labelFor(btn, l10n),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isEnabled
                                          ? OHPalette.textPrimary
                                          : OHPalette.textMuted,
                                    ),
                                  ),
                                  Text(
                                    _descFor(btn, l10n),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: OHPalette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () =>
                                  _showButtonInfo(context, btn, l10n, accent),
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                size: 17,
                                color: OHPalette.textMuted,
                              ),
                            ),
                            if (isEnabled) ...[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: enabledIdx > 0
                                    ? () {
                                        final next =
                                            List<PlayerActionButton>.of(
                                          enabledButtons,
                                        );
                                        final item = next.removeAt(enabledIdx);
                                        next.insert(enabledIdx - 1, item);
                                        notifier.setActionBarButtons(next);
                                      }
                                    : null,
                                icon: Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 17,
                                  color: enabledIdx > 0
                                      ? OHPalette.textPrimary
                                      : OHPalette.textMuted,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed:
                                    enabledIdx < enabledButtons.length - 1
                                        ? () {
                                            final next =
                                                List<PlayerActionButton>.of(
                                              enabledButtons,
                                            );
                                            final item =
                                                next.removeAt(enabledIdx);
                                            next.insert(enabledIdx + 1, item);
                                            notifier.setActionBarButtons(next);
                                          }
                                        : null,
                                icon: Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 17,
                                  color: enabledIdx < enabledButtons.length - 1
                                      ? OHPalette.textPrimary
                                      : OHPalette.textMuted,
                                ),
                              ),
                            ],
                            Transform.scale(
                              scale: 0.85,
                              child: Switch(
                                value: isEnabled,
                                activeTrackColor: accent,
                                activeThumbColor: Colors.black,
                                onChanged: (checked) {
                                  final next = List<PlayerActionButton>.of(
                                    enabledButtons,
                                  );
                                  if (checked) {
                                    if (!next.contains(btn)) next.add(btn);
                                  } else {
                                    if (next.length > 1) next.remove(btn);
                                  }
                                  notifier.setActionBarButtons(next);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showButtonInfo(
    BuildContext context,
    PlayerActionButton btn,
    AppLocalizations l10n,
    Color accent,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        icon: Icon(_iconFor(btn), color: accent),
        title: Text(
          _labelFor(btn, l10n),
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          _descFor(btn, l10n),
          style: const TextStyle(color: OHPalette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.tipsGotIt,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(PlayerActionButton btn) => switch (btn) {
        PlayerActionButton.lock => Icons.lock_rounded,
        PlayerActionButton.subtitles => Icons.closed_caption_rounded,
        PlayerActionButton.audioFx => Icons.graphic_eq_rounded,
        PlayerActionButton.speed => Icons.speed_rounded,
        PlayerActionButton.resize => Icons.aspect_ratio_rounded,
        PlayerActionButton.mute => Icons.volume_off_rounded,
        PlayerActionButton.rotate => Icons.screen_rotation_rounded,
        PlayerActionButton.pip => Icons.picture_in_picture_alt_rounded,
        PlayerActionButton.backgroundAudio => Icons.headphones_rounded,
        PlayerActionButton.decoder => Icons.memory_rounded,
        PlayerActionButton.nightFilter => Icons.nightlight_round,
        PlayerActionButton.stats => Icons.query_stats_rounded,
        PlayerActionButton.tools => Icons.build_rounded,
      };

  String _labelFor(PlayerActionButton btn, AppLocalizations l10n) =>
      switch (btn) {
        PlayerActionButton.lock => l10n.actionLock,
        PlayerActionButton.subtitles => l10n.actionSubtitles,
        PlayerActionButton.audioFx => l10n.actionAudioFx,
        PlayerActionButton.speed => l10n.speedSheetTitle,
        PlayerActionButton.resize => l10n.actionResize,
        PlayerActionButton.mute => l10n.actionMute,
        PlayerActionButton.rotate => l10n.actionRotate,
        PlayerActionButton.pip => l10n.actionPip,
        PlayerActionButton.backgroundAudio => l10n.actionAudioBg,
        PlayerActionButton.decoder => l10n.actionDecoder,
        PlayerActionButton.nightFilter => l10n.actionNightFilter,
        PlayerActionButton.stats => l10n.actionStats,
        PlayerActionButton.tools => l10n.actionTools,
      };

  String _descFor(PlayerActionButton btn, AppLocalizations l10n) =>
      switch (btn) {
        PlayerActionButton.lock => l10n.descBtnLock,
        PlayerActionButton.subtitles => l10n.descBtnSubtitles,
        PlayerActionButton.audioFx => l10n.descBtnAudioFx,
        PlayerActionButton.speed => l10n.descBtnSpeed,
        PlayerActionButton.resize => l10n.descBtnResize,
        PlayerActionButton.mute => l10n.descBtnMute,
        PlayerActionButton.rotate => l10n.descBtnRotate,
        PlayerActionButton.pip => l10n.descBtnPip,
        PlayerActionButton.backgroundAudio => l10n.descBtnBackgroundAudio,
        PlayerActionButton.decoder => l10n.descBtnDecoder,
        PlayerActionButton.nightFilter => l10n.descBtnNightFilter,
        PlayerActionButton.stats => l10n.descBtnStats,
        PlayerActionButton.tools => l10n.descBtnTools,
      };
}
