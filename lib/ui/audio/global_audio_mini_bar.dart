import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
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
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _AudioSleepTimerSheet(),
  );
}

class _AudioSleepTimerSheet extends ConsumerWidget {
  const _AudioSleepTimerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final sleepMode = ref.watch(
      audioPlaybackProvider.select((s) => s.sleepTimerMode),
    );
    final notifier = ref.read(audioPlaybackProvider.notifier);

    final options = <(AudioSleepTimerMode, String)>[
      (AudioSleepTimerMode.off, l10n.audioSleepOff),
      (AudioSleepTimerMode.minutes15, Formatters.ltrIsolate('15m')),
      (AudioSleepTimerMode.minutes30, Formatters.ltrIsolate('30m')),
      (AudioSleepTimerMode.minutes45, Formatters.ltrIsolate('45m')),
      (AudioSleepTimerMode.minutes60, Formatters.ltrIsolate('60m')),
      (AudioSleepTimerMode.endOfTrack, l10n.audioSleepEndOfTrack),
    ];

    return OhBottomSheetContainer(
      title: l10n.audioSleepTimerTitle,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          for (final (mode, label) in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: sleepMode == mode
                    ? accent.withValues(alpha: 0.16)
                    : oh.surfaceElevated,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: sleepMode == mode ? accent : oh.borderHairline,
                  ),
                ),
                child: ListTile(
                  dense: true,
                  title: Text(
                    label,
                    style: TextStyle(
                      color: sleepMode == mode ? accent : oh.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: sleepMode == mode
                      ? Icon(Icons.check_rounded, color: accent, size: 18)
                      : null,
                  onTap: () {
                    notifier.setSleepTimer(mode);
                    Navigator.of(context).pop();
                  },
                ),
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
    final cached = cache.getCached(track.contentUri, albumId: track.albumId);
    if (cache.contains(track.contentUri, albumId: track.albumId)) {
      _artworkBytes = cached;
      _artworkLoaded = true;
      return;
    }
    _artworkBytes = null;
    _artworkLoaded = false;
    cache.getArtwork(track.contentUri, albumId: track.albumId).then((bytes) {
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
    return Container(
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
                // Top-edge thin live progress bar driven solely by positionNotifier
                ValueListenableBuilder<int>(
                  valueListenable: audioNotifier.positionNotifier,
                  builder: (context, posMs, _) {
                    final frac = effectiveDurationMs > 0
                        ? (posMs / effectiveDurationMs).clamp(0.0, 1.0)
                        : 0.0;
                    return LinearProgressIndicator(
                      value: frac,
                      minHeight: 2.5,
                      backgroundColor: oh.borderHairline.withValues(
                        alpha: isLight ? 0.9 : 0.45,
                      ),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    );
                  },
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
                                        child: _LiveEqualizerBars(
                                          positionNotifier:
                                              audioNotifier.positionNotifier,
                                          color: accent,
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
                                  width: 38,
                                  height: 38,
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
                              minWidth: 34,
                              minHeight: 34,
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
                            minWidth: 34,
                            minHeight: 34,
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
    );
  }
}

/// Pure, ticker-free live 3-bar equalizer driven by playback position ticks
/// so it animates smoothly during playback without blocking reduced-motion or
/// widget test `pumpAndSettle()` convergence.
class _LiveEqualizerBars extends StatelessWidget {
  const _LiveEqualizerBars({
    required this.positionNotifier,
    required this.color,
  });

  final ValueNotifier<int> positionNotifier;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: positionNotifier,
      builder: (context, posMs, _) {
        final phase = disableAnim ? 0.6 : (posMs / 170.0);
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
      },
    );
  }

  Widget _eqBar(double height) {
    return Container(
      width: 2.5,
      height: height,
      decoration: BoxDecoration(
        color: color,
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
