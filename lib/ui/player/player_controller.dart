import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../player/audio/mpv_audio_pipeline.dart';
import '../../player/audio/silence_skip_controller.dart';
import '../../player/engine/player_engine_adapter.dart';
import '../../player/gestures/gesture_math.dart';
import '../../player/gestures/system_hardware_controller.dart';
import '../../player/skip/custom_skip_controller.dart';
import '../../player/subtitle/arabic_subtitle_normalizer.dart';
import '../../player/subtitle/srt_subtitle_parser.dart';
import '../../player/thumbnail/seekbar_thumbnail_cache.dart';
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
    this.folderId,
    this.isVaultPlayback = false,
    this.playlistVideos = const [],
    this.isSequentialQueue = false,
  });

  final String contentUri;
  final String title;
  final String? displayName;
  final int initialDurationMs;
  final String? folderId;
  final bool isVaultPlayback;
  final List<VideoItem> playlistVideos;
  final bool isSequentialQueue;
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
    this.transientNotice,
    this.isVaultPlayback = false,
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
  final String? transientNotice;
  final bool isVaultPlayback;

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
    bool clearError = false,
    String? transientNotice,
    bool clearTransientNotice = false,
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
      transientNotice: clearTransientNotice
          ? null
          : (transientNotice ?? this.transientNotice),
      isVaultPlayback: isVaultPlayback,
    );
  }
}

typedef PlayerEngineFactory = PlayerEngineAdapter Function(DecoderMode mode);

class PlayerController extends ChangeNotifier {
  PlayerController({
    required this.args,
    required OHDataStore dataStore,
    required UserPreferencesNotifier preferencesNotifier,
    required UserPreferences initialPreferences,
    PlayerEngineFactory? engineFactory,
    OHPlatformBridge? platformBridge,
    SystemHardwareController? hardwareController,
    Future<bool> Function()? requestNotificationPermission,
    this.hwFallbackTimeout = const Duration(seconds: 3),
  })  : _store = dataStore,
        _prefsNotifier = preferencesNotifier,
        _currentContentUri = args.contentUri,
        _currentTitle = args.title,
        _currentDisplayName = args.displayName,
        _customEngineFactory = engineFactory,
        _requestNotificationPermission = requestNotificationPermission,
        _bridge = platformBridge ?? OHPlatformBridge(),
        _hardware = hardwareController ??
            (kIsWeb
                ? NoopSystemHardwareController()
                : DeviceSystemHardwareController()),
        _state = PlayerUiState(
          title: args.title,
          contentUri: args.contentUri,
          durationMs: args.initialDurationMs,
          skipBackwardSeconds: initialPreferences.skipBackwardSeconds,
          skipForwardSeconds: initialPreferences.skipForwardSeconds,
          holdSpeed: initialPreferences.holdSpeed,
          smartRewindEnabled: initialPreferences.smartRewindOnResume,
          volumeBoostEnabled: initialPreferences.volumeBoostEnabled,
          actionBarButtons: initialPreferences.actionBarButtons,
          subtitleFontSizeSp: initialPreferences.subtitleFontSizeSp,
          subtitleColorHex: initialPreferences.subtitleColorHex,
          subtitleBgOpacity: initialPreferences.subtitleBgOpacity,
          audioSoundMode: initialPreferences.audioSoundMode,
          skipSilenceEnabled: initialPreferences.skipSilenceEnabled,
          nightVisualFilter: initialPreferences.nightVisualFilter,
          forceSdr: initialPreferences.forceSdr,
          sleepTimerFadeOut: initialPreferences.sleepTimerFadeOut,
          isSequentialQueue: args.isSequentialQueue,
          queueLength: args.isSequentialQueue ? args.playlistVideos.length : 0,
          autoPlayNextEnabled: initialPreferences.autoPlayNext,
          isVaultPlayback: args.isVaultPlayback,
        );

  final PlayerLaunchArgs args;
  final Duration hwFallbackTimeout;
  final OHDataStore _store;
  final UserPreferencesNotifier _prefsNotifier;
  final PlayerEngineFactory? _customEngineFactory;
  final Future<bool> Function()? _requestNotificationPermission;
  bool _isAndroidEmulator = false;
  bool _historyLoaded = false;
  int _displayRefreshRateHz = 60;
  final OHPlatformBridge _bridge;
  final SystemHardwareController _hardware;
  final CustomSkipController _skipController = CustomSkipController();
  final SilenceSkipController _silenceController = SilenceSkipController();
  String? _silenceAnalysisId;
  String? _analyzedSilenceKey;
  int _activeAudioTrackIndex = 1;
  Timer? _silenceExitTimer;
  late final SeekbarThumbnailCache thumbnailCache =
      SeekbarThumbnailCache(bridge: _bridge);

  String _currentContentUri;
  String _currentTitle;
  String? _currentDisplayName;
  bool _chaptersRetryAttempted = false;
  bool _isScrubbing = false;
  bool _isRequestingPermission = false;
  bool _isSleepFading = false;
  int _lastPositionNotifyMs = -1;
  int _lastNotifiedSec = -1;
  int _engineGen = 0;
  int? _pendingSeekTargetMs;
  DateTime? _pendingSeekGuardUntil;
  late final String _secureToken = 'vault_player_${identityHashCode(this)}';
  bool _hasAutoFallbackToSw = false;
  int _watchdogBaselinePosMs = 0;

  PlayerUiState _state;
  PlayerUiState get state => _state;

  PlayerEngineAdapter? _engine;
  PlayerEngineAdapter? get engine => _engine;

  String _resolvedUri = '';
  bool _disposed = false;
  bool _brightnessModified = false;
  int _preMuteVolumePercent = 70;
  DateTime? _pausedAt;
  List<SubtitleCue> _parsedExternalCues = const [];
  List<SubtitleCue> _parsedSecondaryCues = const [];

  Timer? _hwFallbackWatchdog;
  Timer? _bufferingDebounceTimer;
  Timer? _burstClearTimer;
  Timer? _hudClearTimer;
  Timer? _noticeTimer;
  Timer? _controlsHideTimer;
  Timer? _resumeToastTimer;
  Timer? _autoSaveTimer;
  Timer? _batteryTimer;
  Timer? _oneSecondTimer;

  StreamSubscription<Map<String, dynamic>>? _eventSub;
  StreamSubscription<List<VideoBookmark>>? _bookmarksSub;
  final List<StreamSubscription<dynamic>> _subs = [];

  PlayerEngineAdapter _createEngineForMode(DecoderMode mode) {
    final custom = _customEngineFactory;
    if (custom != null) return custom(mode);
    if (kIsWeb || _currentContentUri.startsWith('qa://')) {
      return QaPreviewPlayerEngineAdapter(
        initialDuration: Duration(
          milliseconds:
              args.initialDurationMs > 0 ? args.initialDurationMs : 25000,
        ),
      );
    }
    return MpvPlayerEngineAdapter(
      initialDecoder: mode,
      useMediaCodecEmbed: _isAndroidEmulator && mode != DecoderMode.software,
    );
  }

  Future<void> init() async {
    _eventSub = _bridge.events.listen(_handlePlatformEvent);
    unawaited(_hardware.setShowSystemVolumeUi(false));
    if (args.isVaultPlayback) {
      unawaited(_bridge.acquireSecureScreen(_secureToken));
    }
    unawaited(_bridge.setHdrMode(forceSdr: _state.forceSdr));

    _bookmarksSub = _store
        .watchBookmarksForVideo(_currentContentUri)
        .listen((rows) {
      if (_disposed) return;
      _state = _state.copyWith(bookmarks: rows);
      notifyListeners();
    });

    if (args.folderId != null && args.folderId!.isNotEmpty) {
      final cfg = await _store.getFolderConfig(args.folderId!);
      final skipSec = cfg?.customSkipIntroSec ?? 0;
      if (skipSec > 0 && !_disposed) {
        _state = _state.copyWith(effectiveSkipIntroSec: skipSec);
      }
    }

    final nextEp = _findNextEpisodeFor(_currentContentUri);
    final qIdx = args.isSequentialQueue
        ? args.playlistVideos.indexWhere(
            (v) => v.contentUri == _currentContentUri,
          )
        : -1;
    if (nextEp != null || qIdx >= 0) {
      _state = _state.copyWith(
        nextEpisodeUri: nextEp?.contentUri,
        nextEpisodeTitle: nextEp?.title,
        nextEpisodeDurationMs: nextEp?.durationMs ?? 0,
        queueIndex: qIdx,
        queueLength: args.isSequentialQueue ? args.playlistVideos.length : 0,
      );
    }

    final initialBrightness = await _hardware.getBrightness();
    final initialVolume = await _hardware.getVolumePercent();
    if (_disposed) return;

    if (initialVolume != null && initialVolume > 0) {
      _preMuteVolumePercent = initialVolume;
    }

    final outputName = await _bridge.getAudioOutputName();
    final btDelay = await _store.getBluetoothDelay(outputName);
    _isAndroidEmulator = await _bridge.isAndroidEmulator();
    try {
      final caps = await _bridge.getDeviceCapabilities();
      if (caps.refreshRateHz > 0) {
        _displayRefreshRateHz = caps.refreshRateHz;
      }
    } catch (_) {}

    _resolvedUri = await _resolvePlayableUri(_currentContentUri);
    int startPosMs = 0;
    double startSpeed = 1.0;
    int startSubDelayMs = 0;

    if (!args.isVaultPlayback) {
      final saved = await _store.getHistory(_currentContentUri);
      if (saved != null) {
        startSpeed = saved.savedSpeed.clamp(0.25, 3.0);
        startSubDelayMs = saved.subtitleDelayMs;
        if (!saved.isCompleted && saved.lastPositionMs > 5000) {
          startPosMs = saved.lastPositionMs;
        }
      }
    }

    if (_disposed) return;
    _historyLoaded = true;

    _state = _state.copyWith(
      playbackSpeed: startSpeed,
      positionMs: startPosMs,
      subtitleDelayMs: startSubDelayMs,
      audioOutputName: outputName,
      bluetoothDelayMs: btDelay,
      brightnessLevel: initialBrightness ?? _state.brightnessLevel,
      volumePercent: initialVolume ?? _state.volumePercent,
      isMuted: initialVolume == 0,
    );
    notifyListeners();

    await _buildAndOpenEngine(
      decoderMode: _state.decoderMode,
      startPositionMs: startPosMs,
      speed: startSpeed,
    );
    _syncAutoPipAndNowPlaying();

    if (_disposed) return;

    if (startPosMs > 5000) {
      _showResumePrompt(startPosMs);
    }

    unawaited(_tryAutoLoadSidecarSubtitle());

    _refreshBattery();
    _batteryTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_disposed) return;
        _refreshBattery();
      },
    );
    _autoSaveTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_disposed) return;
      if (_state.isPlaying) {
        persistHistory();
      }
    });
    _oneSecondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      if (_state.isPlaying && _state.sleepTimerMode is SleepTimerCountdown) {
        final res = SleepTimerController.tick(_state.sleepTimerMode, 1000);
        _state = _state.copyWith(sleepTimerMode: res.mode);
        if (res.shouldPause) {
          _isSleepFading = false;
          unawaited(_engine?.setVolume(_targetEngineVolume()));
          _engine?.pause();
        } else if (_state.sleepTimerFadeOut) {
          final mult = SleepTimerController.computeFadeMultiplier(
            res.mode,
            fadeOutEnabled: true,
          );
          if (mult < 1.0) {
            _isSleepFading = true;
            unawaited(_engine?.setVolume(_targetEngineVolume() * mult));
          }
        }
        notifyListeners();
      }
      if (_state.showStatsSheet) {
        unawaited(_refreshTelemetry());
      }
    });
  }

  void _handlePlatformEvent(Map<String, dynamic> event) {
    if (_disposed) return;
    final type = event['type'];
    if (type == 'pipChanged') {
      setPipMode(event['isInPip'] == true);
    } else if (type == 'silenceIntervals') {
      final id = event['analysisId']?.toString();
      if (id == null || id != _silenceAnalysisId) return;
      final rawList = event['intervals'];
      if (rawList is List) {
        final batch = <SilenceInterval>[];
        for (final entry in rawList) {
          if (entry is List && entry.length >= 2) {
            final start = (entry[0] as num?)?.toInt();
            final end = (entry[1] as num?)?.toInt();
            if (start != null && end != null && end > start) {
              batch.add(SilenceInterval(startMs: start, endMs: end));
            }
          }
        }
        if (batch.isNotEmpty) {
          _silenceController.addIntervals(batch);
          if (_state.isPlaying) {
            _evaluateSkipSilence(_state.positionMs);
          }
        }
      }
    } else if (type == 'remoteCommand') {
      switch (event['command']) {
        case 'play':
          if (!_state.isPlaying) togglePlayPause();
        case 'pause':
          if (_state.isPlaying) togglePlayPause();
        case 'togglePlayPause':
          togglePlayPause();
        case 'skipForward':
          triggerSkip(SkipDirection.forward);
        case 'skipBackward':
          triggerSkip(SkipDirection.backward);
        case 'seekTo':
          final posMs = (event['positionMs'] as num?)?.toInt() ?? 0;
          seekTo(posMs);
        case 'stop':
          _engine?.pause();
          stopBackgroundAudio();
      }
    }
  }

  void syncPreferences(UserPreferences prefs) {
    if (_disposed) return;
    final forceSdrChanged = prefs.forceSdr != _state.forceSdr;
    final soundModeChanged = prefs.audioSoundMode != _state.audioSoundMode;
    final skipSilenceChanged =
        prefs.skipSilenceEnabled != _state.skipSilenceEnabled;
    _state = _state.copyWith(
      skipBackwardSeconds: prefs.skipBackwardSeconds,
      skipForwardSeconds: prefs.skipForwardSeconds,
      holdSpeed: prefs.holdSpeed,
      smartRewindEnabled: prefs.smartRewindOnResume,
      volumeBoostEnabled: prefs.volumeBoostEnabled,
      actionBarButtons: prefs.actionBarButtons,
      subtitleFontSizeSp: prefs.subtitleFontSizeSp,
      subtitleColorHex: prefs.subtitleColorHex,
      subtitleBgOpacity: prefs.subtitleBgOpacity,
      audioSoundMode: prefs.audioSoundMode,
      skipSilenceEnabled: prefs.skipSilenceEnabled,
      nightVisualFilter: prefs.nightVisualFilter,
      forceSdr: prefs.forceSdr,
      sleepTimerFadeOut: prefs.sleepTimerFadeOut,
      autoPlayNextEnabled: prefs.autoPlayNext,
    );
    if (forceSdrChanged) {
      unawaited(_bridge.setHdrMode(forceSdr: prefs.forceSdr));
      unawaited(_applyHdrToneMapping());
    }
    if (soundModeChanged && _engine != null) {
      unawaited(
        MpvAudioPipeline.applySoundMode(_engine!, prefs.audioSoundMode),
      );
    }
    if (skipSilenceChanged) {
      if (prefs.skipSilenceEnabled) {
        _startSilenceAnalysisIfNeeded();
      } else {
        _cancelSilenceAnalysis();
        _exitSilenceSkip(restoreRate: true);
      }
    }
    notifyListeners();
  }

  Future<String> _resolvePlayableUri(String rawUri) async {
    if (!kIsWeb && rawUri.startsWith('ph://')) {
      try {
        final id = rawUri.substring(5);
        final entity = await AssetEntity.fromId(id);
        final file = await entity?.file;
        if (file != null) return file.path;
      } catch (_) {}
    }
    return rawUri;
  }

  VideoItem? _findNextEpisodeFor(String uri) {
    if (args.playlistVideos.isEmpty) return null;
    if (args.isSequentialQueue) {
      final idx = args.playlistVideos.indexWhere((v) => v.contentUri == uri);
      if (idx >= 0 && idx + 1 < args.playlistVideos.length) {
        return args.playlistVideos[idx + 1];
      }
      return null;
    }
    VideoItem? current;
    for (final v in args.playlistVideos) {
      if (v.contentUri == uri) {
        current = v;
        break;
      }
    }
    if (current == null) return null;
    return EpisodeGrouper.findNextEpisode(current, args.playlistVideos);
  }

  Future<bool> playNextEpisode() async {
    final nextUri = _state.nextEpisodeUri;
    final nextTitle = _state.nextEpisodeTitle;
    if (_disposed || nextUri == null || nextTitle == null) return false;

    await persistHistory();
    final nextDur = _state.nextEpisodeDurationMs;

    _hwFallbackWatchdog?.cancel();
    _resumeToastTimer?.cancel();
    _burstClearTimer?.cancel();
    _hudClearTimer?.cancel();
    _cancelSilenceAnalysis();
    _exitSilenceSkip(restoreRate: false);
    _analyzedSilenceKey = null;
    _activeAudioTrackIndex = 1;
    unawaited(_bookmarksSub?.cancel());
    thumbnailCache.clear();
    _parsedExternalCues = const [];
    _parsedSecondaryCues = const [];
    _hasAutoFallbackToSw = false;

    _currentContentUri = nextUri;
    _currentTitle = nextTitle;
    VideoItem? nextItem;
    for (final v in args.playlistVideos) {
      if (v.contentUri == nextUri) {
        nextItem = v;
        break;
      }
    }
    _currentDisplayName = nextItem?.displayName;
    _historyLoaded = false;

    _bookmarksSub = _store
        .watchBookmarksForVideo(_currentContentUri)
        .listen((rows) {
      if (_disposed) return;
      _state = _state.copyWith(bookmarks: rows);
      notifyListeners();
    });

    final following = _findNextEpisodeFor(nextUri);
    final nextQIdx = args.isSequentialQueue
        ? args.playlistVideos.indexWhere((v) => v.contentUri == nextUri)
        : -1;
    _resolvedUri = await _resolvePlayableUri(_currentContentUri);

    int startPosMs = 0;
    double startSpeed = _state.playbackSpeed;
    int startSubDelayMs = 0;
    if (!args.isVaultPlayback) {
      final saved = await _store.getHistory(_currentContentUri);
      if (saved != null) {
        startSpeed = saved.savedSpeed.clamp(0.25, 3.0);
        startSubDelayMs = saved.subtitleDelayMs;
        if (!saved.isCompleted && saved.lastPositionMs > 5000) {
          startPosMs = saved.lastPositionMs;
        }
      }
    }
    if (_disposed) return false;
    _historyLoaded = true;

    _state = _state.copyWith(
      title: _currentTitle,
      contentUri: _currentContentUri,
      positionMs: startPosMs,
      durationMs: nextDur,
      playbackSpeed: startSpeed,
      subtitleDelayMs: startSubDelayMs,
      isEnded: false,
      autoAdvanceRequested: false,
      clearError: true,
      clearResumePrompt: true,
      clearExternalSubtitle: true,
      clearSecondarySubMeta: true,
      clearActiveSubtitle: true,
      clearSecondarySubtitle: true,
      clearEmbeddedSubtitle: true,
      clearLastScreenshotFeedback: true,
      clearLastClipExport: true,
      abRepeat: const ABRepeatState(),
      bookmarks: const [],
      chapters: const [],
      hasVideoDimensions: false,
      nextEpisodeUri: following?.contentUri,
      nextEpisodeTitle: following?.title,
      nextEpisodeDurationMs: following?.durationMs ?? 0,
      clearNextEpisode: following == null,
      queueIndex: nextQIdx,
      queueLength: args.isSequentialQueue ? args.playlistVideos.length : 0,
    );
    notifyListeners();

    await _buildAndOpenEngine(
      decoderMode: _state.decoderMode,
      startPositionMs: startPosMs,
      speed: startSpeed,
    );
    _syncAutoPipAndNowPlaying();

    if (startPosMs > 5000 && !_disposed) {
      _showResumePrompt(startPosMs);
    }
    unawaited(_tryAutoLoadSidecarSubtitle());
    return true;
  }

  Future<void> _buildAndOpenEngine({
    required DecoderMode decoderMode,
    required int startPositionMs,
    required double speed,
  }) async {
    final gen = ++_engineGen;
    _hwFallbackWatchdog?.cancel();
    _chaptersRetryAttempted = false;
    _lastPositionNotifyMs = -1;
    _lastNotifiedSec = -1;
    _pendingSeekTargetMs = null;
    _pendingSeekGuardUntil = null;
    await _disposeEngineOnly();
    if (_disposed || gen != _engineGen) return;

    final engine = _createEngineForMode(decoderMode);
    _engine = engine;

    _subs.add(
      engine.playingStream.listen((playing) {
        if (_disposed || gen != _engineGen) return;
        _state = _state.copyWith(isPlaying: playing);
        if (playing) {
          _pausedAt = null;
          _scheduleControlsAutoHide();
          if (_state.skipSilenceEnabled) {
            _startSilenceAnalysisIfNeeded();
          }
        } else {
          _hwFallbackWatchdog?.cancel();
          _pausedAt = DateTime.now();
          _cancelControlsAutoHide();
          _exitSilenceSkip(restoreRate: false);
          persistHistory();
        }
        _syncAutoPipAndNowPlaying();
        notifyListeners();
      }),
    );

    _subs.add(
      engine.bufferingStream.listen((buffering) {
        if (_disposed) return;
        _bufferingDebounceTimer?.cancel();
        if (buffering) {
          _bufferingDebounceTimer = Timer(
            const Duration(milliseconds: 300),
            () {
              if (_disposed) return;
              _state = _state.copyWith(isBuffering: true);
              notifyListeners();
            },
          );
        } else {
          _state = _state.copyWith(isBuffering: false);
          notifyListeners();
        }
      }),
    );

    _subs.add(
      engine.positionStream.listen((pos) {
        if (_disposed) return;
        final ms = pos.inMilliseconds < 0 ? 0 : pos.inMilliseconds;
        if (_pendingSeekTargetMs != null && _pendingSeekGuardUntil != null) {
          if (DateTime.now().isBefore(_pendingSeekGuardUntil!)) {
            if ((ms - _pendingSeekTargetMs!).abs() <= 350) {
              _pendingSeekTargetMs = null;
              _pendingSeekGuardUntil = null;
            } else {
              return;
            }
          } else {
            _pendingSeekTargetMs = null;
            _pendingSeekGuardUntil = null;
          }
        }
        final loopBackMs =
            ABRepeatController.shouldLoopBack(_state.abRepeat, ms);
        if (loopBackMs != null) {
          _state = _state.copyWith(positionMs: loopBackMs);
          _pendingSeekTargetMs = loopBackMs;
          _pendingSeekGuardUntil = DateTime.now().add(
            const Duration(milliseconds: 650),
          );
          _refreshSubtitleCuesForPosition(loopBackMs);
          unawaited(engine.seek(Duration(milliseconds: loopBackMs)));
          notifyListeners();
          return;
        }
        if (ms > _watchdogBaselinePosMs) {
          _hwFallbackWatchdog?.cancel();
        }
        _evaluateSkipSilence(ms);
        if (ms == _state.positionMs) return;
        final prevPrimary = _state.activeSubtitleText;
        final prevSecondary = _state.secondarySubtitleText;
        _state = _state.copyWith(positionMs: ms);
        _refreshSubtitleCuesForPosition(ms);
        final subtitleChanged = _state.activeSubtitleText != prevPrimary ||
            _state.secondarySubtitleText != prevSecondary;
        final sec = ms ~/ 1000;
        final shouldNotify = subtitleChanged ||
            _lastPositionNotifyMs < 0 ||
            (_state.controlsVisible && (ms - _lastPositionNotifyMs).abs() >= 200) ||
            (sec != _lastNotifiedSec);
        if (shouldNotify) {
          _lastPositionNotifyMs = ms;
          _lastNotifiedSec = sec;
          notifyListeners();
        }
      }),
    );

    _subs.add(
      engine.audioTracksStream.listen((tracks) {
        if (_disposed) return;
        _state = _state.copyWith(embeddedAudioTracks: tracks);
        notifyListeners();
      }),
    );

    _subs.add(
      engine.subtitleTracksStream.listen((tracks) {
        if (_disposed) return;
        _state = _state.copyWith(embeddedSubtitleTracks: tracks);
        notifyListeners();
      }),
    );

    _subs.add(
      engine.embeddedSubtitleStream.listen((text) {
        if (_disposed) return;
        _state = _state.copyWith(
          embeddedSubtitleText: text,
          clearEmbeddedSubtitle: text == null,
          activeSubtitleText: _parsedExternalCues.isEmpty
              ? text
              : _state.activeSubtitleText,
          clearActiveSubtitle: _parsedExternalCues.isEmpty && text == null,
        );
        notifyListeners();
      }),
    );

    _subs.add(
      engine.durationStream.listen((dur) {
        if (_disposed) return;
        final ms = dur.inMilliseconds;
        if (ms > 0 && ms != _state.durationMs) {
          _state = _state.copyWith(durationMs: ms);
          notifyListeners();
        }
        if (ms > 0 && _state.chapters.isEmpty && !_chaptersRetryAttempted) {
          _chaptersRetryAttempted = true;
          unawaited(_loadChaptersFromEngine(engine));
        }
      }),
    );

    _subs.add(
      engine.videoSizeStream.listen((size) {
        if (_disposed || size.width <= 0 || size.height <= 0) return;
        _state = _state.copyWith(
          videoWidth: size.width,
          videoHeight: size.height,
          hasVideoDimensions: true,
        );
        _syncAutoPipAndNowPlaying();
        notifyListeners();
      }),
    );

    _subs.add(
      engine.completedStream.listen((completed) {
        if (_disposed || !completed) return;
        final sleepEndPause =
            SleepTimerController.shouldPauseOnVideoEnd(_state.sleepTimerMode);
        if (sleepEndPause) {
          _state = _state.copyWith(sleepTimerMode: const SleepTimerOff());
        }
        persistHistory(forceCompleted: true);
        final shouldAutoAdvance = !sleepEndPause &&
            _state.autoPlayNextEnabled &&
            _state.nextEpisodeUri != null;
        _state = _state.copyWith(
          isPlaying: false,
          isEnded: true,
          controlsVisible: true,
          autoAdvanceRequested: shouldAutoAdvance,
        );
        _syncAutoPipAndNowPlaying();
        notifyListeners();
      }),
    );

    _subs.add(
      engine.errorStream.listen((err) {
        if (_disposed || err.trim().isEmpty) return;
        _hwFallbackWatchdog?.cancel();
    _bufferingDebounceTimer?.cancel();
        _state = _state.copyWith(
          errorMessage: err,
          isBuffering: false,
          controlsVisible: true,
        );
        notifyListeners();
      }),
    );

    try {
      await engine.open(
        _resolvedUri.isNotEmpty ? _resolvedUri : _currentContentUri,
        decoderMode: decoderMode,
        startPosition:
            startPositionMs > 0 ? Duration(milliseconds: startPositionMs) : null,
        speed: speed,
      );
      await _applyAudioPipeline();
      await engine.setVolume(
        _state.isMuted
            ? 0.0
            : (_state.volumePercent > 100
                ? _state.volumePercent.toDouble()
                : 100.0),
      );
      await _applySubtitleDelay();
      await _applyHdrToneMapping();
      await _loadChaptersFromEngine(engine);
      if (_state.skipSilenceEnabled) {
        _startSilenceAnalysisIfNeeded();
      }
      if (!_disposed) {
        _state = _state.copyWith(clearError: true);
        notifyListeners();
        final skipQaDefault = _currentContentUri.startsWith('qa://') &&
            hwFallbackTimeout == const Duration(seconds: 3);
        if (decoderMode != DecoderMode.software &&
            !_hasAutoFallbackToSw &&
            !skipQaDefault) {
          _watchdogBaselinePosMs = startPositionMs;
          _hwFallbackWatchdog?.cancel();
          _hwFallbackWatchdog = Timer(hwFallbackTimeout, () async {
            if (_disposed ||
                !_state.isPlaying ||
                _state.durationMs <= 0 ||
                _state.positionMs != _watchdogBaselinePosMs ||
                _state.errorMessage != null ||
                _state.decoderMode == DecoderMode.software) {
              return;
            }
            _hasAutoFallbackToSw = true;
            _state = _state.copyWith(
              decoderMode: DecoderMode.software,
              clearError: true,
            );
            notifyListeners();
            await _buildAndOpenEngine(
              decoderMode: DecoderMode.software,
              startPositionMs: _watchdogBaselinePosMs,
              speed: _state.playbackSpeed,
            );
          });
        }
      }
    } catch (e) {
      if (!_disposed) {
        _state = _state.copyWith(
          errorMessage: e.toString(),
          isBuffering: false,
          controlsVisible: true,
        );
        notifyListeners();
      }
    }
  }

  Future<void> _disposeEngineOnly() async {
    _hwFallbackWatchdog?.cancel();
    final old = _engine;
    _engine = null;
    final subsToCancel = List<StreamSubscription<dynamic>>.of(_subs);
    _subs.clear();
    if (old != null) {
      unawaited(old.dispose().catchError((_) {}));
    }
    for (final s in subsToCancel) {
      unawaited(s.cancel());
    }
  }

  void _syncAutoPipAndNowPlaying() {
    if (args.isVaultPlayback) return;
    final autoPip = _state.isPlaying && !_state.isBackgroundAudioActive;
    unawaited(
      _bridge.setAutoPip(
        enabled: autoPip,
        aspectWidth: _state.videoWidth,
        aspectHeight: _state.videoHeight,
      ),
    );
    if (_state.isBackgroundAudioActive) {
      unawaited(
        _bridge.updateNowPlaying(
          title: _state.title,
          isPlaying: _state.isPlaying,
          positionMs: _state.positionMs,
          durationMs: _state.durationMs,
        ),
      );
    }
  }

  void toggleControlsVisibility() {
    final next = !_state.controlsVisible;
    _state = _state.copyWith(controlsVisible: next);
    if (next && !_state.isLocked) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_state.isLocked) return;
    final engine = _engine;
    if (engine == null) return;
    if (_state.isEnded) {
      _state = _state.copyWith(
        isEnded: false,
        autoAdvanceRequested: false,
        positionMs: 0,
      );
      await engine.seek(Duration.zero);
      await engine.setRate(_state.playbackSpeed);
      await engine.play();
      notifyListeners();
      return;
    }
    if (_state.isPlaying) {
      await engine.pause();
    } else {
      final pausedAt = _pausedAt;
      if (pausedAt != null) {
        final elapsedMs = DateTime.now().difference(pausedAt).inMilliseconds;
        final rewindTarget = _skipController.computeSmartRewindTarget(
          currentPositionMs: _state.positionMs,
          pausedDurationMs: elapsedMs,
          enabled: _state.smartRewindEnabled,
        );
        if (rewindTarget != null) {
          await engine.seek(Duration(milliseconds: rewindTarget));
          _state = _state.copyWith(positionMs: rewindTarget);
        }
      }
      await engine.setRate(_state.playbackSpeed);
      if (_disposed) return;
      await engine.play();
    }
    if (_disposed) return;
    notifyListeners();
  }

  Future<void> triggerSkip(SkipDirection direction) async {
    if (_state.isLocked) return;
    final engine = _engine;
    if (engine == null) return;
    _exitSilenceSkip(restoreRate: true);
    final burst = _skipController.computeSkip(
      direction: direction,
      currentPositionMs: _state.positionMs,
      durationMs: _state.durationMs,
      backwardSeconds: _state.skipBackwardSeconds,
      forwardSeconds: _state.skipForwardSeconds,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    _state = _state.copyWith(
      positionMs: burst.targetPositionMs,
      activeSkipBurst: burst,
      isEnded: false,
    );
    _pendingSeekTargetMs = burst.targetPositionMs;
    _pendingSeekGuardUntil = DateTime.now().add(
      const Duration(milliseconds: 650),
    );
    _lastPositionNotifyMs = -1;
    _lastNotifiedSec = -1;
    _syncAutoPipAndNowPlaying();
    notifyListeners();
    await engine.seek(Duration(milliseconds: burst.targetPositionMs));

    _burstClearTimer?.cancel();
    _burstClearTimer = Timer(const Duration(milliseconds: 950), () {
      if (_disposed) return;
      _skipController.resetBurst();
      _state = _state.copyWith(clearSkipBurst: true);
      notifyListeners();
    });

    if (_state.controlsVisible) _scheduleControlsAutoHide();
  }

  Future<void> seekTo(int positionMs) async {
    _exitSilenceSkip(restoreRate: true);
    final dur = _state.durationMs;
    final clamped = dur > 0
        ? positionMs.clamp(0, dur)
        : (positionMs < 0 ? 0 : positionMs);
    _state = _state.copyWith(positionMs: clamped, isEnded: false);
    _pendingSeekTargetMs = clamped;
    _pendingSeekGuardUntil = DateTime.now().add(
      const Duration(milliseconds: 650),
    );
    _lastPositionNotifyMs = -1;
    _lastNotifiedSec = -1;
    _syncAutoPipAndNowPlaying();
    notifyListeners();
    await _engine?.seek(Duration(milliseconds: clamped));
    _scheduleControlsAutoHide();
  }

  Future<void> startOver() async {
    _state = _state.copyWith(clearResumePrompt: true, isEnded: false);
    await seekTo(0);
    await persistHistory(forceCompleted: false);
  }

  void setHoldFastForward(bool active) {
    if (_state.isLocked) return;
    if (active) {
      _exitSilenceSkip(restoreRate: false);
    }
    final targetSpeed = active ? _state.holdSpeed : _state.playbackSpeed;
    _state = _state.copyWith(isHoldFastForward: active);
    unawaited(_engine?.setRate(targetSpeed));
    notifyListeners();
  }

  void updateBrightnessGesture(double level) {
    if (_state.isLocked) return;
    final safe =
        level.clamp(GestureMath.minBrightness, GestureMath.maxBrightness);
    _brightnessModified = true;
    unawaited(_hardware.setBrightness(GestureMath.brightnessToWindowValue(safe)));
    _state = _state.copyWith(
      brightnessLevel: safe,
      activeGestureHud: BrightnessHud(safe),
    );
    _scheduleHudClear();
    notifyListeners();
  }

  void updateVolumeGesture(int percent) {
    if (_state.isLocked) return;
    final maxVol = _state.volumeBoostEnabled ? 200 : 100;
    final safe = percent.clamp(0, maxVol);
    if (safe > 0) _preMuteVolumePercent = safe;
    final muted = safe == 0;
    unawaited(_hardware.setVolumePercent(safe.clamp(0, 100)));
    unawaited(
      _engine?.setVolume(
        muted ? 0.0 : (safe > 100 ? safe.toDouble() : 100.0),
      ),
    );
    _state = _state.copyWith(
      volumePercent: safe,
      isMuted: muted,
      activeGestureHud: VolumeHud(safe, isMuted: muted),
    );
    _scheduleHudClear();
    notifyListeners();
  }

  void toggleMute() {
    if (_state.isMuted) {
      updateVolumeGesture(_preMuteVolumePercent < 25 ? 25 : _preMuteVolumePercent);
    } else {
      _preMuteVolumePercent =
          _state.volumePercent < 25 ? 25 : _state.volumePercent;
      unawaited(_engine?.setVolume(0.0));
      unawaited(_hardware.setVolumePercent(0));
      _state = _state.copyWith(
        isMuted: true,
        volumePercent: 0,
        activeGestureHud: const VolumeHud(0, isMuted: true),
      );
      _scheduleHudClear();
      notifyListeners();
    }
  }

  void showHorizontalSeekHud(int targetMs, int deltaMs) {
    if (_state.isLocked) return;
    _state = _state.copyWith(
      activeGestureHud: SeekHud(targetMs: targetMs, deltaMs: deltaMs),
    );
    _scheduleHudClear();
    notifyListeners();
  }

  void updateZoomAndPan(double scale, double panX, double panY) {
    if (_state.isLocked) return;
    final safeScale = GestureMath.clampZoomScale(scale);
    _state = _state.copyWith(
      zoomScale: safeScale,
      panX: safeScale <= 1.0 ? 0.0 : panX,
      panY: safeScale <= 1.0 ? 0.0 : panY,
      activeGestureHud: ZoomHud(safeScale),
    );
    _scheduleHudClear();
    notifyListeners();
  }

  void resetZoomAndPan() {
    _state = _state.copyWith(
      zoomScale: 1.0,
      panX: 0.0,
      panY: 0.0,
      clearGestureHud: true,
    );
    notifyListeners();
  }

  void cycleLockMode() {
    final next = switch (_state.lockMode) {
      LockMode.unlocked => LockMode.touchLock,
      LockMode.touchLock => LockMode.kidsLock,
      LockMode.kidsLock => LockMode.unlocked,
    };
    setLockMode(next);
  }

  void setLockMode(LockMode mode) {
    unawaited(_bridge.setKidsLock(mode == LockMode.kidsLock));
    _state = _state.copyWith(
      lockMode: mode,
      controlsVisible: mode == LockMode.unlocked,
      clearGestureHud: true,
    );
    if (mode == LockMode.unlocked) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  void unlock() => setLockMode(LockMode.unlocked);

  void setPipMode(bool inPip) {
    _state = _state.copyWith(
      isInPipMode: inPip,
      controlsVisible: !inPip,
      clearGestureHud: inPip,
    );
    if (!inPip && !_state.isLocked) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  Future<bool> enterPip() async {
    if (args.isVaultPlayback) return false;
    final res = await _bridge.enterPip(
      aspectWidth: _state.videoWidth,
      aspectHeight: _state.videoHeight,
    );
    return res['supported'] == true;
  }

  Future<void> _ensureNotificationPermission() async {
    _isRequestingPermission = true;
    try {
      if (_requestNotificationPermission != null) {
        await _requestNotificationPermission();
        return;
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final status = await Permission.notification.status;
        if (!status.isGranted) {
          await Permission.notification.request();
        }
      }
    } catch (_) {
    } finally {
      _isRequestingPermission = false;
    }
  }

  Future<void> enterBackgroundAudio() async {
    if (args.isVaultPlayback) return;
    await _ensureNotificationPermission();
    if (_disposed) return;
    _state = _state.copyWith(isBackgroundAudioActive: true);
    notifyListeners();
    unawaited(_bridge.setAutoPip(enabled: false));
    await _bridge.startBackgroundAudio(
      title: _state.title,
      isPlaying: _state.isPlaying,
      positionMs: _state.positionMs,
      durationMs: _state.durationMs,
      moveToBack: true,
    );
  }

  Future<void> stopBackgroundAudio() async {
    _state = _state.copyWith(isBackgroundAudioActive: false);
    _syncAutoPipAndNowPlaying();
    notifyListeners();
    await _bridge.stopBackgroundAudio();
  }

  void onDetachToMiniPlayer() {
    unawaited(_hardware.setShowSystemVolumeUi(true));
    if (_brightnessModified) {
      _brightnessModified = false;
      unawaited(_hardware.resetBrightness());
    }
  }

  void onReattachFromMiniPlayer() {
    unawaited(_hardware.setShowSystemVolumeUi(false));
  }

  void setScrubbing(bool scrubbing) {
    _isScrubbing = scrubbing;
    if (scrubbing) {
      _exitSilenceSkip(restoreRate: true);
      _cancelControlsAutoHide();
    } else {
      _scheduleControlsAutoHide();
    }
  }

  void onAppResumed() {
    if (_state.isBackgroundAudioActive) {
      unawaited(stopBackgroundAudio());
    }
  }

  void onAppPaused() {
    if (!_state.isInPipMode &&
        !_state.isBackgroundAudioActive &&
        !_isRequestingPermission) {
      if (_state.isPlaying) {
        _engine?.pause();
      }
    }
    persistHistory();
  }

  Future<void> toggleNightVisualFilter() async {
    final next = !_state.nightVisualFilter;
    _state = _state.copyWith(nightVisualFilter: next);
    notifyListeners();
    await _prefsNotifier.setNightVisualFilter(next);
  }

  void showTransientNotice(String message) {
    _state = _state.copyWith(transientNotice: message);
    notifyListeners();
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(milliseconds: 2000), () {
      if (_disposed) return;
      _state = _state.copyWith(clearTransientNotice: true);
      notifyListeners();
    });
  }

  void openSkipPicker(SkipDirection? direction) {
    _state = direction == null
        ? _state.copyWith(clearSkipPicker: true, controlsVisible: true)
        : _state.copyWith(
            skipPickerDirection: direction,
            controlsVisible: true,
          );
    if (direction == null) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  Future<void> updateCustomSkipSeconds(
    SkipDirection direction,
    int seconds,
  ) async {
    final safe =
        seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds);
    if (direction == SkipDirection.backward) {
      _state = _state.copyWith(
        skipBackwardSeconds: safe,
        clearSkipPicker: true,
      );
      notifyListeners();
      await _prefsNotifier.setSkipBackwardSeconds(safe);
    } else {
      _state = _state.copyWith(
        skipForwardSeconds: safe,
        clearSkipPicker: true,
      );
      notifyListeners();
      await _prefsNotifier.setSkipForwardSeconds(safe);
    }
    _scheduleControlsAutoHide();
  }

  void setShowSpeedSheet(bool show) {
    _state = _state.copyWith(showSpeedSheet: show, controlsVisible: true);
    if (show) {
      _cancelControlsAutoHide();
    } else {
      _scheduleControlsAutoHide();
    }
    notifyListeners();
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final safe = speed.clamp(0.25, 3.0);
    _exitSilenceSkip(restoreRate: false);
    _state = _state.copyWith(playbackSpeed: safe, showSpeedSheet: false);
    _syncAutoPipAndNowPlaying();
    notifyListeners();
    await _engine?.setRate(safe);
    await persistHistory();
    _scheduleControlsAutoHide();
  }

  void cycleResizeMode() {
    _state = _state.copyWith(resizeMode: _state.resizeMode.next());
    notifyListeners();
    _scheduleControlsAutoHide();
  }

  Future<void> cycleDecoderMode() async {
    final nextMode = _state.decoderMode.next();
    final pos = _state.positionMs;
    final speed = _state.playbackSpeed;
    _state = _state.copyWith(decoderMode: nextMode, clearError: true);
    notifyListeners();
    await _buildAndOpenEngine(
      decoderMode: nextMode,
      startPositionMs: pos,
      speed: speed,
    );
    _scheduleControlsAutoHide();
  }

  Future<void> retryPlayback() async {
    final pos = _state.positionMs;
    final speed = _state.playbackSpeed;
    final mode = _state.decoderMode;
    _state = _state.copyWith(clearError: true, isBuffering: false);
    notifyListeners();
    await _buildAndOpenEngine(
      decoderMode: mode,
      startPositionMs: pos,
      speed: speed,
    );
  }

  void toggleRemainingTime() {
    _state = _state.copyWith(showRemainingTime: !_state.showRemainingTime);
    notifyListeners();
  }

  void openPowerTools(int? tabIndex) {
    _state = tabIndex == null
        ? _state.copyWith(clearPowerToolsTab: true, controlsVisible: true)
        : _state.copyWith(
            powerToolsTab: tabIndex.clamp(0, 2),
            showStatsSheet: false,
            controlsVisible: true,
          );
    if (tabIndex == null) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  void toggleStatsSheet(bool show) {
    _state = _state.copyWith(
      showStatsSheet: show,
      clearPowerToolsTab: show,
      controlsVisible: true,
    );
    if (show) {
      _cancelControlsAutoHide();
      unawaited(_refreshTelemetry());
    } else {
      _scheduleControlsAutoHide();
    }
    notifyListeners();
  }

  Future<void> toggleForceSdr(bool enabled) async {
    _state = _state.copyWith(forceSdr: enabled);
    notifyListeners();
    await _prefsNotifier.setForceSdr(enabled);
    await _bridge.setHdrMode(forceSdr: enabled);
    await _applyHdrToneMapping();
  }

  Future<void> _applyHdrToneMapping() async {
    final engine = _engine;
    if (engine == null) return;
    if (_state.forceSdr) {
      await engine.setMpvProperty('tone-mapping', 'hable');
      await engine.setMpvProperty('target-trc', 'bt.1886');
      await engine.setMpvProperty('hdr-compute-peak', 'no');
    } else {
      await engine.setMpvProperty('tone-mapping', 'auto');
      await engine.setMpvProperty('target-trc', 'auto');
      await engine.setMpvProperty('hdr-compute-peak', 'auto');
    }
  }

  void setAbPointA() {
    _state = _state.copyWith(
      abRepeat: ABRepeatController.setPointA(_state.abRepeat, _state.positionMs),
    );
    notifyListeners();
  }

  void setAbPointB() {
    _state = _state.copyWith(
      abRepeat: ABRepeatController.setPointB(
        _state.abRepeat,
        _state.positionMs,
        durationMs: _state.durationMs,
      ),
    );
    notifyListeners();
  }

  void clearAbRepeat() {
    _state = _state.copyWith(abRepeat: ABRepeatController.clear());
    notifyListeners();
  }

  double _targetEngineVolume() {
    if (_state.isMuted) return 0.0;
    return _state.volumePercent > 100
        ? _state.volumePercent.toDouble()
        : 100.0;
  }

  void _restoreVolumeIfFading() {
    if (_isSleepFading) {
      _isSleepFading = false;
      unawaited(_engine?.setVolume(_targetEngineVolume()));
    }
  }

  void setSleepTimerMinutes(int minutes) {
    _restoreVolumeIfFading();
    _state = _state.copyWith(
      sleepTimerMode: SleepTimerController.startMinutes(minutes),
    );
    notifyListeners();
  }

  void setSleepTimerEndOfVideo() {
    _restoreVolumeIfFading();
    _state = _state.copyWith(
      sleepTimerMode: SleepTimerController.startEndOfVideo(),
    );
    notifyListeners();
  }

  void clearSleepTimer() {
    _restoreVolumeIfFading();
    _state = _state.copyWith(sleepTimerMode: const SleepTimerOff());
    notifyListeners();
  }

  Future<void> toggleSleepTimerFadeOut(bool enabled) async {
    if (!enabled) _restoreVolumeIfFading();
    _state = _state.copyWith(sleepTimerFadeOut: enabled);
    notifyListeners();
    await _prefsNotifier.setSleepTimerFadeOut(enabled);
  }

  void setFlipMode(FlipMode mode) {
    _state = _state.copyWith(flipMode: mode);
    notifyListeners();
  }

  Future<void> captureFrameScreenshot() async {
    if (args.isVaultPlayback || _disposed) return;
    final engine = _engine;
    if (engine == null) return;
    final bytes = await engine.captureScreenshot();
    if (_disposed) return;
    if (bytes == null || bytes.isEmpty) {
      _state = _state.copyWith(
        lastScreenshotFeedback: ScreenshotFeedback.unavailable,
      );
      notifyListeners();
      return;
    }
    if (kIsWeb) {
      _state = _state.copyWith(
        lastScreenshotFeedback: ScreenshotFeedback.captured,
      );
      notifyListeners();
      return;
    }
    try {
      var albumGranted =
          await Gal.hasAccess(toAlbum: true) || await Gal.requestAccess(toAlbum: true);
      if (_disposed) return;
      var saveGranted = albumGranted;
      if (!albumGranted) {
        saveGranted =
            await Gal.hasAccess(toAlbum: false) || await Gal.requestAccess(toAlbum: false);
        if (_disposed) return;
      }
      if (!saveGranted) {
        _state = _state.copyWith(
          lastScreenshotFeedback: ScreenshotFeedback.permissionDenied,
        );
        notifyListeners();
        return;
      }
      await Gal.putImageBytes(
        bytes,
        album: albumGranted ? 'OH Player' : null,
        name: 'OHPlayer_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (_disposed) return;
      _state = _state.copyWith(
        lastScreenshotFeedback: ScreenshotFeedback.saved,
      );
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _state = _state.copyWith(
        lastScreenshotFeedback: ScreenshotFeedback.failed,
      );
      notifyListeners();
    }
  }

  Future<void> exportClip({
    required ClipExportFormat format,
    int durationSec = 5,
  }) async {
    if (args.isVaultPlayback || _state.isExportingClip || _disposed) return;
    _state = _state.copyWith(
      isExportingClip: true,
      lastClipExportStatus: ClipExportStatus.exporting,
      lastClipExportFormat: format,
    );
    notifyListeners();

    if (kIsWeb) {
      _state = _state.copyWith(
        isExportingClip: false,
        lastClipExportStatus: ClipExportStatus.saved,
        lastClipExportFormat: format,
      );
      notifyListeners();
      return;
    }

    File? tempFile;
    try {
      var albumGranted =
          await Gal.hasAccess(toAlbum: true) || await Gal.requestAccess(toAlbum: true);
      var saveGranted = albumGranted;
      if (!albumGranted) {
        saveGranted =
            await Gal.hasAccess(toAlbum: false) || await Gal.requestAccess(toAlbum: false);
      }
      if (!saveGranted) {
        if (_disposed) return;
        _state = _state.copyWith(
          isExportingClip: false,
          lastClipExportStatus: ClipExportStatus.permissionDenied,
          lastClipExportFormat: format,
        );
        notifyListeners();
        return;
      }

      final range = ClipExportService.computeRange(
        positionMs: _state.positionMs,
        durationMs: _state.durationMs,
        abPointAMs: _state.abRepeat.pointAMs,
        abPointBMs: _state.abRepeat.pointBMs,
        fallbackDurationMs: durationSec * 1000,
        maxDurationMs: format == ClipExportFormat.gif
            ? ClipExportService.maxGifDurationMs
            : ClipExportService.maxMp4DurationMs,
      );

      final tmpDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final sourceUri =
          _resolvedUri.isNotEmpty ? _resolvedUri : _currentContentUri;

      if (format == ClipExportFormat.mp4) {
        final outPath = p.join(tmpDir.path, 'OHPlayer_clip_$ts.mp4');
        tempFile = File(outPath);
        final savedPath = await _bridge.trimVideoClip(
          uri: sourceUri,
          startMs: range.startMs,
          endMs: range.endMs,
          outputPath: outPath,
        );
        if (savedPath == null || !await File(savedPath).exists()) {
          if (_disposed) return;
          _state = _state.copyWith(
            isExportingClip: false,
            lastClipExportStatus: ClipExportStatus.unsupported,
            lastClipExportFormat: format,
          );
          notifyListeners();
          return;
        }
        await Gal.putVideo(
          savedPath,
          album: albumGranted ? 'OH Player' : null,
        );
      } else {
        final frames = await _bridge.extractClipFrames(
          uri: sourceUri,
          startMs: range.startMs,
          endMs: range.endMs,
          fps: 8,
          maxWidth: 360,
        );
        if (frames.isEmpty) {
          if (_disposed) return;
          _state = _state.copyWith(
            isExportingClip: false,
            lastClipExportStatus: ClipExportStatus.unsupported,
            lastClipExportFormat: format,
          );
          notifyListeners();
          return;
        }
        final gifBytes = await ClipExportService.encodeGifInIsolate(
          frames,
          fps: 8,
        );
        if (gifBytes == null || gifBytes.isEmpty) {
          if (_disposed) return;
          _state = _state.copyWith(
            isExportingClip: false,
            lastClipExportStatus: ClipExportStatus.failed,
            lastClipExportFormat: format,
          );
          notifyListeners();
          return;
        }
        final outPath = p.join(tmpDir.path, 'OHPlayer_gif_$ts.gif');
        tempFile = File(outPath);
        await tempFile.writeAsBytes(gifBytes, flush: true);
        await Gal.putImage(
          outPath,
          album: albumGranted ? 'OH Player' : null,
        );
      }

      if (!_disposed) {
        _state = _state.copyWith(
          isExportingClip: false,
          lastClipExportStatus: ClipExportStatus.saved,
          lastClipExportFormat: format,
        );
        notifyListeners();
      }
    } catch (_) {
      if (!_disposed) {
        _state = _state.copyWith(
          isExportingClip: false,
          lastClipExportStatus: ClipExportStatus.failed,
          lastClipExportFormat: format,
        );
        notifyListeners();
      }
    } finally {
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
    }
  }

  Future<void> addBookmarkAt(int posMs, String? customLabel) async {
    final label = (customLabel ?? '').trim();
    await _store.addBookmark(
      contentUri: _currentContentUri,
      positionMs: posMs < 0 ? 0 : posMs,
      label: label,
    );
  }

  Future<void> renameBookmark(int id, String newLabel) async {
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty) return;
    await _store.renameBookmark(id, trimmed);
  }

  Future<void> deleteBookmark(int id) async {
    await _store.deleteBookmark(id);
  }

  Future<void> skipIntro() async {
    if (_state.effectiveSkipIntroSec <= 0) return;
    await seekTo(_state.effectiveSkipIntroSec * 1000);
  }

  void consumeAutoAdvance() {
    _state = _state.copyWith(autoAdvanceRequested: false);
    notifyListeners();
  }

  Future<void> _loadChaptersFromEngine(PlayerEngineAdapter engine) async {
    final raw = await engine.getMpvProperty('chapter-list');
    var parsed = ChapterExtractor.parseMpvChapterListJson(
      raw,
      _state.durationMs,
    );
    if (parsed.isEmpty && (kIsWeb || _currentContentUri.startsWith('qa://'))) {
      parsed = ChapterExtractor.buildDemoChapters(_state.durationMs);
    }
    if (!_disposed && parsed.isNotEmpty) {
      _state = _state.copyWith(chapters: parsed);
      notifyListeners();
    }
  }

  Future<void> _refreshTelemetry() async {
    final engine = _engine;
    if (engine == null || _disposed) return;
    final vCodec = (await engine.getMpvProperty('video-codec')) ?? '—';
    final aCodec = (await engine.getMpvProperty('audio-codec')) ?? '—';
    final fpsRaw = (await engine.getMpvProperty('estimated-vf-fps')) ??
        (await engine.getMpvProperty('container-fps'));
    final dropRaw = await engine.getMpvProperty('frame-drop-count');
    final primaries = await engine.getMpvProperty('video-params/primaries');
    final cacheRaw = await engine.getMpvProperty('demuxer-cache-state');

    final videoFps = double.tryParse(fpsRaw ?? '')?.round() ?? 0;
    final drops = int.tryParse(dropRaw ?? '') ?? 0;
    final isHdr = !_state.forceSdr &&
        (primaries?.toLowerCase().contains('bt.2020') ?? false);
    final resStr = _state.hasVideoDimensions
        ? '${_state.videoWidth}×${_state.videoHeight}'
        : '—';
    final cacheKb = PlaybackTelemetry.parseCacheSizeKb(cacheRaw);

    if (!_disposed) {
      _state = _state.copyWith(
        telemetry: PlaybackTelemetry(
          resolution: resStr,
          videoCodec: vCodec.toUpperCase(),
          audioCodec: aCodec.toUpperCase(),
          decoderName: _state.decoderMode.shortLabel,
          refreshRateHz: _displayRefreshRateHz,
          videoFps: videoFps,
          droppedFrames: drops,
          hdrMode: isHdr ? 'HDR10' : 'SDR',
          cacheSizeKb: cacheKb,
        ),
      );
      notifyListeners();
    }
  }

  void openAudioSubSheet(int? tabIndex) {
    _state = tabIndex == null
        ? _state.copyWith(clearAudioSubSheet: true, controlsVisible: true)
        : _state.copyWith(
            audioSubSheetTab: tabIndex.clamp(0, 1),
            controlsVisible: true,
          );
    if (tabIndex == null) {
      _scheduleControlsAutoHide();
    } else {
      _cancelControlsAutoHide();
    }
    notifyListeners();
  }

  Future<void> _tryAutoLoadSidecarSubtitle() async {
    if (kIsWeb || _parsedExternalCues.isNotEmpty) return;
    try {
      final lookupName = (_currentDisplayName?.trim().isNotEmpty == true)
          ? _currentDisplayName!.trim()
          : _currentTitle;
      final matched = await _bridge.findSidecarSubtitle(lookupName);
      if (_disposed || matched == null || _parsedExternalCues.isNotEmpty) {
        return;
      }
      final uri = matched['uri']?.toString();
      final name = matched['name']?.toString() ?? 'Subtitle';
      if (uri == null || uri.isEmpty) return;
      final bytes = await _bridge.readUriBytes(uri);
      if (_disposed || bytes == null || bytes.isEmpty) return;
      await applyExternalSubtitleBytes(bytes, name);
    } catch (_) {}
  }

  Future<void> applyExternalSubtitleBytes(Uint8List bytes, String label) async {
    final normalized = ArabicSubtitleNormalizer.decodeToUtf8(bytes);
    final cues = SrtSubtitleParser.parse(normalized.text);
    _parsedExternalCues = cues;
    await _engine?.selectSubtitleTrack(null);
    _state = _state.copyWith(
      externalSubtitleLabel: label,
      externalSubtitleCharset: normalized.detectedCharset,
    );
    _refreshSubtitleCuesForPosition(_state.positionMs);
    notifyListeners();
  }

  void clearExternalSubtitle() {
    _parsedExternalCues = const [];
    _state = _state.copyWith(
      clearExternalSubtitle: true,
      clearActiveSubtitle: true,
    );
    notifyListeners();
  }

  void applySecondarySubtitleBytes(Uint8List bytes, String label) {
    final normalized = ArabicSubtitleNormalizer.decodeToUtf8(bytes);
    _parsedSecondaryCues = SrtSubtitleParser.parse(normalized.text);
    _state = _state.copyWith(
      secondarySubtitleLabel: label,
      secondarySubtitleCharset: normalized.detectedCharset,
    );
    _refreshSubtitleCuesForPosition(_state.positionMs);
    notifyListeners();
  }

  void clearSecondarySubtitle() {
    _parsedSecondaryCues = const [];
    _state = _state.copyWith(
      clearSecondarySubMeta: true,
      clearSecondarySubtitle: true,
    );
    notifyListeners();
  }

  void adjustSubtitleDelay(int deltaMs) {
    final next = AudioProfileMath.clampSubtitleDelayMs(
      _state.subtitleDelayMs + deltaMs,
    );
    _state = _state.copyWith(subtitleDelayMs: next);
    _refreshSubtitleCuesForPosition(_state.positionMs);
    unawaited(_applySubtitleDelay());
    notifyListeners();
    unawaited(persistHistory());
  }

  void tapToSyncSubtitle() {
    final computed = SrtSubtitleParser.computeTapToSyncDelayMs(
      _parsedExternalCues,
      _state.positionMs,
    );
    if (computed == null) return;
    final clamped = AudioProfileMath.clampSubtitleDelayMs(computed);
    _state = _state.copyWith(subtitleDelayMs: clamped);
    _refreshSubtitleCuesForPosition(_state.positionMs);
    unawaited(_applySubtitleDelay());
    notifyListeners();
    unawaited(persistHistory());
  }

  Future<void> updateSubtitleStyle({
    required double fontSizeSp,
    required int colorHex,
    required double bgOpacity,
  }) async {
    final safeSize = fontSizeSp.clamp(14.0, 36.0);
    final safeOpacity = bgOpacity.clamp(0.0, 0.85);
    _state = _state.copyWith(
      subtitleFontSizeSp: safeSize,
      subtitleColorHex: colorHex,
      subtitleBgOpacity: safeOpacity,
    );
    notifyListeners();
    await _prefsNotifier.setSubtitleStyle(
      fontSizeSp: safeSize,
      colorHex: colorHex,
      bgOpacity: safeOpacity,
    );
  }

  Future<void> selectAudioTrack(String trackId) async {
    _activeAudioTrackIndex = int.tryParse(trackId) ?? 1;
    _analyzedSilenceKey = null;
    await _engine?.selectAudioTrack(trackId);
    if (_state.skipSilenceEnabled) {
      _startSilenceAnalysisIfNeeded();
    }
  }

  Future<void> selectEmbeddedSubtitleTrack(String? trackId) async {
    _parsedExternalCues = const [];
    _state = _state.copyWith(
      clearExternalSubtitle: true,
      clearActiveSubtitle: true,
      clearEmbeddedSubtitle: true,
    );
    notifyListeners();
    await _engine?.selectSubtitleTrack(trackId);
  }

  Future<void> selectAudioSoundMode(AudioSoundMode mode) async {
    _state = _state.copyWith(audioSoundMode: mode);
    notifyListeners();
    final engine = _engine;
    if (engine != null) {
      await MpvAudioPipeline.applySoundMode(engine, mode);
    }
    await _prefsNotifier.setAudioSoundMode(mode);
  }

  Future<void> toggleSkipSilence(bool enabled) async {
    _state = _state.copyWith(skipSilenceEnabled: enabled);
    notifyListeners();
    if (enabled) {
      _startSilenceAnalysisIfNeeded();
    } else {
      _cancelSilenceAnalysis();
      _exitSilenceSkip(restoreRate: true);
    }
    await _prefsNotifier.setSkipSilenceEnabled(enabled);
  }

  Future<void> adjustBluetoothDelay(int deltaMs) async {
    final next = AudioProfileMath.clampBluetoothDelayMs(
      _state.bluetoothDelayMs + deltaMs,
    );
    _state = _state.copyWith(bluetoothDelayMs: next);
    notifyListeners();
    final engine = _engine;
    if (engine != null) {
      await MpvAudioPipeline.applyAudioDelay(engine, next);
    }
    await _store.setBluetoothDelay(_state.audioOutputName, next);
  }

  @visibleForTesting
  void ingestSilenceIntervalsForTest(List<SilenceInterval> intervals) {
    _silenceController.addIntervals(intervals);
    if (_state.isPlaying) {
      _evaluateSkipSilence(_state.positionMs);
    }
  }

  void _startSilenceAnalysisIfNeeded() {
    if (!_state.skipSilenceEnabled || _disposed) {
      _cancelSilenceAnalysis();
      return;
    }
    final targetUri =
        _resolvedUri.isNotEmpty ? _resolvedUri : _currentContentUri;
    if (targetUri.isEmpty) return;
    final key = '$targetUri|$_activeAudioTrackIndex';
    if (_analyzedSilenceKey == key) return;
    _silenceController.clear();
    _cancelSilenceAnalysis();
    final id = 'sil_${DateTime.now().microsecondsSinceEpoch}';
    _silenceAnalysisId = id;
    _analyzedSilenceKey = key;
    unawaited(
      _bridge.startSilenceAnalysis(
        analysisId: id,
        uri: targetUri,
        startFromMs: _state.positionMs,
        audioTrackIndex: _activeAudioTrackIndex,
      ),
    );
  }

  void _cancelSilenceAnalysis() {
    final prev = _silenceAnalysisId;
    _silenceAnalysisId = null;
    _analyzedSilenceKey = null;
    if (prev != null) {
      unawaited(_bridge.cancelSilenceAnalysis(prev));
    }
  }

  void _evaluateSkipSilence(int positionMs) {
    if (!_state.skipSilenceEnabled ||
        !_state.isPlaying ||
        _isScrubbing ||
        _state.isHoldFastForward ||
        _state.isEnded) {
      if (_state.isSkippingSilenceActive) {
        _exitSilenceSkip(restoreRate: !_state.isHoldFastForward);
      }
      return;
    }
    final interval = _silenceController.findContaining(positionMs);
    if (interval != null && (interval.endMs - positionMs) >= 120) {
      final remainingMs = interval.endMs - positionMs;
      final rate = SilenceSkipController.computeSkipRate(
        _state.playbackSpeed,
        remainingMs,
      );
      if (!_state.isSkippingSilenceActive) {
        _state = _state.copyWith(isSkippingSilenceActive: true);
        notifyListeners();
        unawaited(_engine?.setRate(rate));
      }
      final waitMs = (remainingMs / rate).round().clamp(40, 3000);
      _silenceExitTimer?.cancel();
      _silenceExitTimer = Timer(Duration(milliseconds: waitMs), () {
        if (_disposed) return;
        _exitSilenceSkip(restoreRate: true);
      });
    } else if (_state.isSkippingSilenceActive) {
      _exitSilenceSkip(restoreRate: true);
    }
  }

  void _exitSilenceSkip({required bool restoreRate}) {
    _silenceExitTimer?.cancel();
    _silenceExitTimer = null;
    final wasSkipping = _state.isSkippingSilenceActive;
    if (wasSkipping) {
      _state = _state.copyWith(isSkippingSilenceActive: false);
      notifyListeners();
    }
    if (wasSkipping && restoreRate && !_state.isHoldFastForward) {
      unawaited(_engine?.setRate(_state.playbackSpeed));
    }
  }

  Future<void> _applySubtitleDelay() async {
    final engine = _engine;
    if (engine == null) return;
    final delaySec = _state.subtitleDelayMs / 1000.0;
    await engine.setMpvProperty('sub-delay', delaySec.toStringAsFixed(3));
  }

  Future<void> _applyAudioPipeline() async {
    final engine = _engine;
    if (engine == null) return;
    await MpvAudioPipeline.apply(
      engine,
      mode: _state.audioSoundMode,
      skipSilence: _state.skipSilenceEnabled,
      bluetoothDelayMs: _state.bluetoothDelayMs,
    );
  }

  void _refreshSubtitleCuesForPosition(int positionMs) {
    final effectiveDelay = _state.subtitleDelayMs;
    String? primary = _state.embeddedSubtitleText;
    if (_parsedExternalCues.isNotEmpty) {
      final cues = SrtSubtitleParser.findActiveCues(
        _parsedExternalCues,
        positionMs,
        delayMs: effectiveDelay,
      );
      primary = cues.isEmpty ? null : cues.map((c) => c.text).join('\n');
    }
    String? secondary;
    if (_parsedSecondaryCues.isNotEmpty) {
      final cues = SrtSubtitleParser.findActiveCues(
        _parsedSecondaryCues,
        positionMs,
        delayMs: effectiveDelay,
      );
      secondary = cues.isEmpty ? null : cues.map((c) => c.text).join('\n');
    }
    _state = _state.copyWith(
      activeSubtitleText: primary,
      clearActiveSubtitle: primary == null,
      secondarySubtitleText: secondary,
      clearSecondarySubtitle: secondary == null,
    );
  }

  Future<void> persistHistory({bool forceCompleted = false}) async {
    if (args.isVaultPlayback || !_historyLoaded) return;
    final pos = _state.positionMs < 0 ? 0 : _state.positionMs;
    final dur = _state.durationMs;
    final completed = forceCompleted || (dur > 0 && pos / dur >= 0.95);
    await _store.upsertHistory(
      VideoHistoriesCompanion.insert(
        contentUri: _currentContentUri,
        title: _currentTitle,
        lastPositionMs: completed && dur > 0 ? dur : pos,
        durationMs: dur,
        savedSpeed: Value(_state.playbackSpeed),
        subtitleDelayMs: Value(_state.subtitleDelayMs),
        lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
        isCompleted: Value(completed),
      ),
    );
  }

  void _showResumePrompt(int posMs) {
    _state = _state.copyWith(resumePromptPositionMs: posMs);
    notifyListeners();
    _resumeToastTimer?.cancel();
    _resumeToastTimer = Timer(const Duration(milliseconds: 3500), () {
      if (_disposed) return;
      _state = _state.copyWith(clearResumePrompt: true);
      notifyListeners();
    });
  }

  void _scheduleHudClear() {
    _hudClearTimer?.cancel();
    _hudClearTimer = Timer(const Duration(milliseconds: 950), () {
      if (_disposed) return;
      _state = _state.copyWith(clearGestureHud: true);
      notifyListeners();
    });
  }

  void _scheduleControlsAutoHide() {
    _cancelControlsAutoHide();
    if (!_state.isPlaying ||
        _state.isLocked ||
        _isScrubbing ||
        _state.audioSubSheetTab != null ||
        _state.powerToolsTab != null ||
        _state.showStatsSheet ||
        _state.skipPickerDirection != null ||
        _state.showSpeedSheet) {
      return;
    }
    _controlsHideTimer = Timer(const Duration(seconds: 4), () {
      if (_disposed) return;
      _state = _state.copyWith(controlsVisible: false);
      notifyListeners();
    });
  }

  void _cancelControlsAutoHide() {
    _controlsHideTimer?.cancel();
    _controlsHideTimer = null;
  }

  Future<void> _refreshBattery() async {
    if (kIsWeb) return;
    try {
      final level = await Battery().batteryLevel;
      if (!_disposed && level >= 0 && level <= 100) {
        _state = _state.copyWith(batteryPercent: level);
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _hwFallbackWatchdog?.cancel();
    _bufferingDebounceTimer?.cancel();
    _burstClearTimer?.cancel();
    _hudClearTimer?.cancel();
    _noticeTimer?.cancel();
    _controlsHideTimer?.cancel();
    _resumeToastTimer?.cancel();
    _autoSaveTimer?.cancel();
    _batteryTimer?.cancel();
    _oneSecondTimer?.cancel();
    _silenceExitTimer?.cancel();
    _cancelSilenceAnalysis();
    thumbnailCache.clear();
    unawaited(_eventSub?.cancel());
    unawaited(_bookmarksSub?.cancel());
    unawaited(_bridge.setKidsLock(false));
    unawaited(_bridge.setAutoPip(enabled: false));
    if (_state.isBackgroundAudioActive) {
      unawaited(_bridge.stopBackgroundAudio());
    }
    if (args.isVaultPlayback) {
      unawaited(_bridge.releaseSecureScreen(_secureToken));
    }
    unawaited(_hardware.setShowSystemVolumeUi(true));
    if (_brightnessModified) {
      unawaited(_hardware.resetBrightness());
    }
    persistHistory();
    _disposeEngineOnly();
    super.dispose();
  }
}
