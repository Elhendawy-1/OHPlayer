import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/store/audio_customization_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

/// Pure OLED customization sheet for Audio Tabs (reorder + visibility + reset),
/// Tag Parsing & Sorting (multi-artist split, delimiters, ignore leading
/// articles), and Media Notification & Lockscreen Actions.
class AudioTabsCustomizeSheet extends ConsumerStatefulWidget {
  const AudioTabsCustomizeSheet({
    super.key,
    this.onNotificationActionsChanged,
  });

  final VoidCallback? onNotificationActionsChanged;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onNotificationActionsChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioTabsCustomizeSheet(
        onNotificationActionsChanged: onNotificationActionsChanged,
      ),
    );
  }

  static String labelForTab(AudioSectionTabId tab, AppLocalizations l10n) {
    return switch (tab) {
      AudioSectionTabId.tracks => l10n.audioTabTracks,
      AudioSectionTabId.folders => l10n.audioTabFolders,
      AudioSectionTabId.artists => l10n.audioTabArtists,
      AudioSectionTabId.albums => l10n.audioTabAlbums,
      AudioSectionTabId.genres => l10n.audioTabGenres,
      AudioSectionTabId.playlists => l10n.audioTabPlaylists,
      AudioSectionTabId.favorites => l10n.audioTabFavorites,
    };
  }

  static IconData iconForTab(AudioSectionTabId tab) {
    return switch (tab) {
      AudioSectionTabId.tracks => Icons.music_note_rounded,
      AudioSectionTabId.folders => Icons.folder_rounded,
      AudioSectionTabId.artists => Icons.person_rounded,
      AudioSectionTabId.albums => Icons.album_rounded,
      AudioSectionTabId.genres => Icons.category_rounded,
      AudioSectionTabId.playlists => Icons.queue_music_rounded,
      AudioSectionTabId.favorites => Icons.favorite_rounded,
    };
  }

  @override
  ConsumerState<AudioTabsCustomizeSheet> createState() =>
      _AudioTabsCustomizeSheetState();
}

class _AudioTabsCustomizeSheetState
    extends ConsumerState<AudioTabsCustomizeSheet> {
  final TextEditingController _delimiterCtrl = TextEditingController();

  @override
  void dispose() {
    _delimiterCtrl.dispose();
    super.dispose();
  }

  void _addDelimiter(
    AudioCustomizationState state,
    AudioCustomizationNotifier notifier,
  ) {
    final raw = _delimiterCtrl.text;
    if (raw.trim().isEmpty) return;
    final next = [...state.artistDelimiters, raw];
    notifier.setArtistDelimiters(next);
    _delimiterCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final state = ref.watch(audioCustomizationProvider);
    final notifier = ref.read(audioCustomizationProvider.notifier);
    final orderedTabs = state.normalizedTabOrder;

    return OhBottomSheetContainer(
      title: l10n.audioCustomizeTabsTitle,
      subtitle: l10n.audioCustomizeTabsSubtitle,
      maxHeightFactor: 0.90,
      trailing: TextButton(
        key: const ValueKey('audio_tabs_reset_btn'),
        onPressed: notifier.resetTabs,
        child: Text(
          l10n.audioCustomizeTabsReset,
          style: TextStyle(
            color: accent,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Section 1: Audio Tabs (Reorder + Show/Hide)
            _SectionHeader(
              icon: Icons.tab_rounded,
              title: l10n.audioCustomizeTabsTitle,
            ),
            const SizedBox(height: 8),
            Material(
              color: oh.surfaceLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: oh.borderHairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: ReorderableListView.builder(
                key: const ValueKey('audio_tabs_reorder_list'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: orderedTabs.length,
                proxyDecorator: (child, index, animation) {
                  return Material(
                    color: oh.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    elevation: 4,
                    child: child,
                  );
                },
                onReorderItem: notifier.reorderTab,
                itemBuilder: (ctx, idx) {
                  final tab = orderedTabs[idx];
                  final isVisible = !state.hiddenTabs.contains(tab);
                  return Container(
                    key: ValueKey('audio_tab_row_${tab.key}'),
                    decoration: BoxDecoration(
                      border: idx == orderedTabs.length - 1
                          ? null
                          : Border(
                              bottom: BorderSide(color: oh.borderHairline),
                            ),
                    ),
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 12, 4),
                    child: Row(
                      children: [
                        ReorderableDragStartListener(
                          index: idx,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: oh.textMuted,
                              size: 20,
                            ),
                          ),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: isVisible
                                ? accent.withValues(alpha: 0.14)
                                : oh.surfaceElevated,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            AudioTabsCustomizeSheet.iconForTab(tab),
                            size: 18,
                            color: isVisible ? accent : oh.textMuted,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AudioTabsCustomizeSheet.labelForTab(tab, l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isVisible
                                  ? oh.textPrimary
                                  : oh.textMuted,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Switch(
                          key: ValueKey('audio_tab_switch_${tab.key}'),
                          value: isVisible,
                          onChanged: (_) {
                            final ok = notifier.toggleTabVisibility(tab);
                            if (!ok && context.mounted) {
                              showOhSnackBar(
                                context,
                                l10n.audioCustomizeTabsMinOneError,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // Section 2: Tag Parsing & Sorting
            _SectionHeader(
              icon: Icons.label_outline_rounded,
              title: l10n.audioSplitArtistsTitle,
            ),
            const SizedBox(height: 8),
            Material(
              color: oh.surfaceLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: oh.borderHairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const ValueKey('audio_split_artists_switch'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    title: Text(
                      l10n.audioSplitArtistsTitle,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l10n.audioSplitArtistsSubtitle,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    value: state.splitMultiArtists,
                    onChanged: notifier.setSplitMultiArtists,
                  ),
                  if (state.splitMultiArtists) ...[
                    Divider(height: 1, color: oh.borderHairline),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.audioArtistDelimitersLabel,
                                  style: TextStyle(
                                    color: oh.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                key: const ValueKey(
                                  'audio_delimiters_reset_btn',
                                ),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                onPressed: () => notifier.setArtistDelimiters(
                                  AudioCustomizationState
                                      .defaultArtistDelimiters,
                                ),
                                child: Text(
                                  l10n.audioCustomizeTabsReset,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final delimiter in state.artistDelimiters)
                                InputChip(
                                  key: ValueKey(
                                    'audio_delimiter_chip_$delimiter',
                                  ),
                                  label: Text(
                                    delimiter.trim(),
                                    style: TextStyle(
                                      color: oh.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  backgroundColor: oh.surfaceCard,
                                  side: BorderSide(color: oh.borderHairline),
                                  deleteIconColor: oh.textSecondary,
                                  onDeleted: state.artistDelimiters.length <= 1
                                      ? null
                                      : () {
                                          final next = state.artistDelimiters
                                              .where((d) => d != delimiter)
                                              .toList();
                                          notifier.setArtistDelimiters(next);
                                        },
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey(
                                    'audio_delimiter_input_field',
                                  ),
                                  controller: _delimiterCtrl,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) =>
                                      _addDelimiter(state, notifier),
                                  style: TextStyle(
                                    color: oh.textPrimary,
                                    fontSize: 13.5,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: l10n.audioArtistDelimitersLabel,
                                    hintStyle: TextStyle(
                                      color: oh.textMuted,
                                      fontSize: 12.5,
                                    ),
                                    filled: true,
                                    fillColor: oh.surfaceCard,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(
                                        color: oh.borderHairline,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(
                                        color: oh.borderHairline,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(
                                        color: accent,
                                        width: 1.4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Tooltip(
                                message: l10n.audioArtistDelimitersLabel,
                                child: FilledButton(
                                  key: const ValueKey(
                                    'audio_delimiter_add_btn',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor:
                                        OHTheme.contrastSafeOnColor(accent),
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () =>
                                      _addDelimiter(state, notifier),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  Divider(height: 1, color: oh.borderHairline),
                  SwitchListTile(
                    key: const ValueKey('audio_ignore_articles_switch'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    title: Text(
                      l10n.audioIgnoreArticlesTitle,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l10n.audioIgnoreArticlesSubtitle,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    value: state.ignoreLeadingArticles,
                    onChanged: notifier.setIgnoreLeadingArticles,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Section 3: Media Notification & Lockscreen Actions
            _SectionHeader(
              icon: Icons.notifications_active_outlined,
              title: l10n.audioCustomizeNotificationTitle,
            ),
            const SizedBox(height: 8),
            Material(
              color: oh.surfaceLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: oh.borderHairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    key: const ValueKey('audio_notif_fav_switch'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    secondary: Icon(
                      Icons.favorite_rounded,
                      color: state.notificationShowFavorite
                          ? accent
                          : oh.textMuted,
                      size: 20,
                    ),
                    title: Text(
                      l10n.audioNotifShowFavorite,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: state.notificationShowFavorite,
                    onChanged: (v) {
                      notifier.setNotificationActions(showFavorite: v);
                      widget.onNotificationActionsChanged?.call();
                    },
                  ),
                  Divider(height: 1, color: oh.borderHairline),
                  SwitchListTile(
                    key: const ValueKey('audio_notif_shuffle_switch'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    secondary: Icon(
                      Icons.shuffle_rounded,
                      color: state.notificationShowShuffle
                          ? accent
                          : oh.textMuted,
                      size: 20,
                    ),
                    title: Text(
                      l10n.audioNotifShowShuffle,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: state.notificationShowShuffle,
                    onChanged: (v) {
                      notifier.setNotificationActions(showShuffle: v);
                      widget.onNotificationActionsChanged?.call();
                    },
                  ),
                  Divider(height: 1, color: oh.borderHairline),
                  SwitchListTile(
                    key: const ValueKey('audio_notif_repeat_switch'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    secondary: Icon(
                      Icons.repeat_rounded,
                      color: state.notificationShowRepeat
                          ? accent
                          : oh.textMuted,
                      size: 20,
                    ),
                    title: Text(
                      l10n.audioNotifShowRepeat,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: state.notificationShowRepeat,
                    onChanged: (v) {
                      notifier.setNotificationActions(showRepeat: v);
                      widget.onNotificationActionsChanged?.call();
                    },
                  ),
                  if (state.notificationShowFavorite &&
                      state.notificationShowShuffle &&
                      state.notificationShowRepeat) ...[
                    Divider(height: 1, color: oh.borderHairline),
                    Padding(
                      key: const ValueKey('audio_notif_max_two_hint'),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: oh.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.audioNotifMaxTwoHint,
                              style: TextStyle(
                                color: oh.textSecondary,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, size: 17, color: accent),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: oh.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
