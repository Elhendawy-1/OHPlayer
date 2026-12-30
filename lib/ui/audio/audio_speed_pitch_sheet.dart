import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'audio_playback_notifier.dart';

/// Bottom sheet for fine playback speed (0.25x–3.00x), independent pitch
/// (0.50x–2.00x), and per-folder custom speed persistence.
class AudioSpeedPitchSheet extends ConsumerWidget {
  const AudioSpeedPitchSheet({super.key});

  static const List<double> speedPresets = [
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    2.0,
    2.5,
    3.0,
  ];

  static const List<int> pitchSemitonePresets = [-2, -1, 0, 1, 2];

  static double pitchForSemitones(int semitones) {
    if (semitones == 0) return 1.0;
    final raw = math.pow(2.0, semitones / 12.0).toDouble();
    return ((raw * 20).round() / 20.0).clamp(0.50, 2.00);
  }

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioSpeedPitchSheet(),
    );
  }

  static String formatPresetLabel(double speed) {
    if (speed == 1.0) return '1.0x';
    if (speed == 2.0) return '2.0x';
    if (speed == 3.0) return '3.0x';
    final s = speed.toStringAsFixed(2);
    return '${s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')}x';
  }

  static String formatSemitones(double pitch) {
    final st = 12.0 * (math.log(pitch.clamp(0.5, 2.0)) / math.ln2);
    final rounded = (st * 10).round() / 10.0;
    if (rounded.abs() < 0.05) return '0.0';
    return rounded > 0
        ? '+${rounded.toStringAsFixed(1)}'
        : rounded.toStringAsFixed(1);
  }

  static String _folderDisplayName(AudioItem track, AppLocalizations l10n) {
    if (track.folderName.trim().isNotEmpty) return track.folderName.trim();
    if (track.filePath.trim().isNotEmpty) {
      final base = p.basename(p.dirname(track.filePath.trim()));
      if (base.isNotEmpty) return base;
    }
    return l10n.audioLocalAlbumDefault;
  }

  static String _folderPath(AudioItem track) {
    if (track.filePath.trim().isEmpty) return '';
    return p.dirname(track.filePath.trim());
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
          speed: s.speed,
          pitch: s.pitch,
          activeTrack: s.activeTrack,
          activeFolderSpeedSource: s.activeFolderSpeedSource,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);

    final speed = audioState.speed.clamp(0.25, 3.0).toDouble();
    final snappedSpeed = ((speed * 20).round() / 20.0).clamp(0.25, 3.0);
    final pitch = audioState.pitch.clamp(0.50, 2.0).toDouble();
    final snappedPitch = ((pitch * 20).round() / 20.0).clamp(0.50, 2.0);
    final track = audioState.activeTrack;
    final store = ref.read(dataStoreProvider);

    return OhBottomSheetContainer(
      title: l10n.audioSpeedPitchTitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Speed Section ---
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          Icons.speed_rounded,
                          color: accent,
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          l10n.audioSpeedLabel,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (audioState.activeFolderSpeedSource) ...[
                        Container(
                          key: const ValueKey('audio_folder_speed_active_badge'),
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            l10n.audioFolderSpeedActiveBadge,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          Formatters.ltrIsolate('${speed.toStringAsFixed(2)}x'),
                          key: const ValueKey('audio_speed_readout'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        IconButton.outlined(
                          key: const ValueKey('audio_speed_dec_btn'),
                          tooltip: '-0.05x',
                          style: IconButton.styleFrom(
                            backgroundColor: oh.surfaceCard,
                            side: BorderSide(color: oh.borderHairline),
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: speed <= 0.251
                              ? null
                              : () => notifier.setSpeed(
                                    ((speed - 0.05) * 20).round() / 20.0,
                                  ),
                          icon: const Icon(Icons.remove_rounded, size: 18),
                        ),
                        Expanded(
                          child: Slider(
                            key: const ValueKey('audio_speed_slider'),
                            value: snappedSpeed,
                            min: 0.25,
                            max: 3.0,
                            divisions: 55,
                            activeColor: accent,
                            inactiveColor: oh.borderHairline,
                            onChanged: (v) => notifier.setSpeed(
                              ((v * 20).round() / 20.0).clamp(0.25, 3.0),
                            ),
                          ),
                        ),
                        IconButton.outlined(
                          key: const ValueKey('audio_speed_inc_btn'),
                          tooltip: '+0.05x',
                          style: IconButton.styleFrom(
                            backgroundColor: oh.surfaceCard,
                            side: BorderSide(color: oh.borderHairline),
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: speed >= 2.999
                              ? null
                              : () => notifier.setSpeed(
                                    ((speed + 0.05) * 20).round() / 20.0,
                                  ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Symmetrical 4x2 Speed Preset Grid (no invisible checkmark gaps)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var row = 0; row < 2; row++) ...[
                          if (row > 0) const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var col = 0; col < 4; col++) ...[
                                if (col > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: Builder(
                                    builder: (_) {
                                      final preset = speedPresets[row * 4 + col];
                                      final isSelected =
                                          (speed - preset).abs() < 0.015;
                                      return _PresetPillButton(
                                        key: ValueKey(
                                          'audio_speed_preset_$preset',
                                        ),
                                        label: formatPresetLabel(preset),
                                        selected: isSelected,
                                        accent: accent,
                                        onAccent: onAccent,
                                        oh: oh,
                                        onTap: () => notifier.setSpeed(preset),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if ((speed - 1.0).abs() >= 0.01) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        key: const ValueKey('audio_speed_reset_btn'),
                        onPressed: () => notifier.setSpeed(1.0),
                        icon: const Icon(Icons.restart_alt_rounded, size: 17),
                        label: Text(Formatters.ltrIsolate('1.0x')),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // --- Pitch Section ---
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          Icons.music_note_rounded,
                          color: accent,
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          l10n.audioPitchLabel,
                          maxLines: 1,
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            Formatters.ltrIsolate(
                              '${pitch.toStringAsFixed(2)}x (${l10n.audioPitchSemitones(formatSemitones(pitch))})',
                            ),
                            key: const ValueKey('audio_pitch_readout'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        IconButton.outlined(
                          key: const ValueKey('audio_pitch_dec_btn'),
                          tooltip: '-0.05x',
                          style: IconButton.styleFrom(
                            backgroundColor: oh.surfaceCard,
                            side: BorderSide(color: oh.borderHairline),
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: pitch <= 0.501
                              ? null
                              : () => notifier.setPitch(
                                    ((pitch - 0.05) * 20).round() / 20.0,
                                  ),
                          icon: const Icon(Icons.remove_rounded, size: 18),
                        ),
                        Expanded(
                          child: Slider(
                            key: const ValueKey('audio_pitch_slider'),
                            value: snappedPitch,
                            min: 0.50,
                            max: 2.00,
                            divisions: 30,
                            activeColor: accent,
                            inactiveColor: oh.borderHairline,
                            onChanged: (v) => notifier.setPitch(
                              ((v * 20).round() / 20.0).clamp(0.50, 2.0),
                            ),
                          ),
                        ),
                        IconButton.outlined(
                          key: const ValueKey('audio_pitch_inc_btn'),
                          tooltip: '+0.05x',
                          style: IconButton.styleFrom(
                            backgroundColor: oh.surfaceCard,
                            side: BorderSide(color: oh.borderHairline),
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: pitch >= 1.999
                              ? null
                              : () => notifier.setPitch(
                                    ((pitch + 0.05) * 20).round() / 20.0,
                                  ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        for (var i = 0; i < pitchSemitonePresets.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final st = pitchSemitonePresets[i];
                                final targetPitch = pitchForSemitones(st);
                                final isSelected =
                                    (pitch - targetPitch).abs() < 0.025;
                                final label = st == 0
                                    ? '0'
                                    : (st > 0 ? '+$st' : '$st');
                                return _PresetPillButton(
                                  key: ValueKey('audio_pitch_preset_$st'),
                                  label: label,
                                  selected: isSelected,
                                  accent: accent,
                                  onAccent: onAccent,
                                  oh: oh,
                                  onTap: () => notifier.setPitch(targetPitch),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: const ValueKey('audio_pitch_reset_btn'),
                      onPressed: (pitch - 1.0).abs() < 0.01
                          ? null
                          : () => notifier.setPitch(1.0),
                      icon: const Icon(Icons.restart_alt_rounded, size: 17),
                      label: Text(l10n.audioPitchReset),
                    ),
                  ),
                ],
              ),
            ),

            // --- Per-Folder Speed Persistence ---
            if (track != null) ...[
              const SizedBox(height: 12),
              StreamBuilder<List<AudioFolderConfig>>(
                stream: store.watchAudioFolderConfigs(),
                builder: (context, snapshot) {
                  final fid = AudioPlaybackNotifier.folderIdForTrack(track);
                  final folderName = _folderDisplayName(track, l10n);
                  final folderPath = _folderPath(track);
                  final configs = snapshot.data ?? const <AudioFolderConfig>[];
                  AudioFolderConfig? matchedCfg;
                  for (final c in configs) {
                    if (c.folderId == fid ||
                        (folderPath.isNotEmpty &&
                            c.folderPath.replaceAll('\\', '/').toLowerCase() ==
                                folderPath.replaceAll('\\', '/').toLowerCase())) {
                      matchedCfg = c;
                      break;
                    }
                  }
                  final hasSavedFolderSpeed =
                      matchedCfg?.customSpeed != null ||
                          audioState.activeFolderSpeedSource;

                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: oh.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: oh.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.folder_rounded, color: accent, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.audioFolderSpeedSectionTitle,
                                style: TextStyle(
                                  color: oh.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (matchedCfg?.customSpeed != null)
                              Text(
                                Formatters.ltrIsolate(
                                  formatPresetLabel(matchedCfg!.customSpeed!),
                                ),
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          key: const ValueKey('audio_folder_speed_save_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: onAccent,
                            minimumSize: const Size(0, 42),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => notifier.setAudioFolderSpeed(
                            fid,
                            speed,
                            folderName: folderName,
                            folderPath: folderPath,
                          ),
                          icon: const Icon(Icons.bookmark_added_rounded, size: 18),
                          label: Text(
                            l10n.audioFolderSpeedSave(folderName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (hasSavedFolderSpeed) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const ValueKey('audio_folder_speed_clear_btn'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              side: BorderSide(color: oh.borderHairline),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => notifier.setAudioFolderSpeed(
                              fid,
                              null,
                              folderName: folderName,
                              folderPath: folderPath,
                            ),
                            icon: Icon(
                              Icons.clear_rounded,
                              size: 18,
                              color: oh.textSecondary,
                            ),
                            label: Text(
                              l10n.audioFolderSpeedClear,
                              style: TextStyle(
                                color: oh.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetPillButton extends StatelessWidget {
  const _PresetPillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onAccent,
    required this.oh,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color onAccent;
  final OHThemeColors oh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? accent : oh.surfaceCard,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: selected ? accent : oh.borderHairline,
                width: selected ? 1.4 : 1.0,
              ),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? onAccent : oh.textPrimary,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
