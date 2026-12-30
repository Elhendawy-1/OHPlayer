import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../library/library_notifier.dart';

IconData folderTagIcon(FolderTag tag) => switch (tag) {
      FolderTag.general => Icons.folder_rounded,
      FolderTag.series => Icons.live_tv_rounded,
      FolderTag.course => Icons.school_rounded,
      FolderTag.movies => Icons.movie_rounded,
      FolderTag.family => Icons.family_restroom_rounded,
      FolderTag.clips => Icons.video_collection_rounded,
    };

String folderTagLabel(AppLocalizations l10n, FolderTag tag) => switch (tag) {
      FolderTag.general => l10n.folderTagGeneral,
      FolderTag.series => l10n.folderTagSeries,
      FolderTag.course => l10n.folderTagCourse,
      FolderTag.movies => l10n.folderTagMovies,
      FolderTag.family => l10n.folderTagFamily,
      FolderTag.clips => l10n.folderTagClips,
    };

class FolderSettingsSheet extends ConsumerWidget {
  const FolderSettingsSheet({
    super.key,
    required this.folder,
    required this.onToggleExcluded,
    required this.onSkipIntroChanged,
    required this.onRenameFolder,
    required this.onDeleteFolder,
  });

  final FolderSummary folder;
  final VoidCallback onToggleExcluded;
  final ValueChanged<int?> onSkipIntroChanged;
  final ValueChanged<String> onRenameFolder;
  final ValueChanged<bool> onDeleteFolder;

  static Future<void> show(
    BuildContext context, {
    required FolderSummary folder,
    required VoidCallback onToggleExcluded,
    required ValueChanged<int?> onSkipIntroChanged,
    required ValueChanged<String> onRenameFolder,
    required ValueChanged<bool> onDeleteFolder,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FolderSettingsSheet(
        folder: folder,
        onToggleExcluded: onToggleExcluded,
        onSkipIntroChanged: onSkipIntroChanged,
        onRenameFolder: onRenameFolder,
        onDeleteFolder: onDeleteFolder,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final extSlice = ref.watch(extendedLibraryMetadataProvider);
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final extra = extSlice.folders[folder.folderId] ??
        FolderExtraConfig(folderId: folder.folderId);
    final displayName = extra.customDisplayName?.trim().isNotEmpty == true
        ? extra.customDisplayName!
        : folder.folderName;
    final sizeLabel = Formatters.ltrIsolate(
      Formatters.formatFileSize(folder.totalSizeBytes),
    );

    return OhBottomSheetContainer(
      title: displayName,
      subtitle: '${Formatters.ltrIsolate('${folder.videoCount}')} · $sizeLabel',
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          // Quick Controls Card
          _SheetCard(
            children: [
              _ToggleTile(
                icon: Icons.push_pin_rounded,
                title: extra.isPinned ? l10n.folderUnpin : l10n.folderPin,
                value: extra.isPinned,
                accent: accent,
                onChanged: (v) =>
                    extNotifier.setFolderPinned(folder.folderId, v),
              ),
              Divider(height: 1, color: colors.borderHairline),
              _ToggleTile(
                icon: Icons.visibility_off_outlined,
                title: folder.isExcluded
                    ? l10n.folderRestore
                    : l10n.folderHide,
                value: folder.isExcluded,
                accent: accent,
                onChanged: (_) => onToggleExcluded(),
              ),
              Divider(height: 1, color: colors.borderHairline),
              _ToggleTile(
                icon: Icons.lock_rounded,
                title: l10n.folderLockVault,
                subtitle: l10n.folderLockVaultHint,
                value: extra.isVaultLocked,
                accent: colors.danger,
                onChanged: (v) {
                  if (v) {
                    final pin =
                        ref.read(userPreferencesProvider).value?.vaultPinHash;
                    if (pin == null || pin.isEmpty) {
                      showOhSnackBar(context, l10n.folderVaultPinRequired);
                      return;
                    }
                  }
                  extNotifier.setFolderVaultLocked(folder.folderId, v);
                  if (v) {
                    final libState = ref.read(libraryProvider);
                    if (libState.selectedFolderId == folder.folderId) {
                      ref.read(libraryProvider.notifier).selectFolder(null);
                    }
                    showOhSnackBar(context, l10n.folderVaultLockedNotice);
                    Navigator.of(context).pop();
                    return;
                  }
                  showOhSnackBar(context, l10n.folderVaultUnlockedNotice);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Folder Tag Picker
          _SectionLabel(label: l10n.folderTagLabel),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: FolderTag.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final tag = FolderTag.values[index];
                final selected = extra.tag == tag;
                return ChoiceChip(
                  avatar: Icon(
                    folderTagIcon(tag),
                    size: 16,
                    color: selected ? onAccent : colors.textSecondary,
                  ),
                  label: Text(folderTagLabel(l10n, tag)),
                  selected: selected,
                  selectedColor: accent,
                  backgroundColor: colors.surfaceElevated,
                  side: BorderSide(
                    color: selected ? accent : colors.borderHairline,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? onAccent : colors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) =>
                      extNotifier.setFolderTag(folder.folderId, tag),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Playback Presets
          _SectionLabel(label: l10n.folderPresetsTitle),
          const SizedBox(height: 8),
          _SheetCard(
            padding: const EdgeInsets.all(14),
            children: [
              // Skip Intro
              Text(
                l10n.skipIntroPresetTitle,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [0, 30, 60, 85, 90, 120].map((sec) {
                  final active = folder.customSkipIntroSec == sec;
                  return _PresetChip(
                    label: sec == 0
                        ? l10n.folderPresetLangOff
                        : Formatters.ltrIsolate('${sec}s'),
                    selected: active,
                    accent: accent,
                    onTap: () => onSkipIntroChanged(sec == 0 ? null : sec),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Default Speed
              Text(
                l10n.folderPresetDefaultSpeed,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <double?>[null, 1.0, 1.25, 1.5, 1.75, 2.0].map((sp) {
                  final active = extra.defaultSpeed == sp;
                  return _PresetChip(
                    label: sp == null
                        ? l10n.folderPresetAppDefault
                        : Formatters.ltrIsolate('${sp}x'),
                    selected: active,
                    accent: accent,
                    onTap: () => extNotifier.updateFolderPresets(
                      folder.folderId,
                      defaultSpeed: sp,
                      clearDefaultSpeed: sp == null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Auto Skip Silence
              Text(
                l10n.folderPresetAutoSilence,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <bool?>[null, true, false].map((val) {
                  final active = extra.autoSkipSilence == val;
                  final label = val == null
                      ? l10n.folderPresetAppDefault
                      : (val ? l10n.skipSilenceTitle : l10n.folderPresetLangOff);
                  return _PresetChip(
                    label: label,
                    selected: active,
                    accent: accent,
                    onTap: () => extNotifier.updateFolderPresets(
                      folder.folderId,
                      autoSkipSilence: val,
                      clearAutoSkipSilence: val == null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Preferred Audio & Subtitle Language
              Text(
                l10n.folderPresetAudioLang,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <String?>[null, 'ar', 'en'].map((code) {
                  final active = extra.preferredAudioLang == code;
                  final label = switch (code) {
                    'ar' => l10n.folderPresetLangArabic,
                    'en' => l10n.folderPresetLangEnglish,
                    _ => l10n.folderPresetLangAuto,
                  };
                  return _PresetChip(
                    label: label,
                    selected: active,
                    accent: accent,
                    onTap: () => extNotifier.updateFolderPresets(
                      folder.folderId,
                      preferredAudioLang: code,
                      clearAudioLang: code == null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.folderPresetSubLang,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <String?>[null, 'ar', 'en', 'off'].map((code) {
                  final active = extra.preferredSubLang == code;
                  final label = switch (code) {
                    'ar' => l10n.folderPresetLangArabic,
                    'en' => l10n.folderPresetLangEnglish,
                    'off' => l10n.folderPresetLangOff,
                    _ => l10n.folderPresetLangAuto,
                  };
                  return _PresetChip(
                    label: label,
                    selected: active,
                    accent: accent,
                    onTap: () => extNotifier.updateFolderPresets(
                      folder.folderId,
                      preferredSubLang: code,
                      clearSubLang: code == null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Danger Zone: Rename & Full Folder Delete
          _SectionLabel(label: l10n.folderDangerZone),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.borderHairline),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final nextName = await OhTextInputDialog.show(
                      context,
                      title: l10n.folderRename,
                      initialValue: displayName,
                      confirmLabel: l10n.applyBtn,
                      cancelLabel: l10n.cancelBtn,
                      resetLabel: extra.customDisplayName != null
                          ? l10n.videoResetAlias
                          : null,
                      onReset: extra.customDisplayName != null
                          ? () =>
                              extNotifier.setFolderAlias(folder.folderId, null)
                          : null,
                    );
                    if (nextName != null && context.mounted) {
                      onRenameFolder(nextName);
                      Navigator.of(context).pop();
                    }
                  },
                  icon: const Icon(Icons.drive_file_rename_outline_rounded,
                      size: 18),
                  label: Text(
                    l10n.folderRename,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.danger,
                    side: BorderSide(
                        color: colors.danger.withValues(alpha: 0.45)),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (folder.videoCount == 0) {
                      final confirmed = await OhConfirmDialog.show(
                        context,
                        title: l10n.folderDeleteTitle,
                        message:
                            l10n.folderDeleteEmptyConfirmMsg(folder.folderName),
                        confirmLabel: l10n.folderDelete,
                        cancelLabel: l10n.cancelBtn,
                        isDanger: true,
                      );
                      if (!confirmed || !context.mounted) return;
                      onDeleteFolder(true);
                      Navigator.of(context).pop();
                      return;
                    }
                    final choice = await OhDangerDoubleConfirmDialog.show(
                      context,
                      title: l10n.folderDeleteTitle,
                      summary:
                          l10n.folderDeleteSummary(folder.videoCount, sizeLabel),
                      emptyOnlyLabel: l10n.folderDeleteEmptyOnly,
                      deleteAllLabel: l10n.folderDeleteAll,
                      cancelLabel: l10n.cancelBtn,
                      acknowledgeLabel: l10n.folderDeleteAck,
                      requireAcknowledge: folder.videoCount >= 3,
                    );
                    if (choice == FolderDeleteChoice.cancel || !context.mounted) {
                      return;
                    }
                    onDeleteFolder(choice == FolderDeleteChoice.deleteAll);
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(
                    l10n.folderDelete,
                    overflow: TextOverflow.ellipsis,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        label,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _SheetCard extends StatelessWidget {
  const _SheetCard({required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Material(
      color: colors.surfaceElevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderHairline),
      ),
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.accent,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final Color accent;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return SwitchListTile(
      value: value,
      activeThumbColor: accent,
      onChanged: onChanged,
      secondary: Icon(icon, color: value ? accent : colors.textSecondary),
      title: Text(
        title,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
              ),
            )
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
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
    final colors = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : colors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : colors.borderHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? onAccent : colors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
