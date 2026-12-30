import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../components/oh_dialogs.dart';
import '../player/player_controller.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_playback_notifier.dart';
import 'full_audio_player_sheet.dart';

/// Single source of truth for Global Audio Mini-Bar geometry, bottom nav
/// stacking offsets, Background Tasks pill clearance, and reactive scroll
/// bottom padding across tabs.
abstract final class GlobalAudioMiniBarLayout {
  const GlobalAudioMiniBarLayout._();

  /// Sleek compact height for the persistent global mini-player banner.
  static const double barHeight = 64.0;

  /// Extra bottom padding added to scrollable tab lists while the global
  /// audio mini-bar is active so bottom items clear the bar cleanly.
  static const double extraScrollClearance = 80.0;

  /// Bottom offset (inside `SafeArea(top: false)`) placing the mini-bar
  /// directly above the active bottom navigation bar style.
  static double miniBarBottomOffset(
    NavBarStyle navBarStyle, {
    bool standalone = false,
  }) {
    if (standalone) return 16.0;
    return navBarStyle == NavBarStyle.dockedBar ? 76.0 : 86.0;
  }

  /// Horizontal margin around the mini-bar card.
  static double miniBarHorizontalInset(
    NavBarStyle navBarStyle, {
    bool standalone = false,
  }) {
    if (standalone) return 16.0;
    return navBarStyle == NavBarStyle.dockedBar ? 12.0 : 16.0;
  }

  /// Corner radius tailored to the active navigation bar style.
  static double miniBarRadius(
    NavBarStyle navBarStyle, {
    bool standalone = false,
  }) {
    if (standalone) return OHRadii.lg;
    return navBarStyle == NavBarStyle.dockedBar ? 16.0 : OHRadii.lg;
  }

  /// Collision-free bottom offset (inside `SafeArea(top: false)`) for the
  /// floating Background Tasks pill in `OHMainShell`.
  static double backgroundTasksBottomOffset({
    required NavBarStyle navBarStyle,
    required bool isAudioMiniBarVisible,
    required bool isSelectionActive,
    required bool isSubScreen,
  }) {
    if (isAudioMiniBarVisible) {
      return miniBarBottomOffset(navBarStyle) + barHeight + 10.0;
    }
    if (isSelectionActive) {
      return 84.0;
    }
    if (isSubScreen) {
      return 20.0;
    }
    return navBarStyle == NavBarStyle.dockedBar ? 74.0 : 84.0;
  }

  /// Reactive bottom scroll clearance for tab list views (`Home`, `Folders`,
  /// `Audio`, `Settings`) including device bottom inset.
  static double scrollBottomClearance(
    BuildContext context, {
    required bool hasActiveAudio,
    double baseClearance = 108.0,
  }) {
    return baseClearance +
        (hasActiveAudio ? extraScrollClearance : 0.0) +
        MediaQuery.paddingOf(context).bottom;
  }
}

/// Scope marker provided by `OHMainShell` so `AudioSectionScreen` knows the
/// global mini-bar is already hosted at the shell level and never duplicates
/// it, while standalone `AudioSectionScreen` instances can still host the same
/// `GlobalAudioMiniBar` widget when mounted outside `OHMainShell`.
class GlobalAudioMiniBarHost extends InheritedWidget {
  const GlobalAudioMiniBarHost({
    super.key,
    required super.child,
  });

  static bool isHosted(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<GlobalAudioMiniBarHost>() !=
        null;
  }

  @override
  bool updateShouldNotify(covariant GlobalAudioMiniBarHost oldWidget) => false;
}

/// Reusable, theme-aware Audio Sleep Timer bottom sheet accessible from
/// `FullAudioPlayerSheet` regardless of which tab opened it.
Future<void> showAudioSleepTimerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _AudioSleepTimerSheet(),
  );
}

class _AudioSleepTimerSheet extends ConsumerStatefulWidget {
  const _AudioSleepTimerSheet();

  @override
  ConsumerState<_AudioSleepTimerSheet> createState() =>
      _AudioSleepTimerSheetState();
}

class _AudioSleepTimerSheetState extends ConsumerState<_AudioSleepTimerSheet> {
  int _customHours = 0;
  int _customMinutes = 20;
  int _trackCount = 3;

  String? _formatRemainingStatus({
    required AudioSleepTimerMode sleepTimerMode,
    required int sleepRemainingTracks,
    required int sleepRemainingSec,
    required int sleepTotalSec,
    required AppLocalizations l10n,
  }) {
    return switch (sleepTimerMode) {
      AudioSleepTimerMode.off => null,
      AudioSleepTimerMode.endOfTrack => l10n.audioSleepEndOfTrack,
      AudioSleepTimerMode.afterTracks =>
        l10n.audioSleepRemainingTracks(sleepRemainingTracks),
      AudioSleepTimerMode.minutes15 ||
      AudioSleepTimerMode.minutes30 ||
      AudioSleepTimerMode.minutes45 ||
      AudioSleepTimerMode.minutes60 ||
      AudioSleepTimerMode.customDuration =>
        SleepTimerController.formatRemaining(
          SleepTimerCountdown(
            remainingMs: sleepRemainingSec * 1000,
            totalMinutes: (sleepTotalSec / 60).ceil(),
          ),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final sleepState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          sleepTimerMode: s.sleepTimerMode,
          sleepStopAction: s.sleepStopAction,
          sleepRemainingSec: s.sleepRemainingSec,
          sleepTotalSec: s.sleepTotalSec,
          sleepRemainingTracks: s.sleepRemainingTracks,
        ),
      ),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final prefs =
        ref.watch(userPreferencesProvider).asData?.value ??
        const UserPreferences();
    final prefsNotifier = ref.read(userPreferencesProvider.notifier);

    final sleepMode = sleepState.sleepTimerMode;
    final stopAction = sleepState.sleepStopAction;
    final remainingText = _formatRemainingStatus(
      sleepTimerMode: sleepState.sleepTimerMode,
      sleepRemainingTracks: sleepState.sleepRemainingTracks,
      sleepRemainingSec: sleepState.sleepRemainingSec,
      sleepTotalSec: sleepState.sleepTotalSec,
      l10n: l10n,
    );

    final options = <(AudioSleepTimerMode, String)>[
      (AudioSleepTimerMode.off, l10n.audioSleepOff),
      (AudioSleepTimerMode.minutes15, l10n.watchStatsUnitMins(15)),
      (AudioSleepTimerMode.minutes30, l10n.watchStatsUnitMins(30)),
      (AudioSleepTimerMode.minutes45, l10n.watchStatsUnitMins(45)),
      (AudioSleepTimerMode.minutes60, l10n.watchStatsUnitMins(60)),
      (AudioSleepTimerMode.endOfTrack, l10n.audioSleepEndOfTrack),
    ];

    return OhBottomSheetContainer(
      title: l10n.audioSleepTimerTitle,
      subtitle: remainingText != null
          ? Formatters.ltrIsolate(l10n.audioSleepRemainingLabel(remainingText))
          : null,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (remainingText != null) ...[
              Container(
                key: const ValueKey('audio_sleep_status_banner'),
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bedtime_rounded, color: accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.audioSleepRemainingLabel(
                          Formatters.ltrIsolate(remainingText),
                        ),
                        style: TextStyle(
                          color: accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Presets
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (mode, label) in options)
                  ChoiceChip(
                    key: ValueKey('audio_sleep_preset_${mode.name}'),
                    showCheckmark: false,
                    label: Text(label),
                    selected: sleepMode == mode,
                    selectedColor: accent,
                    backgroundColor: oh.surfaceElevated,
                    labelStyle: TextStyle(
                      color: sleepMode == mode ? onAccent : oh.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: sleepMode == mode ? accent : oh.borderHairline,
                    ),
                    onSelected: (_) {
                      notifier.setSleepTimer(mode, action: stopAction);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),

            const SizedBox(height: 14),

            // Custom Duration (HH:MM)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.audioSleepCustomDuration,
                    style: TextStyle(
                      color: oh.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SleepStepperTile(
                          label: l10n.audioSleepHoursLabel,
                          valueText: Formatters.ltrIsolate(
                            _customHours.toString().padLeft(2, '0'),
                          ),
                          decKey: const ValueKey('sleep_custom_hours_dec'),
                          incKey: const ValueKey('sleep_custom_hours_inc'),
                          onDec: _customHours > 0
                              ? () => setState(() => _customHours--)
                              : null,
                          onInc: _customHours < 23
                              ? () => setState(() => _customHours++)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SleepStepperTile(
                          label: l10n.audioSleepMinutesLabel,
                          valueText: Formatters.ltrIsolate(
                            _customMinutes.toString().padLeft(2, '0'),
                          ),
                          decKey: const ValueKey('sleep_custom_mins_dec'),
                          incKey: const ValueKey('sleep_custom_mins_inc'),
                          onDec: _customMinutes > 0
                              ? () => setState(() => _customMinutes--)
                              : null,
                          onInc: _customMinutes < 59
                              ? () => setState(() => _customMinutes++)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: const ValueKey('sleep_custom_apply_btn'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: (_customHours == 0 && _customMinutes == 0)
                        ? null
                        : () {
                            notifier.setCustomSleepTimer(
                              hours: _customHours,
                              minutes: _customMinutes,
                              action: stopAction,
                            );
                            Navigator.of(context).pop();
                          },
                    child: Text(
                      l10n.applyBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Stop After N Tracks
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.audioSleepAfterTracks,
                    style: TextStyle(
                      color: oh.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SleepStepperTile(
                          label: l10n.audioSleepTracksLabel,
                          valueText: Formatters.ltrIsolate('$_trackCount'),
                          decKey: const ValueKey('sleep_tracks_dec'),
                          incKey: const ValueKey('sleep_tracks_inc'),
                          onDec: _trackCount > 1
                              ? () => setState(() => _trackCount--)
                              : null,
                          onInc: _trackCount < 99
                              ? () => setState(() => _trackCount++)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        key: const ValueKey('sleep_tracks_apply_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: onAccent,
                          minimumSize: const Size(88, 42),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          notifier.setSleepAfterTracks(
                            _trackCount,
                            action: stopAction,
                          );
                          Navigator.of(context).pop();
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

            const SizedBox(height: 12),

            // When Timer Ends + Fade Out
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: oh.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: oh.borderHairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.audioSleepWhenTimerEnds,
                    style: TextStyle(
                      color: oh.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        key: const ValueKey('sleep_action_pause'),
                        showCheckmark: false,
                        label: Text(l10n.audioSleepActionPause),
                        selected:
                            stopAction == SleepTimerStopAction.pausePlayback,
                        selectedColor: accent,
                        backgroundColor: oh.surfaceCard,
                        labelStyle: TextStyle(
                          color:
                              stopAction == SleepTimerStopAction.pausePlayback
                                  ? onAccent
                                  : oh.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color:
                              stopAction == SleepTimerStopAction.pausePlayback
                                  ? accent
                                  : oh.borderHairline,
                        ),
                        onSelected: (_) => notifier.setSleepStopAction(
                          SleepTimerStopAction.pausePlayback,
                        ),
                      ),
                      ChoiceChip(
                        key: const ValueKey('sleep_action_stop_service'),
                        showCheckmark: false,
                        label: Text(l10n.audioSleepActionStopService),
                        selected: stopAction ==
                            SleepTimerStopAction.stopServiceAndClose,
                        selectedColor: accent,
                        backgroundColor: oh.surfaceCard,
                        labelStyle: TextStyle(
                          color: stopAction ==
                                  SleepTimerStopAction.stopServiceAndClose
                              ? onAccent
                              : oh.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: stopAction ==
                                  SleepTimerStopAction.stopServiceAndClose
                              ? accent
                              : oh.borderHairline,
                        ),
                        onSelected: (_) => notifier.setSleepStopAction(
                          SleepTimerStopAction.stopServiceAndClose,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const ValueKey('sleep_fade_out_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.sleepFadeOutTitle,
                        style: TextStyle(
                          color: oh.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: prefs.sleepTimerFadeOut,
                      activeTrackColor: accent,
                      activeThumbColor: onAccent,
                      onChanged: prefsNotifier.setSleepTimerFadeOut,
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

class _SleepStepperTile extends StatelessWidget {
  const _SleepStepperTile({
    required this.label,
    required this.valueText,
    required this.decKey,
    required this.incKey,
    required this.onDec,
    required this.onInc,
  });

  final String label;
  final String valueText;
  final Key decKey;
  final Key incKey;
  final VoidCallback? onDec;
  final VoidCallback? onInc;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: oh.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: oh.borderHairline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: oh.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  key: decKey,
                  tooltip: '$label -',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onDec,
                  icon: Icon(
                    Icons.remove_circle_outline_rounded,
                    size: 20,
                    color: onDec != null ? oh.textPrimary : oh.textMuted,
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      valueText,
                      style: TextStyle(
                        color: accent,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: incKey,
                  tooltip: '$label +',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onInc,
                  icon: Icon(
                    Icons.add_circle_outline_rounded,
                    size: 20,
                    color: onInc != null ? oh.textPrimary : oh.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Persistent Global Audio Mini-Player Banner hosted by `OHMainShell` above
/// the bottom navigation bar across all 4 main tabs (`Home`, `Folders`,
/// `Audio`, `Settings`).
///
/// - Appears whenever `audioState.activeTrack != null` and `visible` is true.
/// - Remains visible while paused so the user can resume or dismiss from any tab.
/// - Disappears on Close (`X`), horizontal swipe dismiss (`stopAndClear()`),
///   video playback (`audioStopSignalProvider`), active Selection Mode, or
///   sub-screens (`visible: false`).
/// - Tapping the banner from any tab opens `FullAudioPlayerSheet` with working
///   Sleep Timer, Queue, Artwork, Bookmarks, Skip Silence, and transport controls.
class GlobalAudioMiniBar extends ConsumerStatefulWidget {
  const GlobalAudioMiniBar({
    super.key,
    this.visible = true,
    this.navBarStyle = NavBarStyle.floatingPill,
    this.standalone = false,
    this.engineFactory,
  });

  /// External visibility gate from `OHMainShell` (false during selection mode
  /// or on sub-screens where the bottom navigation bar is hidden).
  final bool visible;

  /// Active navigation bar style, used to match corner radius and elevation.
  final NavBarStyle navBarStyle;

  /// True when hosted inside a standalone `AudioSectionScreen` outside
  /// `OHMainShell`.
  final bool standalone;

  /// Optional test/engine override forwarded to `FullAudioPlayerSheet` and
  /// skip controls.
  final PlayerEngineFactory? engineFactory;

  @override
  ConsumerState<GlobalAudioMiniBar> createState() => _GlobalAudioMiniBarState();
}

class _GlobalAudioMiniBarState extends ConsumerState<GlobalAudioMiniBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _visibilityCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  AudioItem? _displayTrack;
  bool _wasShown = false;
  bool _dismissedBySwipe = false;

  String? _artworkKey;
  Uint8List? _artworkBytes;
  bool _artworkLoaded = false;

  @override
  void initState() {
    super.initState();
    _visibilityCtrl = AnimationController(
      vsync: this,
      duration: OHMotion.normal,
      reverseDuration: const Duration(milliseconds: 180),
    );
    _fadeAnim = CurvedAnimation(
      parent: _visibilityCtrl,
      curve: OHMotion.standard,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _visibilityCtrl,
        curve: OHMotion.standard,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _visibilityCtrl.addStatusListener(_handleAnimationStatus);

    final initialTrack = ref.read(audioPlaybackProvider).activeTrack;
    if (widget.visible && initialTrack != null) {
      _displayTrack = initialTrack;
      _wasShown = true;
      _visibilityCtrl.value = 1.0;
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        !_wasShown &&
        _displayTrack != null &&
        mounted) {
      setState(() {
        _displayTrack = null;
      });
    }
  }

  @override
  void dispose() {
    _visibilityCtrl.removeStatusListener(_handleAnimationStatus);
    _visibilityCtrl.dispose();
    super.dispose();
  }

  void _ensureArtwork(AudioItem track) {
    final key = '${track.contentUri}::${track.albumId}';
    if (_artworkKey == key) return;
    _artworkKey = key;
    final cache = ref.read(audioArtworkCacheProvider);
    // Reuse already-cached 128px list thumbnail (0ms hit on track tap) or
    // 512px hero artwork before requesting a compact 128px thumbnail.
    if (cache.contains(track.contentUri, albumId: track.albumId, maxDim: 128)) {
      _artworkBytes =
          cache.getCached(track.contentUri, albumId: track.albumId, maxDim: 128);
      _artworkLoaded = true;
      return;
    }
    if (cache.contains(track.contentUri, albumId: track.albumId)) {
      _artworkBytes = cache.getCached(track.contentUri, albumId: track.albumId);
      _artworkLoaded = true;
      return;
    }
    _artworkBytes = null;
    _artworkLoaded = false;
    cache
        .getArtwork(track.contentUri, albumId: track.albumId, maxDim: 128)
        .then((bytes) {
      if (!mounted || _artworkKey != key) return;
      setState(() {
        _artworkBytes = bytes;
        _artworkLoaded = true;
      });
    });
  }

  String _localizedArtist(AudioItem track, AppLocalizations l10n) {
    final raw = track.artist.trim();
    if (raw.isEmpty ||
        raw.toLowerCase() == 'unknown artist' ||
        raw == '<unknown>') {
      final albumRaw = track.album.trim();
      if (albumRaw.toLowerCase() == 'video audio') {
        return l10n.audioVideoSourceLabel;
      }
      return l10n.unknownArtistLabel;
    }
    return raw;
  }

  void _syncVisibility({
    required bool shouldShow,
    required AudioItem? activeTrack,
    required bool reduceMotion,
  }) {
    if (shouldShow && activeTrack != null) {
      _displayTrack = activeTrack;
      _dismissedBySwipe = false;
      if (!_wasShown) {
        _wasShown = true;
        if (reduceMotion) {
          _visibilityCtrl.value = 1.0;
        } else {
          _visibilityCtrl.forward();
        }
      } else if (_visibilityCtrl.status == AnimationStatus.reverse ||
          _visibilityCtrl.status == AnimationStatus.dismissed) {
        if (reduceMotion) {
          _visibilityCtrl.value = 1.0;
        } else {
          _visibilityCtrl.forward();
        }
      }
      return;
    }

    if (_wasShown) {
      _wasShown = false;
      if (_dismissedBySwipe || reduceMotion) {
        _dismissedBySwipe = false;
        _displayTrack = null;
        _visibilityCtrl.value = 0.0;
      } else {
        _visibilityCtrl.reverse();
      }
    } else if (_dismissedBySwipe) {
      _dismissedBySwipe = false;
      _displayTrack = null;
      _visibilityCtrl.value = 0.0;
    }
  }

  void _handleSwipeDismiss(AudioPlaybackNotifier audioNotifier) {
    _dismissedBySwipe = true;
    _wasShown = false;
    _displayTrack = null;
    _visibilityCtrl.value = 0.0;
    audioNotifier.stopAndClear();
  }

  @override
  Widget build(BuildContext context) {
    final audioState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          activeTrack: s.activeTrack,
          isPlaying: s.isPlaying,
          durationMs: s.durationMs,
          hasNext: s.hasNext,
          hasSleepTimer: s.hasSleepTimer,
          skipSilenceEnabled: s.skipSilenceEnabled,
          isSkippingSilenceActive: s.isSkippingSilenceActive,
        ),
      ),
    );
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);

    final activeTrack = audioState.activeTrack;
    final shouldShow = widget.visible && activeTrack != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    _syncVisibility(
      shouldShow: shouldShow,
      activeTrack: activeTrack,
      reduceMotion: reduceMotion,
    );

    final track = activeTrack ?? _displayTrack;
    if (track == null || (!shouldShow && _visibilityCtrl.isDismissed)) {
      return const SizedBox.shrink();
    }

    _ensureArtwork(track);

    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isAmoled = !isLight && oh.background == OHPalette.trueBlack;
    final radius = GlobalAudioMiniBarLayout.miniBarRadius(
      widget.navBarStyle,
      standalone: widget.standalone,
    );
    final effectiveDurationMs =
        audioState.durationMs > 0 ? audioState.durationMs : track.durationMs;
    final audioMeta = ref.watch(
      extendedMetadataProvider.select((s) => s.audioFor(track.contentUri)),
    );
    final artistLabel = _localizedArtist(track, l10n);

    final surfaceColor = isLight
        ? oh.surfaceCard
        : (isAmoled ? oh.surfaceCard : oh.glassFill);
    final borderColor = audioState.isSkippingSilenceActive
        ? accent.withValues(alpha: 0.72)
        : (audioState.skipSilenceEnabled
            ? accent.withValues(alpha: 0.42)
            : oh.glassStroke);
    final shadowColor = Colors.black.withValues(
      alpha: isLight ? 0.12 : (isAmoled ? 0.55 : 0.40),
    );

    final cardContent = _buildBarCard(
      context: context,
      l10n: l10n,
      oh: oh,
      accent: accent,
      onAccent: onAccent,
      isLight: isLight,
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      shadowColor: shadowColor,
      radius: radius,
      track: track,
      artistLabel: artistLabel,
      audioMeta: audioMeta,
      audioNotifier: audioNotifier,
      effectiveDurationMs: effectiveDurationMs,
      isPlaying: audioState.isPlaying,
      hasNext: audioState.hasNext,
      hasSleepTimer: audioState.hasSleepTimer,
      isSkippingSilenceActive: audioState.isSkippingSilenceActive,
      interactive: shouldShow,
    );

    final wrappedCard = shouldShow
        ? Dismissible(
            key: ValueKey('mini_audio_${track.contentUri}'),
            direction: DismissDirection.horizontal,
            onDismissed: (_) => _handleSwipeDismiss(audioNotifier),
            background: _DismissSwipeBackdrop(
              radius: radius,
              color: oh.danger.withValues(alpha: isLight ? 0.12 : 0.18),
              iconColor: oh.danger,
              alignment: AlignmentDirectional.centerStart,
            ),
            secondaryBackground: _DismissSwipeBackdrop(
              radius: radius,
              color: oh.danger.withValues(alpha: isLight ? 0.12 : 0.18),
              iconColor: oh.danger,
              alignment: AlignmentDirectional.centerEnd,
            ),
            child: cardContent,
          )
        : ExcludeSemantics(child: cardContent);

    return IgnorePointer(
      ignoring: !shouldShow,
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: wrappedCard,
        ),
      ),
    );
  }

  Widget _buildBarCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
    required Color onAccent,
    required bool isLight,
    required Color surfaceColor,
    required Color borderColor,
    required Color shadowColor,
    required double radius,
    required AudioItem track,
    required String artistLabel,
    required AudioExtraMeta audioMeta,
    required AudioPlaybackNotifier audioNotifier,
    required int effectiveDurationMs,
    required bool isPlaying,
    required bool hasNext,
    required bool hasSleepTimer,
    required bool isSkippingSilenceActive,
    required bool interactive,
  }) {
    return RepaintBoundary(
      child: Container(
        key: interactive ? const ValueKey('global_audio_mini_bar') : null,
        height: GlobalAudioMiniBarLayout.barHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: isLight ? 18 : 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: interactive
              ? () => FullAudioPlayerSheet.show(
                    context,
                    engineFactory: widget.engineFactory,
                    onOpenSleepTimer: () => showAudioSleepTimerSheet(context),
                  )
              : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                // Top-edge thin live progress bar isolated in a RepaintBoundary
                // and quantized to 400 steps so rapid 10-30Hz native libmpv
                // position events never force sub-pixel repaints while scrolling.
                RepaintBoundary(
                  child: _QuantizedMiniProgressBar(
                    positionNotifier: audioNotifier.positionNotifier,
                    durationMs: effectiveDurationMs,
                    backgroundColor: oh.borderHairline.withValues(
                      alpha: isLight ? 0.9 : 0.45,
                    ),
                    color: accent,
                  ),
                ),
                  Expanded(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.35,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                      children: [
                        // Artwork + animated playing equalizer badge
                        SizedBox(
                          width: 42,
                          height: 42,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              AudioArtworkWidget(
                                contentUri: track.contentUri,
                                embeddedBytes:
                                    _artworkLoaded ? _artworkBytes : null,
                                audioMeta: audioMeta,
                                size: 42,
                                borderRadius: 10,
                                accentColor: accent,
                              ),
                              if (isPlaying)
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: Container(
                                        key: interactive
                                            ? const ValueKey(
                                                'global_audio_mini_playing_indicator',
                                              )
                                            : null,
                                        height: 15,
                                        width: double.infinity,
                                        color:
                                            Colors.black.withValues(alpha: 0.58),
                                        alignment: Alignment.center,
                                        child: RepaintBoundary(
                                          child: _LiveEqualizerBars(
                                            positionNotifier:
                                                audioNotifier.positionNotifier,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Track Title + Subtitle / Artist (+ subtle ambient status)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: oh.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      artistLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: oh.textSecondary,
                                        fontSize: 11.5,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                  if (isSkippingSilenceActive) ...[
                                    const SizedBox(width: 5),
                                    Icon(
                                      Icons.graphic_eq_rounded,
                                      size: 12,
                                      color: accent,
                                    ),
                                  ],
                                  if (hasSleepTimer) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.bedtime_rounded,
                                      size: 11,
                                      color: accent,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Primary Play/Pause circular control (WCAG contrast safe)
                        Semantics(
                          button: true,
                          label: isPlaying ? l10n.a11yPause : l10n.a11yPlay,
                          child: Tooltip(
                            excludeFromSemantics: true,
                            message: isPlaying ? l10n.a11yPause : l10n.a11yPlay,
                            child: Material(
                              key: interactive
                                  ? const ValueKey(
                                      'global_audio_mini_play_pause',
                                    )
                                  : null,
                              color: accent,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: interactive
                                    ? audioNotifier.togglePlayPause
                                    : null,
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Icon(
                                    isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: onAccent,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (hasNext) ...[
                          const SizedBox(width: 2),
                          IconButton(
                            key: interactive
                                ? const ValueKey('global_audio_mini_next')
                                : null,
                            tooltip: interactive ? l10n.audioNextTooltip : null,
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: interactive
                                ? () => audioNotifier.skipToNext(
                                      engineFactory: widget.engineFactory,
                                    )
                                : null,
                            icon: Icon(
                              Icons.skip_next_rounded,
                              color: oh.textPrimary,
                              size: 21,
                            ),
                          ),
                        ],
                        const SizedBox(width: 2),
                        // Close (X) dismiss button
                        IconButton(
                          key: interactive
                              ? const ValueKey('global_audio_mini_close')
                              : null,
                          tooltip: interactive ? l10n.audioCloseTooltip : null,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed:
                              interactive ? audioNotifier.stopAndClear : null,
                          icon: Icon(
                            Icons.close_rounded,
                            color: oh.textSecondary,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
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

/// Quantized top-edge progress bar that only repaints when visible progress
/// crosses a 1/400 step (~0.25%), eliminating sub-pixel redraw churn during
/// 120Hz scrolling while audio plays.
class _QuantizedMiniProgressBar extends StatefulWidget {
  const _QuantizedMiniProgressBar({
    required this.positionNotifier,
    required this.durationMs,
    required this.backgroundColor,
    required this.color,
  });

  final ValueNotifier<int> positionNotifier;
  final int durationMs;
  final Color backgroundColor;
  final Color color;

  @override
  State<_QuantizedMiniProgressBar> createState() =>
      _QuantizedMiniProgressBarState();
}

class _QuantizedMiniProgressBarState extends State<_QuantizedMiniProgressBar> {
  static const int _steps = 400;
  int _bucket = 0;

  int _computeBucket(int posMs) {
    if (widget.durationMs <= 0 || posMs <= 0) return 0;
    return ((posMs * _steps) ~/ widget.durationMs).clamp(0, _steps);
  }

  void _onTick() {
    final next = _computeBucket(widget.positionNotifier.value);
    if (next != _bucket && mounted) {
      setState(() => _bucket = next);
    }
  }

  @override
  void initState() {
    super.initState();
    _bucket = _computeBucket(widget.positionNotifier.value);
    widget.positionNotifier.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _QuantizedMiniProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onTick);
      widget.positionNotifier.addListener(_onTick);
    }
    _bucket = _computeBucket(widget.positionNotifier.value);
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onTick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LinearProgressIndicator(
      value: _bucket / _steps,
      minHeight: 2.5,
      backgroundColor: widget.backgroundColor,
      valueColor: AlwaysStoppedAnimation<Color>(widget.color),
    );
  }
}

/// Pure, ticker-free live 3-bar equalizer driven by playback position ticks
/// quantized to 125ms buckets so it animates smoothly during playback without
/// churning layout/paint on 30Hz native ticks or blocking `pumpAndSettle()`.
class _LiveEqualizerBars extends StatefulWidget {
  const _LiveEqualizerBars({
    required this.positionNotifier,
    required this.color,
  });

  final ValueNotifier<int> positionNotifier;
  final Color color;

  @override
  State<_LiveEqualizerBars> createState() => _LiveEqualizerBarsState();
}

class _LiveEqualizerBarsState extends State<_LiveEqualizerBars> {
  int _phaseBucket = 0;

  void _onTick() {
    final nextBucket = widget.positionNotifier.value ~/ 125;
    if (nextBucket != _phaseBucket && mounted) {
      setState(() => _phaseBucket = nextBucket);
    }
  }

  @override
  void initState() {
    super.initState();
    _phaseBucket = widget.positionNotifier.value ~/ 125;
    widget.positionNotifier.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _LiveEqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onTick);
      widget.positionNotifier.addListener(_onTick);
    }
    _phaseBucket = widget.positionNotifier.value ~/ 125;
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onTick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final phase = disableAnim ? 0.6 : ((_phaseBucket * 125) / 170.0);
    final h1 = 3.5 + 6.5 * (0.5 + 0.5 * math.sin(phase));
    final h2 = 4.0 + 7.0 * (0.5 + 0.5 * math.sin(phase + 2.1));
    final h3 = 3.5 + 6.0 * (0.5 + 0.5 * math.sin(phase + 4.2));
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _eqBar(h1),
        const SizedBox(width: 2),
        _eqBar(h2),
        const SizedBox(width: 2),
        _eqBar(h3),
      ],
    );
  }

  Widget _eqBar(double height) {
    return Container(
      width: 2.5,
      height: height,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _DismissSwipeBackdrop extends StatelessWidget {
  const _DismissSwipeBackdrop({
    required this.radius,
    required this.color,
    required this.iconColor,
    required this.alignment,
  });

  final double radius;
  final Color color;
  final Color iconColor;
  final AlignmentDirectional alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Icon(
        Icons.close_rounded,
        color: iconColor,
        size: 20,
      ),
    );
  }
}
