import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../settings/skip_silence_settings_sheet.dart';
import 'player_controller.dart';

const List<int> _subColorSwatches = [
  0xFFFFFFFF, // White
  0xFFFFE066, // Yellow
  0xFF7DD3FC, // Cyan
  0xFF86EFAC, // Green
  0xFFFDBA74, // Amber
  0xFFF9A8D4, // Pink
  0xFF93C5FD, // Ice Blue
  0xFFD1D5DB, // Soft Gray
];

class AudioSubtitleBottomSheet extends StatefulWidget {
  const AudioSubtitleBottomSheet({
    super.key,
    required this.initialTab,
    required this.state,
    required this.onLoadExternalSubtitle,
    required this.onClearExternalSubtitle,
    required this.onLoadSecondarySubtitle,
    required this.onClearSecondarySubtitle,
    required this.onTapToSyncSubtitle,
    required this.onAdjustSubtitleDelay,
    required this.onUpdateSubtitleStyle,
    required this.onSelectAudioSoundMode,
    required this.onToggleSkipSilence,
    required this.onAdjustBluetoothDelay,
    required this.onSelectAudioTrack,
    required this.onSelectEmbeddedSubtitleTrack,
    required this.onDismiss,
  });

  final int initialTab; // 0 = Subtitles, 1 = Audio
  final PlayerUiState state;
  final VoidCallback onLoadExternalSubtitle;
  final VoidCallback onClearExternalSubtitle;
  final VoidCallback onLoadSecondarySubtitle;
  final VoidCallback onClearSecondarySubtitle;
  final VoidCallback onTapToSyncSubtitle;
  final ValueChanged<int> onAdjustSubtitleDelay;
  final void Function(double fontSizeSp, int colorHex, double bgOpacity)
      onUpdateSubtitleStyle;
  final ValueChanged<AudioSoundMode> onSelectAudioSoundMode;
  final ValueChanged<bool> onToggleSkipSilence;
  final ValueChanged<int> onAdjustBluetoothDelay;
  final ValueChanged<String> onSelectAudioTrack;
  final ValueChanged<String?> onSelectEmbeddedSubtitleTrack;
  final VoidCallback onDismiss;

  @override
  State<AudioSubtitleBottomSheet> createState() =>
      _AudioSubtitleBottomSheetState();
}

class _AudioSubtitleBottomSheetState extends State<AudioSubtitleBottomSheet> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab.clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final st = widget.state;
    final maxHeight = MediaQuery.of(context).size.height * 0.82;

    return Positioned.fill(
      child: GestureDetector(
        onTap: widget.onDismiss,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.55),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: OHPalette.surfaceCard,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                    border: Border(
                      top: BorderSide(color: OHPalette.borderHairline),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 10),
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: OHPalette.borderHairline,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Tab selector
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: _SheetTabButton(
                                  selected: _selectedTab == 0,
                                  icon: Icons.closed_caption_rounded,
                                  label: l10n.actionSubtitles,
                                  accent: accent,
                                  onTap: () => setState(() => _selectedTab = 0),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _SheetTabButton(
                                  selected: _selectedTab == 1,
                                  icon: Icons.graphic_eq_rounded,
                                  label: l10n.actionAudioFx,
                                  accent: accent,
                                  onTap: () => setState(() => _selectedTab = 1),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            child: _selectedTab == 0
                                ? _buildSubtitlesTab(context, l10n, accent, st)
                                : _buildAudioTab(context, l10n, accent, st),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitlesTab(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    PlayerUiState st,
  ) {
    final allOff = st.externalSubtitleLabel == null &&
        st.embeddedSubtitleTracks.every((t) => !t.isSelected);
    final delaySec = (st.subtitleDelayMs / 1000.0);
    final delaySign = delaySec >= 0 ? '+' : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (st.embeddedSubtitleTracks.isNotEmpty) ...[
          Text(
            l10n.subEmbeddedTracks,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SelectChip(
                label: l10n.subOffTrack,
                selected: allOff,
                accent: accent,
                onTap: () => widget.onSelectEmbeddedSubtitleTrack(null),
              ),
              for (final track in st.embeddedSubtitleTracks)
                _SelectChip(
                  label: track.label,
                  selected:
                      st.externalSubtitleLabel == null && track.isSelected,
                  accent: accent,
                  onTap: () => widget.onSelectEmbeddedSubtitleTrack(track.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],

        // External Subtitle Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: OHPalette.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OHPalette.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      st.externalSubtitleLabel ?? l10n.subNoneLoaded,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (st.externalSubtitleCharset != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        Formatters.ltrIsolate(st.externalSubtitleCharset!),
                        style: TextStyle(
                          fontSize: 10,
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: accent.withValues(alpha: 0.5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: widget.onLoadExternalSubtitle,
                      icon: Icon(
                        Icons.upload_file_rounded,
                        size: 16,
                        color: accent,
                      ),
                      label: Text(
                        l10n.subLoadExternal,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  if (st.externalSubtitleLabel != null) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side:
                            const BorderSide(color: OHPalette.borderHairline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: widget.onClearExternalSubtitle,
                      child: Text(
                        l10n.subTurnOff,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Subtitle Sync ±0.1s
        _SyncStepperRow(
          title: l10n.subSyncTitle,
          valueLabel:
              Formatters.ltrIsolate('$delaySign${delaySec.toStringAsFixed(1)}s'),
          accent: accent,
          onMinus: () => widget.onAdjustSubtitleDelay(-100),
          onReset: () => widget.onAdjustSubtitleDelay(-st.subtitleDelayMs),
          onPlus: () => widget.onAdjustSubtitleDelay(100),
        ),

        if (st.externalSubtitleLabel != null) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: widget.onTapToSyncSubtitle,
              child: Text(
                l10n.subTapToSync,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Secondary Subtitle (Dual Sub)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: OHPalette.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OHPalette.borderHairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  st.secondarySubtitleLabel ?? l10n.subSecondaryTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OHPalette.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: st.secondarySubtitleLabel != null
                        ? OHPalette.borderHairline
                        : accent.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: st.secondarySubtitleLabel != null
                    ? widget.onClearSecondarySubtitle
                    : widget.onLoadSecondarySubtitle,
                child: Text(
                  st.secondarySubtitleLabel != null
                      ? l10n.subOffTrack
                      : l10n.subLoadSecondary,
                  style: TextStyle(
                    color: st.secondarySubtitleLabel != null
                        ? OHPalette.textSecondary
                        : accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Font Size Slider
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.subFontSize,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 13,
              ),
            ),
            Text(
              Formatters.ltrIsolate('${st.subtitleFontSizeSp.round()}sp'),
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: st.subtitleFontSizeSp.clamp(14.0, 36.0),
          min: 14.0,
          max: 36.0,
          activeColor: accent,
          onChanged: (v) => widget.onUpdateSubtitleStyle(
            v,
            st.subtitleColorHex,
            st.subtitleBgOpacity,
          ),
        ),

        // Color Swatches
        Text(
          l10n.subColor,
          style: const TextStyle(color: OHPalette.textPrimary, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final hex in _subColorSwatches)
              GestureDetector(
                onTap: () => widget.onUpdateSubtitleStyle(
                  st.subtitleFontSizeSp,
                  hex,
                  st.subtitleBgOpacity,
                ),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Color(hex),
                    shape: BoxShape.circle,
                    border: st.subtitleColorHex == hex
                        ? Border.all(color: accent, width: 2.5)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Background Opacity Slider
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.subBgOpacity,
              style: const TextStyle(
                color: OHPalette.textPrimary,
                fontSize: 13,
              ),
            ),
            Text(
              Formatters.ltrIsolate(
                '${(st.subtitleBgOpacity * 100).round()}%',
              ),
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: st.subtitleBgOpacity.clamp(0.0, 0.85),
          min: 0.0,
          max: 0.85,
          activeColor: accent,
          onChanged: (v) => widget.onUpdateSubtitleStyle(
            st.subtitleFontSizeSp,
            st.subtitleColorHex,
            v,
          ),
        ),
      ],
    );
  }

  void _openDarkModal(
    BuildContext context,
    WidgetBuilder builder,
  ) {
    final darkTheme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Theme(
        data: darkTheme,
        child: builder(ctx),
      ),
    );
  }

  Widget _buildAudioTab(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    PlayerUiState st,
  ) {
    final btSign = st.bluetoothDelayMs >= 0 ? '+' : '';
    final modeDesc = switch (st.audioSoundMode) {
      AudioSoundMode.standard => l10n.audioDescStandard,
      AudioSoundMode.dialogue => l10n.audioDescDialogue,
      AudioSoundMode.night => l10n.audioDescNight,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (st.embeddedAudioTracks.isNotEmpty) ...[
          Text(
            l10n.audioEmbeddedTracks,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final track in st.embeddedAudioTracks)
                _SelectChip(
                  label: track.label
                      .replaceAll(' · Stereo', ' · ${l10n.audioChannelStereo}')
                      .replaceAll(' · Mono', ' · ${l10n.audioChannelMono}'),
                  selected: track.isSelected,
                  accent: accent,
                  onTap: () => widget.onSelectAudioTrack(track.id),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        Text(
          l10n.audioModeTitle,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SelectChip(
              label: l10n.audioModeStandard,
              selected: st.audioSoundMode == AudioSoundMode.standard,
              accent: accent,
              onTap: () => widget.onSelectAudioSoundMode(AudioSoundMode.standard),
            ),
            _SelectChip(
              label: l10n.audioModeDialogue,
              selected: st.audioSoundMode == AudioSoundMode.dialogue,
              accent: accent,
              onTap: () => widget.onSelectAudioSoundMode(AudioSoundMode.dialogue),
            ),
            _SelectChip(
              label: l10n.audioModeNight,
              selected: st.audioSoundMode == AudioSoundMode.night,
              accent: accent,
              onTap: () => widget.onSelectAudioSoundMode(AudioSoundMode.night),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          modeDesc,
          style: const TextStyle(color: OHPalette.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 16),

        // Skip Silence Toggle
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.skipSilenceTitle,
                    style: const TextStyle(
                      color: OHPalette.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    l10n.skipSilenceHint,
                    style: const TextStyle(
                      color: OHPalette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: st.skipSilenceEnabled,
              activeTrackColor: accent,
              activeThumbColor: OHTheme.contrastSafeOnColor(accent),
              onChanged: widget.onToggleSkipSilence,
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _openDarkModal(
              context,
              (_) => const SkipSilenceSettingsSheet(),
            ),
            icon: Icon(Icons.tune_rounded, size: 16, color: accent),
            label: Text(
              l10n.skipSilenceSettingsTitle,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Bluetooth A/V Sync Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: OHPalette.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OHPalette.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.headphones_rounded, color: accent, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${l10n.btSyncTitle} · ${st.audioOutputName == 'Speaker' ? l10n.defaultSpeakerName : st.audioOutputName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SyncStepperRow(
                title: l10n.btSyncOffset,
                valueLabel:
                    Formatters.ltrIsolate('$btSign${st.bluetoothDelayMs}ms'),
                accent: accent,
                onMinus: () => widget.onAdjustBluetoothDelay(-25),
                onReset: () => widget.onAdjustBluetoothDelay(-st.bluetoothDelayMs),
                onPlus: () => widget.onAdjustBluetoothDelay(25),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetTabButton extends StatelessWidget {
  const _SheetTabButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.18)
              : OHPalette.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent : OHPalette.borderHairline,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? accent : Colors.white70),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: selected ? accent : OHPalette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectChip extends StatelessWidget {
  const _SelectChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : OHPalette.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : OHPalette.borderHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: selected
                ? OHTheme.contrastSafeOnColor(accent)
                : OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SyncStepperRow extends StatelessWidget {
  const _SyncStepperRow({
    required this.title,
    required this.valueLabel,
    required this.accent,
    required this.onMinus,
    required this.onReset,
    required this.onPlus,
  });

  final String title;
  final String valueLabel;
  final Color accent;
  final VoidCallback onMinus;
  final VoidCallback onReset;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: OHPalette.textPrimary, fontSize: 13),
          ),
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onMinus,
                icon: const Icon(
                  Icons.remove_rounded,
                  color: OHPalette.textPrimary,
                  size: 18,
                ),
              ),
              GestureDetector(
                onTap: onReset,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: OHPalette.surfaceCard,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  valueLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onPlus,
                icon: const Icon(
                  Icons.add_rounded,
                  color: OHPalette.textPrimary,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
