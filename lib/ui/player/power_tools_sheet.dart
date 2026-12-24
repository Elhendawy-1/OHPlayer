import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../../player/tools/bookmark_label_formatter.dart';
import '../../player/tools/clip_export_service.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../../player/tools/video_chapter.dart';
import '../components/visual_gesture_map_sheet.dart';
import 'player_controller.dart';
import 'player_overlays.dart';

class PowerToolsSheet extends StatelessWidget {
  const PowerToolsSheet({
    super.key,
    required this.activeTab,
    required this.state,
    required this.onSelectTab,
    required this.onCycleDecoderMode,
    required this.onToggleNightFilter,
    required this.onToggleMute,
    required this.onEnterBackgroundAudio,
    required this.onEnableKidsLock,
    required this.onSetPointA,
    required this.onSetPointB,
    required this.onClearAbRepeat,
    required this.onSetSleepMinutes,
    required this.onSetSleepEndOfVideo,
    required this.onClearSleepTimer,
    required this.onToggleSleepFadeOut,
    required this.onSetFlipMode,
    required this.onCaptureScreenshot,
    required this.onExportClip,
    required this.onOpenStats,
    required this.onAddBookmark,
    required this.onRenameBookmark,
    required this.onDeleteBookmark,
    required this.onSeekTo,
    required this.onDismiss,
    this.visibleBarButtons = const [],
    this.onTriggerAction,
    this.onResetZoom,
  });

  final int activeTab;
  final PlayerUiState state;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCycleDecoderMode;
  final VoidCallback onToggleNightFilter;
  final VoidCallback onToggleMute;
  final VoidCallback onEnterBackgroundAudio;
  final VoidCallback onEnableKidsLock;
  final VoidCallback onSetPointA;
  final VoidCallback onSetPointB;
  final VoidCallback onClearAbRepeat;
  final ValueChanged<int> onSetSleepMinutes;
  final VoidCallback onSetSleepEndOfVideo;
  final VoidCallback onClearSleepTimer;
  final ValueChanged<bool> onToggleSleepFadeOut;
  final ValueChanged<FlipMode> onSetFlipMode;
  final VoidCallback onCaptureScreenshot;
  final void Function(ClipExportFormat format, int durationSec) onExportClip;
  final VoidCallback onOpenStats;
  final void Function(int posMs, String? label) onAddBookmark;
  final void Function(int id, String label) onRenameBookmark;
  final ValueChanged<int> onDeleteBookmark;
  final ValueChanged<int> onSeekTo;
  final VoidCallback onDismiss;
  final List<PlayerActionButton> visibleBarButtons;
  final ValueChanged<PlayerActionButton>? onTriggerAction;
  final VoidCallback? onResetZoom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final safeTab = activeTab.clamp(0, 2);

    return Positioned.fill(
      child: GestureDetector(
        onTap: onDismiss,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.5),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: isLandscape ? 340 : 540),
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFA0A0B0F),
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
                        // Handle
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 2),
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: OHPalette.borderHairline,
                              borderRadius: BorderRadius.circular(50),
                            ),
                          ),
                        ),
                        // Header
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            20,
                            8,
                            12,
                            8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Icon(
                                  Icons.build_rounded,
                                  color: accent,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.toolsSheetTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OHPalette.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: onDismiss,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: OHPalette.textSecondary,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Recessed Segmented 3-Tab Bar
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF050608),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: OHPalette.borderHairline,
                              ),
                            ),
                            child: Row(
                              children: [
                                _TabPill(
                                  label: l10n.toolsTabTools,
                                  selected: safeTab == 0,
                                  accent: accent,
                                  onTap: () => onSelectTab(0),
                                ),
                                _TabPill(
                                  label: l10n.toolsTabBookmarks,
                                  selected: safeTab == 1,
                                  accent: accent,
                                  onTap: () => onSelectTab(1),
                                ),
                                _TabPill(
                                  label: l10n.toolsTabChapters,
                                  selected: safeTab == 2,
                                  accent: accent,
                                  onTap: () => onSelectTab(2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            child: switch (safeTab) {
                              0 => _buildToolsTab(context, l10n, accent),
                              1 => _buildBookmarksTab(context, l10n, accent),
                              _ => _buildChaptersTab(l10n, accent),
                            },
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

  Widget _buildToolsTab(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
  ) {
    final sleepLabel = SleepTimerController.formatRemaining(state.sleepTimerMode);
    final aStr = state.abRepeat.pointAMs != null
        ? Formatters.formatDurationMs(state.abRepeat.pointAMs!)
        : '--:--';
    final bStr = state.abRepeat.pointBMs != null
        ? Formatters.formatDurationMs(state.abRepeat.pointBMs!)
        : '--:--';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Quick Options Card — Symmetrical 2-Column Action Tile Grid
        _Card(
          child: Builder(
            builder: (context) {
              final specs = <_QuickOptionSpec>[
                for (final btn in PlayerActionButton.values)
                  if (btn != PlayerActionButton.tools &&
                      !visibleBarButtons.contains(btn) &&
                      !(state.isVaultPlayback &&
                          (btn == PlayerActionButton.pip ||
                              btn == PlayerActionButton.backgroundAudio)))
                    _QuickOptionSpec(
                      icon: playerActionIcon(btn, state),
                      label: playerActionLabel(btn, state, l10n),
                      description: _quickOptionDescription(btn, l10n),
                      selected: isPlayerActionHighlighted(btn, state),
                      onTap: () {
                        onDismiss();
                        if (onTriggerAction != null) {
                          onTriggerAction!(btn);
                        } else {
                          switch (btn) {
                            case PlayerActionButton.decoder:
                              onCycleDecoderMode();
                            case PlayerActionButton.nightFilter:
                              onToggleNightFilter();
                            case PlayerActionButton.mute:
                              onToggleMute();
                            case PlayerActionButton.backgroundAudio:
                              onEnterBackgroundAudio();
                            case PlayerActionButton.stats:
                              onOpenStats();
                            default:
                              break;
                          }
                        }
                      },
                    ),
                _QuickOptionSpec(
                  icon: Icons.child_care_rounded,
                  label: state.lockMode == LockMode.kidsLock
                      ? l10n.kidsLockActive
                      : l10n.actionKidsLock,
                  description: l10n.descBtnKidsLock,
                  selected: state.lockMode == LockMode.kidsLock,
                  onTap: () {
                    onDismiss();
                    onEnableKidsLock();
                  },
                ),
                if ((state.zoomScale - 1.0).abs() > 0.02 && onResetZoom != null)
                  _QuickOptionSpec(
                    icon: Icons.zoom_out_map_rounded,
                    label:
                        '${Formatters.ltrIsolate('${(state.zoomScale * 100).round()}%')} · ${l10n.zoomResetLabel}',
                    description: l10n.descBtnZoomReset,
                    selected: true,
                    onTap: () {
                      onDismiss();
                      onResetZoom!();
                    },
                  ),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ToolSectionHeader(
                    icon: Icons.bolt_rounded,
                    title: l10n.quickOptionsTitle,
                    description: l10n.toolsDescQuickOptions,
                    accent: accent,
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < specs.length; i += 2) ...[
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _QuickOptionTile(
                              spec: specs[i],
                              accent: accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: (i + 1 < specs.length)
                                ? _QuickOptionTile(
                                    spec: specs[i + 1],
                                    accent: accent,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                    if (i + 2 < specs.length) const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // 2. A-B Repeat Card
        _Card(
          borderColor: state.abRepeat.isActive
              ? accent.withValues(alpha: 0.65)
              : OHPalette.borderHairline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ToolSectionHeader(
                icon: Icons.repeat_rounded,
                title: l10n.abRepeatTitle,
                description: l10n.toolsDescAbRepeat,
                accent: accent,
                trailing: (state.abRepeat.pointAMs != null ||
                        state.abRepeat.pointBMs != null)
                    ? _ToolStatusBadge(
                        text: Formatters.ltrIsolate('A $aStr → B $bStr'),
                        accent: accent,
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.abSetA,
                      selected: state.abRepeat.pointAMs != null,
                      accent: accent,
                      onTap: onSetPointA,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.abSetB,
                      selected: state.abRepeat.pointBMs != null,
                      accent: accent,
                      onTap: onSetPointB,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.abClear,
                      selected: false,
                      accent: accent,
                      onTap: onClearAbRepeat,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 3. Sleep Timer Card — Clean 2-Tier Symmetrical Layout
        _Card(
          borderColor: state.sleepTimerMode is! SleepTimerOff
              ? accent.withValues(alpha: 0.65)
              : OHPalette.borderHairline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ToolSectionHeader(
                icon: Icons.bedtime_outlined,
                title: l10n.sleepTimerTitle,
                description: l10n.toolsDescSleepTimer,
                accent: accent,
                trailing: sleepLabel != null
                    ? _ToolStatusBadge(
                        text: Formatters.ltrIsolate(
                          state.sleepTimerMode is SleepTimerEndOfVideo
                              ? l10n.sleepEndShort
                              : sleepLabel,
                        ),
                        accent: accent,
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              // Tier 1: 4-Column Recessed Segmented Bar
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF07080C),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentedToolButton(
                        label: l10n.sleepOff,
                        selected: state.sleepTimerMode is SleepTimerOff,
                        accent: accent,
                        onTap: onClearSleepTimer,
                      ),
                    ),
                    const SizedBox(width: 4),
                    for (final min in const [15, 30, 60]) ...[
                      Expanded(
                        child: _SegmentedToolButton(
                          label: Formatters.ltrIsolate('${min}m'),
                          selected: state.sleepTimerMode is SleepTimerCountdown &&
                              (state.sleepTimerMode as SleepTimerCountdown)
                                      .totalMinutes ==
                                  min,
                          accent: accent,
                          onTap: () => onSetSleepMinutes(min),
                        ),
                      ),
                      if (min != 60) const SizedBox(width: 4),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Tier 2: Full-Width "End of Video" Toggle Tile
              GestureDetector(
                onTap: onSetSleepEndOfVideo,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: state.sleepTimerMode is SleepTimerEndOfVideo
                        ? accent.withValues(alpha: 0.14)
                        : const Color(0xFF101218),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: state.sleepTimerMode is SleepTimerEndOfVideo
                          ? accent
                          : OHPalette.borderHairline,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.flag_rounded,
                        size: 16,
                        color: state.sleepTimerMode is SleepTimerEndOfVideo
                            ? accent
                            : OHPalette.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.sleepEndOfVideo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: state.sleepTimerMode is SleepTimerEndOfVideo
                                ? Colors.white
                                : OHPalette.textPrimary,
                            fontSize: 12.5,
                            fontWeight:
                                state.sleepTimerMode is SleepTimerEndOfVideo
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                          ),
                        ),
                      ),
                      Icon(
                        state.sleepTimerMode is SleepTimerEndOfVideo
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: state.sleepTimerMode is SleepTimerEndOfVideo
                            ? accent
                            : OHPalette.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 16, color: OHPalette.borderHairline),
              // Tier 3: Audio Fade-Out Row
              Row(
                children: [
                  Icon(
                    Icons.volume_down_rounded,
                    size: 17,
                    color: OHPalette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.sleepFadeOutTitle,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Transform.scale(
                    scale: 0.85,
                    child: Switch(
                      value: state.sleepTimerFadeOut,
                      activeTrackColor: accent,
                      activeThumbColor: Colors.black,
                      onChanged: onToggleSleepFadeOut,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 4. Offline Clip / GIF Export Card (hidden in Private Vault)
        if (!state.isVaultPlayback) ...[
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ToolSectionHeader(
                  icon: Icons.movie_creation_outlined,
                  title: l10n.clipExportTitle,
                  description: l10n.toolsDescClipExport,
                  accent: accent,
                  trailing: _ToolStatusBadge(
                    text: Formatters.ltrIsolate(
                      state.abRepeat.isActive
                          ? 'A–B'
                          : l10n.clipDurationSecLabel(5),
                    ),
                    accent: accent,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFF101218),
                          side: BorderSide(color: accent.withValues(alpha: 0.45)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: state.isExportingClip
                            ? null
                            : () => onExportClip(ClipExportFormat.mp4, 5),
                        icon: Icon(
                          Icons.videocam_rounded,
                          size: 16,
                          color: accent,
                        ),
                        label: Text(
                          l10n.clipExportMp4Btn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFF101218),
                          side: BorderSide(color: accent.withValues(alpha: 0.45)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: state.isExportingClip
                            ? null
                            : () => onExportClip(ClipExportFormat.gif, 5),
                        icon: Icon(
                          Icons.gif_box_rounded,
                          size: 16,
                          color: accent,
                        ),
                        label: Text(
                          l10n.clipExportGifBtn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (state.lastClipExportStatus != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    switch (state.lastClipExportStatus!) {
                      ClipExportStatus.exporting => l10n.clipExporting,
                      ClipExportStatus.saved => l10n.clipExportSaved,
                      ClipExportStatus.permissionDenied =>
                        l10n.clipExportDenied,
                      ClipExportStatus.unsupported =>
                        l10n.clipExportUnsupported,
                      ClipExportStatus.failed => l10n.clipExportFailed,
                    },
                    style: TextStyle(color: accent, fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // 5. Mirror / Flip Card
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ToolSectionHeader(
                icon: Icons.flip_rounded,
                title: l10n.flipTitle,
                description: l10n.toolsDescFlip,
                accent: accent,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.flipNone,
                      selected: state.flipMode == FlipMode.none,
                      accent: accent,
                      onTap: () => onSetFlipMode(FlipMode.none),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.flipH,
                      selected: state.flipMode == FlipMode.horizontal,
                      accent: accent,
                      onTap: () => onSetFlipMode(FlipMode.horizontal),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.flipV,
                      selected: state.flipMode == FlipMode.vertical,
                      accent: accent,
                      onTap: () => onSetFlipMode(FlipMode.vertical),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SegmentedToolButton(
                      label: l10n.flipBoth,
                      selected: state.flipMode == FlipMode.both,
                      accent: accent,
                      onTap: () => onSetFlipMode(FlipMode.both),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 6. Capture Original Frame & Playback Stats Side-by-Side Action Cards
        if (!state.isVaultPlayback) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ToolActionCard(
                    icon: Icons.camera_alt_rounded,
                    title: l10n.screenshotCaptureBtn,
                    description: l10n.toolsDescScreenshot,
                    accent: accent,
                    highlighted: true,
                    onTap: onCaptureScreenshot,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ToolActionCard(
                    icon: Icons.query_stats_rounded,
                    title: l10n.actionStats,
                    description: l10n.toolsDescStats,
                    accent: accent,
                    highlighted: false,
                    onTap: onOpenStats,
                  ),
                ),
              ],
            ),
          ),
        ] else
          _ToolActionCard(
            icon: Icons.query_stats_rounded,
            title: l10n.actionStats,
            description: l10n.toolsDescStats,
            accent: accent,
            highlighted: false,
            onTap: onOpenStats,
          ),
        const SizedBox(height: 10),
        _ToolActionCard(
          icon: Icons.touch_app_rounded,
          title: l10n.gestureMapTitle,
          description: l10n.gestureMapSubtitle,
          accent: accent,
          highlighted: false,
          onTap: () => VisualGestureMapSheet.show(context),
        ),
        if (state.lastScreenshotFeedback != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Text(
              switch (state.lastScreenshotFeedback!) {
                ScreenshotFeedback.saved => l10n.screenshotSaved,
                ScreenshotFeedback.captured => l10n.screenshotCaptured,
                ScreenshotFeedback.unavailable => l10n.screenshotUnavailable,
                ScreenshotFeedback.permissionDenied =>
                  l10n.screenshotPermissionDenied,
                ScreenshotFeedback.failed => l10n.screenshotFailed,
              },
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBookmarksTab(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: accent.withValues(alpha: 0.65)),
            backgroundColor: accent.withValues(alpha: 0.18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
          ),
          onPressed: () => _showBookmarkDialog(
            context: context,
            title: l10n.bookmarkAddBtn,
            positionMs: state.positionMs,
            initialName: '',
            l10n: l10n,
            accent: accent,
            onSave: (name) => onAddBookmark(state.positionMs, name),
          ),
          icon: Icon(Icons.bookmark_add_rounded, color: accent, size: 18),
          label: Text(
            l10n.bookmarkAddBtn,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (state.bookmarks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              l10n.bookmarkEmpty,
              textAlign: TextAlign.center,
              style: const TextStyle(color: OHPalette.textMuted, fontSize: 13),
            ),
          )
        else
          for (final bm in state.bookmarks) ...[
            GestureDetector(
              onTap: () => onSeekTo(bm.positionMs),
              child: _Card(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border:
                            Border.all(color: accent.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        Formatters.ltrIsolate(
                          Formatters.formatDurationMs(bm.positionMs),
                        ),
                        style: TextStyle(
                          color: accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        BookmarkLabelFormatter.resolveSavedLabel(
                          BookmarkLabelFormatter.editableInitialName(bm.label),
                          l10n.bookmarkDefaultScene,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showBookmarkDialog(
                        context: context,
                        title: l10n.bookmarkRenameTitle,
                        positionMs: bm.positionMs,
                        initialName: BookmarkLabelFormatter.editableInitialName(
                          bm.label,
                        ),
                        l10n: l10n,
                        accent: accent,
                        onSave: (name) {
                          if (name.trim().isNotEmpty) {
                            onRenameBookmark(bm.id, name.trim());
                          }
                        },
                      ),
                      icon: const Icon(
                        Icons.edit_rounded,
                        size: 16,
                        color: OHPalette.textSecondary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onDeleteBookmark(bm.id),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: OHPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _buildChaptersTab(AppLocalizations l10n, Color accent) {
    if (state.chapters.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          l10n.chaptersEmpty,
          textAlign: TextAlign.center,
          style: const TextStyle(color: OHPalette.textMuted, fontSize: 13),
        ),
      );
    }
    final activeIdx =
        ChapterExtractor.findCurrentChapterIndex(state.chapters, state.positionMs);
    return Column(
      children: [
        for (final ch in state.chapters) ...[
          GestureDetector(
            onTap: () => onSeekTo(ch.startMs),
            child: _Card(
              color: ch.index == activeIdx
                  ? accent.withValues(alpha: 0.18)
                  : OHPalette.surfaceCard,
              borderColor: ch.index == activeIdx
                  ? accent
                  : OHPalette.borderHairline,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Text(
                    Formatters.ltrIsolate('${ch.index + 1}'),
                    style: TextStyle(
                      color: ch.index == activeIdx
                          ? accent
                          : OHPalette.textMuted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      () {
                        final m = RegExp(r'^Chapter\s+(\d+)$')
                            .firstMatch(ch.title.trim());
                        return m != null
                            ? l10n.chapterNumber(int.parse(m.group(1)!))
                            : ch.title;
                      }(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13,
                        fontWeight: ch.index == activeIdx
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  Text(
                    Formatters.ltrIsolate(
                      Formatters.formatDurationMs(ch.startMs),
                    ),
                    style: TextStyle(
                      color: ch.index == activeIdx
                          ? accent
                          : OHPalette.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  void _showBookmarkDialog({
    required BuildContext context,
    required String title,
    required int positionMs,
    required String initialName,
    required AppLocalizations l10n,
    required Color accent,
    required ValueChanged<String> onSave,
  }) {
    final textCtrl = TextEditingController(text: initialName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          title,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Formatters.ltrIsolate(Formatters.formatDurationMs(positionMs)),
              style: TextStyle(
                color: accent,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              autofocus: true,
              style: const TextStyle(color: OHPalette.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.bookmarkNameHint,
                hintStyle: const TextStyle(color: OHPalette.textMuted),
              ),
            ),
          ],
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
              final value = textCtrl.text.trim();
              Navigator.pop(ctx);
              onSave(value);
            },
            child: Text(
              l10n.bookmarkSaveBtn,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(textCtrl.dispose);
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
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
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.55)
                  : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? accent : OHPalette.textSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolSectionHeader extends StatelessWidget {
  const _ToolSectionHeader({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, color: accent, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    Flexible(child: trailing!),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: OHPalette.textSecondary,
                  fontSize: 11.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolStatusBadge extends StatelessWidget {
  const _ToolStatusBadge({
    required this.text,
    required this.accent,
  });

  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: accent,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SegmentedToolButton extends StatelessWidget {
  const _SegmentedToolButton({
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
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? accent : const Color(0xFF101218),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : OHPalette.borderHairline,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.black : OHPalette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ToolActionCard extends StatelessWidget {
  const _ToolActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
    required this.highlighted,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF101218),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: highlighted
              ? accent.withValues(alpha: 0.45)
              : OHPalette.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: highlighted ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: highlighted ? 0.35 : 0.22),
                  ),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OHPalette.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OHPalette.textSecondary,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.color = OHPalette.surfaceCard,
    this.borderColor = OHPalette.borderHairline,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final Color color;
  final Color borderColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}

String _quickOptionDescription(
  PlayerActionButton btn,
  AppLocalizations l10n,
) =>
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

class _QuickOptionSpec {
  const _QuickOptionSpec({
    required this.icon,
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;
}

class _QuickOptionTile extends StatelessWidget {
  const _QuickOptionTile({
    required this.spec,
    required this.accent,
  });

  final _QuickOptionSpec spec;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: spec.onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: spec.selected
              ? accent.withValues(alpha: 0.14)
              : const Color(0xFF101218),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: spec.selected ? accent : OHPalette.borderHairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: spec.selected
                        ? accent.withValues(alpha: 0.22)
                        : OHPalette.surfaceCard,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: spec.selected
                          ? accent.withValues(alpha: 0.4)
                          : OHPalette.borderHairline,
                    ),
                  ),
                  child: Icon(
                    spec.icon,
                    size: 15,
                    color: spec.selected ? accent : OHPalette.textPrimary,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: spec.selected ? Colors.white : OHPalette.textPrimary,
                    ),
                  ),
                ),
                if (spec.selected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              spec.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OHPalette.textSecondary,
                fontSize: 10.5,
                height: 1.28,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
