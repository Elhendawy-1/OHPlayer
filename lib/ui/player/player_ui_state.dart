import 'dart:convert';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/config/player_gesture_config.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_models.dart';
import '../../player/engine/player_engine_adapter.dart';
import '../../player/skip/custom_skip_controller.dart';
import '../../player/tools/ab_repeat_controller.dart';
import '../../player/tools/clip_export_service.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../../player/tools/video_chapter.dart';
import '../../player/tracks/track_label_formatter.dart';

enum LockMode {
  unlocked,
  touchLock,
  kidsLock,
}

enum ScreenshotFeedback {
  unavailable,
  captured,
  permissionDenied,
  saved,
  failed,
}

sealed class GestureHudState {
  const GestureHudState();
}

class BrightnessHud extends GestureHudState {
  const BrightnessHud(this.level);
  final double level;
}

class VolumeHud extends GestureHudState {
  const VolumeHud(this.percent, {required this.isMuted});
  final int percent;
  final bool isMuted;
}

class SeekHud extends GestureHudState {
  const SeekHud({required this.targetMs, required this.deltaMs});
  final int targetMs;
  final int deltaMs;
}

class ZoomHud extends GestureHudState {
  const ZoomHud(this.scale);
  final double scale;
}

class SpeedHud extends GestureHudState {
  const SpeedHud(this.speed);
  final double speed;
}

class PlaybackTelemetry {
  const PlaybackTelemetry({
    this.resolution = '—',
    this.videoCodec = '—',
    this.audioCodec = '—',
    this.decoderName = 'HW+',
    this.refreshRateHz = 60,
    this.videoFps = 0,
    this.droppedFrames = 0,
    this.hdrMode = 'SDR',
    this.cacheSizeKb = 0,
  });

  final String resolution;
  final String videoCodec;
  final String audioCodec;
  final String decoderName;
  final int refreshRateHz;
  final int videoFps;
  final int droppedFrames;
  final String hdrMode;
  final int cacheSizeKb;

  static int parseCacheSizeKb(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return 0;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        final rawBytes = decoded['fw-bytes'] ??
            decoded['total-bytes'] ??
            decoded['cache-bytes'];
        if (rawBytes is num && rawBytes.isFinite && rawBytes > 0) {
          return (rawBytes / 1024).round().clamp(0, 1 << 30);
        }
      }
    } catch (_) {}
    return 0;
  }
}

class PlayerLaunchArgs {
  const PlayerLaunchArgs({
    required this.contentUri,
    required this.title,
    this.displayName,
    this.initialDurationMs = 0,
    this.searchPositionMs,
    this.folderId,
    this.folderName,
    this.isVaultPlayback = false,
    this.playlistVideos = const [],
    this.isSequentialQueue = false,
    this.folderPresets,
  });

  final String contentUri;
  final String title;
  final String? displayName;
  final int initialDurationMs;
  final int? searchPositionMs;
  final String? folderId;
  final String? folderName;
  final bool isVaultPlayback;
  final List<VideoItem> playlistVideos;
  final bool isSequentialQueue;
  final FolderExtraConfig? folderPresets;
}

class PlayerUiState {
  const PlayerUiState({
    required this.title,
    required this.contentUri,
    this.isPlaying = false,
    this.isEnded = false,
    this.isBuffering = false,
    this.positionMs = 0,
    this.durationMs = 0,
    this.playbackSpeed = 1.0,
    this.holdSpeed = AppConstants.defaultHoldSpeed,
    this.isHoldFastForward = false,
    this.skipBackwardSeconds = AppConstants.defaultSkipBackwardSeconds,
    this.skipForwardSeconds = AppConstants.defaultSkipForwardSeconds,
    this.smartRewindEnabled = true,
    this.volumeBoostEnabled = true,
    this.brightnessLevel = 0.65,
    this.volumePercent = 70,
    this.isMuted = false,
    this.zoomScale = 1.0,
    this.panX = 0.0,
    this.panY = 0.0,
    this.lockMode = LockMode.unlocked,
    this.actionBarButtons = PlayerActionButton.defaultOrder,
    this.activeGestureHud,
    this.isInPipMode = false,
    this.isBackgroundAudioActive = false,
    this.resizeMode = VideoResizeMode.fit,
    this.decoderMode = DecoderMode.autoHwPlus,
    this.controlsVisible = true,
    this.activeSkipBurst,
    this.resumePromptPositionMs,
    this.skipPickerDirection,
    this.showSpeedSheet = false,
    this.showRemainingTime = false,
    this.audioSubSheetTab,
    this.activeSubtitleText,
    this.secondarySubtitleText,
    this.embeddedSubtitleText,
    this.externalSubtitleLabel,
    this.externalSubtitleCharset,
    this.secondarySubtitleLabel,
    this.secondarySubtitleCharset,
    this.subtitleDelayMs = 0,
    this.subtitleFontSizeSp = 20.0,
    this.subtitleColorHex = 0xFFFFFFFF,
    this.subtitleBgOpacity = 0.55,
    this.audioSoundMode = AudioSoundMode.standard,
    this.skipSilenceEnabled = false,
    this.isSkippingSilenceActive = false,
    this.audioOutputName = 'Speaker',
    this.bluetoothDelayMs = 0,
    this.embeddedAudioTracks = const [],
    this.embeddedSubtitleTracks = const [],
    this.nightVisualFilter = false,
    this.flipMode = FlipMode.none,
    this.abRepeat = const ABRepeatState(),
    this.sleepTimerMode = const SleepTimerOff(),
    this.sleepTimerFadeOut = true,
    this.bookmarks = const [],
    this.chapters = const [],
    this.powerToolsTab,
    this.showStatsSheet = false,
    this.forceSdr = false,
    this.telemetry = const PlaybackTelemetry(),
    this.lastScreenshotFeedback,
    this.isExportingClip = false,
    this.activeClipExportId,
    this.clipExportProgressPercent = 0,
    this.clipExportEtaMs = 0,
    this.clipExportStatusText = '',
    this.lastClipExportOutputPath,
    this.lastClipExportStatus,
    this.lastClipExportFormat,
    this.effectiveSkipIntroSec = 0,
    this.nextEpisodeUri,
    this.nextEpisodeTitle,
    this.nextEpisodeDurationMs = 0,
    this.isSequentialQueue = false,
    this.queueIndex = -1,
    this.queueLength = 0,
    this.autoPlayNextEnabled = true,
    this.autoAdvanceRequested = false,
    this.videoWidth = 16,
    this.videoHeight = 9,
    this.hasVideoDimensions = false,
    this.batteryPercent,
    this.errorMessage,
    this.isStorageDisconnected = false,
    this.transientNotice,
    this.isVaultPlayback = false,
    this.leftVerticalSwipe = PlayerGestureDefaults.leftVertical,
    this.rightVerticalSwipe = PlayerGestureDefaults.rightVertical,
    this.horizontalSwipe = PlayerGestureDefaults.horizontal,
    this.doubleTapSeekEnabled = PlayerGestureDefaults.doubleTapSeekEnabled,
    this.pinchZoomEnabled = PlayerGestureDefaults.pinchZoomEnabled,
    this.longPressSpeedEnabled = PlayerGestureDefaults.longPressSpeedEnabled,
  });

  final String title;
  final String contentUri;
  final bool isPlaying;
  final bool isEnded;
  final bool isBuffering;
  final int positionMs;
  final int durationMs;
  final double playbackSpeed;
  final double holdSpeed;
  final bool isHoldFastForward;
  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final bool smartRewindEnabled;
  final bool volumeBoostEnabled;
  final double brightnessLevel;
  final int volumePercent;
  final bool isMuted;
  final double zoomScale;
  final double panX;
  final double panY;
  final LockMode lockMode;
  final List<PlayerActionButton> actionBarButtons;
  final GestureHudState? activeGestureHud;
  final bool isInPipMode;
  final bool isBackgroundAudioActive;
  final VideoResizeMode resizeMode;
  final DecoderMode decoderMode;
  final bool controlsVisible;
  final SkipBurstState? activeSkipBurst;
  final int? resumePromptPositionMs;
  final SkipDirection? skipPickerDirection;
  final bool showSpeedSheet;
  final bool showRemainingTime;
  final int? audioSubSheetTab;
  final String? activeSubtitleText;
  final String? secondarySubtitleText;
  final String? embeddedSubtitleText;
  final String? externalSubtitleLabel;
  final String? externalSubtitleCharset;
  final String? secondarySubtitleLabel;
  final String? secondarySubtitleCharset;
  final int subtitleDelayMs;
  final double subtitleFontSizeSp;
  final int subtitleColorHex;
  final double subtitleBgOpacity;
  final AudioSoundMode audioSoundMode;
  final bool skipSilenceEnabled;
  final bool isSkippingSilenceActive;
  final String audioOutputName;
  final int bluetoothDelayMs;
  final List<MediaTrackOption> embeddedAudioTracks;
  final List<MediaTrackOption> embeddedSubtitleTracks;
  final bool nightVisualFilter;
  final FlipMode flipMode;
  final ABRepeatState abRepeat;
  final SleepTimerMode sleepTimerMode;
  final bool sleepTimerFadeOut;
  final List<VideoBookmark> bookmarks;
  final List<VideoChapter> chapters;
  final int? powerToolsTab;
  final bool showStatsSheet;
  final bool forceSdr;
  final PlaybackTelemetry telemetry;
  final ScreenshotFeedback? lastScreenshotFeedback;
  final bool isExportingClip;
  final String? activeClipExportId;
  final int clipExportProgressPercent;
  final int clipExportEtaMs;
  final String clipExportStatusText;
  final String? lastClipExportOutputPath;
  final ClipExportStatus? lastClipExportStatus;
  final ClipExportFormat? lastClipExportFormat;
  final int effectiveSkipIntroSec;
  final String? nextEpisodeUri;
  final String? nextEpisodeTitle;
  final int nextEpisodeDurationMs;
  final bool isSequentialQueue;
  final int queueIndex;
  final int queueLength;
  final bool autoPlayNextEnabled;
  final bool autoAdvanceRequested;
  final int videoWidth;
  final int videoHeight;
  final bool hasVideoDimensions;
  final int? batteryPercent;
  final String? errorMessage;
  final bool isStorageDisconnected;
  final String? transientNotice;
  final bool isVaultPlayback;
  final VerticalSwipeAction leftVerticalSwipe;
  final VerticalSwipeAction rightVerticalSwipe;
  final HorizontalSwipeAction horizontalSwipe;
  final bool doubleTapSeekEnabled;
  final bool pinchZoomEnabled;
  final bool longPressSpeedEnabled;

  bool get isLocked => lockMode != LockMode.unlocked;

  PlayerUiState copyWith({
    String? title,
    String? contentUri,
    bool? isPlaying,
    bool? isEnded,
    bool? isBuffering,
    int? positionMs,
    int? durationMs,
    double? playbackSpeed,
    double? holdSpeed,
    bool? isHoldFastForward,
    int? skipBackwardSeconds,
    int? skipForwardSeconds,
    bool? smartRewindEnabled,
    bool? volumeBoostEnabled,
    double? brightnessLevel,
    int? volumePercent,
    bool? isMuted,
    double? zoomScale,
    double? panX,
    double? panY,
    LockMode? lockMode,
    List<PlayerActionButton>? actionBarButtons,
    GestureHudState? activeGestureHud,
    bool clearGestureHud = false,
    bool? isInPipMode,
    bool? isBackgroundAudioActive,
    VideoResizeMode? resizeMode,
    DecoderMode? decoderMode,
    bool? controlsVisible,
    SkipBurstState? activeSkipBurst,
    bool clearSkipBurst = false,
    int? resumePromptPositionMs,
    bool clearResumePrompt = false,
    SkipDirection? skipPickerDirection,
    bool clearSkipPicker = false,
    bool? showSpeedSheet,
    bool? showRemainingTime,
    int? audioSubSheetTab,
    bool clearAudioSubSheet = false,
    String? activeSubtitleText,
    bool clearActiveSubtitle = false,
    String? secondarySubtitleText,
    bool clearSecondarySubtitle = false,
    String? embeddedSubtitleText,
    bool clearEmbeddedSubtitle = false,
    String? externalSubtitleLabel,
    String? externalSubtitleCharset,
    bool clearExternalSubtitle = false,
    String? secondarySubtitleLabel,
    String? secondarySubtitleCharset,
    bool clearSecondarySubMeta = false,
    int? subtitleDelayMs,
    double? subtitleFontSizeSp,
    int? subtitleColorHex,
    double? subtitleBgOpacity,
    AudioSoundMode? audioSoundMode,
    bool? skipSilenceEnabled,
    bool? isSkippingSilenceActive,
    String? audioOutputName,
    int? bluetoothDelayMs,
    List<MediaTrackOption>? embeddedAudioTracks,
    List<MediaTrackOption>? embeddedSubtitleTracks,
    bool? nightVisualFilter,
    FlipMode? flipMode,
    ABRepeatState? abRepeat,
    SleepTimerMode? sleepTimerMode,
    bool? sleepTimerFadeOut,
    List<VideoBookmark>? bookmarks,
    List<VideoChapter>? chapters,
    int? powerToolsTab,
    bool clearPowerToolsTab = false,
    bool? showStatsSheet,
    bool? forceSdr,
    PlaybackTelemetry? telemetry,
    ScreenshotFeedback? lastScreenshotFeedback,
    bool clearLastScreenshotFeedback = false,
    bool? isExportingClip,
    String? activeClipExportId,
    bool clearActiveClipExportId = false,
    int? clipExportProgressPercent,
    int? clipExportEtaMs,
    String? clipExportStatusText,
    String? lastClipExportOutputPath,
    bool clearLastClipExportOutputPath = false,
    ClipExportStatus? lastClipExportStatus,
    ClipExportFormat? lastClipExportFormat,
    bool clearLastClipExport = false,
    int? effectiveSkipIntroSec,
    String? nextEpisodeUri,
    String? nextEpisodeTitle,
    int? nextEpisodeDurationMs,
    bool clearNextEpisode = false,
    bool? isSequentialQueue,
    int? queueIndex,
    int? queueLength,
    bool? autoPlayNextEnabled,
    bool? autoAdvanceRequested,
    int? videoWidth,
    int? videoHeight,
    bool? hasVideoDimensions,
    int? batteryPercent,
    String? errorMessage,
    bool? isStorageDisconnected,
    bool clearError = false,
    String? transientNotice,
    bool clearTransientNotice = false,
    VerticalSwipeAction? leftVerticalSwipe,
    VerticalSwipeAction? rightVerticalSwipe,
    HorizontalSwipeAction? horizontalSwipe,
    bool? doubleTapSeekEnabled,
    bool? pinchZoomEnabled,
    bool? longPressSpeedEnabled,
  }) {
    return PlayerUiState(
      title: title ?? this.title,
      contentUri: contentUri ?? this.contentUri,
      isPlaying: isPlaying ?? this.isPlaying,
      isEnded: isEnded ?? this.isEnded,
      isBuffering: isBuffering ?? this.isBuffering,
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      holdSpeed: holdSpeed ?? this.holdSpeed,
      isHoldFastForward: isHoldFastForward ?? this.isHoldFastForward,
      skipBackwardSeconds: skipBackwardSeconds ?? this.skipBackwardSeconds,
      skipForwardSeconds: skipForwardSeconds ?? this.skipForwardSeconds,
      smartRewindEnabled: smartRewindEnabled ?? this.smartRewindEnabled,
      volumeBoostEnabled: volumeBoostEnabled ?? this.volumeBoostEnabled,
      brightnessLevel: brightnessLevel ?? this.brightnessLevel,
      volumePercent: volumePercent ?? this.volumePercent,
      isMuted: isMuted ?? this.isMuted,
      zoomScale: zoomScale ?? this.zoomScale,
      panX: panX ?? this.panX,
      panY: panY ?? this.panY,
      lockMode: lockMode ?? this.lockMode,
      actionBarButtons: actionBarButtons ?? this.actionBarButtons,
      activeGestureHud:
          clearGestureHud ? null : (activeGestureHud ?? this.activeGestureHud),
      isInPipMode: isInPipMode ?? this.isInPipMode,
      isBackgroundAudioActive:
          isBackgroundAudioActive ?? this.isBackgroundAudioActive,
      resizeMode: resizeMode ?? this.resizeMode,
      decoderMode: decoderMode ?? this.decoderMode,
      controlsVisible: controlsVisible ?? this.controlsVisible,
      activeSkipBurst:
          clearSkipBurst ? null : (activeSkipBurst ?? this.activeSkipBurst),
      resumePromptPositionMs: clearResumePrompt
          ? null
          : (resumePromptPositionMs ?? this.resumePromptPositionMs),
      skipPickerDirection: clearSkipPicker
          ? null
          : (skipPickerDirection ?? this.skipPickerDirection),
      showSpeedSheet: showSpeedSheet ?? this.showSpeedSheet,
      showRemainingTime: showRemainingTime ?? this.showRemainingTime,
      audioSubSheetTab: clearAudioSubSheet
          ? null
          : (audioSubSheetTab ?? this.audioSubSheetTab),
      activeSubtitleText: clearActiveSubtitle
          ? null
          : (activeSubtitleText ?? this.activeSubtitleText),
      secondarySubtitleText: clearSecondarySubtitle
          ? null
          : (secondarySubtitleText ?? this.secondarySubtitleText),
      embeddedSubtitleText: clearEmbeddedSubtitle
          ? null
          : (embeddedSubtitleText ?? this.embeddedSubtitleText),
      externalSubtitleLabel: clearExternalSubtitle
          ? null
          : (externalSubtitleLabel ?? this.externalSubtitleLabel),
      externalSubtitleCharset: clearExternalSubtitle
          ? null
          : (externalSubtitleCharset ?? this.externalSubtitleCharset),
      secondarySubtitleLabel: clearSecondarySubMeta
          ? null
          : (secondarySubtitleLabel ?? this.secondarySubtitleLabel),
      secondarySubtitleCharset: clearSecondarySubMeta
          ? null
          : (secondarySubtitleCharset ?? this.secondarySubtitleCharset),
      subtitleDelayMs: subtitleDelayMs ?? this.subtitleDelayMs,
      subtitleFontSizeSp: subtitleFontSizeSp ?? this.subtitleFontSizeSp,
      subtitleColorHex: subtitleColorHex ?? this.subtitleColorHex,
      subtitleBgOpacity: subtitleBgOpacity ?? this.subtitleBgOpacity,
      audioSoundMode: audioSoundMode ?? this.audioSoundMode,
      skipSilenceEnabled: skipSilenceEnabled ?? this.skipSilenceEnabled,
      isSkippingSilenceActive:
          isSkippingSilenceActive ?? this.isSkippingSilenceActive,
      audioOutputName: audioOutputName ?? this.audioOutputName,
      bluetoothDelayMs: bluetoothDelayMs ?? this.bluetoothDelayMs,
      embeddedAudioTracks: embeddedAudioTracks ?? this.embeddedAudioTracks,
      embeddedSubtitleTracks:
          embeddedSubtitleTracks ?? this.embeddedSubtitleTracks,
      nightVisualFilter: nightVisualFilter ?? this.nightVisualFilter,
      flipMode: flipMode ?? this.flipMode,
      abRepeat: abRepeat ?? this.abRepeat,
      sleepTimerMode: sleepTimerMode ?? this.sleepTimerMode,
      sleepTimerFadeOut: sleepTimerFadeOut ?? this.sleepTimerFadeOut,
      bookmarks: bookmarks ?? this.bookmarks,
      chapters: chapters ?? this.chapters,
      powerToolsTab:
          clearPowerToolsTab ? null : (powerToolsTab ?? this.powerToolsTab),
      showStatsSheet: showStatsSheet ?? this.showStatsSheet,
      forceSdr: forceSdr ?? this.forceSdr,
      telemetry: telemetry ?? this.telemetry,
      lastScreenshotFeedback: clearLastScreenshotFeedback
          ? null
          : (lastScreenshotFeedback ?? this.lastScreenshotFeedback),
      isExportingClip: isExportingClip ?? this.isExportingClip,
      activeClipExportId: (clearActiveClipExportId || clearLastClipExport)
          ? null
          : (activeClipExportId ?? this.activeClipExportId),
      clipExportProgressPercent: clearLastClipExport
          ? 0
          : (clipExportProgressPercent ?? this.clipExportProgressPercent),
      clipExportEtaMs: clearLastClipExport
          ? 0
          : (clipExportEtaMs ?? this.clipExportEtaMs),
      clipExportStatusText: clearLastClipExport
          ? ''
          : (clipExportStatusText ?? this.clipExportStatusText),
      lastClipExportOutputPath:
          (clearLastClipExportOutputPath || clearLastClipExport)
              ? null
              : (lastClipExportOutputPath ?? this.lastClipExportOutputPath),
      lastClipExportStatus: clearLastClipExport
          ? null
          : (lastClipExportStatus ?? this.lastClipExportStatus),
      lastClipExportFormat: clearLastClipExport
          ? null
          : (lastClipExportFormat ?? this.lastClipExportFormat),
      effectiveSkipIntroSec:
          effectiveSkipIntroSec ?? this.effectiveSkipIntroSec,
      nextEpisodeUri:
          clearNextEpisode ? null : (nextEpisodeUri ?? this.nextEpisodeUri),
      nextEpisodeTitle:
          clearNextEpisode ? null : (nextEpisodeTitle ?? this.nextEpisodeTitle),
      nextEpisodeDurationMs: clearNextEpisode
          ? 0
          : (nextEpisodeDurationMs ?? this.nextEpisodeDurationMs),
      isSequentialQueue: isSequentialQueue ?? this.isSequentialQueue,
      queueIndex: queueIndex ?? this.queueIndex,
      queueLength: queueLength ?? this.queueLength,
      autoPlayNextEnabled: autoPlayNextEnabled ?? this.autoPlayNextEnabled,
      autoAdvanceRequested: autoAdvanceRequested ?? this.autoAdvanceRequested,
      videoWidth: videoWidth ?? this.videoWidth,
      videoHeight: videoHeight ?? this.videoHeight,
      hasVideoDimensions: hasVideoDimensions ?? this.hasVideoDimensions,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isStorageDisconnected: clearError
          ? false
          : (isStorageDisconnected ?? this.isStorageDisconnected),
      transientNotice: clearTransientNotice
          ? null
          : (transientNotice ?? this.transientNotice),
      isVaultPlayback: isVaultPlayback,
      leftVerticalSwipe: leftVerticalSwipe ?? this.leftVerticalSwipe,
      rightVerticalSwipe: rightVerticalSwipe ?? this.rightVerticalSwipe,
      horizontalSwipe: horizontalSwipe ?? this.horizontalSwipe,
      doubleTapSeekEnabled:
          doubleTapSeekEnabled ?? this.doubleTapSeekEnabled,
      pinchZoomEnabled: pinchZoomEnabled ?? this.pinchZoomEnabled,
      longPressSpeedEnabled:
          longPressSpeedEnabled ?? this.longPressSpeedEnabled,
    );
  }
}

typedef PlayerEngineFactory = PlayerEngineAdapter Function(DecoderMode mode);
