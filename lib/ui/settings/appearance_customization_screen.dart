import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Dedicated Appearance & Layout Customization screen (Section 28).
class AppearanceCustomizationScreen extends ConsumerStatefulWidget {
  const AppearanceCustomizationScreen({super.key});

  @override
  ConsumerState<AppearanceCustomizationScreen> createState() =>
      _AppearanceCustomizationScreenState();
}

class _AppearanceCustomizationScreenState
    extends ConsumerState<AppearanceCustomizationScreen> {
  final TextEditingController _hexController = TextEditingController();
  double _hue = 212;
  double _saturation = 0.70;
  double _lightness = 0.65;
  bool _initializedFromPrefs = false;
  String? _hexError;

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _syncFromColor(Color color) {
    final hsl = HSLColor.fromColor(color);
    _hue = hsl.hue;
    _saturation = hsl.saturation;
    _lightness = hsl.lightness;
    _hexController.text = _toHexString(color);
    _hexError = null;
  }

  static String _toHexString(Color color) {
    final argb = color.toARGB32();
    final rgb = argb & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static int? _parseHex(String input) {
    var clean = input.trim().replaceAll('#', '');
    if (clean.length == 6) {
      clean = 'FF$clean';
    }
    if (clean.length != 8) return null;
    return int.tryParse(clean, radix: 16);
  }

  void _applyCustomColor(Color color, UserPreferencesNotifier notifier) {
    final hex = color.toARGB32() | 0xFF000000;
    notifier.setCustomAccentHex(hex);
    ref.read(platformBridgeProvider).setWidgetAccentColor(hex);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final l10n = AppLocalizations.of(context)!;
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final notifier = ref.read(userPreferencesProvider.notifier);
    final accent = Theme.of(context).colorScheme.primary;

    if (!_initializedFromPrefs) {
      _initializedFromPrefs = true;
      final initialColor = OHTheme.resolveAccent(
        prefs.accentPreset,
        customAccentHex: prefs.customAccentHex,
      );
      _syncFromColor(initialColor);
    }

    final customColor = HSLColor.fromAHSL(
      1.0,
      _hue.clamp(0.0, 360.0),
      _saturation.clamp(0.0, 1.0),
      _lightness.clamp(0.15, 0.90),
    ).toColor();
    final onCustomColor = OHTheme.contrastSafeOnColor(customColor);
    final contrastRatio = OHTheme.contrastRatio(onCustomColor, customColor);
    final contrastLabel = l10n.wcagContrastBadge(
      contrastRatio.toStringAsFixed(1),
    );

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

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: Text(l10n.settingsAppearanceTitle),
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          48 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // 1. Theme Mode Selector (symmetrical 2×2 grid)
          _SectionHeader(title: l10n.themeModeTitle, color: c.textSecondary),
          _CardContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in [
                  [
                    (
                      AppThemeMode.light,
                      l10n.themeModeLight,
                      Icons.light_mode_rounded,
                    ),
                    (
                      AppThemeMode.dark,
                      l10n.themeModeDark,
                      Icons.dark_mode_rounded,
                    ),
                  ],
                  [
                    (
                      AppThemeMode.amoled,
                      l10n.themeModeAmoled,
                      Icons.contrast_rounded,
                    ),
                    (
                      AppThemeMode.system,
                      l10n.themeModeSystem,
                      Icons.brightness_auto_rounded,
                    ),
                  ],
                ]) ...[
                  Row(
                    children: [
                      for (var i = 0; i < row.length; i++) ...[
                        Expanded(
                          child: _ThemeModeCard(
                            key: ValueKey('theme_mode_${row[i].$1.key}'),
                            icon: row[i].$3,
                            label: row[i].$2,
                            selected: prefs.themeMode == row[i].$1,
                            accent: accent,
                            onTap: () => notifier.setThemeMode(row[i].$1),
                          ),
                        ),
                        if (i == 0) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                  if (row[0].$1 == AppThemeMode.light)
                    const SizedBox(height: 10),
                ],
                const SizedBox(height: 12),
                _ToggleRow(
                  switchKey: const ValueKey('dynamic_color_switch'),
                  title: l10n.themeDynamicColor,
                  subtitle: l10n.appearanceDynamicColorHint,
                  value: prefs.useDynamicColor,
                  accent: accent,
                  onChanged: notifier.setUseDynamicColor,
                ),
                _ToggleRow(
                  switchKey: const ValueKey('high_contrast_switch'),
                  title: l10n.themeHighContrast,
                  subtitle: l10n.appearanceHighContrastHint,
                  value: prefs.highContrastMode,
                  accent: accent,
                  onChanged: notifier.setHighContrastMode,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. Studio Accent Presets
          _SectionHeader(title: l10n.accentThemeTitle, color: c.textSecondary),
          _CardContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var row = 0; row < 3; row++) ...[
                  Row(
                    children: [
                      for (var col = 0; col < 3; col++) ...[
                        Expanded(
                          child: _PresetTile(
                            preset: presets[row * 3 + col].$1,
                            label: presets[row * 3 + col].$2,
                            selected:
                                prefs.customAccentHex == null &&
                                prefs.accentPreset == presets[row * 3 + col].$1,
                            onTap: () {
                              final chosen = presets[row * 3 + col].$1;
                              notifier.setCustomAccentHex(null);
                              notifier.setAccentPreset(chosen);
                              ref
                                  .read(platformBridgeProvider)
                                  .setWidgetAccentColor(
                                    chosen.color.toARGB32(),
                                  );
                              setState(() => _syncFromColor(chosen.color));
                            },
                          ),
                        ),
                        if (col < 2) const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  if (row < 2) const SizedBox(height: 8),
                ],
                const Divider(height: 28),

                // Custom Accent Color Picker
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.themeCustomAccent,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: customColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.borderHairline),
                      ),
                      child: Text(
                        Formatters.ltrIsolate(contrastLabel),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: onCustomColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _HslSlider(
                  label: l10n.colorHueLabel,
                  value: _hue,
                  min: 0,
                  max: 360,
                  valueLabel: Formatters.ltrIsolate('${_hue.round()}°'),
                  accent: customColor,
                  onChanged: (v) {
                    setState(() {
                      _hue = v;
                      _hexError = null;
                      final next = HSLColor.fromAHSL(
                        1.0,
                        _hue,
                        _saturation,
                        _lightness,
                      ).toColor();
                      _hexController.text = _toHexString(next);
                    });
                  },
                ),
                _HslSlider(
                  label: l10n.colorSaturationLabel,
                  value: _saturation,
                  min: 0,
                  max: 1,
                  valueLabel: Formatters.ltrIsolate(
                    '${(_saturation * 100).round()}%',
                  ),
                  accent: customColor,
                  onChanged: (v) {
                    setState(() {
                      _saturation = v;
                      _hexError = null;
                      final next = HSLColor.fromAHSL(
                        1.0,
                        _hue,
                        _saturation,
                        _lightness,
                      ).toColor();
                      _hexController.text = _toHexString(next);
                    });
                  },
                ),
                _HslSlider(
                  label: l10n.colorLightnessLabel,
                  value: _lightness,
                  min: 0.15,
                  max: 0.90,
                  valueLabel: Formatters.ltrIsolate(
                    '${(_lightness * 100).round()}%',
                  ),
                  accent: customColor,
                  onChanged: (v) {
                    setState(() {
                      _lightness = v;
                      _hexError = null;
                      final next = HSLColor.fromAHSL(
                        1.0,
                        _hue,
                        _saturation,
                        _lightness,
                      ).toColor();
                      _hexController.text = _toHexString(next);
                    });
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('custom_accent_hex_field'),
                        controller: _hexController,
                        style: TextStyle(color: c.textPrimary, fontSize: 13),
                        onChanged: (_) {
                          if (_hexError != null) {
                            setState(() => _hexError = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: l10n.colorHexLabel,
                          labelStyle: TextStyle(color: c.textSecondary),
                          errorText: _hexError,
                          isDense: true,
                          filled: true,
                          fillColor: c.surfaceElevated,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: c.borderHairline),
                          ),
                        ),
                        onSubmitted: (val) {
                          final parsed = _parseHex(val);
                          if (parsed != null) {
                            final col = Color(parsed);
                            setState(() => _syncFromColor(col));
                            _applyCustomColor(col, notifier);
                          } else {
                            setState(
                              () => _hexError = l10n.invalidHexColorError,
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: customColor,
                        foregroundColor: onCustomColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        final raw = _hexController.text.trim();
                        final parsed = _parseHex(raw);
                        if (raw.isNotEmpty && parsed == null) {
                          setState(() => _hexError = l10n.invalidHexColorError);
                          return;
                        }
                        final col =
                            parsed != null ? Color(parsed) : customColor;
                        setState(() => _syncFromColor(col));
                        _applyCustomColor(col, notifier);
                      },
                      child: Text(
                        l10n.applyBtn,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 3. Layout Customization
          _SectionHeader(
            title: l10n.layoutCustomizationTitle,
            color: c.textSecondary,
          ),
          _CardContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.layoutDefaultLibraryView,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.view_list_rounded, size: 16),
                      label: Text(l10n.layoutViewModeList),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.grid_view_rounded, size: 16),
                      label: Text(l10n.layoutViewModeGrid),
                    ),
                  ],
                  selected: {prefs.defaultLibraryViewGrid},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) {
                      notifier.setDefaultLibraryViewGrid(s.first);
                    }
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.layoutGridColumns,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 2, label: Text(l10n.layoutTwoColumns)),
                    ButtonSegment(
                      value: 3,
                      label: Text(l10n.layoutThreeColumns),
                    ),
                  ],
                  selected: {prefs.gridColumns.clamp(2, 3)},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) notifier.setGridColumns(s.first);
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.layoutDensityTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<LayoutDensity>(
                  segments: [
                    ButtonSegment(
                      value: LayoutDensity.comfortable,
                      label: Text(l10n.layoutDensityComfortable),
                    ),
                    ButtonSegment(
                      value: LayoutDensity.compact,
                      label: Text(l10n.layoutDensityCompact),
                    ),
                  ],
                  selected: {prefs.layoutDensity},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) notifier.setLayoutDensity(s.first);
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.layoutThumbnailSize,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<ThumbnailSize>(
                  segments: [
                    ButtonSegment(
                      value: ThumbnailSize.small,
                      label: Text(l10n.layoutThumbSmall),
                    ),
                    ButtonSegment(
                      value: ThumbnailSize.medium,
                      label: Text(l10n.layoutThumbMedium),
                    ),
                    ButtonSegment(
                      value: ThumbnailSize.large,
                      label: Text(l10n.layoutThumbLarge),
                    ),
                  ],
                  selected: {prefs.thumbnailSize},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) notifier.setThumbnailSize(s.first);
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.layoutNavBarStyle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<NavBarStyle>(
                  segments: [
                    ButtonSegment(
                      value: NavBarStyle.floatingPill,
                      label: Text(l10n.layoutNavFloating),
                    ),
                    ButtonSegment(
                      value: NavBarStyle.dockedBar,
                      label: Text(l10n.layoutNavDocked),
                    ),
                  ],
                  selected: {prefs.navBarStyle},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) notifier.setNavBarStyle(s.first);
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.layoutDefaultTab,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue:
                      const [
                        'home',
                        'folders',
                        'audio',
                        'playlists',
                      ].contains(prefs.defaultLandingTab)
                      ? prefs.defaultLandingTab
                      : 'home',
                  dropdownColor: c.surfaceElevated,
                  style: TextStyle(color: c.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: c.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: c.borderHairline),
                    ),
                  ),
                  items: [
                    DropdownMenuItem(value: 'home', child: Text(l10n.navHome)),
                    DropdownMenuItem(
                      value: 'folders',
                      child: Text(l10n.navFolders),
                    ),
                    DropdownMenuItem(
                      value: 'audio',
                      child: Text(l10n.navAudio),
                    ),
                    DropdownMenuItem(
                      value: 'playlists',
                      child: Text(l10n.playlistsTitle),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) notifier.setDefaultLandingTab(v);
                  },
                ),
                const Divider(height: 28),
                Text(
                  l10n.layoutMetadataTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                _ToggleRow(
                  title: l10n.layoutMetaDuration,
                  value: prefs.showMetadataDuration,
                  accent: accent,
                  onChanged: notifier.setShowMetadataDuration,
                ),
                _ToggleRow(
                  title: l10n.layoutMetaSize,
                  value: prefs.showMetadataSize,
                  accent: accent,
                  onChanged: notifier.setShowMetadataSize,
                ),
                _ToggleRow(
                  title: l10n.layoutMetaResolution,
                  value: prefs.showMetadataResolution,
                  accent: accent,
                  onChanged: notifier.setShowMetadataResolution,
                ),
                _ToggleRow(
                  title: l10n.layoutMetaFolder,
                  value: prefs.showMetadataFolder,
                  accent: accent,
                  onChanged: notifier.setShowMetadataFolder,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4. Separate Reset Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('reset_appearance_defaults_btn'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    await notifier.resetAppearanceDefaults();
                    ref
                        .read(platformBridgeProvider)
                        .setWidgetAccentColor(OHPalette.galaxyBlue.toARGB32());
                    if (!context.mounted) return;
                    setState(() => _syncFromColor(OHPalette.galaxyBlue));
                    showOhSnackBar(context, l10n.appearanceResetNotice);
                  },
                  icon: Icon(Icons.palette_outlined, color: accent, size: 17),
                  label: Text(
                    l10n.themeResetBtn,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('reset_layout_defaults_btn'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    await notifier.resetLayoutDefaults();
                    if (!context.mounted) return;
                    showOhSnackBar(context, l10n.layoutResetNotice);
                  },
                  icon: Icon(Icons.dashboard_outlined, color: accent, size: 17),
                  label: Text(
                    l10n.layoutResetBtn,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: color,
        ),
      ),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    super.key,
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
    final c = context.ohColors;
    return Material(
      color: selected ? accent.withValues(alpha: 0.14) : c.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : c.borderHairline,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: selected ? accent : c.textSecondary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? c.textPrimary : c.textSecondary,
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

class _CardContainer extends StatelessWidget {
  const _CardContainer({required this.child});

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

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    this.switchKey,
    required this.title,
    this.subtitle,
    required this.value,
    required this.accent,
    required this.onChanged,
  });

  final Key? switchKey;
  final String title;
  final String? subtitle;
  final bool value;
  final Color accent;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
              ],
            ),
          ),
          Switch(
            key: switchKey,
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

class _PresetTile extends StatelessWidget {
  const _PresetTile({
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
    final c = context.ohColors;
    final swatch = preset.color;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? swatch.withValues(alpha: 0.14) : c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? swatch : c.borderHairline,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(
                  color: c.textPrimary.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: OHTheme.contrastSafeOnColor(swatch),
                    )
                  : null,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HslSlider extends StatelessWidget {
  const _HslSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.valueLabel,
    required this.accent,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String valueLabel;
  final Color accent;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: c.textSecondary),
          ),
        ),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: accent,
                thumbColor: accent,
                inactiveTrackColor: c.surfaceElevated,
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            valueLabel,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
