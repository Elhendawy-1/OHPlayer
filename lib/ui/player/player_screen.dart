import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/security/subtitle_path_guard.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../../player/gestures/gesture_math.dart';
import '../../player/gestures/system_hardware_controller.dart';
import '../../player/skip/custom_skip_controller.dart';
import '../../player/streaming/streaming_ux_math.dart';
import '../../player/tools/sleep_timer_controller.dart';
import 'audio_subtitle_sheet.dart';
import 'cinema_seek_bar.dart';
import 'custom_skip_controls.dart';
import 'mini_player_controller.dart';
import 'playback_stats_sheet.dart';
import 'player_controller.dart';
import 'player_overlays.dart';
import 'power_tools_sheet.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    required this.args,
    this.engineFactory,
    this.existingController,
    this.hardwareController,
    this.platformBridge,
  });

  final PlayerLaunchArgs args;
  final PlayerEngineFactory? engineFactory;
  final PlayerController? existingController;
  final SystemHardwareController? hardwareController;
  final OHPlatformBridge? platformBridge;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with WidgetsBindingObserver {
  static int _mountedPlayerCount = 0;

  late final PlayerController _controller;
  bool _hasAutoOriented = false;
  bool _userManuallyOriented = false;
  bool _isScrubbing = false;
  bool _isPickingExternalFile = false;
  double _scrubFraction = 0.0;
  Uint8List? _scrubThumbnailBytes;
  int _lastThumbBucketSec = -1;
  Timer? _thumbDebounce;
  Timer? _clockTimer;
  final ValueNotifier<int> _clockTick = ValueNotifier<int>(0);
  bool _transferredToMiniPlayer = false;
  bool _isAutoAdvancing = false;
  bool _isEnteringPip = false;
  bool? _lastWakelockPlaying;
  String _lastOrientedUri = '';

  // Unified gesture state (scale + 1-finger drag)
  TapDownDetails? _lastDoubleTapDetails;
  double _gestureBaseZoom = 1.0;
  double _gestureZoomFloat = 1.0;
  double _gestureSpeedFloat = 1.0;
  Offset _gestureBasePan = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  Offset _gesturePrevFocal = Offset.zero;
  double _gestureStartBrightness = 0.65;
  double _gestureVolumeFloat = 70.0;
  int _gestureStartPosMs = 0;
  _ActiveDragMode _dragMode = _ActiveDragMode.undecided;

  @override
  void initState() {
    super.initState();
    _mountedPlayerCount++;
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _controller.state.controlsVisible) {
        _clockTick.value++;
      }
    });
    if (widget.existingController != null) {
      _controller = widget.existingController!;
      _controller.addListener(_onControllerUpdated);
      _controller.onReattachFromMiniPlayer();
      final prefs = ref.read(userPreferencesProvider).value;
      if (prefs != null) {
        _controller.syncPreferences(prefs);
      }
      _onControllerUpdated();
    } else {
      final prefs =
          ref.read(userPreferencesProvider).value ?? const UserPreferences();
      final container = ProviderScope.containerOf(context, listen: false);
      var lastKnownIncognito =
          container.read(extendedMetadataProvider).incognitoMode;
      bool readIncognito() {
        try {
          lastKnownIncognito =
              container.read(extendedMetadataProvider).incognitoMode;
        } catch (_) {}
        return lastKnownIncognito;
      }
      final extNotifier = ref.read(extendedMetadataProvider.notifier);
      final widgetSync = ref.read(continueWatchingWidgetSyncProvider);
      _controller = PlayerController(
        args: widget.args,
        dataStore: ref.read(dataStoreProvider),
        preferencesNotifier: ref.read(userPreferencesProvider.notifier),
        initialPreferences: prefs,
        engineFactory: widget.engineFactory,
        platformBridge:
            widget.platformBridge ?? ref.read(platformBridgeProvider),
        hardwareController: widget.hardwareController,
        onRecordActualWatchSeconds: (sec, folderId) {
          try {
            extNotifier.recordActualWatchTime(seconds: sec, folderId: folderId);
          } catch (_) {}
        },
        onRecordTimeSavedSeconds: (sec) {
          try {
            extNotifier.addTimeSavedSeconds(sec);
          } catch (_) {}
        },
        onRequestWidgetSync: ({required bool force}) =>
            widgetSync.syncNow(force: force),
        onIndexSubtitleDoc: (doc) {
          try {
            extNotifier.indexSubtitleDoc(doc);
          } catch (_) {}
        },
        isIncognitoMode: readIncognito,
      );
      _controller.addListener(_onControllerUpdated);
      _controller.init();
    }
  }

  void _onControllerUpdated() {
    final st = _controller.state;
    if (_lastOrientedUri != st.contentUri) {
      _lastOrientedUri = st.contentUri;
      _hasAutoOriented = false;
    }
    if (st.autoAdvanceRequested && !_isAutoAdvancing) {
      _isAutoAdvancing = true;
      Future.microtask(() {
        if (!mounted) {
          _isAutoAdvancing = false;
          return;
        }
        _controller.consumeAutoAdvance();
        _controller.playNextEpisode().whenComplete(() {
          _isAutoAdvancing = false;
        });
      });
    }
    if (_lastWakelockPlaying != st.isPlaying) {
      _lastWakelockPlaying = st.isPlaying;
      WakelockPlus.toggle(enable: st.isPlaying).catchError((_) {});
    }
    if (st.hasVideoDimensions &&
        !_hasAutoOriented &&
        !_userManuallyOriented) {
      _hasAutoOriented = true;
      if (st.videoWidth > st.videoHeight) {
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.portraitUp,
        ]);
      }
    }
  }

  void _requestScrubThumbnail(String uri, int targetMs) {
    final bucketSec = (targetMs < 0 ? 0 : targetMs) ~/ 1000;
    if (bucketSec == _lastThumbBucketSec) return;
    _lastThumbBucketSec = bucketSec;
    _thumbDebounce?.cancel();
    _thumbDebounce = Timer(const Duration(milliseconds: 40), () async {
      final bytes = await _controller.thumbnailCache.getFrameAt(uri, targetMs);
      if (mounted && _isScrubbing && _lastThumbBucketSec == bucketSec) {
        setState(() => _scrubThumbnailBytes = bytes);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _controller.onAppPaused();
      if (widget.args.isVaultPlayback && !_isPickingExternalFile && mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } else if (state == AppLifecycleState.resumed) {
      _controller.onAppResumed();
    }
  }

  @override
  void dispose() {
    _thumbDebounce?.cancel();
    _clockTimer?.cancel();
    _clockTick.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerUpdated);
    if (!_transferredToMiniPlayer) {
      _controller.dispose();
    }
    _mountedPlayerCount = (_mountedPlayerCount - 1).clamp(0, 1 << 20);
    if (_mountedPlayerCount == 0) {
      if (!_transferredToMiniPlayer) {
        WakelockPlus.disable().catchError((_) {});
      }
      SystemChrome.setPreferredOrientations(const []);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _toggleOrientation() {
    _userManuallyOriented = true;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    if (isLandscape) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    } else {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _handleEnterPip() async {
    if (_isEnteringPip) return;
    _isEnteringPip = true;
    try {
      final enteredNative = await _controller.enterPip();
      if (!enteredNative && mounted && !widget.args.isVaultPlayback) {
        _transferredToMiniPlayer = true;
        _controller.onDetachToMiniPlayer();
        ref.read(miniPlayerProvider.notifier).attach(_controller);
        Navigator.of(context).pop();
      }
    } finally {
      _isEnteringPip = false;
    }
  }

  Future<void> _pickSubtitleFile({required bool secondary}) async {
    _isPickingExternalFile = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['srt', 'vtt', 'ass', 'ssa'],
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final picked = result.files.single;
      Uint8List? bytes = picked.bytes;
      if (bytes == null && picked.path != null) {
        bytes = await SubtitlePathGuard.readBoundedBytes(
          File(picked.path!).openRead(),
        );
      }
      if (!mounted || bytes == null || bytes.isEmpty) return;
      if (bytes.length > SubtitlePathGuard.maxSubtitleBytes) {
        _controller.showTransientNotice(
          AppLocalizations.of(context)!.subtitleLoadFailed,
        );
        return;
      }
      if (secondary) {
        _controller.applySecondarySubtitleBytes(bytes, picked.name);
      } else {
        await _controller.applyExternalSubtitleBytes(bytes, picked.name);
      }
    } catch (_) {
      if (!mounted) return;
      _controller.showTransientNotice(
        AppLocalizations.of(context)!.subtitleLoadFailed,
      );
    } finally {
      _isPickingExternalFile = false;
    }
  }

  void _toggleBackgroundAudio(AppLocalizations l10n) {
    if (_controller.state.isBackgroundAudioActive) {
      unawaited(_controller.stopBackgroundAudio());
    } else {
      unawaited(_controller.enterBackgroundAudio());
    }
  }

  void _handleActionButton(PlayerActionButton btn, AppLocalizations l10n) {
    switch (btn) {
      case PlayerActionButton.lock:
        _controller.cycleLockMode();
      case PlayerActionButton.speed:
        _controller.setShowSpeedSheet(true);
      case PlayerActionButton.resize:
        _controller.cycleResizeMode();
      case PlayerActionButton.mute:
        _controller.toggleMute();
      case PlayerActionButton.rotate:
        _toggleOrientation();
      case PlayerActionButton.pip:
        _handleEnterPip();
      case PlayerActionButton.backgroundAudio:
        _toggleBackgroundAudio(l10n);
      case PlayerActionButton.decoder:
        _controller.cycleDecoderMode();
      case PlayerActionButton.nightFilter:
        _controller.toggleNightVisualFilter();
      case PlayerActionButton.subtitles:
        _controller.openAudioSubSheet(0);
      case PlayerActionButton.audioFx:
        _controller.openAudioSubSheet(1);
      case PlayerActionButton.stats:
        _controller.toggleStatsSheet(true);
      case PlayerActionButton.tools:
        _controller.openPowerTools(0);
    }
  }

  void _onScaleStart(ScaleStartDetails details, Size viewport) {
    final st = _controller.state;
    if (st.isLocked || st.isInPipMode) {
      _dragMode = _ActiveDragMode.edgeIgnored;
      return;
    }
    _gestureStartFocal = details.localFocalPoint;
    _gesturePrevFocal = details.localFocalPoint;
    _gestureBaseZoom = st.zoomScale;
    _gestureZoomFloat = st.zoomScale;
    _gestureSpeedFloat = st.playbackSpeed;
    _gestureBasePan = Offset(st.panX, st.panY);
    _gestureStartBrightness = st.brightnessLevel;
    _gestureVolumeFloat = st.volumePercent.toDouble();
    _gestureStartPosMs = st.positionMs;

    if (details.pointerCount >= 2) {
      _dragMode = st.pinchZoomEnabled
          ? _ActiveDragMode.pinchPan
          : _ActiveDragMode.edgeIgnored;
    } else if (GestureMath.isInCurvedEdgeZone(
      x: details.localFocalPoint.dx,
      viewportWidth: viewport.width,
      marginPx: AppConstants.curvedEdgeSafePadding,
    )) {
      _dragMode = _ActiveDragMode.edgeIgnored;
    } else {
      _dragMode = _ActiveDragMode.undecided;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Size viewport) {
    final st = _controller.state;
    if (_dragMode == _ActiveDragMode.edgeIgnored ||
        st.isLocked ||
        st.isInPipMode) {
      return;
    }

    if ((details.pointerCount >= 2 && st.pinchZoomEnabled) ||
        _dragMode == _ActiveDragMode.pinchPan) {
      if (!st.pinchZoomEnabled && details.pointerCount >= 2) return;
      _dragMode = _ActiveDragMode.pinchPan;
      final newScale =
          GestureMath.clampZoomScale(_gestureBaseZoom * details.scale);
      final delta = details.localFocalPoint - _gestureStartFocal;
      final clamped = GestureMath.clampPanOffset(
        offsetX: _gestureBasePan.dx + delta.dx,
        offsetY: _gestureBasePan.dy + delta.dy,
        scale: newScale,
        width: viewport.width,
        height: viewport.height,
      );
      _controller.updateZoomAndPan(newScale, clamped.x, clamped.y);
      return;
    }

    final frameDelta = details.localFocalPoint - _gesturePrevFocal;
    _gesturePrevFocal = details.localFocalPoint;

    if (_dragMode == _ActiveDragMode.undecided) {
      final totalDelta = details.localFocalPoint - _gestureStartFocal;
      if (totalDelta.distance < 10.0) return;
      if (totalDelta.dx.abs() > totalDelta.dy.abs() * 1.25) {
        if (st.zoomScale > 1.02 &&
            st.horizontalSwipe != HorizontalSwipeAction.zoom) {
          _dragMode = _ActiveDragMode.pinchPan;
        } else {
          _dragMode = switch (st.horizontalSwipe) {
            HorizontalSwipeAction.seek => _ActiveDragMode.seekHorizontal,
            HorizontalSwipeAction.zoom => _ActiveDragMode.zoomHorizontal,
            HorizontalSwipeAction.speed => _ActiveDragMode.speedHorizontal,
            HorizontalSwipeAction.volume => _ActiveDragMode.volumeHorizontal,
            HorizontalSwipeAction.brightness =>
              _ActiveDragMode.brightnessHorizontal,
            HorizontalSwipeAction.none => _ActiveDragMode.edgeIgnored,
          };
        }
      } else {
        final action = GestureMath.resolveVerticalSwipeAction(
          x: _gestureStartFocal.dx,
          viewportWidth: viewport.width,
          leftAction: st.leftVerticalSwipe,
          rightAction: st.rightVerticalSwipe,
        );
        _dragMode = switch (action) {
          VerticalSwipeAction.brightness => _ActiveDragMode.brightnessVertical,
          VerticalSwipeAction.volume => _ActiveDragMode.volumeVertical,
          VerticalSwipeAction.zoom => _ActiveDragMode.zoomVertical,
          VerticalSwipeAction.speed => _ActiveDragMode.speedVertical,
          VerticalSwipeAction.seek => _ActiveDragMode.seekVertical,
          VerticalSwipeAction.none => st.zoomScale > 1.02
              ? _ActiveDragMode.pinchPan
              : _ActiveDragMode.edgeIgnored,
        };
      }
    }

    switch (_dragMode) {
      case _ActiveDragMode.brightnessVertical:
        _gestureStartBrightness = GestureMath.computeBrightness(
          current: _gestureStartBrightness,
          deltaY: frameDelta.dy,
          viewportHeight: viewport.height,
        );
        _controller.updateBrightnessGesture(_gestureStartBrightness);
      case _ActiveDragMode.brightnessHorizontal:
        _gestureStartBrightness = GestureMath.computeBrightness(
          current: _gestureStartBrightness,
          deltaY: -frameDelta.dx,
          viewportHeight: viewport.width,
        );
        _controller.updateBrightnessGesture(_gestureStartBrightness);
      case _ActiveDragMode.volumeVertical:
        _gestureVolumeFloat = GestureMath.computeVolumePercentFloat(
          currentPercent: _gestureVolumeFloat,
          deltaY: frameDelta.dy,
          viewportHeight: viewport.height,
          allowBoost: st.volumeBoostEnabled,
        );
        _controller.updateVolumeGesture(_gestureVolumeFloat.round());
      case _ActiveDragMode.volumeHorizontal:
        _gestureVolumeFloat = GestureMath.computeVolumePercentFloat(
          currentPercent: _gestureVolumeFloat,
          deltaY: -frameDelta.dx,
          viewportHeight: viewport.width,
          allowBoost: st.volumeBoostEnabled,
        );
        _controller.updateVolumeGesture(_gestureVolumeFloat.round());
      case _ActiveDragMode.zoomVertical:
        _gestureZoomFloat = GestureMath.computeSwipeZoom(
          currentScale: _gestureZoomFloat,
          delta: frameDelta.dy,
          viewportExtent: viewport.height,
          invertSign: true,
        );
        final clamped = GestureMath.clampPanOffset(
          offsetX: st.panX,
          offsetY: st.panY,
          scale: _gestureZoomFloat,
          width: viewport.width,
          height: viewport.height,
        );
        _controller.updateZoomAndPan(_gestureZoomFloat, clamped.x, clamped.y);
      case _ActiveDragMode.zoomHorizontal:
        _gestureZoomFloat = GestureMath.computeSwipeZoom(
          currentScale: _gestureZoomFloat,
          delta: frameDelta.dx,
          viewportExtent: viewport.width,
          invertSign: false,
        );
        final clamped = GestureMath.clampPanOffset(
          offsetX: st.panX,
          offsetY: st.panY,
          scale: _gestureZoomFloat,
          width: viewport.width,
          height: viewport.height,
        );
        _controller.updateZoomAndPan(_gestureZoomFloat, clamped.x, clamped.y);
      case _ActiveDragMode.speedVertical:
        _gestureSpeedFloat = GestureMath.computeGestureSpeed(
          currentSpeed: _gestureSpeedFloat,
          delta: frameDelta.dy,
          viewportExtent: viewport.height,
          invertSign: true,
        );
        _controller.updateSpeedGesture(_gestureSpeedFloat);
      case _ActiveDragMode.speedHorizontal:
        _gestureSpeedFloat = GestureMath.computeGestureSpeed(
          currentSpeed: _gestureSpeedFloat,
          delta: frameDelta.dx,
          viewportExtent: viewport.width,
          invertSign: false,
        );
        _controller.updateSpeedGesture(_gestureSpeedFloat);
      case _ActiveDragMode.seekHorizontal:
        final totalDx = details.localFocalPoint.dx - _gestureStartFocal.dx;
        final deltaMs = GestureMath.computeHorizontalSeekDeltaMs(
          deltaX: totalDx,
          viewportWidth: viewport.width,
          durationMs: st.durationMs,
        );
        final target = st.durationMs > 0
            ? (_gestureStartPosMs + deltaMs).clamp(0, st.durationMs)
            : (_gestureStartPosMs + deltaMs).clamp(0, 1 << 31);
        _controller.showHorizontalSeekHud(target, deltaMs);
      case _ActiveDragMode.seekVertical:
        final totalDy = details.localFocalPoint.dy - _gestureStartFocal.dy;
        final deltaMs = GestureMath.computeVerticalSeekDeltaMs(
          deltaY: totalDy,
          viewportHeight: viewport.height,
          durationMs: st.durationMs,
        );
        final target = st.durationMs > 0
            ? (_gestureStartPosMs + deltaMs).clamp(0, st.durationMs)
            : (_gestureStartPosMs + deltaMs).clamp(0, 1 << 31);
        _controller.showHorizontalSeekHud(target, deltaMs);
      case _ActiveDragMode.edgeIgnored:
      case _ActiveDragMode.undecided:
      case _ActiveDragMode.pinchPan:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails details, Size viewport) {
    final st = _controller.state;
    if (!st.isLocked) {
      if (_dragMode == _ActiveDragMode.seekHorizontal && st.durationMs > 0) {
        final totalDx = _gesturePrevFocal.dx - _gestureStartFocal.dx;
        final deltaMs = GestureMath.computeHorizontalSeekDeltaMs(
          deltaX: totalDx,
          viewportWidth: viewport.width,
          durationMs: st.durationMs,
        );
        final target = (_gestureStartPosMs + deltaMs).clamp(0, st.durationMs);
        _controller.seekTo(target);
      } else if (_dragMode == _ActiveDragMode.seekVertical &&
          st.durationMs > 0) {
        final totalDy = _gesturePrevFocal.dy - _gestureStartFocal.dy;
        final deltaMs = GestureMath.computeVerticalSeekDeltaMs(
          deltaY: totalDy,
          viewportHeight: viewport.height,
          durationMs: st.durationMs,
        );
        final target = (_gestureStartPosMs + deltaMs).clamp(0, st.durationMs);
        _controller.seekTo(target);
      } else if (_dragMode == _ActiveDragMode.speedVertical ||
          _dragMode == _ActiveDragMode.speedHorizontal) {
        _controller.commitSpeedGesture();
      }
    }
    _dragMode = _ActiveDragMode.undecided;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    ref.listen<AsyncValue<UserPreferences>>(userPreferencesProvider, (_, next) {
      final prefs = next.value;
      if (prefs != null) {
        _controller.syncPreferences(prefs);
      }
    });

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final st = _controller.state;
        final canPop = !st.isLocked &&
            st.powerToolsTab == null &&
            !st.showStatsSheet &&
            st.audioSubSheetTab == null &&
            st.skipPickerDirection == null &&
            !st.showSpeedSheet;

        final prefs = ref.watch(userPreferencesProvider).value ??
            const UserPreferences();
        final playerDarkTheme = OHTheme.amoled(
          prefs.accentPreset,
          customAccentHex: prefs.customAccentHex,
          highContrastMode: prefs.highContrastMode,
        );

        return Theme(
          data: playerDarkTheme,
          child: PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              unawaited(
                _controller
                    .persistHistory(force: true, forceWidgetSync: true)
                    .catchError((_) {}),
              );
              return;
            }
            if (st.isLocked) {
              if (!st.controlsVisible) {
                _controller.toggleControlsVisibility();
              }
            } else if (st.powerToolsTab != null) {
              _controller.openPowerTools(null);
            } else if (st.showStatsSheet) {
              _controller.toggleStatsSheet(false);
            } else if (st.audioSubSheetTab != null) {
              _controller.openAudioSubSheet(null);
            } else if (st.skipPickerDirection != null) {
              _controller.openSkipPicker(null);
            } else if (st.showSpeedSheet) {
              _controller.setShowSpeedSheet(false);
            }
          },
          child: Scaffold(
            backgroundColor: OHPalette.trueBlack,
            body: LayoutBuilder(
              builder: (context, constraints) {
                final viewport = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                final videoController = _controller.engine?.videoController;
                final fit = switch (st.resizeMode) {
                  VideoResizeMode.fit => BoxFit.contain,
                  VideoResizeMode.crop => BoxFit.cover,
                  VideoResizeMode.stretch => BoxFit.fill,
                };

                final videoSurface = Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..translateByDouble(st.panX, st.panY, 0.0, 1.0)
                    ..scaleByDouble(
                      st.zoomScale * st.flipMode.scaleXSign,
                      st.zoomScale * st.flipMode.scaleYSign,
                      1.0,
                      1.0,
                    ),
                  child: RepaintBoundary(
                    child: videoController != null
                        ? Video(
                            key: ValueKey(videoController),
                            controller: videoController,
                            controls: NoVideoControls,
                            fit: fit,
                            pauseUponEnteringBackgroundMode: false,
                            subtitleViewConfiguration:
                                const SubtitleViewConfiguration(visible: false),
                          )
                        : QaCinemaPreviewFrame(fit: fit),
                  ),
                );

                // In native PiP mode render the clean centered video surface (BoxFit.contain on OLED black) + subtle transient skip/speed feedback pill
                if (st.isInPipMode) {
                  final pipVideoSurface = RepaintBoundary(
                    child: videoController != null
                        ? Video(
                            key: ValueKey(videoController),
                            controller: videoController,
                            controls: NoVideoControls,
                            fit: BoxFit.contain,
                            pauseUponEnteringBackgroundMode: false,
                            subtitleViewConfiguration:
                                const SubtitleViewConfiguration(visible: false),
                          )
                        : const QaCinemaPreviewFrame(fit: BoxFit.contain),
                  );
                  final pipFeedback = st.activeSkipBurst != null
                      ? Formatters.ltrIsolate(
                          Formatters.formatSkipLabel(
                            st.activeSkipBurst!.totalDeltaSeconds,
                            isForward: st.activeSkipBurst!.direction ==
                                SkipDirection.forward,
                          ),
                        )
                      : st.transientNotice;
                  return ColoredBox(
                    color: OHPalette.trueBlack,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Center(child: pipVideoSurface),
                        if (pipFeedback != null)
                          Align(
                            alignment: Alignment.topCenter,
                            child: IgnorePointer(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OHPalette.glassFill,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.65),
                                    ),
                                  ),
                                  child: Text(
                                    pipFeedback,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }

                final dimAlpha =
                    GestureMath.brightnessToExtraDimAlpha(st.brightnessLevel);
                final visibleBarButtons = st.actionBarButtons
                    .where(
                      (b) =>
                          !st.isVaultPlayback ||
                          (b != PlayerActionButton.pip &&
                              b != PlayerActionButton.backgroundAudio),
                    )
                    .take(5)
                    .toList();

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Unified Gesture + Video Surface
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        if (!st.isLocked &&
                            st.doubleTapSeekEnabled &&
                            st.activeSkipBurst != null) {
                          final dir =
                              GestureMath.resolveDoubleTapSkipDirection(
                            x: details.localPosition.dx,
                            viewportWidth: viewport.width,
                          );
                          if (dir == st.activeSkipBurst!.direction) {
                            HapticFeedback.selectionClick();
                            _controller.triggerSkip(dir);
                            return;
                          }
                        }
                        _controller.toggleControlsVisibility();
                      },
                      onDoubleTapDown: (d) => _lastDoubleTapDetails = d,
                      onDoubleTap: () {
                        if (st.isLocked || !st.doubleTapSeekEnabled) return;
                        final x = _lastDoubleTapDetails?.localPosition.dx ??
                            viewport.width / 2.0;
                        final dir = GestureMath.resolveDoubleTapSkipDirection(
                          x: x,
                          viewportWidth: viewport.width,
                        );
                        HapticFeedback.selectionClick();
                        _controller.triggerSkip(dir);
                      },
                      onLongPressStart: (_) {
                        if (!st.isLocked &&
                            st.longPressSpeedEnabled &&
                            st.isPlaying &&
                            !st.isEnded) {
                          HapticFeedback.lightImpact();
                          _controller.setHoldFastForward(true);
                        }
                      },
                      onLongPressEnd: (_) =>
                          _controller.setHoldFastForward(false),
                      onLongPressCancel: () =>
                          _controller.setHoldFastForward(false),
                      onScaleStart: (d) => _onScaleStart(d, viewport),
                      onScaleUpdate: (d) => _onScaleUpdate(d, viewport),
                      onScaleEnd: (d) => _onScaleEnd(d, viewport),
                      child: videoSurface,
                    ),

                    // Extra-Dim Software Veil
                    if (dimAlpha > 0)
                      IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: dimAlpha),
                        ),
                      ),

                    // Warm Night Visual Filter Veil
                    if (st.nightVisualFilter)
                      const IgnorePointer(
                        child: ColoredBox(color: Color(0x28FF9E44)),
                      ),

                    // Dual Subtitle Overlay (Secondary soft gold above Primary)
                    if (st.activeSubtitleText != null ||
                        st.secondarySubtitleText != null)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: IgnorePointer(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              32,
                              0,
                              32,
                              (st.controlsVisible && !st.isLocked) ? 98 : 32,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (st.secondarySubtitleText != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: st.subtitleBgOpacity,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      st.secondarySubtitleText!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: const Color(0xFFFFE08A),
                                        fontSize: st.subtitleFontSizeSp * 0.85,
                                        fontWeight: FontWeight.w500,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                ],
                                if (st.activeSubtitleText != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: st.subtitleBgOpacity,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      st.activeSubtitleText!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Color(st.subtitleColorHex),
                                        fontSize: st.subtitleFontSizeSp,
                                        fontWeight: FontWeight.w600,
                                        height: 1.35,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black,
                                            offset: Offset(1.5, 1.5),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Error Overlay Card
                    if (st.errorMessage != null)
                      Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 32),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: OHPalette.surfaceCard,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color:
                                  OHPalette.cinemaRed.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                st.isStorageDisconnected
                                    ? l10n.extStorageDisconnectedBanner
                                    : l10n.playbackErrorTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                st.isStorageDisconnected
                                    ? l10n.extStoragePlaybackInterrupted
                                    : st.errorMessage!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: OHPalette.pureWhite,
                                      foregroundColor: Colors.black,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _controller.retryPlayback,
                                    child: Text(
                                      l10n.retryBtn,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: OHPalette.borderHairline,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _controller.cycleDecoderMode,
                                    child: Text(
                                      l10n.switchDecoderBtn,
                                      style: const TextStyle(
                                        color: OHPalette.pureWhite,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Hold-to-2x Fast Forward Banner
                    if (st.isHoldFastForward && !st.isLocked)
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 56),
                          child: HoldSpeedBanner(
                            holdSpeed: st.holdSpeed,
                            accent: accent,
                          ),
                        ),
                      ),

                    // Active Skip Silence Indicator Pill
                    if (st.controlsVisible &&
                        st.isSkippingSilenceActive &&
                        !st.isHoldFastForward &&
                        !st.isLocked)
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 56),
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: OHPalette.glassFill,
                                borderRadius: BorderRadius.circular(50),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.65),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.fast_forward_rounded,
                                    color: accent,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.skipSilenceActiveBadge,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Gesture HUD Card
                    if (st.activeGestureHud != null && !st.isLocked)
                      Align(
                        alignment: Alignment.center,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 110),
                          child: GestureHudCard(
                            hud: st.activeGestureHud!,
                            accent: accent,
                          ),
                        ),
                      ),

                    // Skip Burst Overlay
                    if (st.activeSkipBurst != null && !st.isLocked)
                      Align(
                        alignment: st.activeSkipBurst!.direction ==
                                SkipDirection.backward
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 44),
                          child: SkipBurstOverlay(burst: st.activeSkipBurst!),
                        ),
                      ),

                    // Transient Notice Pill
                    if (st.transientNotice != null)
                      Align(
                        alignment: Alignment.topCenter,
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 64),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: OHPalette.surfaceElevated
                                    .withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(50),
                                border: Border.all(
                                  color: OHPalette.borderHairline,
                                ),
                              ),
                              child: Text(
                                st.transientNotice!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Lock Overlay Badge
                    if (st.isLocked && st.controlsVisible)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 28),
                          child: LockOverlayBadge(
                            lockMode: st.lockMode,
                            accent: accent,
                            onUnlock: _controller.unlock,
                            onToggleKidsLock: () => _controller.setLockMode(
                              st.lockMode == LockMode.kidsLock
                                  ? LockMode.touchLock
                                  : LockMode.kidsLock,
                            ),
                          ),
                        ),
                      ),

                    // Main HUD Overlay (only when unlocked)
                    IgnorePointer(
                      ignoring: !st.controlsVisible || st.isLocked,
                      child: AnimatedOpacity(
                        opacity:
                            (st.controlsVisible && !st.isLocked) ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Visual scrim must never intercept video surface gestures
                            const IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: [0.0, 0.25, 0.72, 1.0],
                                    colors: [
                                      Color(0xB8000000),
                                      Color(0x29000000),
                                      Color(0x29000000),
                                      Color(0xD9000000),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              child: Stack(
                                children: [
                                  // Top Bar (Back, Title + status, Lock, PiP, ⋮ More)
                                  Align(
                                    alignment: Alignment.topCenter,
                                    child: Row(
                                      children: [
                                        IconButton(
                                          tooltip: MaterialLocalizations.of(
                                            context,
                                          ).backButtonTooltip,
                                          onPressed: () =>
                                              Navigator.of(context).pop(),
                                          icon: const Icon(
                                            Icons.arrow_back_rounded,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                st.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              ValueListenableBuilder<int>(
                                                valueListenable: _clockTick,
                                                builder: (context, _, _) {
                                                  return ValueListenableBuilder<int>(
                                                    valueListenable:
                                                        _controller.positionNotifier,
                                                    builder: (context, posMs, _) {
                                                      final now = DateTime.now();
                                                      final use24Hour = MediaQuery
                                                          .alwaysUse24HourFormatOf(
                                                        context,
                                                      );
                                                      final effectivePosMs =
                                                          _isScrubbing &&
                                                                  st.durationMs >
                                                                      0
                                                              ? (_scrubFraction *
                                                                      st.durationMs)
                                                                  .round()
                                                              : posMs;
                                                      final clockStr =
                                                          Formatters.formatClockTime(
                                                        now,
                                                        use24Hour: use24Hour,
                                                        amLabel: l10n.clockAm,
                                                        pmLabel: l10n.clockPm,
                                                      );
                                                      final endsEpochMs =
                                                          StreamingUxMath
                                                              .computeEndsAtEpochMs(
                                                        nowEpochMs: now
                                                            .millisecondsSinceEpoch,
                                                        positionMs:
                                                            effectivePosMs,
                                                        durationMs:
                                                            st.durationMs,
                                                        playbackSpeed:
                                                            st.playbackSpeed,
                                                      );
                                                      final endsLabel =
                                                          endsEpochMs != null
                                                              ? l10n.endsAtLabel(
                                                                  Formatters
                                                                      .ltrIsolate(
                                                                    Formatters
                                                                        .formatClockTime(
                                                                      DateTime
                                                                          .fromMillisecondsSinceEpoch(
                                                                        endsEpochMs,
                                                                      ),
                                                                      use24Hour:
                                                                          use24Hour,
                                                                      amLabel: l10n
                                                                          .clockAm,
                                                                      pmLabel: l10n
                                                                          .clockPm,
                                                                    ),
                                                                  ),
                                                                )
                                                              : null;
                                                      final statusParts = [
                                                        Formatters.ltrIsolate(
                                                          clockStr,
                                                        ),
                                                        ?endsLabel,
                                                        if (st.batteryPercent !=
                                                            null)
                                                          Formatters.ltrIsolate(
                                                            '${st.batteryPercent}%',
                                                          ),
                                                      ];
                                                      return Text(
                                                        statusParts.join(' · '),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: Colors.white
                                                              .withValues(
                                                            alpha: 0.68,
                                                          ),
                                                          fontSize: 11,
                                                        ),
                                                      );
                                                    },
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                        Semantics(
                                          label: l10n.actionLock,
                                          button: true,
                                          child: GestureDetector(
                                            onLongPress: () =>
                                                _controller.setLockMode(
                                              LockMode.kidsLock,
                                            ),
                                            child: IconButton(
                                              tooltip: l10n.actionLock,
                                              onPressed:
                                                  _controller.cycleLockMode,
                                              icon: const Icon(
                                                Icons.lock_rounded,
                                                color: Colors.white,
                                                size: 21,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (!st.isVaultPlayback)
                                          IconButton(
                                            tooltip: l10n.actionPip,
                                            onPressed: _handleEnterPip,
                                            icon: const Icon(
                                              Icons
                                                  .picture_in_picture_alt_rounded,
                                              color: Colors.white,
                                              size: 21,
                                            ),
                                          ),
                                        IconButton(
                                          tooltip: l10n.actionMore,
                                          onPressed: () =>
                                              _controller.openPowerTools(0),
                                          icon: const Icon(
                                            Icons.more_vert_rounded,
                                            color: Colors.white,
                                            size: 22,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Center LTR Transport Cluster — symmetric safe-area clearance
                                  // so asymmetric punch-hole cutouts in landscape never shift Play/Pause.
                                  Builder(
                                    builder: (context) {
                                      final mq = MediaQuery.of(context);
                                      final symInset = mq.padding.left > mq.padding.right
                                          ? mq.padding.left
                                          : mq.padding.right;
                                      final gap = (mq.size.width *
                                              (isLandscape ? 0.06 : 0.08))
                                          .clamp(24.0, 48.0);
                                      return Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: symInset,
                                        ),
                                        child: SizedBox(
                                          width: double.infinity,
                                          child: Center(
                                            child: Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  SizedBox(
                                                    width: 72,
                                                    height: 72,
                                                    child: Center(
                                                      child: CustomSkipButton(
                                                        direction: SkipDirection
                                                            .backward,
                                                        seconds: st
                                                            .skipBackwardSeconds,
                                                        onTap: () => _controller
                                                            .triggerSkip(
                                                          SkipDirection
                                                              .backward,
                                                        ),
                                                        onLongPress: () =>
                                                            _controller
                                                                .openSkipPicker(
                                                          SkipDirection
                                                              .backward,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(width: gap),
                                                  CenterPlayPauseButton(
                                                    isPlaying: st.isPlaying,
                                                    isBuffering: st.isBuffering,
                                                    onTap: _controller
                                                        .togglePlayPause,
                                                  ),
                                                  SizedBox(width: gap),
                                                  SizedBox(
                                                    width: 72,
                                                    height: 72,
                                                    child: Center(
                                                      child: CustomSkipButton(
                                                        direction: SkipDirection
                                                            .forward,
                                                        seconds: st
                                                            .skipForwardSeconds,
                                                        onTap: () => _controller
                                                            .triggerSkip(
                                                          SkipDirection.forward,
                                                        ),
                                                        onLongPress: () =>
                                                            _controller
                                                                .openSkipPicker(
                                                          SkipDirection.forward,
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
                                    },
                                  ),

                                  // Bottom Controls
                                  Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if ((st.zoomScale - 1.0).abs() > 0.02)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 6,
                                            ),
                                            child: GestureDetector(
                                              onTap: _controller.resetZoomAndPan,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: OHPalette
                                                      .surfaceElevated
                                                      .withValues(alpha: 0.9),
                                                  borderRadius:
                                                      BorderRadius.circular(50),
                                                  border: Border.all(
                                                    color: accent.withValues(
                                                      alpha: 0.6,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  '${Formatters.ltrIsolate('${(st.zoomScale * 100).round()}%')} · ${l10n.zoomResetLabel}',
                                                  style: TextStyle(
                                                    color: accent,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        if (st.resumePromptPositionMs !=
                                            null) ...[
                                          Container(
                                            padding: const EdgeInsetsDirectional
                                                .only(
                                              start: 14,
                                              end: 6,
                                              top: 2,
                                              bottom: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: OHPalette.surfaceElevated
                                                  .withValues(alpha: 0.92),
                                              borderRadius:
                                                  BorderRadius.circular(50),
                                              border: Border.all(
                                                color: accent.withValues(
                                                  alpha: 0.5,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  l10n.resumedFromLabel(
                                                    Formatters.ltrIsolate(
                                                      Formatters
                                                          .formatDurationMs(
                                                        st.resumePromptPositionMs!,
                                                      ),
                                                    ),
                                                  ),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed:
                                                      _controller.startOver,
                                                  child: Text(
                                                    l10n.sheetStartOver,
                                                    style: TextStyle(
                                                      color: accent,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                        ],

                                        // Skip Intro Pill (Next Episode popup removed per user preference)
                                        if (StreamingUxMath.shouldShowSkipIntro(
                                          positionMs: st.positionMs,
                                          durationMs: st.durationMs,
                                          introEndSec: st.effectiveSkipIntroSec,
                                        ))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 6,
                                            ),
                                            child: GestureDetector(
                                              onTap: _controller.skipIntro,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(50),
                                                ),
                                                child: Text(
                                                  l10n.skipIntroBtn,
                                                  style: const TextStyle(
                                                    color: Colors.black,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // Active Power-Pack Status Chips
                                        if (st.abRepeat.isActive ||
                                            SleepTimerController
                                                    .formatRemaining(
                                                  st.sleepTimerMode,
                                                ) !=
                                                null ||
                                            st.flipMode != FlipMode.none)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              children: [
                                                if (st.abRepeat.isActive)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 3,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                        alpha: 0.72,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        50,
                                                      ),
                                                      border: Border.all(
                                                        color: accent
                                                            .withValues(
                                                          alpha: 0.7,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      Formatters.ltrIsolate(
                                                        'A–B ${Formatters.formatDurationMs(st.abRepeat.pointAMs!)}–${Formatters.formatDurationMs(st.abRepeat.pointBMs!)}',
                                                      ),
                                                      style: TextStyle(
                                                        color: accent,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                if (SleepTimerController
                                                        .formatRemaining(
                                                      st.sleepTimerMode,
                                                    ) !=
                                                    null)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 3,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                        alpha: 0.72,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        50,
                                                      ),
                                                      border: Border.all(
                                                        color: accent
                                                            .withValues(
                                                          alpha: 0.7,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      Formatters.ltrIsolate(
                                                        st.sleepTimerMode
                                                                is SleepTimerEndOfVideo
                                                            ? l10n.sleepEndShort
                                                            : SleepTimerController
                                                                .formatRemaining(
                                                                st.sleepTimerMode,
                                                              )!,
                                                      ),
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                if (st.flipMode !=
                                                    FlipMode.none)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 3,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                        alpha: 0.72,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        50,
                                                      ),
                                                      border: Border.all(
                                                        color: accent
                                                            .withValues(
                                                          alpha: 0.7,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      switch (st.flipMode) {
                                                        FlipMode.horizontal =>
                                                          l10n.flipH,
                                                        FlipMode.vertical =>
                                                          l10n.flipV,
                                                        FlipMode.both =>
                                                          l10n.flipBoth,
                                                        FlipMode.none => '',
                                                      },
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),

                                        // Position-scoped Scrubber + Thumbnail Preview (5Hz updates only rebuild this subtree)
                                        ValueListenableBuilder<int>(
                                          valueListenable:
                                              _controller.positionNotifier,
                                          builder: (context, livePosMs, _) {
                                            final displayFraction = _isScrubbing
                                                ? _scrubFraction
                                                : (st.durationMs > 0
                                                    ? (livePosMs /
                                                            st.durationMs)
                                                        .clamp(0.0, 1.0)
                                                    : 0.0);
                                            final displayPosMs = _isScrubbing &&
                                                    st.durationMs > 0
                                                ? (_scrubFraction *
                                                        st.durationMs)
                                                    .round()
                                                : livePosMs;
                                            final remainingMs =
                                                (st.durationMs - displayPosMs)
                                                    .clamp(0, 1 << 31);
                                            return Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                // Live Seekbar Thumbnail Preview Card
                                                if (_isScrubbing &&
                                                    st.durationMs > 0)
                                                  Directionality(
                                                    textDirection:
                                                        TextDirection.ltr,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        bottom: 8,
                                                      ),
                                                      child: LayoutBuilder(
                                                        builder: (context, bc) {
                                                          final maxLeft =
                                                              (bc.maxWidth -
                                                                      SeekbarThumbnailPreviewCard
                                                                          .cardWidth)
                                                                  .clamp(
                                                                    0.0,
                                                                    double
                                                                        .infinity,
                                                                  );
                                                          final left =
                                                              ((_scrubFraction *
                                                                          bc.maxWidth) -
                                                                      (SeekbarThumbnailPreviewCard
                                                                              .cardWidth /
                                                                          2))
                                                                  .clamp(
                                                                    0.0,
                                                                    maxLeft,
                                                                  );
                                                          return SizedBox(
                                                            width: bc.maxWidth,
                                                            child: Align(
                                                              alignment:
                                                                  Alignment
                                                                      .centerLeft,
                                                              child: Padding(
                                                                padding:
                                                                    EdgeInsets
                                                                        .only(
                                                                  left: left,
                                                                ),
                                                                child:
                                                                    SeekbarThumbnailPreviewCard(
                                                                  thumbnailBytes:
                                                                      _scrubThumbnailBytes,
                                                                  positionMs:
                                                                      displayPosMs,
                                                                  chapters:
                                                                      st.chapters,
                                                                  accent:
                                                                      accent,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ),

                                                // LTR Scrubber Row (with aligned A-B & bookmark ticks)
                                                Directionality(
                                                  textDirection:
                                                      TextDirection.ltr,
                                                  child: Row(
                                                    children: [
                                                      Text(
                                                        Formatters.ltrIsolate(
                                                          Formatters
                                                              .formatDurationMs(
                                                            displayPosMs,
                                                          ),
                                                        ),
                                                        style: TextStyle(
                                                          color: Colors.white
                                                              .withValues(
                                                            alpha: 0.92,
                                                          ),
                                                          fontSize: 12,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: CinemaSeekBar(
                                                          key: const Key(
                                                            'cinema_seek_bar',
                                                          ),
                                                          value: displayFraction
                                                              .clamp(0.0, 1.0),
                                                          durationMs:
                                                              st.durationMs,
                                                          accent: accent,
                                                          abRepeat: st.abRepeat,
                                                          bookmarks:
                                                              st.bookmarks,
                                                          chapters: st.chapters,
                                                          onTapSeek: (frac) {
                                                            _thumbDebounce
                                                                ?.cancel();
                                                            _controller
                                                                .setScrubbing(
                                                              false,
                                                            );
                                                            if (_isScrubbing) {
                                                              setState(() {
                                                                _isScrubbing =
                                                                    false;
                                                                _lastThumbBucketSec =
                                                                    -1;
                                                                _scrubThumbnailBytes =
                                                                    null;
                                                              });
                                                            }
                                                            if (st.durationMs >
                                                                0) {
                                                              _controller
                                                                  .seekTo(
                                                                (frac *
                                                                        st.durationMs)
                                                                    .round(),
                                                              );
                                                            }
                                                          },
                                                          onScrubStart: (frac) {
                                                            _controller
                                                                .setScrubbing(
                                                              true,
                                                            );
                                                            setState(() {
                                                              _isScrubbing =
                                                                  true;
                                                              _scrubFraction =
                                                                  frac;
                                                            });
                                                            if (st.durationMs >
                                                                0) {
                                                              _requestScrubThumbnail(
                                                                st.contentUri,
                                                                (frac *
                                                                        st.durationMs)
                                                                    .round(),
                                                              );
                                                            }
                                                          },
                                                          onScrubUpdate:
                                                              (frac) {
                                                            setState(() {
                                                              _isScrubbing =
                                                                  true;
                                                              _scrubFraction =
                                                                  frac;
                                                            });
                                                            if (st.durationMs >
                                                                0) {
                                                              _requestScrubThumbnail(
                                                                st.contentUri,
                                                                (frac *
                                                                        st.durationMs)
                                                                    .round(),
                                                              );
                                                            }
                                                          },
                                                          onScrubEnd: (frac) {
                                                            _thumbDebounce
                                                                ?.cancel();
                                                            _controller
                                                                .setScrubbing(
                                                              false,
                                                            );
                                                            setState(() {
                                                              _isScrubbing =
                                                                  false;
                                                              _lastThumbBucketSec =
                                                                  -1;
                                                              _scrubThumbnailBytes =
                                                                  null;
                                                            });
                                                            if (st.durationMs >
                                                                0) {
                                                              _controller
                                                                  .seekTo(
                                                                (frac *
                                                                        st.durationMs)
                                                                    .round(),
                                                              );
                                                            }
                                                          },
                                                        ),
                                                      ),
                                                      GestureDetector(
                                                        onTap: _controller
                                                            .toggleRemainingTime,
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 4,
                                                            vertical: 8,
                                                          ),
                                                          child: Text(
                                                            Formatters
                                                                .ltrIsolate(
                                                              st.showRemainingTime
                                                                  ? '-${Formatters.formatDurationMs(remainingMs)}'
                                                                  : Formatters
                                                                      .formatDurationMs(
                                                                      st.durationMs,
                                                                    ),
                                                            ),
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .white
                                                                  .withValues(
                                                                alpha: 0.92,
                                                              ),
                                                              fontSize: 12,
                                                              fontFeatures: const [
                                                                FontFeature
                                                                    .tabularFigures(),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),

                                        // Dynamic Customizable Bottom Action Bar (max 5)
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: [
                                            for (final btn in visibleBarButtons)
                                              Expanded(
                                                child: _CinemaActionItem(
                                                  icon: playerActionIcon(
                                                    btn,
                                                    st,
                                                  ),
                                                  label: playerActionLabel(
                                                    btn,
                                                    st,
                                                    l10n,
                                                  ),
                                                  highlighted:
                                                      isPlayerActionHighlighted(
                                                    btn,
                                                    st,
                                                  ),
                                                  onTap: () =>
                                                      _handleActionButton(
                                                    btn,
                                                    l10n,
                                                  ),
                                                  onLongPress: () =>
                                                      showActionButtonTooltipDialog(
                                                    context,
                                                    btn,
                                                    l10n,
                                                    accent,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ],
                        ),
                      ),
                    ),

                    // Playback Stats & Force SDR Sheet
                    if (st.showStatsSheet)
                      PlaybackStatsSheet(
                        telemetry: st.telemetry,
                        forceSdr: st.forceSdr,
                        nightVisualFilter: st.nightVisualFilter,
                        onToggleForceSdr: _controller.toggleForceSdr,
                        onToggleNightFilter: (_) =>
                            _controller.toggleNightVisualFilter(),
                        onDismiss: () => _controller.toggleStatsSheet(false),
                      ),

                    // Power Tools Sheet (Tools / Bookmarks / Chapters)
                    if (st.powerToolsTab != null)
                      PowerToolsSheet(
                        activeTab: st.powerToolsTab!,
                        state: st,
                        onSelectTab: _controller.openPowerTools,
                        onCycleDecoderMode: _controller.cycleDecoderMode,
                        onToggleNightFilter:
                            _controller.toggleNightVisualFilter,
                        onToggleMute: _controller.toggleMute,
                        onEnterBackgroundAudio: () =>
                            _toggleBackgroundAudio(l10n),
                        onEnableKidsLock: () =>
                            _controller.setLockMode(LockMode.kidsLock),
                        onSetPointA: _controller.setAbPointA,
                        onSetPointB: _controller.setAbPointB,
                        onClearAbRepeat: _controller.clearAbRepeat,
                        onSetSleepMinutes: _controller.setSleepTimerMinutes,
                        onSetSleepEndOfVideo:
                            _controller.setSleepTimerEndOfVideo,
                        onClearSleepTimer: _controller.clearSleepTimer,
                        onToggleSleepFadeOut:
                            _controller.toggleSleepTimerFadeOut,
                        onSetFlipMode: _controller.setFlipMode,
                        onCaptureScreenshot: _controller.captureFrameScreenshot,
                        onExportClip: (format, sec) => _controller.exportClip(
                          format: format,
                          durationSec: sec,
                        ),
                        onExportClipV2: (options) => _controller.exportClip(
                          format: options.format,
                          durationSec: options.durationSec,
                          options: options,
                        ),
                        onCancelClipExport: _controller.cancelActiveClipExport,
                        onShareClipExport: _controller.shareLastClipExport,
                        onOpenStats: () => _controller.toggleStatsSheet(true),
                        onAddBookmark: _controller.addBookmarkAt,
                        onRenameBookmark: _controller.renameBookmark,
                        onDeleteBookmark: _controller.deleteBookmark,
                        onSeekTo: _controller.seekTo,
                        onDismiss: () => _controller.openPowerTools(null),
                        visibleBarButtons: visibleBarButtons,
                        onTriggerAction: (btn) =>
                            _handleActionButton(btn, l10n),
                        onResetZoom: _controller.resetZoomAndPan,
                      ),

                    // Audio & Subtitle Bottom Sheet
                    if (st.audioSubSheetTab != null)
                      AudioSubtitleBottomSheet(
                        initialTab: st.audioSubSheetTab!,
                        state: st,
                        onLoadExternalSubtitle: () =>
                            _pickSubtitleFile(secondary: false),
                        onClearExternalSubtitle:
                            _controller.clearExternalSubtitle,
                        onLoadSecondarySubtitle: () =>
                            _pickSubtitleFile(secondary: true),
                        onClearSecondarySubtitle:
                            _controller.clearSecondarySubtitle,
                        onTapToSyncSubtitle: _controller.tapToSyncSubtitle,
                        onAdjustSubtitleDelay: _controller.adjustSubtitleDelay,
                        onUpdateSubtitleStyle: (size, hex, opacity) =>
                            _controller.updateSubtitleStyle(
                          fontSizeSp: size,
                          colorHex: hex,
                          bgOpacity: opacity,
                        ),
                        onSelectAudioSoundMode:
                            _controller.selectAudioSoundMode,
                        onToggleSkipSilence: _controller.toggleSkipSilence,
                        onAdjustBluetoothDelay:
                            _controller.adjustBluetoothDelay,
                        onSelectAudioTrack: _controller.selectAudioTrack,
                        onSelectEmbeddedSubtitleTrack:
                            _controller.selectEmbeddedSubtitleTrack,
                        onDismiss: () => _controller.openAudioSubSheet(null),
                      ),

                    // Live Skip Duration Picker Dialog
                    if (st.skipPickerDirection != null)
                      Positioned.fill(
                        child: LiveSkipDurationPicker(
                          direction: st.skipPickerDirection!,
                          currentSeconds:
                              st.skipPickerDirection == SkipDirection.backward
                                  ? st.skipBackwardSeconds
                                  : st.skipForwardSeconds,
                          onSelect: (sec) =>
                              _controller.updateCustomSkipSeconds(
                            st.skipPickerDirection!,
                            sec,
                          ),
                          onDismiss: () => _controller.openSkipPicker(null),
                        ),
                      ),

                    // Speed Picker Bottom Sheet
                    if (st.showSpeedSheet)
                      SpeedPickerBottomSheet(
                        currentSpeed: st.playbackSpeed,
                        onSelectSpeed: _controller.setPlaybackSpeed,
                        onDismiss: () => _controller.setShowSpeedSheet(false),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        );
      },
    );
  }
}

enum _ActiveDragMode {
  edgeIgnored,
  undecided,
  brightnessVertical,
  brightnessHorizontal,
  volumeVertical,
  volumeHorizontal,
  seekHorizontal,
  seekVertical,
  zoomVertical,
  zoomHorizontal,
  speedVertical,
  speedHorizontal,
  pinchPan,
}

class _CinemaActionItem extends StatelessWidget {
  const _CinemaActionItem({
    required this.icon,
    required this.label,
    required this.highlighted,
    required this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final tint = highlighted ? accent : Colors.white.withValues(alpha: 0.92);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: tint),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: tint,
                fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sleek SMPTE-inspired cinema frame used only during widget tests (`qa://` URIs)
/// where native libmpv surface rendering is unavailable.
class QaCinemaPreviewFrame extends StatelessWidget {
  const QaCinemaPreviewFrame({super.key, required this.fit});

  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: OHPalette.trueBlack,
      child: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Row(
            children: const [
              Expanded(child: ColoredBox(color: Color(0xFFBF1B2C))),
              Expanded(child: ColoredBox(color: Color(0xFF1F9D55))),
              Expanded(child: ColoredBox(color: Color(0xFFD69E2E))),
              Expanded(child: ColoredBox(color: Color(0xFF2B6CB0))),
              Expanded(child: ColoredBox(color: Color(0xFF805AD5))),
              Expanded(child: ColoredBox(color: Color(0xFF00B5D8))),
            ],
          ),
        ),
      ),
    );
  }
}
