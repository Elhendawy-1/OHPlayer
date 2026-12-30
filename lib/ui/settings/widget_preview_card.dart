import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/library_notifier.dart';

final _widgetRecentHistoryProvider =
    StreamProvider<List<VideoHistory>>((ref) {
  final store = ref.watch(dataStoreProvider);
  return store.watchRecentMediaHistory(limit: 20);
});

class ContinueWatchingWidgetPreviewCard extends ConsumerStatefulWidget {
  const ContinueWatchingWidgetPreviewCard({super.key});

  @override
  ConsumerState<ContinueWatchingWidgetPreviewCard> createState() =>
      _ContinueWatchingWidgetPreviewCardState();
}

class _ContinueWatchingWidgetPreviewCardState
    extends ConsumerState<ContinueWatchingWidgetPreviewCard> {
  int _activeIndex = 0;

  String _formatRemainingLabel(
    int positionMs,
    int durationMs,
    AppLocalizations l10n,
  ) {
    if (durationMs <= 0) return '';
    final remMs = (durationMs - positionMs).clamp(0, 1 << 31);
    if (remMs < 5000) return l10n.widgetAlmostDone;
    final totalSec = remMs ~/ 1000;
    final hours = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    if (hours > 0) return l10n.widgetRemainingHours(hours, mins);
    if (mins > 0) return l10n.widgetRemainingMins(mins);
    return l10n.widgetRemainingSecs(totalSec < 1 ? 1 : totalSec);
  }

  List<ContinueWatchingWidgetItem> _buildPreviewItems(
    LibraryState lib,
    List<VideoHistory> recentHistory,
    int maxItems,
  ) {
    final safeMax = maxItems.clamp(1, 10);
    final vaultUris = lib.vaultEntries.map((e) => e.contentUri).toSet();
    final recycledUris =
        lib.recycleBinItems.map((e) => e.originalUri).toSet();
    final excludedFolderNames =
        lib.excludedFolders.map((f) => f.folderName.toLowerCase()).toSet();
    final videoByUri = <String, VideoItem>{
      for (final v in lib.allUnvaultedVideos) v.contentUri: v,
      for (final v in lib.continueWatching) v.contentUri: v,
      for (final v in lib.videos) v.contentUri: v,
    };

    final items = <ContinueWatchingWidgetItem>[];
    final seen = <String>{};

    // 1. Live Video + Audio history rows (most recent first)
    for (final h in recentHistory) {
      if (items.length >= safeMax) break;
      if (h.isCompleted || h.lastPositionMs <= 0) continue;
      if (h.durationMs > 0 && h.lastPositionMs / h.durationMs >= 0.95) continue;
      if (vaultUris.contains(h.contentUri) ||
          recycledUris.contains(h.contentUri)) {
        continue;
      }
      final cleanFolder = ContinueWatchingWidgetSyncService.sanitizeFolderName(
        h.folderName.isNotEmpty
            ? h.folderName
            : videoByUri[h.contentUri]?.folderName,
      );
      if (cleanFolder.isNotEmpty &&
          excludedFolderNames.contains(cleanFolder.toLowerCase())) {
        continue;
      }
      if (!seen.add(h.contentUri)) continue;
      items.add(
        ContinueWatchingWidgetItem(
          uri: h.contentUri,
          title: h.title,
          positionMs: h.lastPositionMs,
          durationMs: h.durationMs,
          folderName: cleanFolder,
          mediaType: h.mediaType.toLowerCase() == 'audio' ? 'audio' : 'video',
        ),
      );
    }

    // 2. Fallback to LibraryState continueWatching / videos (keeps preview
    // populated on first launch and in isolated widget tests)
    if (items.isEmpty) {
      final fallbackSource = lib.continueWatching.isNotEmpty
          ? lib.continueWatching
          : lib.videos.take(1).toList();
      for (final v in fallbackSource) {
        if (items.length >= safeMax) break;
        if (!seen.add(v.contentUri)) continue;
        items.add(
          ContinueWatchingWidgetItem(
            uri: v.contentUri,
            title: v.title,
            positionMs: v.lastPositionMs,
            durationMs: v.durationMs,
            folderName: ContinueWatchingWidgetSyncService.sanitizeFolderName(
              v.folderName,
            ),
            mediaType: 'video',
          ),
        );
      }
    }

    return items;
  }

  Future<void> _syncWidget(
    List<ContinueWatchingWidgetItem> items,
    int maxItems,
    Color accent,
  ) async {
    final bridge = ref.read(platformBridgeProvider);
    final accentInt = accent.toARGB32();
    await bridge.setWidgetAccentColor(accentInt);
    if (items.isNotEmpty) {
      final head = items.first;
      await bridge.updateContinueWatchingWidget(
        uri: head.uri,
        title: head.title,
        positionMs: head.positionMs,
        durationMs: head.durationMs,
        folderName: head.folderName,
      );
      // Fire-and-forget multi-item payload sync so test bridges that only
      // override `updateContinueWatchingWidget` never stall awaiting an
      // unmocked MethodChannel call before `pinContinueWatchingWidget()`.
      unawaited(
        bridge.updateContinueWatchingWidgetItems(
          items,
          maxItems: maxItems,
          accentColorInt: accentInt,
        ),
      );
    } else {
      unawaited(bridge.clearContinueWatchingWidget());
    }
  }

  Future<void> _updateMaxItems(int nextMax) async {
    final clamped = nextMax.clamp(1, 10);
    await ref.read(platformBridgeProvider).setWidgetMaxItems(clamped);
    try {
      await ref
          .read(userPreferencesProvider.notifier)
          .setWidgetMaxItems(clamped);
    } catch (_) {}
    await ref.read(continueWatchingWidgetSyncProvider).syncNow(force: true);
    if (mounted && _activeIndex >= clamped) {
      setState(() => _activeIndex = clamped - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final lib = ref.watch(libraryProvider);
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();
    final recentHistory =
        ref.watch(_widgetRecentHistoryProvider).value ?? const <VideoHistory>[];
    final maxItems = prefs.widgetMaxItems.clamp(1, 10);
    final items = _buildPreviewItems(lib, recentHistory, maxItems);

    final hasItems = items.isNotEmpty;
    final safeIdx = hasItems ? _activeIndex.clamp(0, items.length - 1) : 0;
    final current = hasItems ? items[safeIdx] : null;
    final isAudio = current?.isAudio == true;
    final showMaxItemsRow = hasItems || recentHistory.isNotEmpty;

    final progress = (current != null && current.durationMs > 0)
        ? (current.positionMs / current.durationMs).clamp(0.0, 1.0)
        : 0.0;
    final pct = (progress * 100).round();
    final remaining = current != null
        ? _formatRemainingLabel(current.positionMs, current.durationMs, l10n)
        : '';
    final metaLine = current != null
        ? [
            if (current.folderName.trim().isNotEmpty) current.folderName.trim(),
            if (remaining.isNotEmpty) remaining,
          ].join(' · ')
        : l10n.widgetPreviewEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.28)),
                ),
                child: Icon(Icons.widgets_rounded, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.widgetPreviewTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                    ),
                    Text(
                      l10n.widgetMediaHistorySubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (items.length > 1) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.borderHairline),
                  ),
                  child: Text(
                    Formatters.ltrIsolate('${safeIdx + 1} / ${items.length}'),
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // Pixel-Faithful Pure OLED Home Widget Live Preview
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0D1018),
                  Color(0xFF050609),
                  OHPalette.trueBlack,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x2BFFFFFF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 16:9 Rounded Cinema / Audio Art Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 106,
                    height: 82,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasItems && !isAudio)
                          VideoThumbnailBox(
                            contentUri: current!.uri,
                            iconSize: 24,
                          )
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isAudio
                                    ? [
                                        accent.withValues(alpha: 0.35),
                                        const Color(0xFF090B10),
                                      ]
                                    : const [
                                        Color(0xFF1B2438),
                                        Color(0xFF090B10),
                                      ],
                              ),
                            ),
                            child: isAudio
                                ? Center(
                                    child: Icon(
                                      Icons.music_note_rounded,
                                      color: accent,
                                      size: 28,
                                    ),
                                  )
                                : null,
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.35, 1.0],
                              colors: [
                                Colors.transparent,
                                Color(0x9E000000),
                              ],
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0x2EFFFFFF),
                              width: 0.75,
                            ),
                          ),
                        ),
                        if (!isAudio)
                          Center(
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                          ),
                        // Media Type Badge (Video / Audio)
                        if (hasItems)
                          PositionedDirectional(
                            top: 5,
                            start: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isAudio
                                      ? accent.withValues(alpha: 0.5)
                                      : const Color(0x24FFFFFF),
                                  width: 0.6,
                                ),
                              ),
                              child: Text(
                                isAudio
                                    ? l10n.widgetAudioBadge
                                    : l10n.widgetVideoBadge,
                                style: TextStyle(
                                  color: isAudio
                                      ? accent
                                      : OHPalette.textPrimary,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        // Elapsed Position Chip
                        if (current != null && current.positionMs > 0)
                          PositionedDirectional(
                            bottom: 5,
                            end: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                Formatters.ltrIsolate(
                                  Formatters.formatDurationMs(
                                    current.positionMs,
                                  ),
                                ),
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Right Info & Action Pills Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Brand Mark + Label + Percent Chip
                      Row(
                        children: [
                          const OhBrandLogoMark(size: 14),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              l10n.continueWatching,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (current != null && current.durationMs > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF161A26),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x24FFFFFF),
                                  width: 0.75,
                                ),
                              ),
                              child: Text(
                                Formatters.ltrIsolate('$pct%'),
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 5),

                      // Media Title
                      Text(
                        current != null ? current.title : l10n.widgetEmptyTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),

                      const SizedBox(height: 2),

                      // Folder & Remaining Time
                      Text(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 11,
                        ),
                      ),

                      // Progress Bar
                      if (hasItems) ...[
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            color: accent,
                            backgroundColor: const Color(0xFF1E2433),
                          ),
                        ),
                      ],

                      const SizedBox(height: 8),

                      // Mockup CTA Pill + Prev/Next Switcher + Library Icon
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              height: 26,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: OHPalette.textPrimary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasItems) ...[
                                    const Icon(
                                      Icons.play_arrow_rounded,
                                      color: OHPalette.trueBlack,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Flexible(
                                    child: Text(
                                      hasItems
                                          ? l10n.widgetResumeCta
                                          : l10n.widgetOpenLibraryCta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OHPalette.trueBlack,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (items.length > 1) ...[
                            const SizedBox(width: 6),
                            _WidgetNavDot(
                              tooltip: l10n.widgetPrevItemTooltip,
                              icon: Icons.chevron_left_rounded,
                              onTap: () => setState(() {
                                _activeIndex =
                                    (safeIdx - 1 + items.length) % items.length;
                              }),
                            ),
                            const SizedBox(width: 4),
                            _WidgetNavDot(
                              tooltip: l10n.widgetNextItemTooltip,
                              icon: Icons.chevron_right_rounded,
                              onTap: () => setState(() {
                                _activeIndex = (safeIdx + 1) % items.length;
                              }),
                            ),
                          ] else ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: const Color(0xFF161A26),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0x26FFFFFF),
                                  width: 0.75,
                                ),
                              ),
                              child: const Icon(
                                Icons.video_library_rounded,
                                color: OHPalette.iceTitanium,
                                size: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Configurable Widget Max Items (1..10)
          if (showMaxItemsRow) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.widgetMaxItemsTitle}: ${l10n.widgetMaxItemsHint(maxItems)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  key: const ValueKey('widget_max_items_dec'),
                  tooltip: l10n.widgetMaxItemsTitle,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: maxItems > 1
                      ? () => _updateMaxItems(maxItems - 1)
                      : null,
                  icon: Icon(
                    Icons.remove_circle_outline_rounded,
                    size: 20,
                    color: maxItems > 1 ? accent : colors.textMuted,
                  ),
                ),
                SizedBox(
                  width: 24,
                  child: Text(
                    Formatters.ltrIsolate('$maxItems'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('widget_max_items_inc'),
                  tooltip: l10n.widgetMaxItemsTitle,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: maxItems < 10
                      ? () => _updateMaxItems(maxItems + 1)
                      : null,
                  icon: Icon(
                    Icons.add_circle_outline_rounded,
                    size: 20,
                    color: maxItems < 10 ? accent : colors.textMuted,
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 10),

          // Action Buttons Row: Add to Home Screen + Sync Widget
          // Stack cleanly at enlarged text scales or narrow widths so labels never clip.
          LayoutBuilder(
            builder: (ctx, constraints) {
              final largeText =
                  MediaQuery.textScalerOf(ctx).scale(14.0) > 16.5;
              final stackButtons =
                  hasItems && (largeText || constraints.maxWidth < 330);

              final addBtn = FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  await _syncWidget(items, maxItems, accent);
                  final pinned = await ref
                      .read(platformBridgeProvider)
                      .pinContinueWatchingWidget();
                  if (context.mounted) {
                    showOhSnackBar(
                      context,
                      pinned
                          ? l10n.widgetPinnedNotice
                          : l10n.widgetPinFallbackNotice,
                      icon: pinned
                          ? Icons.add_to_home_screen_rounded
                          : Icons.widgets_rounded,
                    );
                  }
                },
                icon: const Icon(Icons.add_to_home_screen_rounded, size: 16),
                label: Text(
                  l10n.widgetAddToHome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              );

              final syncBtn = OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  side: BorderSide(color: accent.withValues(alpha: 0.4)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  await _syncWidget(items, maxItems, accent);
                  if (context.mounted) {
                    showOhSnackBar(
                      context,
                      l10n.widgetSyncedNotice,
                      icon: Icons.sync_rounded,
                    );
                  }
                },
                icon: const Icon(Icons.sync_rounded, size: 15),
                label: Text(
                  l10n.widgetSyncNow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              );

              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    addBtn,
                    const SizedBox(height: 8),
                    syncBtn,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: addBtn),
                  if (hasItems) ...[
                    const SizedBox(width: 8),
                    syncBtn,
                  ],
                ],
              );
            },
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    const _AudioHomeWidgetPreviewCard(),
  ],
);
  }
}

class _AudioHomeWidgetPreviewCard extends ConsumerWidget {
  const _AudioHomeWidgetPreviewCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final audioSlice = ref.watch(
      audioPlaybackProvider.select(
        (s) => (activeTrack: s.activeTrack, isPlaying: s.isPlaying),
      ),
    );
    final track = audioSlice.activeTrack;
    final isPlayingAudio = audioSlice.isPlaying;
    final isFav = track != null &&
        ref.watch(
          extendedMetadataProvider.select(
            (s) => s.audioFor(track.contentUri).isFavorite,
          ),
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.28)),
                ),
                child: Icon(Icons.music_note_rounded, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.audioHomeWidgetTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                    ),
                    Text(
                      l10n.audioHomeWidgetSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Pure OLED Android Audio Widget Live Preview
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0D1018),
                  Color(0xFF050609),
                  OHPalette.trueBlack,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x2BFFFFFF)),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accent.withValues(alpha: 0.45),
                        const Color(0xFF10131D),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x2EFFFFFF)),
                  ),
                  child: Icon(
                    Icons.graphic_eq_rounded,
                    color: accent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track?.title ?? l10n.audioHomeWidgetTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (track != null && track.artist.isNotEmpty)
                            ? track.artist
                            : l10n.audioHomeWidgetSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.skip_previous_rounded,
                              color: OHPalette.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isPlayingAudio
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: onAccent,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.skip_next_rounded,
                              color: OHPalette.textPrimary,
                              size: 20,
                            ),
                            const Spacer(),
                            Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: isFav ? accent : OHPalette.textSecondary,
                              size: 18,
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
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('add_audio_widget_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                ref
                    .read(audioPlaybackProvider.notifier)
                    .syncNotificationAndWidget();
                final pinned = await ref
                    .read(platformBridgeProvider)
                    .requestPinAudioWidget();
                if (context.mounted) {
                  showOhSnackBar(
                    context,
                    pinned
                        ? l10n.widgetPinnedNotice
                        : l10n.widgetPinFallbackNotice,
                    icon: pinned
                        ? Icons.add_to_home_screen_rounded
                        : Icons.widgets_rounded,
                  );
                }
              },
              icon: const Icon(Icons.add_to_home_screen_rounded, size: 16),
              label: Text(
                l10n.addAudioWidgetAction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WidgetNavDot extends StatelessWidget {
  const _WidgetNavDot({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF161A26),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0x26FFFFFF),
              width: 0.75,
            ),
          ),
          child: Icon(
            icon,
            color: OHPalette.iceTitanium,
            size: 18,
          ),
        ),
      ),
    );
  }
}
