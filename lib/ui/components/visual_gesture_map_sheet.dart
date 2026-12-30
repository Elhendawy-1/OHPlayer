import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';

enum _GestureZone { leftSide, rightSide, seek, doubleTap, holdZoom }

IconData gestureVerticalIcon(VerticalSwipeAction action) => switch (action) {
      VerticalSwipeAction.brightness => Icons.brightness_6_rounded,
      VerticalSwipeAction.volume => Icons.volume_up_rounded,
      VerticalSwipeAction.zoom => Icons.zoom_in_rounded,
      VerticalSwipeAction.speed => Icons.speed_rounded,
      VerticalSwipeAction.seek => Icons.swap_vert_rounded,
      VerticalSwipeAction.none => Icons.block_rounded,
    };

String gestureVerticalLabel(
  VerticalSwipeAction action,
  AppLocalizations l10n,
) =>
    switch (action) {
      VerticalSwipeAction.brightness => l10n.gestureZoneBrightness,
      VerticalSwipeAction.volume => l10n.gestureZoneVolume,
      VerticalSwipeAction.zoom => l10n.gestureActionZoom,
      VerticalSwipeAction.speed => l10n.gestureActionSpeed,
      VerticalSwipeAction.seek => l10n.gestureZoneSeek,
      VerticalSwipeAction.none => l10n.gestureActionOff,
    };

String gestureVerticalDesc(
  VerticalSwipeAction action,
  AppLocalizations l10n,
) =>
    switch (action) {
      VerticalSwipeAction.brightness => l10n.gestureZoneBrightnessDesc,
      VerticalSwipeAction.volume => l10n.gestureZoneVolumeDesc,
      VerticalSwipeAction.zoom => l10n.gestureActionZoomDesc,
      VerticalSwipeAction.speed => l10n.gestureActionSpeedDesc,
      VerticalSwipeAction.seek => l10n.gestureZoneSeekDesc,
      VerticalSwipeAction.none => l10n.gestureActionOffDesc,
    };

IconData gestureHorizontalIcon(HorizontalSwipeAction action) =>
    switch (action) {
      HorizontalSwipeAction.seek => Icons.swap_horiz_rounded,
      HorizontalSwipeAction.zoom => Icons.zoom_in_rounded,
      HorizontalSwipeAction.speed => Icons.speed_rounded,
      HorizontalSwipeAction.volume => Icons.volume_up_rounded,
      HorizontalSwipeAction.brightness => Icons.brightness_6_rounded,
      HorizontalSwipeAction.none => Icons.block_rounded,
    };

String gestureHorizontalLabel(
  HorizontalSwipeAction action,
  AppLocalizations l10n,
) =>
    switch (action) {
      HorizontalSwipeAction.seek => l10n.gestureZoneSeek,
      HorizontalSwipeAction.zoom => l10n.gestureActionZoom,
      HorizontalSwipeAction.speed => l10n.gestureActionSpeed,
      HorizontalSwipeAction.volume => l10n.gestureZoneVolume,
      HorizontalSwipeAction.brightness => l10n.gestureZoneBrightness,
      HorizontalSwipeAction.none => l10n.gestureActionOff,
    };

String gestureHorizontalDesc(
  HorizontalSwipeAction action,
  AppLocalizations l10n,
) =>
    switch (action) {
      HorizontalSwipeAction.seek => l10n.gestureZoneSeekDesc,
      HorizontalSwipeAction.zoom => l10n.gestureActionZoomDesc,
      HorizontalSwipeAction.speed => l10n.gestureActionSpeedDesc,
      HorizontalSwipeAction.volume => l10n.gestureZoneVolumeDesc,
      HorizontalSwipeAction.brightness => l10n.gestureZoneBrightnessDesc,
      HorizontalSwipeAction.none => l10n.gestureActionOffDesc,
    };

class VisualGestureMapSheet extends ConsumerStatefulWidget {
  const VisualGestureMapSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const VisualGestureMapSheet(),
    );
  }

  @override
  ConsumerState<VisualGestureMapSheet> createState() =>
      _VisualGestureMapSheetState();
}

class _VisualGestureMapSheetState extends ConsumerState<VisualGestureMapSheet> {
  _GestureZone _selected = _GestureZone.leftSide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final prefsNotifier = ref.read(userPreferencesProvider.notifier);

    final (zoneTitle, zoneDesc, zoneIcon) = switch (_selected) {
      _GestureZone.leftSide => (
          '${l10n.gestureSideLeft} · ${gestureVerticalLabel(prefs.leftVerticalSwipe, l10n)}',
          gestureVerticalDesc(prefs.leftVerticalSwipe, l10n),
          gestureVerticalIcon(prefs.leftVerticalSwipe),
        ),
      _GestureZone.rightSide => (
          '${l10n.gestureSideRight} · ${gestureVerticalLabel(prefs.rightVerticalSwipe, l10n)}',
          gestureVerticalDesc(prefs.rightVerticalSwipe, l10n),
          gestureVerticalIcon(prefs.rightVerticalSwipe),
        ),
      _GestureZone.seek => (
          gestureHorizontalLabel(prefs.horizontalSwipe, l10n),
          gestureHorizontalDesc(prefs.horizontalSwipe, l10n),
          gestureHorizontalIcon(prefs.horizontalSwipe),
        ),
      _GestureZone.doubleTap => (
          l10n.gestureZoneDoubleTap,
          l10n.gestureZoneDoubleTapDesc,
          Icons.fast_forward_rounded,
        ),
      _GestureZone.holdZoom => (
          l10n.gestureZoneHoldSpeed,
          l10n.gestureZoneHoldSpeedDesc,
          Icons.pinch_rounded,
        ),
    };

    return OhBottomSheetContainer(
      title: l10n.gestureMapTitle,
      subtitle: l10n.gestureCustomizerHint,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Interactive 16:9 Player Zone Diagram (always physical LTR)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.borderHairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: _ZoneBox(
                          icon: gestureVerticalIcon(prefs.leftVerticalSwipe),
                          label: gestureVerticalLabel(
                            prefs.leftVerticalSwipe,
                            l10n,
                          ),
                          selected: _selected == _GestureZone.leftSide,
                          accent: accent,
                          onTap: () =>
                              setState(() => _selected = _GestureZone.leftSide),
                        ),
                      ),
                      Container(width: 1, color: colors.borderHairline),
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            Expanded(
                              child: _ZoneBox(
                                icon: Icons.pinch_rounded,
                                label: l10n.gestureZoneHoldSpeed,
                                selected: _selected == _GestureZone.holdZoom,
                                accent: accent,
                                onTap: () => setState(
                                  () => _selected = _GestureZone.holdZoom,
                                ),
                              ),
                            ),
                            Container(height: 1, color: colors.borderHairline),
                            Expanded(
                              flex: 2,
                              child: _ZoneBox(
                                icon:
                                    gestureHorizontalIcon(prefs.horizontalSwipe),
                                label: gestureHorizontalLabel(
                                  prefs.horizontalSwipe,
                                  l10n,
                                ),
                                selected: _selected == _GestureZone.seek,
                                accent: accent,
                                onTap: () => setState(
                                  () => _selected = _GestureZone.seek,
                                ),
                              ),
                            ),
                            Container(height: 1, color: colors.borderHairline),
                            Expanded(
                              child: _ZoneBox(
                                icon: Icons.fast_forward_rounded,
                                label: l10n.gestureZoneDoubleTap,
                                selected: _selected == _GestureZone.doubleTap,
                                accent: accent,
                                onTap: () => setState(
                                  () => _selected = _GestureZone.doubleTap,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, color: colors.borderHairline),
                      Expanded(
                        flex: 2,
                        child: _ZoneBox(
                          icon: gestureVerticalIcon(prefs.rightVerticalSwipe),
                          label: gestureVerticalLabel(
                            prefs.rightVerticalSwipe,
                            l10n,
                          ),
                          selected: _selected == _GestureZone.rightSide,
                          accent: accent,
                          onTap: () => setState(
                            () => _selected = _GestureZone.rightSide,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 1-Tap Swap Left <-> Right Bar (always physical LTR order)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.borderHairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SideSummaryPill(
                        side: l10n.gestureSideLeft,
                        icon: gestureVerticalIcon(prefs.leftVerticalSwipe),
                        label: gestureVerticalLabel(
                          prefs.leftVerticalSwipe,
                          l10n,
                        ),
                        accent: accent,
                        selected: _selected == _GestureZone.leftSide,
                        onTap: () =>
                            setState(() => _selected = _GestureZone.leftSide),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: l10n.gestureSwapSidesBtn,
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent.withValues(alpha: 0.16),
                          foregroundColor: accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          minimumSize: const Size(48, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: accent.withValues(alpha: 0.38),
                            ),
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          prefsNotifier.swapVerticalSwipeSides();
                        },
                        icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                        label: Text(
                          l10n.gestureSwapSidesBtn,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SideSummaryPill(
                        side: l10n.gestureSideRight,
                        icon: gestureVerticalIcon(prefs.rightVerticalSwipe),
                        label: gestureVerticalLabel(
                          prefs.rightVerticalSwipe,
                          l10n,
                        ),
                        accent: accent,
                        selected: _selected == _GestureZone.rightSide,
                        onTap: () =>
                            setState(() => _selected = _GestureZone.rightSide),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Selected Zone Explanation & Live Customization Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(zoneIcon, color: accent, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                zoneTitle,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                zoneDesc,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_selected == _GestureZone.leftSide ||
                        _selected == _GestureZone.rightSide) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.gestureChooseActionHint,
                        style: TextStyle(
                          color: colors.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final action in VerticalSwipeAction.values)
                            _ActionChoiceChip(
                              icon: gestureVerticalIcon(action),
                              label: gestureVerticalLabel(action, l10n),
                              selected: (_selected == _GestureZone.leftSide
                                      ? prefs.leftVerticalSwipe
                                      : prefs.rightVerticalSwipe) ==
                                  action,
                              accent: accent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                if (_selected == _GestureZone.leftSide) {
                                  prefsNotifier.setLeftVerticalSwipe(action);
                                } else {
                                  prefsNotifier.setRightVerticalSwipe(action);
                                }
                              },
                            ),
                        ],
                      ),
                    ] else if (_selected == _GestureZone.seek) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.gestureChooseActionHint,
                        style: TextStyle(
                          color: colors.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final action in HorizontalSwipeAction.values)
                            _ActionChoiceChip(
                              icon: gestureHorizontalIcon(action),
                              label: gestureHorizontalLabel(action, l10n),
                              selected: prefs.horizontalSwipe == action,
                              accent: accent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                prefsNotifier.setHorizontalSwipe(action);
                              },
                            ),
                        ],
                      ),
                    ] else if (_selected == _GestureZone.doubleTap) ...[
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeTrackColor: accent,
                        title: Text(
                          l10n.gestureToggleDoubleTap,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: prefs.doubleTapSeekEnabled,
                        onChanged: prefsNotifier.setDoubleTapSeekEnabled,
                      ),
                    ] else if (_selected == _GestureZone.holdZoom) ...[
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeTrackColor: accent,
                        title: Text(
                          l10n.gestureToggleLongPress,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: prefs.longPressSpeedEnabled,
                        onChanged: prefsNotifier.setLongPressSpeedEnabled,
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeTrackColor: accent,
                        title: Text(
                          l10n.gestureTogglePinchZoom,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: prefs.pinchZoomEnabled,
                        onChanged: prefsNotifier.setPinchZoomEnabled,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (prefs.hasCustomGestures) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    prefsNotifier.resetGestureSettings();
                  },
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    size: 16,
                    color: accent,
                  ),
                  label: Text(
                    l10n.gestureResetDefaultsBtn,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SideSummaryPill extends StatelessWidget {
  const _SideSummaryPill({
    required this.side,
    required this.icon,
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String side;
  final IconData icon;
  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: selected ? accent.withValues(alpha: 0.14) : colors.surfaceCard,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  side,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: selected ? accent : colors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 13,
                      color: selected ? accent : colors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: selected ? accent : colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionChoiceChip extends StatelessWidget {
  const _ActionChoiceChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return Tooltip(
      message: label,
      child: Material(
        color: selected ? accent : colors.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? accent : colors.borderHairline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? onAccent : colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? onAccent : colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoneBox extends StatelessWidget {
  const _ZoneBox({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Tooltip(
      message: label,
      child: Material(
        color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: selected ? accent : colors.textSecondary,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? accent : colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
