import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';

enum _GestureZone { brightness, volume, seek, doubleTap, holdZoom }

class VisualGestureMapSheet extends StatefulWidget {
  const VisualGestureMapSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const VisualGestureMapSheet(),
    );
  }

  @override
  State<VisualGestureMapSheet> createState() => _VisualGestureMapSheetState();
}

class _VisualGestureMapSheetState extends State<VisualGestureMapSheet> {
  _GestureZone _selected = _GestureZone.seek;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;

    final (zoneTitle, zoneDesc, zoneIcon) = switch (_selected) {
      _GestureZone.brightness => (
          l10n.gestureZoneBrightness,
          l10n.gestureZoneBrightnessDesc,
          Icons.brightness_6_rounded,
        ),
      _GestureZone.volume => (
          l10n.gestureZoneVolume,
          l10n.gestureZoneVolumeDesc,
          Icons.volume_up_rounded,
        ),
      _GestureZone.seek => (
          l10n.gestureZoneSeek,
          l10n.gestureZoneSeekDesc,
          Icons.swap_horiz_rounded,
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
      subtitle: l10n.gestureMapSubtitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Interactive 16:9 Player Zone Diagram
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  color: OHPalette.trueBlack,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: _ZoneBox(
                          icon: Icons.volume_up_rounded,
                          label: l10n.gestureZoneVolume,
                          selected: _selected == _GestureZone.volume,
                          accent: accent,
                          onTap: () =>
                              setState(() => _selected = _GestureZone.volume),
                        ),
                      ),
                      Container(width: 1, color: OHPalette.borderHairline),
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
                            Container(height: 1, color: OHPalette.borderHairline),
                            Expanded(
                              flex: 2,
                              child: _ZoneBox(
                                icon: Icons.swap_horiz_rounded,
                                label: l10n.gestureZoneSeek,
                                selected: _selected == _GestureZone.seek,
                                accent: accent,
                                onTap: () =>
                                    setState(() => _selected = _GestureZone.seek),
                              ),
                            ),
                            Container(height: 1, color: OHPalette.borderHairline),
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
                      Container(width: 1, color: OHPalette.borderHairline),
                      Expanded(
                        flex: 2,
                        child: _ZoneBox(
                          icon: Icons.brightness_6_rounded,
                          label: l10n.gestureZoneBrightness,
                          selected: _selected == _GestureZone.brightness,
                          accent: accent,
                          onTap: () =>
                              setState(() => _selected = _GestureZone.brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Zone Explanation Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: OHPalette.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Row(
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
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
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
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.18)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? accent : OHPalette.textSecondary,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? accent : OHPalette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
