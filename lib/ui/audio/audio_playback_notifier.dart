import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/stats/audio_stats_store.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../player/audio/audio_loudness_models.dart';
import '../../player/audio/mpv_audio_pipeline.dart';
import '../../player/audio/silence_skip_controller.dart';
import '../../player/engine/player_engine_adapter.dart';
import '../../player/tools/ab_repeat_controller.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';
import 'audio_queue_models.dart';

export 'audio_queue_models.dart';

String _encodeAudioSessionJson(Map<String, dynamic> payload) =>
    jsonEncode(payload);

enum AudioRepeatMode { off, all, one }

enum AudioSleepTimerMode {
  off,
  minutes15,
  minutes30,
  minutes45,
  minutes60,
  endOfTrack,
  customDuration,
  afterTracks,
}

extension AudioSleepTimerModeX on AudioSleepTimerMode {
  int get durationSeconds => switch (this) {
        AudioSleepTimerMode.off => 0,
        AudioSleepTimerMode.minutes15 => 15 * 60,
        AudioSleepTimerMode.minutes30 => 30 * 60,
        AudioSleepTimerMode.minutes45 => 45 * 60,
        AudioSleepTimerMode.minutes60 => 60 * 60,
        AudioSleepTimerMode.endOfTrack => 0,
        AudioSleepTimerMode.customDuration => 0,
        AudioSleepTimerMode.afterTracks => 0,
      };
}

class AudioStopSignalNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final audioStopSignalProvider =
    NotifierProvider<AudioStopSignalNotifier, int>(AudioStopSignalNotifier.new);

final audioLibraryRefreshSignalProvider =
    NotifierProvider<AudioStopSignalNotifier, int>(AudioStopSignalNotifier.new);

final openAudioTabSignalProvider =
    NotifierProvider<AudioStopSignalNotifier, int>(AudioStopSignalNotifier.new);

class PendingAudioShortcutNotifier extends Notifier<AudioShortcutLaunch?> {
  @override
  AudioShortcutLaunch? build() => null;

  void setPending(AudioShortcutLaunch launch) {
    if (!launch.isEmpty) {
      state = launch;
    }
  }

  void clear() {
    if (state != null) {
      state = null;
    }
  }
}

final pendingAudioShortcutProvider =
    NotifierProvider<PendingAudioShortcutNotifier, AudioShortcutLaunch?>(
  PendingAudioShortcutNotifier.new,
);

class AudioPlaybackState {
  const AudioPlaybackState({
    this.activeTrack,
    this.isPlaying = false,
    this.isCompleted = false,
    this.bgAudioActive = false,
    this.positionMs = 0,
    this.durationMs = 0,
    this.speed = 1.0,
    this.skipBackwardSeconds = 10,
    this.skipForwardSeconds = 10,
    this.queue = const [],
    this.currentIndex = -1,
    this.repeatMode = AudioRepeatMode.off,
    this.shuffleEnabled = false,
    this.sleepTimerMode = AudioSleepTimerMode.off,
    this.sleepRemainingSec = 0,
    this.skipSilenceEnabled = false,
    this.isSkippingSilenceActive = false,
    this.skipSilenceUnsupported = false,
    this.savedSilenceMs = 0,
    this.audioSoundMode = AudioSoundMode.standard,
    this.bluetoothDelayMs = 0,
    this.volumeBoostPercent = 100,
    this.transientNotice,
    this.hasShuffleHistory = false,
    this.hasShuffleRemaining = false,
    this.queues = const [],
    this.activeQueueId = AudioQueueManager.defaultQueueId,
    this.abRepeat = const ABRepeatState(),
    this.pitch = 1.0,
    this.activeFolderSpeedSource = false,
    this.sleepTotalSec = 0,
    this.sleepRemainingTracks = 0,
    this.sleepTargetTracks = 0,
    this.sleepStopAction = SleepTimerStopAction.pausePlayback,
    this.gaplessPlaybackEnabled = true,
    this.crossfadeDurationSec = 0,
    this.isCrossfading = false,
    this.normalizationMode = AudioNormalizationMode.off,
    this.activeTrackGainDb,
    this.isAnalyzingLoudness = false,
  });

  final AudioItem? activeTrack;
  final bool isPlaying;
  final bool isCompleted;
  final bool bgAudioActive;
  final int positionMs;
  final int durationMs;
  final double speed;
  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final List<AudioItem> queue;
  final int currentIndex;
  final AudioRepeatMode repeatMode;
  final bool shuffleEnabled;
  final AudioSleepTimerMode sleepTimerMode;
  final int sleepRemainingSec;
  final bool skipSilenceEnabled;
  final bool isSkippingSilenceActive;
  final bool skipSilenceUnsupported;
  final int savedSilenceMs;
  final AudioSoundMode audioSoundMode;
  final int bluetoothDelayMs;
  final int volumeBoostPercent;
  final String? transientNotice;
  final bool hasShuffleHistory;
  final bool hasShuffleRemaining;

  // R1 Features (1-6)
  final List<AudioQueueEntry> queues;
  final String activeQueueId;
  final ABRepeatState abRepeat;
  final double pitch;
  final bool activeFolderSpeedSource;
  final int sleepTotalSec;
  final int sleepRemainingTracks;
  final int sleepTargetTracks;
  final SleepTimerStopAction sleepStopAction;
  final bool gaplessPlaybackEnabled;
  final int crossfadeDurationSec;
  final bool isCrossfading;
  final AudioNormalizationMode normalizationMode;
  final double? activeTrackGainDb;
  final bool isAnalyzingLoudness;

  bool get hasSleepTimer => sleepTimerMode != AudioSleepTimerMode.off;

  AudioQueueEntry? get activeQueue {
    for (final q in queues) {
      if (q.id == activeQueueId) return q;
    }
    return queues.isEmpty ? null : queues.first;
  }

  bool get hasNext {
    if (queue.isEmpty) return false;
    if (shuffleEnabled && queue.length > 1) {
      if (repeatMode == AudioRepeatMode.all ||
          repeatMode == AudioRepeatMode.one) {
        return true;
      }
      return hasShuffleRemaining;
    }
    if (repeatMode == AudioRepeatMode.all && queue.length > 1) return true;
    return currentIndex >= 0 && currentIndex < queue.length - 1;
  }

  bool get hasPrevious {
    if (queue.isEmpty) return false;
    if (shuffleEnabled && hasShuffleHistory) return true;
    if (repeatMode == AudioRepeatMode.all && queue.length > 1) return true;
    return currentIndex > 0;
  }

  AudioPlaybackState copyWith({
    AudioItem? activeTrack,
    bool clearActiveTrack = false,
    bool? isPlaying,
    bool? isCompleted,
    bool? bgAudioActive,
    int? positionMs,
    int? durationMs,
    double? speed,
    int? skipBackwardSeconds,
    int? skipForwardSeconds,
    List<AudioItem>? queue,
    int? currentIndex,
    AudioRepeatMode? repeatMode,
    bool? shuffleEnabled,
    AudioSleepTimerMode? sleepTimerMode,
    int? sleepRemainingSec,
    bool? skipSilenceEnabled,
    bool? isSkippingSilenceActive,
    bool? skipSilenceUnsupported,
    int? savedSilenceMs,
    AudioSoundMode? audioSoundMode,
    int? bluetoothDelayMs,
    int? volumeBoostPercent,
    String? transientNotice,
    bool clearTransientNotice = false,
    bool? hasShuffleHistory,
    bool? hasShuffleRemaining,
    List<AudioQueueEntry>? queues,
    String? activeQueueId,
    ABRepeatState? abRepeat,
    double? pitch,
    bool? activeFolderSpeedSource,
    int? sleepTotalSec,
    int? sleepRemainingTracks,
    int? sleepTargetTracks,
    SleepTimerStopAction? sleepStopAction,
    bool? gaplessPlaybackEnabled,
    int? crossfadeDurationSec,
    bool? isCrossfading,
    AudioNormalizationMode? normalizationMode,
    double? activeTrackGainDb,
    bool clearActiveTrackGainDb = false,
    bool? isAnalyzingLoudness,
  }) {
    return AudioPlaybackState(
      activeTrack:
          clearActiveTrack ? null : (activeTrack ?? this.activeTrack),
      isPlaying: isPlaying ?? this.isPlaying,
      isCompleted: isCompleted ?? this.isCompleted,
      bgAudioActive: bgAudioActive ?? this.bgAudioActive,
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      speed: speed ?? this.speed,
      skipBackwardSeconds: skipBackwardSeconds ?? this.skipBackwardSeconds,
      skipForwardSeconds: skipForwardSeconds ?? this.skipForwardSeconds,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      repeatMode: repeatMode ?? this.repeatMode,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      sleepTimerMode: sleepTimerMode ?? this.sleepTimerMode,
      sleepRemainingSec: sleepRemainingSec ?? this.sleepRemainingSec,
      skipSilenceEnabled: skipSilenceEnabled ?? this.skipSilenceEnabled,
      isSkippingSilenceActive:
          isSkippingSilenceActive ?? this.isSkippingSilenceActive,
      skipSilenceUnsupported:
          skipSilenceUnsupported ?? this.skipSilenceUnsupported,
      savedSilenceMs: savedSilenceMs ?? this.savedSilenceMs,
      audioSoundMode: audioSoundMode ?? this.audioSoundMode,
      bluetoothDelayMs: bluetoothDelayMs ?? this.bluetoothDelayMs,
      volumeBoostPercent: volumeBoostPercent ?? this.volumeBoostPercent,
      transientNotice: clearTransientNotice
          ? null
          : (transientNotice ?? this.transientNotice),
      hasShuffleHistory: hasShuffleHistory ?? this.hasShuffleHistory,
      hasShuffleRemaining: hasShuffleRemaining ?? this.hasShuffleRemaining,
      queues: queues ?? this.queues,
      activeQueueId: activeQueueId ?? this.activeQueueId,
      abRepeat: abRepeat ?? this.abRepeat,
      pitch: pitch ?? this.pitch,
      activeFolderSpeedSource:
          activeFolderSpeedSource ?? this.activeFolderSpeedSource,
      sleepTotalSec: sleepTotalSec ?? this.sleepTotalSec,
      sleepRemainingTracks: sleepRemainingTracks ?? this.sleepRemainingTracks,
      sleepTargetTracks: sleepTargetTracks ?? this.sleepTargetTracks,
      sleepStopAction: sleepStopAction ?? this.sleepStopAction,
      gaplessPlaybackEnabled:
          gaplessPlaybackEnabled ?? this.gaplessPlaybackEnabled,
      crossfadeDurationSec: crossfadeDurationSec ?? this.crossfadeDurationSec,
      isCrossfading: isCrossfading ?? this.isCrossfading,
      normalizationMode: normalizationMode ?? this.normalizationMode,
      activeTrackGainDb: clearActiveTrackGainDb
          ? null
          : (activeTrackGainDb ?? this.activeTrackGainDb),
      isAnalyzingLoudness: isAnalyzingLoudness ?? this.isAnalyzingLoudness,
    );
  }
}

class AudioPlaybackNotifier extends Notifier<AudioPlaybackState> {
  static const String _persistedSessionKey = AudioQueueManager.legacySessionKey;
  static const String _loudnessCacheKey = 'oh_audio_loudness_cache_v1';
  static const int _maxLoudnessCacheEntries = 500;

  PlayerEngineAdapter? _engine;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<int>? _playlistPosSub;
  StreamSubscription<Map<String, dynamic>>? _eventSub;

  Timer? _sleepTimer;
  Timer? _historyTimer;
  Timer? _silenceExitTimer;
  Timer? _sessionPersistTimer;
  Timer? _noticeTimer;
  Timer? _crossfadeTimer;
  Timer? _listeningTimer;

  PlayerEngineFactory? _lastEngineFactory;

  int _playGen = 0;
  int _engineSessionGen = 0;
  int _silenceGen = 0;
  int _preloadGen = 0;
  int _historyReadyForGen = -1;

  // Multi-queue & session persistence guards
  bool _queuesMutatedByUser = false;
  bool _hasActiveSessionForStorage = true;

  // Persistent engine reuse & gapless preload state
  bool _isReopeningEngine = false;
  int _lastPlaylistIndex = 0;
  String? _preloadedNextUri;
  int? _preloadedNextTrackIndex;
  bool _preloadedNextFromShuffleBag = false;

  // Isolated Cutter segment preview state (never mutates main queue or abRepeat)
  PlayerEngineAdapter? _previewEngine;
  StreamSubscription<Duration>? _previewPosSub;
  StreamSubscription<bool>? _previewCompletedSub;
  Timer? _previewAutoStopTimer;
  int _previewGen = 0;
  bool _isPreviewSegmentActive = false;

  /// Whether an isolated Audio Cutter segment preview is currently playing.
  bool get isPreviewSegmentActive => _isPreviewSegmentActive;

  // Dual-deck crossfade state
  PlayerEngineAdapter? _crossfadeDeckEngine;
  int? _crossfadeTargetIndex;
  AudioItem? _crossfadeTargetTrack;
  double _crossfadeTargetSpeed = 1.0;
  bool _crossfadeTargetFromShuffleBag = false;
  bool _crossfadeTargetFolderSpeedSource = false;
  String? _crossfadeTargetFolderId;
  bool _isWarmingCrossfadeDeck = false;
  int _crossfadeWarmFailedGen = -1;
  int _crossfadeElapsedMs = 0;
  int _crossfadeEffectiveDurationMs = 0;
  final Stopwatch _crossfadeStopwatch = Stopwatch();
  double _deckAFadeMultiplier = 1.0;
  double _deckBFadeMultiplier = 0.0;
  bool _volumeUpdateInFlightA = false;
  bool _volumeUpdateInFlightB = false;

  // Per-folder speed tracking
  String? _lastResolvedFolderId;
  bool _sessionSpeedOverrideInFolder = false;

  // Volume normalization / ReplayGain state + LRU cache
  double _activeRuntimeVolumeDb = 0.0;
  double _appliedPreOpenFallbackDb = 0.0;
  double _activePreampDb = 0.0;
  double _activeFallbackDb = -4.0;
  bool _activePreventClipping = true;
  bool _activeAutoAnalyzeLoudness = true;
  int _inFlightLoudnessGen = -1;
  String? _inFlightLoudnessUri;
  int _completedLoudnessGen = -1;
  String? _completedLoudnessUri;
  bool _loudnessCacheLoaded = false;
  final LinkedHashMap<String, AudioLoudnessInfo> _loudnessCache =
      LinkedHashMap<String, AudioLoudnessInfo>();

  // Local override guards for async initial UserPreferences load
  bool _hasUserAudioSoundModeOverride = false;
  bool _hasUserGaplessOverride = false;
  bool _hasUserCrossfadeOverride = false;
  bool _hasUserPitchOverride = false;
  bool _hasUserSpeedOverride = false;
  bool _hasUserNormOverride = false;
  bool _isSyncingFromPrefsListener = false;

  ValueNotifier<int> _positionNotifier = ValueNotifier<int>(0);
  bool _positionNotifierDisposed = false;
  ValueNotifier<bool> _previewActiveNotifier = ValueNotifier<bool>(false);
  bool _previewActiveNotifierDisposed = false;
  String? _lastNotifActionsSig;
  String? _lastWidgetSyncSig;
  String? _lastNowPlayingSig;
  String? _lastPersistedSessionPayload;
  int _historyTickCounter = 0;

  /// High-frequency playback position ticks (ms) so seekbars/timers update
  /// without rebuilding the entire track list.
  ValueNotifier<int> get positionNotifier => _positionNotifier;

  /// Emits whether an isolated Audio Cutter segment preview is active so the
  /// Cutter sheet resets its Preview/Stop toggle deterministically on auto-stop.
  ValueNotifier<bool> get previewActiveNotifier => _previewActiveNotifier;

  void _setPreviewActive(bool active) {
    _isPreviewSegmentActive = active;
    if (!_previewActiveNotifierDisposed &&
        _previewActiveNotifier.value != active) {
      _previewActiveNotifier.value = active;
    }
  }

  void _setPositionTick(int ms) {
    if (!_positionNotifierDisposed && _positionNotifier.value != ms) {
      _positionNotifier.value = ms;
    }
  }

  bool _disposed = false;
  bool _bgAudioActive = false;
  bool _isNotificationPermRequested = false;
  int? _pendingSeekTargetMs;
  DateTime? _pendingSeekUntil;
  bool _pendingSeekAllowForwardPast = false;
  bool _isTogglingPlayPause = false;

  // Audio Focus & Ducking state
  bool _pausedByTransientFocusLoss = false;
  double _audioFocusDuckMultiplier = 1.0;

  // Sleep Timer state (reusing SleepTimerController with 10s fade-out)
  SleepTimerMode _sleepControllerMode = const SleepTimerOff();
  double _sleepFadeMultiplier = 1.0;

  // Skip Silence state (reusing SilenceSkipController: binary search + smooth ramp)
  final SilenceSkipController _silenceController = SilenceSkipController();
  String? _activeSilenceAnalysisId;
  double _activeSilenceSkipRate = 0.0;
  int _activeSilenceRemainingMs = 0;
  int _activeSilenceIntervalEndMs = -1;
  final Stopwatch _activeSilenceStopwatch = Stopwatch();

  // Listening stats & silence-saved tracking
  int _unflushedListeningSec = 0;
  int _unflushedSavedSilenceMs = 0;
  double _unflushedSavedSilenceFracMs = 0.0;
  late AudioListeningStatsNotifier _statsNotifier;
  bool _lastKnownIncognito = false;
  AudioItem? _lastActiveTrackForStats;

  // Proper Shuffle Bag + Previous History stack
  final List<int> _shuffleBag = <int>[];
  final List<int> _shuffleHistory = <int>[];
  final math.Random _random = math.Random();
  int? _wrapShufflePreviewIndex;
  int? _wrapShufflePreviewFromIndex;
  bool _isLowRamDevice = false;
  bool _deviceCapsProbed = false;

  void _clearShuffleWrapPreview() {
    _wrapShufflePreviewIndex = null;
    _wrapShufflePreviewFromIndex = null;
  }

  int? _resolveWrapShuffleNextIndex(int queueLength, int currentIndex) {
    if (queueLength <= 1) return null;
    final cached = _wrapShufflePreviewIndex;
    if (cached != null &&
        _wrapShufflePreviewFromIndex == currentIndex &&
        cached >= 0 &&
        cached < queueLength &&
        cached != currentIndex) {
      return cached;
    }
    final candidates = <int>[
      for (var i = 0; i < queueLength; i++)
        if (i != currentIndex) i,
    ];
    if (candidates.isEmpty) return null;
    final picked = candidates[_random.nextInt(candidates.length)];
    _wrapShufflePreviewIndex = picked;
    _wrapShufflePreviewFromIndex = currentIndex;
    return picked;
  }

  // Optional test hooks
  @visibleForTesting
  Future<bool> Function()? requestNotificationPermissionOverride;

  @visibleForTesting
  PlayerEngineFactory? crossfadeEngineFactoryOverride;

  late OHPlatformBridge _cachedBridge;
  OHPlatformBridge get _bridge => _cachedBridge;

  @visibleForTesting
  PlayerEngineAdapter? get activeEngineForTest => _engine;

  @visibleForTesting
  PlayerEngineAdapter? get crossfadeDeckForTest => _crossfadeDeckEngine;

  UserPreferences? get _prefsOrNull {
    if (_disposed || !ref.mounted) return null;
    return ref.read(userPreferencesProvider).asData?.value;
  }

  @override
  AudioPlaybackState build() {
    _disposed = false;
    _queuesMutatedByUser = false;
    _hasActiveSessionForStorage = true;
    _lastResolvedFolderId = null;
    _sessionSpeedOverrideInFolder = false;
    _inFlightLoudnessGen = -1;
    _inFlightLoudnessUri = null;
    _completedLoudnessGen = -1;
    _completedLoudnessUri = null;
    _hasUserAudioSoundModeOverride = false;
    _hasUserGaplessOverride = false;
    _hasUserCrossfadeOverride = false;
    _hasUserPitchOverride = false;
    _hasUserSpeedOverride = false;
    _hasUserNormOverride = false;
    _isSyncingFromPrefsListener = false;
    _lastNotifActionsSig = null;
    _lastWidgetSyncSig = null;
    _lastNowPlayingSig = null;
    _historyTickCounter = 0;
    _clearShuffleWrapPreview();

    if (_positionNotifierDisposed) {
      _positionNotifier = ValueNotifier<int>(0);
      _positionNotifierDisposed = false;
    }
    if (_previewActiveNotifierDisposed) {
      _previewActiveNotifier = ValueNotifier<bool>(false);
      _previewActiveNotifierDisposed = false;
    }
    final activePosNotifier = _positionNotifier;
    final activePreviewNotifier = _previewActiveNotifier;
    final bridge = ref.watch(platformBridgeProvider);
    _cachedBridge = bridge;
    _statsNotifier = ref.watch(audioListeningStatsProvider.notifier);
    _lastKnownIncognito = ref.read(extendedMetadataProvider).incognitoMode;
    _unflushedListeningSec = 0;
    _unflushedSavedSilenceMs = 0;
    _unflushedSavedSilenceFracMs = 0.0;
    _lastActiveTrackForStats = null;

    ref.listen<bool>(
      extendedMetadataProvider.select((s) => s.incognitoMode),
      (_, next) {
        _lastKnownIncognito = next;
        if (next) {
          _unflushedListeningSec = 0;
          _unflushedSavedSilenceMs = 0;
          _unflushedSavedSilenceFracMs = 0.0;
        }
      },
    );

    ref.listen<ExtendedMetadataState>(
      extendedMetadataProvider,
      (prev, next) {
        if (_disposed || !ref.mounted) return;
        final uri = state.activeTrack?.contentUri;
        if (uri == null || uri.isEmpty) return;
        final prevMeta = prev?.audioFor(uri);
        final nextMeta = next.audioFor(uri);
        if (prevMeta?.isFavorite != nextMeta.isFavorite ||
            prevMeta?.customCoverPath != nextMeta.customCoverPath) {
          _syncNowPlaying();
        }
      },
    );

    ref.listen<AudioCustomizationState>(
      audioCustomizationProvider,
      (prev, next) {
        if (_disposed || !ref.mounted) return;
        final notifChanged = prev == null ||
            prev.notificationShowFavorite != next.notificationShowFavorite ||
            prev.notificationShowShuffle != next.notificationShowShuffle ||
            prev.notificationShowRepeat != next.notificationShowRepeat;
        if (notifChanged) {
          _syncNotificationAndWidget();
        }
        if (prev == null || !mapEquals(prev.tagOverrides, next.tagOverrides)) {
          applyTagOverridesToActiveAndQueue(next);
        }
      },
    );

    final prefs = _prefsOrNull;
    final initialSoundMode = prefs?.audioSoundMode ?? AudioSoundMode.standard;
    final initialBackSec =
        prefs?.skipBackwardSeconds ?? AppConstants.defaultSkipBackwardSeconds;
    final initialFwdSec =
        prefs?.skipForwardSeconds ?? AppConstants.defaultSkipForwardSeconds;
    final initialGapless = prefs?.gaplessPlaybackEnabled ?? true;
    final initialCrossfade = (prefs?.crossfadeDurationSec ?? 0).clamp(0, 12);
    final initialSpeed =
        (prefs?.defaultAudioSpeed ?? 1.0).clamp(0.25, 3.0).toDouble();
    final initialPitch = (prefs?.audioPitch ?? 1.0).clamp(0.50, 2.0).toDouble();
    final initialNormMode =
        prefs?.audioNormalizationMode ?? AudioNormalizationMode.off;
    _activePreampDb = (prefs?.replayGainPreampDb ?? 0.0).clamp(-15.0, 15.0);
    _activeFallbackDb = (prefs?.replayGainFallbackDb ?? -4.0).clamp(-15.0, 6.0);
    _activePreventClipping = prefs?.replayGainPreventClipping ?? true;
    _activeAutoAnalyzeLoudness = prefs?.autoAnalyzeTrackLoudness ?? true;

    final initialQueues = AudioQueueManager.ensureNonEmpty(
      const [],
      AudioQueueManager.defaultQueueId,
    );

    _eventSub?.cancel();
    _eventSub = bridge.events.listen(_handlePlatformEvent);

    ref.listen<AsyncValue<UserPreferences>>(userPreferencesProvider,
        (previous, next) {
      final p = next.asData?.value;
      if (p == null || _disposed) return;
      final oldPrefs = previous?.asData?.value;

      final oldSkipCfg = oldPrefs?.skipSilenceConfig;
      if (oldSkipCfg != p.skipSilenceConfig &&
          (oldSkipCfg != null || !state.skipSilenceEnabled)) {
        final enabled = oldSkipCfg?.enabled != p.skipSilenceEnabled
            ? p.skipSilenceEnabled
            : state.skipSilenceEnabled;
        _exitSilenceSkip(restoreRate: true);
        _cancelSilenceAnalysis();
        state = state.copyWith(skipSilenceEnabled: enabled);
        final track = state.activeTrack;
        if (enabled && track != null) _startSilenceAnalysisIfNeeded(track);
      }

      syncSkipSeconds(p.skipBackwardSeconds, p.skipForwardSeconds);

      _isSyncingFromPrefsListener = true;
      try {
        final soundChanged = oldPrefs == null
            ? (!_hasUserAudioSoundModeOverride &&
                p.audioSoundMode != state.audioSoundMode)
            : (oldPrefs.audioSoundMode != p.audioSoundMode &&
                p.audioSoundMode != state.audioSoundMode);
        if (soundChanged) {
          unawaited(setAudioSoundMode(p.audioSoundMode, persistPref: false));
        }

        final gaplessChanged = oldPrefs == null
            ? (!_hasUserGaplessOverride &&
                p.gaplessPlaybackEnabled != state.gaplessPlaybackEnabled)
            : (oldPrefs.gaplessPlaybackEnabled != p.gaplessPlaybackEnabled &&
                p.gaplessPlaybackEnabled != state.gaplessPlaybackEnabled);
        if (gaplessChanged) {
          unawaited(
            setGaplessPlaybackEnabled(
              p.gaplessPlaybackEnabled,
              persistPref: false,
            ),
          );
        }

        final clampedCrossfade = p.crossfadeDurationSec.clamp(0, 12);
        final crossfadeChanged = oldPrefs == null
            ? (!_hasUserCrossfadeOverride &&
                clampedCrossfade != state.crossfadeDurationSec)
            : (oldPrefs.crossfadeDurationSec != p.crossfadeDurationSec &&
                clampedCrossfade != state.crossfadeDurationSec);
        if (crossfadeChanged) {
          unawaited(
            setCrossfadeDurationSec(
              clampedCrossfade,
              persistPref: false,
            ),
          );
        }

        final clampedPitch = p.audioPitch.clamp(0.50, 2.0).toDouble();
        final pitchChanged = oldPrefs == null
            ? (!_hasUserPitchOverride &&
                (clampedPitch - state.pitch).abs() >= 0.005)
            : ((oldPrefs.audioPitch - p.audioPitch).abs() >= 0.005 &&
                (clampedPitch - state.pitch).abs() >= 0.005);
        if (pitchChanged) {
          unawaited(setPitch(clampedPitch, persistPref: false));
        }

        final clampedDefaultSpeed = p.defaultAudioSpeed.clamp(0.25, 3.0).toDouble();
        final defaultSpeedChanged = oldPrefs == null
            ? (!_hasUserSpeedOverride &&
                state.activeTrack == null &&
                (clampedDefaultSpeed - state.speed).abs() >= 0.005)
            : (oldPrefs.defaultAudioSpeed != p.defaultAudioSpeed &&
                state.activeTrack == null &&
                !_hasUserSpeedOverride &&
                (clampedDefaultSpeed - state.speed).abs() >= 0.005);
        if (defaultSpeedChanged) {
          state = state.copyWith(speed: clampedDefaultSpeed);
        }

        final normMatchesCurrent =
            p.audioNormalizationMode == state.normalizationMode &&
                (p.replayGainPreampDb.clamp(-15.0, 15.0) - _activePreampDb)
                        .abs() <=
                    0.01 &&
                (p.replayGainFallbackDb.clamp(-15.0, 6.0) - _activeFallbackDb)
                        .abs() <=
                    0.01 &&
                p.replayGainPreventClipping == _activePreventClipping &&
                p.autoAnalyzeTrackLoudness == _activeAutoAnalyzeLoudness;

        final normChanged = oldPrefs == null
            ? (!_hasUserNormOverride && !normMatchesCurrent)
            : ((oldPrefs.audioNormalizationMode != p.audioNormalizationMode ||
                    (oldPrefs.replayGainPreampDb - p.replayGainPreampDb).abs() >
                        0.01 ||
                    (oldPrefs.replayGainFallbackDb - p.replayGainFallbackDb)
                            .abs() >
                        0.01 ||
                    oldPrefs.replayGainPreventClipping !=
                        p.replayGainPreventClipping ||
                    oldPrefs.autoAnalyzeTrackLoudness !=
                        p.autoAnalyzeTrackLoudness) &&
                !normMatchesCurrent);
        if (normChanged) {
          unawaited(_syncNormalizationFromPrefs(p));
        }
      } finally {
        _isSyncingFromPrefsListener = false;
      }
    });

    ref.listen<int>(audioStopSignalProvider, (_, _) {
      if (state.activeTrack != null) {
        unawaited(stopAndClear());
      } else {
        // Invalidate any in-flight cold-start session restoration so a newly
        // launched video never races with a restored audio track.
        _playGen++;
      }
    });

    ref.onDispose(() {
      _disposed = true;
      _listeningTimer?.cancel();
      _listeningTimer = null;
      try {
        _flushAudioListeningStats(forDispose: true);
      } catch (_) {}
      _sleepTimer?.cancel();
      _sleepTimer = null;
      _historyTimer?.cancel();
      _historyTimer = null;
      _silenceExitTimer?.cancel();
      _silenceExitTimer = null;
      _sessionPersistTimer?.cancel();
      _sessionPersistTimer = null;
      _noticeTimer?.cancel();
      _noticeTimer = null;
      _crossfadeTimer?.cancel();
      _crossfadeTimer = null;
      _crossfadeStopwatch.stop();
      _crossfadeStopwatch.reset();
      _activeSilenceStopwatch.stop();
      _activeSilenceStopwatch.reset();
      _cancelSilenceAnalysis();
      _disposePreviewEngine();
      _disposeCrossfadeDeck();
      _eventSub?.cancel();
      _eventSub = null;
      if (!_positionNotifierDisposed &&
          identical(_positionNotifier, activePosNotifier)) {
        _positionNotifierDisposed = true;
        activePosNotifier.dispose();
      }
      if (!_previewActiveNotifierDisposed &&
          identical(_previewActiveNotifier, activePreviewNotifier)) {
        _previewActiveNotifierDisposed = true;
        activePreviewNotifier.dispose();
      }
      if (_bgAudioActive) {
        _bgAudioActive = false;
        unawaited(_bridge.stopBackgroundAudio());
      }
      _disposeEngine();
    });

    // Restore persisted audio queues + active index + position lazily
    Future.microtask(restorePersistedSession);

    return AudioPlaybackState(
      skipBackwardSeconds: initialBackSec,
      skipForwardSeconds: initialFwdSec,
      audioSoundMode: initialSoundMode,
      skipSilenceEnabled: prefs?.skipSilenceEnabled ?? false,
      queues: initialQueues.queues,
      activeQueueId: initialQueues.activeQueueId,
      speed: initialSpeed,
      pitch: initialPitch,
      gaplessPlaybackEnabled: initialGapless,
      crossfadeDurationSec: initialCrossfade,
      normalizationMode: initialNormMode,
    );
  }

  // --- Platform Events & Audio Focus ---

  void _handlePlatformEvent(Map<String, dynamic> event) {
    if (_disposed) return;
    final type = event['type']?.toString();

    if (type == 'silenceIntervals') {
      final id = event['analysisId']?.toString();
      if (id != null && id == _activeSilenceAnalysisId) {
        final raw = event['intervals'];
        if (raw is List) {
          final batch = <SilenceInterval>[];
          for (final item in raw) {
            if (item is List && item.length >= 2) {
              final s = (item[0] as num?)?.toInt() ?? 0;
              final e = (item[1] as num?)?.toInt() ?? 0;
              if (e - s >= 200) {
                batch.add(SilenceInterval(startMs: s, endMs: e));
              }
            }
          }
          if (batch.isNotEmpty) {
            _silenceController.addIntervals(batch);
            if (state.isPlaying) {
              _evaluateSkipSilence(state.positionMs);
            }
          }
        }
      }
      return;
    }

    if (type == 'silenceAnalysisDone') {
      final id = event['analysisId']?.toString();
      if (id != null && id == _activeSilenceAnalysisId) {
        final supported = event['supported'] != false;
        if (!supported) {
          _exitSilenceSkip(restoreRate: true);
          state = state.copyWith(
            skipSilenceUnsupported: true,
            isSkippingSilenceActive: false,
            transientNotice: 'skip_silence_unsupported',
          );
          _scheduleClearNotice();
        }
      }
      return;
    }

    if (state.activeTrack == null) return;

    if (type == 'storageVolumeChanged') {
      final ev = StorageVolumeEvent.fromMap(event);
      final actionLower = ev.action.toLowerCase();
      final isDisconnect = ev.event == 'storageDisconnected' ||
          actionLower.contains('eject') ||
          actionLower.contains('unmount') ||
          actionLower.contains('removed') ||
          actionLower.contains('bad_removal');
      if (isDisconnect) {
        _handleStorageDisconnected(ev);
      }
      return;
    }

    if (type == 'media_command' || type == 'remoteCommand') {
      final cmd = event['command']?.toString() ?? '';
      _handleMediaCommand(cmd, event);
    }
  }

  void _handleStorageDisconnected(StorageVolumeEvent ev) {
    final active = state.activeTrack;
    if (active == null || _disposed) return;

    final uriLower = active.contentUri.toLowerCase();
    final pathLower = active.filePath.toLowerCase();
    final evPath = ev.path.trim().toLowerCase();
    final evUuid = ev.uuid.trim().toLowerCase();

    final matchesDisconnected =
        (evPath.isNotEmpty &&
            (pathLower.startsWith(evPath) || uriLower.contains(evPath))) ||
        (evUuid.isNotEmpty &&
            (pathLower.contains(evUuid) || uriLower.contains(evUuid))) ||
        (evPath.isEmpty &&
            evUuid.isEmpty &&
            (uriLower.contains('externalstorage') ||
                (pathLower.startsWith('/storage/') &&
                    !pathLower.startsWith('/storage/emulated/'))));

    if (!matchesDisconnected) return;

    _persistAudioHistory(forceWidgetSync: true);
    if (state.isPlaying) {
      unawaited(togglePlayPause());
    }
    state = state.copyWith(
      transientNotice: 'external_storage_disconnected',
    );
    _scheduleClearNotice();
  }

  void _handleMediaCommand(String command, Map<String, dynamic> event) {
    switch (command) {
      case 'play':
        _pausedByTransientFocusLoss = false;
        if (!state.isPlaying) unawaited(togglePlayPause());
      case 'pause':
        _pausedByTransientFocusLoss = false;
        if (state.isPlaying) unawaited(togglePlayPause());
      case 'toggle_play':
      case 'togglePlayPause':
        _pausedByTransientFocusLoss = false;
        unawaited(togglePlayPause());
      case 'skipForward':
        seekRelative(state.skipForwardSeconds * 1000);
      case 'skipBackward':
        seekRelative(-state.skipBackwardSeconds * 1000);
      case 'seek':
      case 'seekTo':
        final posMs = (event['positionMs'] as num?)?.toInt() ?? 0;
        seekTo(posMs);
      case 'next':
        unawaited(skipToNext());
      case 'prev':
      case 'previous':
        unawaited(skipToPrevious());
      case 'stop':
        unawaited(stopAndClear());
      case 'toggleFavorite':
        final track = state.activeTrack;
        if (track != null && ref.mounted) {
          ref
              .read(extendedMetadataProvider.notifier)
              .toggleAudioFavorite(track.contentUri);
          _syncNotificationAndWidget();
        }
      case 'toggleShuffle':
        toggleShuffle();
      case 'cycleRepeat':
        cycleRepeatMode();
      case 'audio_focus_loss':
        _pausedByTransientFocusLoss = false;
        if (state.isPlaying) {
          unawaited(togglePlayPause());
        }
      case 'audio_focus_transient_loss':
        if (state.isPlaying) {
          _pausedByTransientFocusLoss = true;
          unawaited(togglePlayPause());
        }
      case 'audio_focus_duck':
        final mult = (event['volumeMultiplier'] as num?)?.toDouble() ?? 0.25;
        _audioFocusDuckMultiplier = mult.clamp(0.1, 1.0);
        unawaited(_applyEffectiveEngineVolume());
      case 'audio_focus_gain':
        final wasDucked = (_audioFocusDuckMultiplier - 1.0).abs() > 0.01;
        _audioFocusDuckMultiplier = 1.0;
        if (wasDucked) {
          unawaited(_applyEffectiveEngineVolume());
        }
        if (_pausedByTransientFocusLoss) {
          _pausedByTransientFocusLoss = false;
          if (!state.isPlaying && state.activeTrack != null) {
            unawaited(togglePlayPause());
          }
        }
      case 'audio_becoming_noisy':
        _pausedByTransientFocusLoss = false;
        if (state.isPlaying) {
          unawaited(togglePlayPause());
        }
    }
  }

  void _scheduleClearNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      if (_disposed) return;
      state = state.copyWith(clearTransientNotice: true);
    });
  }

  void clearTransientNotice() {
    _noticeTimer?.cancel();
    if (!_disposed && state.transientNotice != null) {
      state = state.copyWith(clearTransientNotice: true);
    }
  }

  void syncSkipSeconds(int backward, int forward) {
    if (_disposed) return;
    if (state.skipBackwardSeconds == backward &&
        state.skipForwardSeconds == forward) {
      return;
    }
    state = state.copyWith(
      skipBackwardSeconds: backward,
      skipForwardSeconds: forward,
    );
  }

  Future<void> setAudioSoundMode(
    AudioSoundMode mode, {
    bool persistPref = true,
  }) async {
    if (_disposed) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserAudioSoundModeOverride = true;
    }
    state = state.copyWith(audioSoundMode: mode);
    final engine = _engine;
    if (engine != null) {
      await _applyPlaybackChainToEngine(engine, modeOverride: mode);
    }
    if (persistPref) {
      unawaited(
        ref.read(userPreferencesProvider.notifier).setAudioSoundMode(mode),
      );
    }
  }

  Future<void> setBluetoothDelayMs(int delayMs) async {
    if (_disposed) return;
    final clamped = AudioProfileMath.clampBluetoothDelayMs(delayMs);
    state = state.copyWith(bluetoothDelayMs: clamped);
    final engine = _engine;
    if (engine != null) {
      await MpvAudioPipeline.applyAudioDelay(engine, clamped);
    }
  }

  Future<void> setVolumeBoostPercent(int percent) async {
    if (_disposed) return;
    final clamped = percent.clamp(0, 200);
    state = state.copyWith(volumeBoostPercent: clamped);
    await _applyEffectiveEngineVolume();
  }

  double _computeEffectiveVolume({double deckMultiplier = 1.0}) {
    return (state.volumeBoostPercent *
            _audioFocusDuckMultiplier *
            _sleepFadeMultiplier *
            deckMultiplier)
        .clamp(0.0, 200.0);
  }

  Future<void> _applyEffectiveEngineVolume() async {
    final engine = _engine;
    if (engine != null && !_disposed) {
      await engine
          .setVolume(_computeEffectiveVolume(deckMultiplier: _deckAFadeMultiplier))
          .catchError((_) {});
    }
    final deckB = _crossfadeDeckEngine;
    if (deckB != null && state.isCrossfading && !_disposed) {
      await deckB
          .setVolume(_computeEffectiveVolume(deckMultiplier: _deckBFadeMultiplier))
          .catchError((_) {});
    }
  }

  Future<void> _applyPlaybackChainToEngine(
    PlayerEngineAdapter engine, {
    double? speedOverride,
    double? pitchOverride,
    AudioSoundMode? modeOverride,
    double? runtimeVolumeDbOverride,
  }) async {
    final effectiveSpeed =
        (speedOverride ?? state.speed).clamp(0.25, 4.0).toDouble();
    final effectivePitch =
        (pitchOverride ?? state.pitch).clamp(0.50, 2.0).toDouble();
    final effectiveMode = modeOverride ?? state.audioSoundMode;
    final effectiveRuntimeDb =
        runtimeVolumeDbOverride ?? _activeRuntimeVolumeDb;
    await MpvAudioPipeline.applyPlaybackChain(
      engine,
      speed: effectiveSpeed,
      pitch: effectivePitch,
      mode: effectiveMode,
      runtimeVolumeDb: effectiveRuntimeDb,
    );
    if (engine is! MpvPlayerEngineAdapter &&
        engine is! QaPreviewPlayerEngineAdapter) {
      await engine.setRate(effectiveSpeed);
      await engine.setPitch(effectivePitch);
    }
  }

  Future<void> _applyAudioPipelineToEngine(PlayerEngineAdapter engine) async {
    if (_disposed || !ref.mounted) return;
    try {
      final outputName = await _bridge.getAudioOutputName();
      if (_disposed || !ref.mounted) return;
      final btDelay = await ref.read(dataStoreProvider).getBluetoothDelay(
            outputName,
          );
      if (!_disposed && ref.mounted && btDelay != state.bluetoothDelayMs) {
        state = state.copyWith(bluetoothDelayMs: btDelay);
      }
      await _applyPlaybackChainToEngine(engine);
      await MpvAudioPipeline.applyAudioDelay(engine, state.bluetoothDelayMs);
      await engine.setVolume(
        _computeEffectiveVolume(deckMultiplier: _deckAFadeMultiplier),
      );
    } catch (_) {}
  }

  Future<void> _ensureNotificationPermission() async {
    if (_isNotificationPermRequested) return;
    _isNotificationPermRequested = true;
    try {
      final override = requestNotificationPermissionOverride;
      if (override != null) {
        await override();
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final status = await Permission.notification.status;
        if (!status.isGranted) {
          await Permission.notification.request();
        }
      }
    } catch (_) {
    } finally {
      _isNotificationPermRequested = false;
    }
  }

  Future<void> _startForegroundMediaService({bool moveToBack = false}) async {
    final track = state.activeTrack;
    if (_disposed || track == null) return;
    await _ensureNotificationPermission();
    if (_disposed || state.activeTrack == null) return;
    _bgAudioActive = true;
    state = state.copyWith(bgAudioActive: true);
    unawaited(
      _bridge.startBackgroundPlayback(
        title: track.title,
        artist: track.artist,
        album: track.album,
        mediaType: 'audio',
        isPlaying: state.isPlaying,
        positionMs: state.positionMs,
        durationMs: state.durationMs > 0 ? state.durationMs : track.durationMs,
        speed: state.speed,
        artworkUri: track.contentUri,
        hasPrev: state.hasPrevious,
        hasNext: state.hasNext,
        moveToBack: moveToBack,
      ),
    );
    _syncNotificationAndWidget();
  }

  String? _resolveCustomCoverPath(String contentUri) {
    if (_disposed || !ref.mounted || contentUri.isEmpty) return null;
    final fromExt =
        ref.read(extendedMetadataProvider).audioFor(contentUri).customCoverPath;
    if (fromExt != null && fromExt.trim().isNotEmpty) {
      return fromExt.trim();
    }
    final fromCustom = ref
        .read(audioCustomizationProvider)
        .tagOverrideFor(contentUri)
        ?.customCoverPath;
    if (fromCustom != null && fromCustom.trim().isNotEmpty) {
      return fromCustom.trim();
    }
    return null;
  }

  void syncNotificationAndWidget() => _syncNotificationAndWidget(force: true);

  void _syncNotificationAndWidget({bool force = false}) {
    if (_disposed || !ref.mounted) return;
    try {
      final customization = ref.read(audioCustomizationProvider);
      final track = state.activeTrack;
      final isFavorite = track != null &&
          ref.read(extendedMetadataProvider).audioFor(track.contentUri).isFavorite;
      final customCoverPath =
          track != null ? _resolveCustomCoverPath(track.contentUri) : null;
      final effectiveDur = track == null
          ? 0
          : (state.durationMs > 0 ? state.durationMs : track.durationMs);
      final posMs = track == null ? 0 : state.positionMs;

      final notifSig =
          '$isFavorite|${state.shuffleEnabled}|${state.repeatMode.name}|'
          '${customization.notificationShowFavorite}|'
          '${customization.notificationShowShuffle}|'
          '${customization.notificationShowRepeat}';
      if (force || notifSig != _lastNotifActionsSig) {
        _lastNotifActionsSig = notifSig;
        unawaited(
          _bridge
              .updateAudioNotificationActions(
                isFavorite: isFavorite,
                shuffleEnabled: state.shuffleEnabled,
                repeatMode: state.repeatMode.name,
                showFavorite: customization.notificationShowFavorite,
                showShuffle: customization.notificationShowShuffle,
                showRepeat: customization.notificationShowRepeat,
              )
              .catchError((_) => false),
        );
      }

      // Quantize widget position to 5s buckets for deduplication so rapid
      // play/duration/metadata bursts don't spam SharedPreferences & RemoteViews
      // while real state transitions (track/play/favorite/shuffle/repeat/seek)
      // always update immediately.
      final widgetSig =
          '${track?.contentUri ?? ''}|${track?.title ?? ''}|'
          '${track?.artist ?? ''}|${track?.album ?? ''}|'
          '${track != null && state.isPlaying}|$isFavorite|'
          '${state.shuffleEnabled}|${state.repeatMode.name}|'
          '${posMs ~/ 5000}|$effectiveDur|${customCoverPath ?? ''}';
      if (force || widgetSig != _lastWidgetSyncSig) {
        _lastWidgetSyncSig = widgetSig;
        unawaited(
          _bridge
              .updateAudioWidget(
                uri: track?.contentUri ?? '',
                title: track?.title ?? '',
                artist: track?.artist ?? '',
                album: track?.album ?? '',
                isPlaying: track != null && state.isPlaying,
                isFavorite: isFavorite,
                shuffleEnabled: state.shuffleEnabled,
                repeatMode: state.repeatMode.name,
                positionMs: posMs,
                durationMs: effectiveDur,
                customCoverPath: customCoverPath,
              )
              .catchError((_) => false),
        );
      }
    } catch (_) {}
  }

  void _syncNowPlaying({bool force = false}) {
    _syncNotificationAndWidget(force: force);
    final track = state.activeTrack;
    if (!_bgAudioActive || track == null) return;
    final isFavorite = ref.mounted &&
        ref.read(extendedMetadataProvider).audioFor(track.contentUri).isFavorite;
    final customCoverPath = _resolveCustomCoverPath(track.contentUri);
    final effectiveDur = state.durationMs > 0 ? state.durationMs : track.durationMs;
    final nowPlayingSig =
        '${track.contentUri}|${track.title}|${track.artist}|${track.album}|'
        '${state.isPlaying}|$effectiveDur|${state.speed.toStringAsFixed(2)}|'
        '${state.hasPrevious}|${state.hasNext}|$isFavorite|'
        '${customCoverPath ?? ''}|${state.positionMs ~/ 1000}';
    if (!force && nowPlayingSig == _lastNowPlayingSig) return;
    _lastNowPlayingSig = nowPlayingSig;
    unawaited(
      _bridge.updateBackgroundNowPlaying(
        title: track.title,
        artist: track.artist,
        album: track.album,
        mediaType: 'audio',
        isPlaying: state.isPlaying,
        positionMs: state.positionMs,
        durationMs: effectiveDur,
        speed: state.speed,
        artworkUri: track.contentUri,
        hasPrev: state.hasPrevious,
        hasNext: state.hasNext,
        isFavorite: isFavorite,
        customCoverPath: customCoverPath,
      ),
    );
  }

  void _persistAudioHistory({
    AudioItem? trackOverride,
    int? positionMsOverride,
    int? durationMsOverride,
    bool isCompleted = false,
    bool forceWidgetSync = false,
  }) {
    final track = trackOverride ?? state.activeTrack;
    if (track == null || _disposed || !ref.mounted) return;
    final incognito = ref.read(extendedMetadataProvider).incognitoMode;
    if (incognito) return;
    final dur = durationMsOverride ??
        (state.durationMs > 0 ? state.durationMs : track.durationMs);
    final rawPos = isCompleted && dur > 0
        ? dur
        : (positionMsOverride ?? state.positionMs);
    final pos = rawPos < 0 ? 0 : rawPos;
    final completed = isCompleted || (dur > 0 && pos / dur >= 0.95);
    final folderLabel = ContinueWatchingWidgetSyncService.sanitizeFolderName(
      track.folderName.isNotEmpty ? track.folderName : track.album,
    );
    unawaited(
      ref
          .read(dataStoreProvider)
          .upsertHistory(
            VideoHistoriesCompanion.insert(
              contentUri: track.contentUri,
              title: track.title,
              lastPositionMs: pos,
              durationMs: dur,
              savedSpeed: Value(state.speed),
              lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
              isCompleted: Value(completed),
              mediaType: const Value('audio'),
              folderName: Value(folderLabel),
            ),
          )
          .then((_) {
            if (!_disposed && ref.mounted) {
              unawaited(
                ref.read(continueWatchingWidgetSyncProvider).syncNow(
                      force: forceWidgetSync,
                    ),
              );
            }
          })
          .catchError((_) {}),
    );
  }

  void _startHistoryTimer() {
    _historyTimer?.cancel();
    _historyTickCounter = 0;
    _historyTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_disposed || !state.isPlaying || state.activeTrack == null) return;
      _historyTickCounter++;
      _persistAudioHistory();
      // Persist the large multi-queue JSON snapshot every 30s during steady
      // playback (immediate persistence still runs on pause/seek/track switch/
      // app background/stop) so we don't serialize 300 tracks every 15s on UI.
      if (_historyTickCounter.isEven) {
        _scheduleSessionPersist();
      }
    });
  }

  // --- Multi-Queue Snapshot & Session Persistence ---

  List<AudioQueueEntry> _snapshotActiveQueue({
    List<AudioItem>? tracksOverride,
    int? currentIndexOverride,
    String? lastPlayedTrackUriOverride,
    int? lastPositionMsOverride,
    AudioRepeatMode? repeatModeOverride,
    bool? shuffleEnabledOverride,
  }) {
    final existing = state.activeQueue;
    final hasActive = state.activeTrack != null;
    final effectiveIndex = currentIndexOverride ??
        (hasActive
            ? state.currentIndex
            : (existing?.currentIndex ?? state.currentIndex));
    final effectiveUri = lastPlayedTrackUriOverride ??
        (state.activeTrack?.contentUri ?? existing?.lastPlayedTrackUri);
    final effectivePos = lastPositionMsOverride ??
        (hasActive
            ? state.positionMs
            : (existing?.lastPositionMs ?? state.positionMs));

    return AudioQueueManager.updateActiveQueueSnapshot(
      queues: state.queues,
      activeQueueId: state.activeQueueId,
      tracks: tracksOverride ?? state.queue,
      currentIndex: effectiveIndex,
      lastPlayedTrackUri: effectiveUri,
      lastPositionMs: effectivePos,
      repeatModeName: (repeatModeOverride ?? state.repeatMode).name,
      shuffleEnabled: shuffleEnabledOverride ?? state.shuffleEnabled,
    );
  }

  void _scheduleSessionPersist({bool immediate = false}) {
    if (_disposed) return;
    if (immediate) {
      _sessionPersistTimer?.cancel();
      _sessionPersistTimer = null;
      unawaited(_writeSessionToPrefs());
      return;
    }
    _sessionPersistTimer?.cancel();
    _sessionPersistTimer = Timer(const Duration(seconds: 2), () {
      _sessionPersistTimer = null;
      if (!_disposed) {
        unawaited(_writeSessionToPrefs());
      }
    });
  }

  Future<void> _writeSessionToPrefs({bool? hasActiveSessionOverride}) async {
    if (_disposed || !ref.mounted) return;
    try {
      if (ref.read(extendedMetadataProvider).incognitoMode) return;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || !ref.mounted) return;
      if (ref.read(extendedMetadataProvider).incognitoMode) return;

      final activeSession =
          hasActiveSessionOverride ?? _hasActiveSessionForStorage;
      final updatedQueues = _snapshotActiveQueue(
        lastPlayedTrackUriOverride:
            state.activeTrack?.contentUri ?? state.activeQueue?.lastPlayedTrackUri,
        lastPositionMsOverride: state.activeTrack != null
            ? state.positionMs
            : (state.activeQueue?.lastPositionMs ?? 0),
      );
      final normalized = AudioQueueManager.ensureNonEmpty(
        updatedQueues,
        state.activeQueueId,
      );

      final queuesSlice =
          normalized.queues.take(AudioQueueManager.maxQueues).toList();
      var totalTracks = 0;
      for (final q in queuesSlice) {
        totalTracks += math.min(
          q.tracks.length,
          AudioQueueManager.maxPersistedTracks,
        );
      }
      final payload = <String, dynamic>{
        'version': 1,
        'activeQueueId': normalized.activeQueueId,
        'hasActiveSession': activeSession,
        'speed': state.speed,
        'queues': [
          for (final q in queuesSlice)
            q.toJson(maxPersistedTracks: AudioQueueManager.maxPersistedTracks),
        ],
      };
      // Offload large queue serialization (e.g. 2,000+ tracks) off the Main UI
      // Thread so older / budget phones never stall when switching tracks.
      final encoded = totalTracks > 120
          ? await compute(_encodeAudioSessionJson, payload)
          : jsonEncode(payload);
      if (_disposed || !ref.mounted) return;
      if (encoded != _lastPersistedSessionPayload) {
        _lastPersistedSessionPayload = encoded;
        await prefs.setString(AudioQueueManager.storageKey, encoded);
      }

      // Keep legacy key synchronized for activeTrack: null when stopped so any
      // existing legacy readers observe dismissal cleanly.
      if (!activeSession && prefs.containsKey(_persistedSessionKey)) {
        final legacyRaw = prefs.getString(_persistedSessionKey);
        if (legacyRaw != null) {
          await prefs.setString(
            _persistedSessionKey,
            jsonEncode({
              'version': 1,
              'currentIndex': -1,
              'positionMs': 0,
              'speed': state.speed,
              'repeatMode': state.repeatMode.name,
              'shuffleEnabled': state.shuffleEnabled,
              'activeTrack': null,
              'queue': const [],
            }),
          );
        }
      }
    } catch (_) {}
  }

  /// Restores previously saved multi-queue state (or migrates legacy
  /// `'oh_audio_session_v2'`) on cold start without auto-playing unexpectedly.
  Future<void> restorePersistedSession() async {
    if (_disposed ||
        _queuesMutatedByUser ||
        state.activeTrack != null ||
        state.queue.isNotEmpty) {
      return;
    }
    final gen = _playGen;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed ||
          gen != _playGen ||
          _queuesMutatedByUser ||
          state.activeTrack != null) {
        return;
      }

      ({List<AudioQueueEntry> queues, String activeQueueId})? restored;
      var hasActiveSession = true;
      double? restoredSpeed;
      var migratedFromLegacy = false;

      final queuesRaw = prefs.getString(AudioQueueManager.storageKey);
      if (queuesRaw != null && queuesRaw.trim().isNotEmpty) {
        restored = AudioQueueManager.decodeStorage(queuesRaw);
        try {
          final decoded = jsonDecode(queuesRaw);
          if (decoded is Map<String, dynamic>) {
            if (decoded.containsKey('hasActiveSession')) {
              hasActiveSession = decoded['hasActiveSession'] != false;
            }
            final sp = (decoded['speed'] as num?)?.toDouble();
            if (sp != null && sp.isFinite) {
              restoredSpeed = sp.clamp(0.25, 3.0).toDouble();
            }
          }
        } catch (_) {}
      } else {
        final legacyRaw = prefs.getString(_persistedSessionKey);
        if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
          restored = AudioQueueManager.migrateFromLegacySession(legacyRaw);
          migratedFromLegacy = restored != null;
          try {
            final decoded = jsonDecode(legacyRaw);
            if (decoded is Map<String, dynamic>) {
              final hasExplicitNullActive =
                  decoded.containsKey('activeTrack') &&
                      decoded['activeTrack'] == null;
              if (hasExplicitNullActive) {
                hasActiveSession = false;
              }
              final sp = (decoded['speed'] as num?)?.toDouble();
              if (sp != null && sp.isFinite) {
                restoredSpeed = sp.clamp(0.25, 3.0).toDouble();
              }
            }
          } catch (_) {}
        }
      }

      if (restored == null ||
          _disposed ||
          gen != _playGen ||
          _queuesMutatedByUser ||
          state.activeTrack != null) {
        return;
      }

      final normalized = AudioQueueManager.ensureNonEmpty(
        restored.queues,
        restored.activeQueueId,
      );
      final activeEntry = normalized.queues.firstWhere(
        (q) => q.id == normalized.activeQueueId,
        orElse: () => normalized.queues.first,
      );

      final repeatMode = AudioRepeatMode.values.firstWhere(
        (m) => m.name == activeEntry.repeatModeName,
        orElse: () => AudioRepeatMode.off,
      );
      final shuffle = activeEntry.shuffleEnabled;
      final resolvedTrack =
          hasActiveSession ? activeEntry.resolvedActiveTrack : null;
      final resolvedIdx = hasActiveSession
          ? activeEntry.resolvedCurrentIndex
          : (activeEntry.tracks.isEmpty ? -1 : -1);

      final posMs = resolvedTrack == null
          ? 0
          : activeEntry.lastPositionMs.clamp(
              0,
              resolvedTrack.durationMs > 0
                  ? resolvedTrack.durationMs
                  : (1 << 31),
            );
      final speed = restoredSpeed ?? state.speed;
      if (restoredSpeed != null) {
        _hasUserSpeedOverride = true;
      }

      _hasActiveSessionForStorage = resolvedTrack != null;
      _lastActiveTrackForStats = resolvedTrack;
      _setPositionTick(posMs);
      _shuffleHistory.clear();
      _shuffleBag.clear();
      _clearShuffleWrapPreview();
      if (shuffle && activeEntry.tracks.isNotEmpty) {
        _rebuildShuffleBag(
          queueOverride: activeEntry.tracks,
          excludeIndex: resolvedIdx,
        );
      }
      state = state.copyWith(
        queues: normalized.queues,
        activeQueueId: normalized.activeQueueId,
        activeTrack: resolvedTrack,
        clearActiveTrack: resolvedTrack == null,
        queue: activeEntry.tracks,
        currentIndex: resolvedTrack == null ? -1 : resolvedIdx,
        positionMs: posMs,
        durationMs: resolvedTrack?.durationMs ?? 0,
        speed: speed,
        repeatMode: repeatMode,
        shuffleEnabled: shuffle,
        isPlaying: false,
        hasShuffleHistory: false,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );

      await _reconcilePendingWidgetFavorite();
      _syncNotificationAndWidget();

      if (migratedFromLegacy &&
          !_disposed &&
          ref.mounted &&
          !ref.read(extendedMetadataProvider).incognitoMode) {
        await prefs.setString(
          AudioQueueManager.storageKey,
          jsonEncode({
            'version': 1,
            'activeQueueId': normalized.activeQueueId,
            'hasActiveSession': hasActiveSession,
            'speed': speed,
            'queues': [
              for (final q in normalized.queues)
                q.toJson(
                  maxPersistedTracks: AudioQueueManager.maxPersistedTracks,
                ),
            ],
          }),
        );
      }
    } catch (_) {}
  }

  Future<void> _reconcilePendingWidgetFavorite() async {
    if (_disposed || !ref.mounted) return;
    try {
      final pending = await _bridge.consumePendingWidgetFavorite();
      if (_disposed || !ref.mounted || pending == null) return;
      final uri = pending['uri']?.toString().trim() ?? '';
      final isFav = pending['isFavorite'];
      if (uri.isEmpty || isFav is! bool) return;
      final ext = ref.read(extendedMetadataProvider);
      if (ext.audioFor(uri).isFavorite != isFav) {
        ref.read(extendedMetadataProvider.notifier).toggleAudioFavorite(uri);
      }
    } catch (_) {}
  }

  /// Exports all persisted multi-queue state as JSON for `.ohbackup` v2.
  String exportQueuesJson() {
    final updatedQueues = _snapshotActiveQueue();
    final normalized = AudioQueueManager.ensureNonEmpty(
      updatedQueues,
      state.activeQueueId,
    );
    return jsonEncode({
      'version': 1,
      'activeQueueId': normalized.activeQueueId,
      'hasActiveSession': _hasActiveSessionForStorage,
      'speed': state.speed,
      'queues': [
        for (final q in normalized.queues.take(AudioQueueManager.maxQueues))
          q.toJson(maxPersistedTracks: AudioQueueManager.maxPersistedTracks),
      ],
    });
  }

  /// Restores multi-queue state from `.ohbackup` v2 JSON.
  Future<void> importQueuesJson(String rawJson) async {
    if (_disposed || !ref.mounted || rawJson.trim().isEmpty) return;
    final decoded = AudioQueueManager.decodeStorage(rawJson);
    if (decoded == null) return;
    _queuesMutatedByUser = true;
    final normalized = AudioQueueManager.ensureNonEmpty(
      decoded.queues,
      decoded.activeQueueId,
    );
    await _applyQueueSwitchState(
      queues: normalized.queues,
      targetQueueId: normalized.activeQueueId,
      autoPlay: false,
    );
    await _writeSessionToPrefs();
    _syncNotificationAndWidget();
  }

  // --- Feature 1: Multi-Queue Management (up to 20) ---

  Future<QueueOpResult> createQueue(
    String name, {
    List<AudioItem> initialTracks = const [],
    bool switchTo = true,
  }) async {
    _queuesMutatedByUser = true;
    final currentQueues = _snapshotActiveQueue();
    final res = AudioQueueManager.createQueue(
      queues: currentQueues,
      activeQueueId: state.activeQueueId,
      name: name,
      initialTracks: initialTracks,
      switchTo: switchTo,
    );
    if (!res.isOk) return res;

    if (!switchTo) {
      state = state.copyWith(queues: res.queues);
      _scheduleSessionPersist(immediate: true);
      return res;
    }

    // Switching to the newly created queue
    await _applyQueueSwitchState(
      queues: res.queues,
      targetQueueId: res.activeQueueId,
      autoPlay: false,
    );
    return res;
  }

  QueueOpResult renameQueue(String queueId, String newName) {
    _queuesMutatedByUser = true;
    final currentQueues = _snapshotActiveQueue();
    final res = AudioQueueManager.renameQueue(
      queues: currentQueues,
      activeQueueId: state.activeQueueId,
      queueId: queueId,
      newName: newName,
    );
    if (!res.isOk) return res;
    state = state.copyWith(queues: res.queues);
    _scheduleSessionPersist(immediate: true);
    return res;
  }

  Future<QueueOpResult> deleteQueue(String queueId) async {
    _queuesMutatedByUser = true;
    final wasActive = queueId == state.activeQueueId;
    final currentQueues = _snapshotActiveQueue();
    final res = AudioQueueManager.deleteQueue(
      queues: currentQueues,
      activeQueueId: state.activeQueueId,
      queueId: queueId,
    );
    if (!res.isOk) return res;

    if (!wasActive) {
      state = state.copyWith(queues: res.queues);
      _scheduleSessionPersist(immediate: true);
      return res;
    }

    await _applyQueueSwitchState(
      queues: res.queues,
      targetQueueId: res.activeQueueId,
      autoPlay: false,
    );
    return res;
  }

  Future<QueueOpResult> switchQueue(
    String queueId, {
    bool autoPlay = false,
  }) async {
    _queuesMutatedByUser = true;
    if (queueId == state.activeQueueId) {
      final currentQueues = _snapshotActiveQueue();
      state = state.copyWith(queues: currentQueues);
      final activeEntry = state.activeQueue;
      if (activeEntry == null) {
        return QueueOpResult(
          status: QueueOpStatus.notFound,
          queues: currentQueues,
          activeQueueId: state.activeQueueId,
        );
      }
      if (autoPlay && !state.isPlaying) {
        final track = state.activeTrack ?? activeEntry.resolvedActiveTrack;
        if (track != null) {
          final pos = state.activeTrack != null
              ? state.positionMs
              : activeEntry.lastPositionMs;
          await _playTrackInternal(
            track,
            engineFactory: _lastEngineFactory,
            queue: activeEntry.tracks,
            startIndex: activeEntry.resolvedCurrentIndex,
            searchPositionMs: pos,
            preserveQueuePosition: true,
          );
        }
      }
      return QueueOpResult(
        status: QueueOpStatus.ok,
        queues: currentQueues,
        activeQueueId: state.activeQueueId,
        affectedQueue: activeEntry,
      );
    }

    final res = AudioQueueManager.switchQueue(
      queues: state.queues,
      activeQueueId: state.activeQueueId,
      targetQueueId: queueId,
      snapshotOutgoing: (outgoing) => outgoing.copyWith(
        tracks: AudioQueueManager.deduplicateTracks(state.queue),
        currentIndex: state.currentIndex,
        lastPlayedTrackUri:
            state.activeTrack?.contentUri ?? outgoing.lastPlayedTrackUri,
        lastPositionMs: state.activeTrack != null
            ? state.positionMs
            : outgoing.lastPositionMs,
        repeatModeName: state.repeatMode.name,
        shuffleEnabled: state.shuffleEnabled,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (!res.isOk) return res;

    await _applyQueueSwitchState(
      queues: res.queues,
      targetQueueId: res.activeQueueId,
      autoPlay: autoPlay,
    );
    return res;
  }

  Future<void> _applyQueueSwitchState({
    required List<AudioQueueEntry> queues,
    required String targetQueueId,
    required bool autoPlay,
  }) async {
    _cancelCrossfade(restoreDeckAVolume: false);
    _stopListeningTimer();
    _flushAudioListeningStats();
    if (state.activeTrack != null) {
      _persistAudioHistory(forceWidgetSync: true);
    }

    final target = queues.firstWhere(
      (q) => q.id == targetQueueId,
      orElse: () => queues.first,
    );
    final repeatMode = AudioRepeatMode.values.firstWhere(
      (m) => m.name == target.repeatModeName,
      orElse: () => AudioRepeatMode.off,
    );
    final shuffle = target.shuffleEnabled;
    final resolvedTrack = target.resolvedActiveTrack;
    final resolvedIdx = target.resolvedCurrentIndex;
    final restoredPos = resolvedTrack == null
        ? 0
        : target.lastPositionMs.clamp(
            0,
            resolvedTrack.durationMs > 0
                ? resolvedTrack.durationMs
                : (1 << 31),
          );

    _shuffleHistory.clear();
    _shuffleBag.clear();
    _clearShuffleWrapPreview();

    if (resolvedTrack == null) {
      _playGen++;
      _pendingSeekTargetMs = null;
      _pendingSeekUntil = null;
      _pausedByTransientFocusLoss = false;
      _cancelSilenceAnalysis();
      final wasBg = _bgAudioActive || state.bgAudioActive;
      _bgAudioActive = false;
      _hasActiveSessionForStorage = false;
      _lastActiveTrackForStats = null;
      _setPositionTick(0);
      state = state.copyWith(
        queues: queues,
        activeQueueId: target.id,
        queue: target.tracks,
        currentIndex: -1,
        clearActiveTrack: true,
        positionMs: 0,
        durationMs: 0,
        isPlaying: false,
        isCompleted: false,
        bgAudioActive: false,
        repeatMode: repeatMode,
        shuffleEnabled: shuffle,
        abRepeat: const ABRepeatState(),
        hasShuffleHistory: false,
        hasShuffleRemaining: false,
        isCrossfading: false,
      );
      _disposeEngine();
      if (wasBg) {
        unawaited(_bridge.stopBackgroundAudio());
      }
      _scheduleSessionPersist(immediate: true);
      return;
    }

    if (autoPlay) {
      _hasActiveSessionForStorage = true;
      // Dispose existing engine if target track has the same URI so
      // playTrack treats it as a clean switch to target queue's restoredPos.
      if (state.activeTrack?.contentUri == resolvedTrack.contentUri) {
        _disposeEngine();
      }
      state = state.copyWith(
        queues: queues,
        activeQueueId: target.id,
        repeatMode: repeatMode,
        shuffleEnabled: shuffle,
        abRepeat: const ABRepeatState(),
        hasShuffleHistory: false,
        isCrossfading: false,
      );
      await _playTrackInternal(
        resolvedTrack,
        engineFactory: _lastEngineFactory,
        queue: target.tracks,
        startIndex: resolvedIdx,
        searchPositionMs: restoredPos,
        preserveQueuePosition: true,
      );
      _scheduleSessionPersist(immediate: true);
      return;
    }

    // Paused restore: keep mini-bar/UI ready at saved track & position without auto-playing.
    _playGen++;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _pausedByTransientFocusLoss = false;
    _cancelSilenceAnalysis();
    final wasBg = _bgAudioActive || state.bgAudioActive;
    _bgAudioActive = false;
    _hasActiveSessionForStorage = true;
    _lastActiveTrackForStats = resolvedTrack;
    _disposeEngine();
    if (wasBg) {
      unawaited(_bridge.stopBackgroundAudio());
    }

    _setPositionTick(restoredPos);
    state = state.copyWith(
      queues: queues,
      activeQueueId: target.id,
      queue: target.tracks,
      currentIndex: resolvedIdx,
      activeTrack: resolvedTrack,
      positionMs: restoredPos,
      durationMs: resolvedTrack.durationMs,
      isPlaying: false,
      isCompleted: false,
      bgAudioActive: false,
      repeatMode: repeatMode,
      shuffleEnabled: shuffle,
      abRepeat: const ABRepeatState(),
      hasShuffleHistory: false,
      isCrossfading: false,
    );
    if (shuffle && target.tracks.isNotEmpty) {
      _rebuildShuffleBag(
        queueOverride: target.tracks,
        excludeIndex: resolvedIdx,
      );
    }
    state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    _scheduleSessionPersist(immediate: true);
  }

  Future<QueueOpResult> mergeQueues({
    required String sourceQueueId,
    required String targetQueueId,
  }) async {
    _queuesMutatedByUser = true;
    final currentQueues = _snapshotActiveQueue();
    final res = AudioQueueManager.mergeQueues(
      queues: currentQueues,
      activeQueueId: state.activeQueueId,
      sourceQueueId: sourceQueueId,
      targetQueueId: targetQueueId,
    );
    if (!res.isOk) return res;

    if (targetQueueId == state.activeQueueId && res.affectedQueue != null) {
      final updated = res.affectedQueue!;
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(
          queueOverride: updated.tracks,
          excludeIndex: updated.currentIndex,
        );
      }
      state = state.copyWith(
        queues: res.queues,
        queue: updated.tracks,
        currentIndex: updated.currentIndex,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );
      _syncNowPlaying();
      unawaited(_syncGaplessPreload());
    } else {
      state = state.copyWith(queues: res.queues);
    }
    _scheduleSessionPersist(immediate: true);
    return res;
  }

  Future<QueueOpResult> replaceQueue({
    required String targetQueueId,
    List<AudioItem> tracks = const [],
    int startIndex = 0,
    int startPositionMs = 0,
    String? sourceQueueId,
  }) async {
    _queuesMutatedByUser = true;
    final currentQueues = _snapshotActiveQueue();
    final res = AudioQueueManager.replaceQueue(
      queues: currentQueues,
      activeQueueId: state.activeQueueId,
      targetQueueId: targetQueueId,
      tracks: tracks,
      sourceQueueId: sourceQueueId,
      startIndex: startIndex,
      startPositionMs: startPositionMs,
    );
    if (!res.isOk) return res;

    if (targetQueueId != state.activeQueueId || res.affectedQueue == null) {
      state = state.copyWith(queues: res.queues);
      _scheduleSessionPersist(immediate: true);
      return res;
    }

    final updated = res.affectedQueue!;
    _cancelCrossfade(restoreDeckAVolume: false);
    _shuffleHistory.clear();
    _shuffleBag.clear();
    _clearShuffleWrapPreview();

    if (updated.tracks.isEmpty) {
      state = state.copyWith(
        queues: res.queues,
        queue: const [],
        currentIndex: -1,
        abRepeat: const ABRepeatState(),
        hasShuffleHistory: false,
        hasShuffleRemaining: false,
      );
      if (state.activeTrack != null) {
        await stopAndClear();
      } else {
        _scheduleSessionPersist(immediate: true);
      }
      return res;
    }

    final resolvedTrack = updated.resolvedActiveTrack ?? updated.tracks.first;
    final resolvedIdx = updated.resolvedCurrentIndex >= 0
        ? updated.resolvedCurrentIndex
        : 0;
    final restoredPos = updated.lastPositionMs.clamp(
      0,
      resolvedTrack.durationMs > 0 ? resolvedTrack.durationMs : (1 << 31),
    );

    if (state.isPlaying || _engine != null) {
      if (state.activeTrack?.contentUri == resolvedTrack.contentUri) {
        _disposeEngine();
      }
      state = state.copyWith(
        queues: res.queues,
        abRepeat: const ABRepeatState(),
        hasShuffleHistory: false,
      );
      await _playTrackInternal(
        resolvedTrack,
        engineFactory: _lastEngineFactory,
        queue: updated.tracks,
        startIndex: resolvedIdx,
        searchPositionMs: restoredPos,
        preserveQueuePosition: true,
      );
    } else {
      _setPositionTick(restoredPos);
      state = state.copyWith(
        queues: res.queues,
        queue: updated.tracks,
        currentIndex: resolvedIdx,
        activeTrack: resolvedTrack,
        positionMs: restoredPos,
        durationMs: resolvedTrack.durationMs,
        abRepeat: const ABRepeatState(),
        isCompleted: false,
        hasShuffleHistory: false,
      );
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(
          queueOverride: updated.tracks,
          excludeIndex: resolvedIdx,
        );
      }
      state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    }
    _scheduleSessionPersist(immediate: true);
    return res;
  }

  // --- Skip Silence (Separate _silenceGen + SilenceSkipController smooth ramp) ---

  void _startSilenceAnalysisIfNeeded(AudioItem track) {
    _cancelSilenceAnalysis();
    if (!state.skipSilenceEnabled) return;
    // CRITICAL: Uses dedicated `_silenceGen` (never `_playGen`) so toggling
    // Skip Silence never invalidates active playback stream listeners!
    final id =
        'audio_sil_${++_silenceGen}_${DateTime.now().millisecondsSinceEpoch}';
    _activeSilenceAnalysisId = id;
    state = state.copyWith(skipSilenceUnsupported: false);
    unawaited(
      _bridge.startSilenceAnalysis(
        analysisId: id,
        uri: track.contentUri,
        config: _prefsOrNull?.skipSilenceConfig.toMap(),
        startFromMs: state.positionMs,
      ),
    );
  }

  void _cancelSilenceAnalysis() {
    final id = _activeSilenceAnalysisId;
    _activeSilenceAnalysisId = null;
    _silenceController.clear();
    _exitSilenceSkip(restoreRate: false);
    if (id != null) {
      unawaited(_bridge.cancelSilenceAnalysis(id));
    }
  }

  void _evaluateSkipSilence(int positionMs) {
    if (!state.skipSilenceEnabled || !state.isPlaying || state.isCompleted) {
      if (state.isSkippingSilenceActive) {
        _exitSilenceSkip(restoreRate: true);
      }
      return;
    }
    final skipCfg = _prefsOrNull?.skipSilenceConfig ?? const SkipSilenceConfig();
    final action = _silenceController.evaluateAudioAction(
      positionMs: positionMs,
      baseSpeed: state.speed,
      config: skipCfg,
    );
    if (action.shouldJump && action.jumpToMs != null) {
      final ab = state.abRepeat;
      if (ab.isActive &&
          ab.pointBMs != null &&
          ab.pointAMs != null &&
          action.jumpToMs! >= ab.pointBMs!) {
        _performAbLoopBack(ab.pointAMs!);
        return;
      }
      final targetMs = action.jumpToMs!;
      if (state.isSkippingSilenceActive) {
        _exitSilenceSkip(restoreRate: true);
      }
      if (action.savedDeltaMs > 0) {
        state = state.copyWith(
          savedSilenceMs: state.savedSilenceMs + action.savedDeltaMs,
        );
        _unflushedSavedSilenceMs += action.savedDeltaMs;
        _flushSavedSilenceIfReady();
      }
      unawaited(
        _engine?.seek(Duration(milliseconds: targetMs)).catchError((_) {}),
      );
      return;
    }
    final interval = _silenceController.findContaining(positionMs);
    if (interval != null && (interval.endMs - positionMs) >= 120) {
      final ab = state.abRepeat;
      if (ab.isActive && ab.pointBMs != null && positionMs >= ab.pointBMs!) {
        _exitSilenceSkip(restoreRate: true);
        return;
      }
      final effectiveEnd = (ab.isActive && ab.pointBMs != null)
          ? math.min(interval.endMs, ab.pointBMs!)
          : interval.endMs;
      final remainingMs = effectiveEnd - positionMs;
      if (remainingMs < 120) {
        if (state.isSkippingSilenceActive) {
          _exitSilenceSkip(restoreRate: true);
        }
        return;
      }
      final rate = action.targetRate ??
          SilenceSkipController.computeSkipRate(
            state.speed,
            remainingMs,
          );
      if (!state.isSkippingSilenceActive) {
        _activeSilenceSkipRate = rate;
        _activeSilenceRemainingMs = remainingMs;
        _activeSilenceIntervalEndMs = effectiveEnd;
        _activeSilenceStopwatch
          ..reset()
          ..start();
        state = state.copyWith(isSkippingSilenceActive: true);
        final engine = _engine;
        if (engine != null) {
          unawaited(
            _applyPlaybackChainToEngine(engine, speedOverride: rate)
                .catchError((_) {}),
          );
        }
      } else if (_activeSilenceIntervalEndMs != effectiveEnd) {
        _activeSilenceSkipRate = rate;
        _activeSilenceRemainingMs = remainingMs;
        _activeSilenceIntervalEndMs = effectiveEnd;
        _activeSilenceStopwatch
          ..reset()
          ..start();
        final engine = _engine;
        if (engine != null) {
          unawaited(
            _applyPlaybackChainToEngine(engine, speedOverride: rate)
                .catchError((_) {}),
          );
        }
      } else {
        _activeSilenceSkipRate = rate;
        if (remainingMs < _activeSilenceRemainingMs) {
          _activeSilenceRemainingMs = remainingMs;
        }
      }
      final waitMs = (remainingMs / rate).round().clamp(40, 3000);
      _silenceExitTimer?.cancel();
      _silenceExitTimer = Timer(Duration(milliseconds: waitMs), () {
        if (_disposed) return;
        _exitSilenceSkip(restoreRate: true);
      });
    } else if (state.isSkippingSilenceActive) {
      _exitSilenceSkip(restoreRate: true);
    }
  }

  void _exitSilenceSkip({required bool restoreRate}) {
    _silenceExitTimer?.cancel();
    _silenceExitTimer = null;
    if (_disposed || !ref.mounted) {
      _activeSilenceStopwatch.stop();
      _activeSilenceStopwatch.reset();
      _activeSilenceRemainingMs = 0;
      _activeSilenceIntervalEndMs = -1;
      _activeSilenceSkipRate = 0.0;
      return;
    }
    final wasSkipping = state.isSkippingSilenceActive;
    if (wasSkipping &&
        _activeSilenceRemainingMs > 0 &&
        _activeSilenceSkipRate > state.speed &&
        _activeSilenceStopwatch.isRunning) {
      final elapsedWallMs = _activeSilenceStopwatch.elapsedMilliseconds;
      if (elapsedWallMs > 0) {
        final audioTraversed = math.min(
          _activeSilenceRemainingMs.toDouble(),
          elapsedWallMs * _activeSilenceSkipRate,
        );
        final savedMs = audioTraversed *
            ((1.0 / state.speed) - (1.0 / _activeSilenceSkipRate));
        if (savedMs > 0) {
          _recordSmoothRampSavedMs(savedMs);
        }
      }
    }
    _activeSilenceStopwatch.stop();
    _activeSilenceStopwatch.reset();
    _activeSilenceRemainingMs = 0;
    _activeSilenceIntervalEndMs = -1;
    _activeSilenceSkipRate = 0.0;
    if (wasSkipping) {
      state = state.copyWith(isSkippingSilenceActive: false);
    }
    if (wasSkipping && restoreRate) {
      final engine = _engine;
      if (engine != null) {
        unawaited(
          _applyPlaybackChainToEngine(engine, speedOverride: state.speed)
              .catchError((_) {}),
        );
      }
    }
  }

  @visibleForTesting
  void ingestSilenceIntervalsForTest(List<SilenceInterval> intervals) {
    _silenceController.addIntervals(intervals);
    if (state.isPlaying) {
      _evaluateSkipSilence(state.positionMs);
    }
  }

  // --- Feature 5: Folder Speed Resolution ---

  static String _normalizeFolderPath(String path) =>
      path.replaceAll('\\', '/').trim().toLowerCase();

  static String folderIdForTrack(AudioItem track) {
    if (track.folderId.trim().isNotEmpty) return track.folderId.trim();
    if (track.filePath.trim().isNotEmpty) {
      return p.dirname(track.filePath.trim()).toLowerCase();
    }
    if (track.folderName.trim().isNotEmpty) {
      return track.folderName.trim().toLowerCase();
    }
    return 'local_audio';
  }

  static bool _trackBelongsToFolder(
    AudioItem track,
    String folderId, {
    String? folderPath,
  }) {
    if (folderIdForTrack(track) == folderId) return true;
    final filePath = track.filePath.trim();
    if (filePath.isNotEmpty) {
      final dirNorm = _normalizeFolderPath(p.dirname(filePath));
      if (dirNorm == _normalizeFolderPath(folderId)) return true;
      if (folderPath != null &&
          folderPath.trim().isNotEmpty &&
          dirNorm == _normalizeFolderPath(folderPath)) {
        return true;
      }
    }
    return false;
  }

  Future<AudioFolderConfig?> _resolveFolderConfigForTrack(
    AudioItem track,
  ) async {
    if (_disposed || !ref.mounted) return null;
    try {
      final store = ref.read(dataStoreProvider);
      final fid = folderIdForTrack(track);
      final direct = await store.getAudioFolderConfig(fid);
      if (direct != null) return direct;
      if (_disposed || !ref.mounted) return null;
      final filePath = track.filePath.trim();
      if (filePath.isEmpty) return null;
      final dirNorm = _normalizeFolderPath(p.dirname(filePath));
      final all = await store.getAllAudioFolderConfigs();
      for (final cfg in all) {
        if (cfg.folderId == fid) return cfg;
        if (cfg.folderPath.trim().isNotEmpty &&
            _normalizeFolderPath(cfg.folderPath) == dirNorm) {
          return cfg;
        }
        if (_normalizeFolderPath(cfg.folderId) == dirNorm) {
          return cfg;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<({double speed, bool fromFolderConfig, String folderId})>
      _resolveTrackPlaybackSpeed(
    AudioItem track, {
    VideoHistory? history,
  }) async {
    final folderId = folderIdForTrack(track);
    if (_disposed || !ref.mounted) {
      return (speed: 1.0, fromFolderConfig: false, folderId: folderId);
    }
    final enteredNewFolder =
        _lastResolvedFolderId == null || _lastResolvedFolderId != folderId;
    final folderCfg = await _resolveFolderConfigForTrack(track);
    if (_disposed || !ref.mounted) {
      return (speed: 1.0, fromFolderConfig: false, folderId: folderId);
    }
    final hist = history ??
        await ref
            .read(dataStoreProvider)
            .getHistory(track.contentUri)
            .catchError((_) => null);
    if (_disposed || !ref.mounted) {
      return (speed: 1.0, fromFolderConfig: false, folderId: folderId);
    }
    final prefsDefault =
        (_prefsOrNull?.defaultAudioSpeed ?? 1.0).clamp(0.25, 3.0).toDouble();

    final folderSpeed = folderCfg?.customSpeed?.clamp(0.25, 3.0).toDouble();
    if (folderSpeed != null &&
        (enteredNewFolder || !_sessionSpeedOverrideInFolder)) {
      return (
        speed: folderSpeed,
        fromFolderConfig: true,
        folderId: folderId,
      );
    }

    if (!enteredNewFolder && _sessionSpeedOverrideInFolder) {
      return (
        speed: state.speed.clamp(0.25, 3.0).toDouble(),
        fromFolderConfig: false,
        folderId: folderId,
      );
    }

    if (hist != null &&
        hist.savedSpeed >= 0.25 &&
        hist.savedSpeed <= 3.0 &&
        (hist.savedSpeed - 1.0).abs() > 0.01) {
      return (
        speed: hist.savedSpeed,
        fromFolderConfig: false,
        folderId: folderId,
      );
    }

    return (
      speed: prefsDefault,
      fromFolderConfig: false,
      folderId: folderId,
    );
  }

  // --- Feature 6: Loudness Cache & ReplayGain Helpers ---

  Future<void> _ensureLoudnessCacheLoaded() async {
    if (_loudnessCacheLoaded) return;
    _loudnessCacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_loudnessCacheKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final item in decoded) {
        if (item is Map) {
          final info = AudioLoudnessInfo.fromJson(
            item.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (info.contentUri.isNotEmpty) {
            _loudnessCache[info.cacheKey] = info;
          }
        }
      }
      while (_loudnessCache.length > _maxLoudnessCacheEntries) {
        _loudnessCache.remove(_loudnessCache.keys.first);
      }
    } catch (_) {}
  }

  Future<AudioLoudnessInfo?> _getCachedLoudnessInfo(AudioItem track) async {
    await _ensureLoudnessCacheLoaded();
    final key = AudioLoudnessInfo.buildCacheKey(
      contentUri: track.contentUri,
      sizeBytes: track.sizeBytes,
      dateModifiedSec: track.dateModifiedSec,
    );
    final existing = _loudnessCache.remove(key);
    if (existing != null) {
      // Touch for LRU recency
      _loudnessCache[key] = existing;
    }
    return existing;
  }

  Future<void> _putCachedLoudnessInfo(AudioLoudnessInfo info) async {
    await _ensureLoudnessCacheLoaded();
    final key = info.cacheKey;
    _loudnessCache.remove(key);
    _loudnessCache[key] = info;
    while (_loudnessCache.length > _maxLoudnessCacheEntries) {
      _loudnessCache.remove(_loudnessCache.keys.first);
    }
    try {
      if (_disposed || !ref.mounted) return;
      if (ref.read(extendedMetadataProvider).incognitoMode) return;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed ||
          !ref.mounted ||
          ref.read(extendedMetadataProvider).incognitoMode) {
        return;
      }
      final encoded = jsonEncode(
        [for (final entry in _loudnessCache.values) entry.toJson()],
      );
      await prefs.setString(_loudnessCacheKey, encoded);
    } catch (_) {}
  }

  static double? _parseReplayGainDb(String? raw, {bool isR128 = false}) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final stripped =
        trimmed.replaceAll(RegExp(r'\s*dB\s*$', caseSensitive: false), '').trim();
    final parsed = double.tryParse(stripped);
    if (parsed == null || !parsed.isFinite) return null;
    if (isR128 && !trimmed.toLowerCase().contains('db') && parsed.abs() > 40) {
      // R128_TRACK_GAIN is stored in Q7.8 fixed-point (-23 LUFS reference, +5dB to align to -18 LUFS)
      return (parsed / 256.0).clamp(-24.0, 24.0);
    }
    return parsed.clamp(-24.0, 24.0);
  }

  ({double fallbackDb, double? activeGainDb}) _computePreOpenNormalization(
    AudioLoudnessInfo? cached,
    UserPreferences prefs,
  ) {
    final mode = prefs.audioNormalizationMode;
    if (mode == AudioNormalizationMode.off) {
      return (fallbackDb: 0.0, activeGainDb: null);
    }
    if (cached != null) {
      if (cached.hasReplayGainTag) {
        final rawTag = mode == AudioNormalizationMode.album
            ? (cached.tagAlbumGainDb ?? cached.tagTrackGainDb)
            : (cached.tagTrackGainDb ?? cached.tagAlbumGainDb);
        return (
          fallbackDb: prefs.replayGainFallbackDb,
          activeGainDb:
              rawTag != null ? (rawTag + prefs.replayGainPreampDb) : null,
        );
      }
      return (
        fallbackDb: cached.recommendedGainDb,
        activeGainDb: cached.recommendedGainDb,
      );
    }
    return (fallbackDb: prefs.replayGainFallbackDb, activeGainDb: null);
  }

  Future<void> _applyPreOpenReplayGain(
    PlayerEngineAdapter engine,
    AudioLoudnessInfo? cached,
    UserPreferences prefs,
  ) async {
    final pre = _computePreOpenNormalization(cached, prefs);
    _appliedPreOpenFallbackDb =
        prefs.audioNormalizationMode == AudioNormalizationMode.off
            ? 0.0
            : pre.fallbackDb;
    _activeRuntimeVolumeDb = 0.0;
    await MpvAudioPipeline.applyReplayGain(
      engine,
      mode: prefs.audioNormalizationMode,
      preampDb: prefs.replayGainPreampDb,
      fallbackGainDb: pre.fallbackDb,
      preventClipping: prefs.replayGainPreventClipping,
    );
  }

  Future<void> _inspectAndAnalyzeTrackLoudness({
    required PlayerEngineAdapter engine,
    required AudioItem track,
    required AudioLoudnessInfo? preCached,
    required UserPreferences prefs,
    required int gen,
  }) async {
    final mode = prefs.audioNormalizationMode;
    if (_disposed || gen != _playGen) return;
    if (mode == AudioNormalizationMode.off) {
      if (state.activeTrackGainDb != null || state.isAnalyzingLoudness) {
        state = state.copyWith(
          clearActiveTrackGainDb: true,
          isAnalyzingLoudness: false,
        );
      }
      return;
    }

    // Step 1: Check libmpv metadata properties for embedded ReplayGain/R128 tags
    String? rawTrackGain;
    String? rawAlbumGain;
    String? rawR128Gain;
    try {
      rawTrackGain =
          await engine.getMpvProperty('metadata/by-key/replaygain_track_gain');
      rawAlbumGain =
          await engine.getMpvProperty('metadata/by-key/replaygain_album_gain');
      rawR128Gain =
          await engine.getMpvProperty('metadata/by-key/r128_track_gain');
    } catch (_) {}

    if (_disposed || gen != _playGen) return;

    final tagTrackDb = _parseReplayGainDb(rawTrackGain) ??
        _parseReplayGainDb(rawR128Gain, isR128: true);
    final tagAlbumDb = _parseReplayGainDb(rawAlbumGain);
    if (tagTrackDb != null || tagAlbumDb != null) {
      final info = AudioLoudnessInfo(
        contentUri: track.contentUri,
        sizeBytes: track.sizeBytes,
        dateModifiedSec: track.dateModifiedSec,
        hasReplayGainTag: true,
        tagTrackGainDb: tagTrackDb,
        tagAlbumGainDb: tagAlbumDb,
        recommendedGainDb: tagTrackDb ?? tagAlbumDb ?? 0.0,
      );
      await _putCachedLoudnessInfo(info);
      if (_disposed || gen != _playGen) return;
      final effectiveTag = mode == AudioNormalizationMode.album
          ? (tagAlbumDb ?? tagTrackDb)
          : (tagTrackDb ?? tagAlbumDb);
      final hadRuntimeVol = _activeRuntimeVolumeDb.abs() >= 0.05;
      _activeRuntimeVolumeDb = 0.0;
      if (hadRuntimeVol) {
        await _applyPlaybackChainToEngine(
          engine,
          runtimeVolumeDbOverride: 0.0,
        ).catchError((_) {});
        if (_disposed || gen != _playGen) return;
      }
      state = state.copyWith(
        activeTrackGainDb: (effectiveTag ?? 0.0) + prefs.replayGainPreampDb,
        isAnalyzingLoudness: false,
      );
      return;
    }

    // Step 2: If already cached without tags, ensure UI badge is populated
    if (preCached != null) {
      final gain = preCached.hasReplayGainTag
          ? ((mode == AudioNormalizationMode.album
                  ? (preCached.tagAlbumGainDb ?? preCached.tagTrackGainDb)
                  : (preCached.tagTrackGainDb ?? preCached.tagAlbumGainDb)) ??
              0.0) +
              prefs.replayGainPreampDb
          : preCached.recommendedGainDb;
      final hadRuntimeVol = _activeRuntimeVolumeDb.abs() >= 0.05;
      if (hadRuntimeVol) {
        _activeRuntimeVolumeDb = 0.0;
        await _applyPlaybackChainToEngine(
          engine,
          runtimeVolumeDbOverride: 0.0,
        ).catchError((_) {});
        if (_disposed || gen != _playGen) return;
      }
      state = state.copyWith(
        activeTrackGainDb: gain,
        isAnalyzingLoudness: false,
      );
      return;
    }

    // Step 3: Uncached & no libmpv ReplayGain tags -> native loudness scan
    if (!prefs.autoAnalyzeTrackLoudness) {
      state = state.copyWith(
        activeTrackGainDb: prefs.replayGainFallbackDb,
        isAnalyzingLoudness: false,
      );
      return;
    }

    if ((_inFlightLoudnessGen == gen &&
            _inFlightLoudnessUri == track.contentUri) ||
        (_completedLoudnessGen == gen &&
            _completedLoudnessUri == track.contentUri)) {
      return;
    }

    _inFlightLoudnessGen = gen;
    _inFlightLoudnessUri = track.contentUri;
    state = state.copyWith(isAnalyzingLoudness: true);
    AudioLoudnessScanResult? scan;
    try {
      scan = await _bridge.analyzeAudioLoudness(track.contentUri);
    } catch (_) {
      scan = null;
    } finally {
      if (_inFlightLoudnessGen == gen &&
          _inFlightLoudnessUri == track.contentUri) {
        _inFlightLoudnessGen = -1;
        _inFlightLoudnessUri = null;
      }
    }
    if (_disposed || gen != _playGen) return;

    _completedLoudnessGen = gen;
    _completedLoudnessUri = track.contentUri;

    if (scan == null) {
      state = state.copyWith(
        activeTrackGainDb: prefs.replayGainFallbackDb,
        isAnalyzingLoudness: false,
      );
      return;
    }

    final info = AudioLoudnessInfo(
      contentUri: track.contentUri,
      sizeBytes: track.sizeBytes,
      dateModifiedSec: track.dateModifiedSec,
      hasReplayGainTag: scan.hasReplayGainTag,
      tagTrackGainDb: scan.tagTrackGainDb,
      tagAlbumGainDb: scan.tagAlbumGainDb,
      measuredRmsDbfs: scan.measuredRmsDbfs,
      peakDbfs: scan.peakDbfs,
      recommendedGainDb: scan.recommendedGainDb,
    );
    await _putCachedLoudnessInfo(info);
    if (_disposed || gen != _playGen) return;

    if (scan.hasReplayGainTag) {
      final tagGain = mode == AudioNormalizationMode.album
          ? (scan.tagAlbumGainDb ?? scan.tagTrackGainDb)
          : (scan.tagTrackGainDb ?? scan.tagAlbumGainDb);
      _activeRuntimeVolumeDb = 0.0;
      state = state.copyWith(
        activeTrackGainDb:
            (tagGain ?? scan.recommendedGainDb) + prefs.replayGainPreampDb,
        isAnalyzingLoudness: false,
      );
      return;
    }

    // Apply runtime delta gain immediately on the active track since
    // replaygain-fallback does not hot-reload mid-stream in libmpv.
    final delta = (scan.recommendedGainDb - _appliedPreOpenFallbackDb)
        .clamp(-24.0, 24.0)
        .toDouble();
    _activeRuntimeVolumeDb = delta;
    await _applyPlaybackChainToEngine(
      engine,
      runtimeVolumeDbOverride: _activeRuntimeVolumeDb,
    ).catchError((_) {});
    if (_disposed || gen != _playGen) return;
    state = state.copyWith(
      activeTrackGainDb: scan.recommendedGainDb,
      isAnalyzingLoudness: false,
    );
  }

  UserPreferences _effectiveNormPrefs() {
    final base = _prefsOrNull ?? const UserPreferences();
    return base.copyWith(
      audioNormalizationMode: state.normalizationMode,
      replayGainPreampDb: _activePreampDb,
      replayGainFallbackDb: _activeFallbackDb,
      replayGainPreventClipping: _activePreventClipping,
      autoAnalyzeTrackLoudness: _activeAutoAnalyzeLoudness,
    );
  }

  Future<void> _syncNormalizationFromPrefs(UserPreferences prefs) async {
    if (_disposed || !ref.mounted) return;
    final mode = prefs.audioNormalizationMode;
    final nextPreamp = prefs.replayGainPreampDb.clamp(-15.0, 15.0).toDouble();
    final nextFallback =
        prefs.replayGainFallbackDb.clamp(-15.0, 6.0).toDouble();
    final nextPrevent = prefs.replayGainPreventClipping;
    final nextAutoAnalyze = prefs.autoAnalyzeTrackLoudness;

    final configUnchanged = mode == state.normalizationMode &&
        (nextPreamp - _activePreampDb).abs() <= 0.005 &&
        (nextFallback - _activeFallbackDb).abs() <= 0.005 &&
        nextPrevent == _activePreventClipping &&
        nextAutoAnalyze == _activeAutoAnalyzeLoudness;
    if (configUnchanged && (state.activeTrack == null || mode == AudioNormalizationMode.off)) {
      return;
    }

    final autoAnalyzeTurnedOn =
        !_activeAutoAnalyzeLoudness && nextAutoAnalyze;
    if (autoAnalyzeTurnedOn) {
      _completedLoudnessGen = -1;
      _completedLoudnessUri = null;
    }

    _activePreampDb = nextPreamp;
    _activeFallbackDb = nextFallback;
    _activePreventClipping = nextPrevent;
    _activeAutoAnalyzeLoudness = nextAutoAnalyze;
    state = state.copyWith(normalizationMode: mode);
    final engine = _engine;
    final track = state.activeTrack;
    if (engine == null || track == null) {
      if (mode == AudioNormalizationMode.off) {
        _activeRuntimeVolumeDb = 0.0;
        state = state.copyWith(
          clearActiveTrackGainDb: true,
          isAnalyzingLoudness: false,
        );
      }
      return;
    }
    final gen = _playGen;
    final cached = await _getCachedLoudnessInfo(track);
    if (_disposed || !ref.mounted || gen != _playGen) return;

    if (mode == AudioNormalizationMode.off) {
      _activeRuntimeVolumeDb = 0.0;
      _appliedPreOpenFallbackDb = 0.0;
      await MpvAudioPipeline.applyReplayGain(
        engine,
        mode: AudioNormalizationMode.off,
        preampDb: 0.0,
        fallbackGainDb: 0.0,
        preventClipping: prefs.replayGainPreventClipping,
      ).catchError((_) {});
      await _applyPlaybackChainToEngine(engine, runtimeVolumeDbOverride: 0.0)
          .catchError((_) {});
      if (!_disposed && ref.mounted && gen == _playGen) {
        state = state.copyWith(
          clearActiveTrackGainDb: true,
          isAnalyzingLoudness: false,
        );
      }
      return;
    }

    await MpvAudioPipeline.applyReplayGain(
      engine,
      mode: mode,
      preampDb: _activePreampDb,
      fallbackGainDb: cached != null && !cached.hasReplayGainTag
          ? cached.recommendedGainDb
          : _activeFallbackDb,
      preventClipping: _activePreventClipping,
    ).catchError((_) {});

    if (cached != null && !cached.hasReplayGainTag) {
      final delta = (cached.recommendedGainDb - _appliedPreOpenFallbackDb)
          .clamp(-24.0, 24.0)
          .toDouble();
      _activeRuntimeVolumeDb = delta;
      await _applyPlaybackChainToEngine(engine, runtimeVolumeDbOverride: delta)
          .catchError((_) {});
    }

    await _inspectAndAnalyzeTrackLoudness(
      engine: engine,
      track: track,
      preCached: cached,
      prefs: prefs,
      gen: gen,
    );
    unawaited(_syncGaplessPreload());
  }

  Future<void> setNormalizationMode(
    AudioNormalizationMode mode, {
    bool persistPref = true,
  }) async {
    if (_disposed || !ref.mounted) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserNormOverride = true;
    }
    if (mode == state.normalizationMode) return;
    final updated = _effectiveNormPrefs().copyWith(audioNormalizationMode: mode);
    await _syncNormalizationFromPrefs(updated);
    if (persistPref && !_disposed && ref.mounted) {
      unawaited(
        ref.read(userPreferencesProvider.notifier).setAudioNormalizationMode(mode),
      );
    }
  }

  Future<void> setReplayGainPreampDb(
    double db, {
    bool persistPref = true,
  }) async {
    if (_disposed || !ref.mounted) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserNormOverride = true;
    }
    final safe = db.clamp(-15.0, 15.0).toDouble();
    if ((safe - _activePreampDb).abs() <= 0.005) return;
    final updated = _effectiveNormPrefs().copyWith(replayGainPreampDb: safe);
    await _syncNormalizationFromPrefs(updated);
    if (persistPref && !_disposed && ref.mounted) {
      unawaited(
        ref.read(userPreferencesProvider.notifier).setReplayGainPreampDb(safe),
      );
    }
  }

  Future<void> setReplayGainFallbackDb(
    double db, {
    bool persistPref = true,
  }) async {
    if (_disposed || !ref.mounted) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserNormOverride = true;
    }
    final safe = db.clamp(-15.0, 6.0).toDouble();
    if ((safe - _activeFallbackDb).abs() <= 0.005) return;
    final updated = _effectiveNormPrefs().copyWith(replayGainFallbackDb: safe);
    await _syncNormalizationFromPrefs(updated);
    if (persistPref && !_disposed && ref.mounted) {
      unawaited(
        ref
            .read(userPreferencesProvider.notifier)
            .setReplayGainFallbackDb(safe),
      );
    }
  }

  Future<void> setReplayGainPreventClipping(
    bool prevent, {
    bool persistPref = true,
  }) async {
    if (_disposed || !ref.mounted) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserNormOverride = true;
    }
    if (prevent == _activePreventClipping) return;
    final updated =
        _effectiveNormPrefs().copyWith(replayGainPreventClipping: prevent);
    await _syncNormalizationFromPrefs(updated);
    if (persistPref && !_disposed && ref.mounted) {
      unawaited(
        ref
            .read(userPreferencesProvider.notifier)
            .setReplayGainPreventClipping(prevent),
      );
    }
  }

  Future<void> setAutoAnalyzeTrackLoudness(
    bool enabled, {
    bool persistPref = true,
  }) async {
    if (_disposed || !ref.mounted) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserNormOverride = true;
    }
    if (enabled == _activeAutoAnalyzeLoudness) return;
    final updated =
        _effectiveNormPrefs().copyWith(autoAnalyzeTrackLoudness: enabled);
    await _syncNormalizationFromPrefs(updated);
    if (persistPref && !_disposed && ref.mounted) {
      unawaited(
        ref
            .read(userPreferencesProvider.notifier)
            .setAutoAnalyzeTrackLoudness(enabled),
      );
    }
  }

  // --- Feature 2: Gapless Preloading & Dual-Deck Crossfade ---

  ({int index, AudioItem track, bool fromShuffleBag})? _peekNextTrack() {
    final q = state.queue;
    if (q.isEmpty) return null;
    if (state.repeatMode == AudioRepeatMode.one) return null;
    if (state.abRepeat.isActive) return null;
    if (state.sleepTimerMode == AudioSleepTimerMode.endOfTrack) return null;
    if (state.sleepTimerMode == AudioSleepTimerMode.afterTracks &&
        state.sleepRemainingTracks <= 1) {
      return null;
    }

    if (state.shuffleEnabled && q.length > 1) {
      if (_shuffleBag.isNotEmpty) {
        final idx = _shuffleBag.last;
        if (idx >= 0 && idx < q.length && idx != state.currentIndex) {
          return (index: idx, track: q[idx], fromShuffleBag: true);
        }
      }
      if (state.repeatMode == AudioRepeatMode.all) {
        final wrapIdx = _resolveWrapShuffleNextIndex(
          q.length,
          state.currentIndex,
        );
        if (wrapIdx != null) {
          return (index: wrapIdx, track: q[wrapIdx], fromShuffleBag: true);
        }
      }
      return null;
    }

    if (state.currentIndex >= 0 && state.currentIndex < q.length - 1) {
      final idx = state.currentIndex + 1;
      return (index: idx, track: q[idx], fromShuffleBag: false);
    }
    if (state.repeatMode == AudioRepeatMode.all && q.length > 1) {
      return (index: 0, track: q[0], fromShuffleBag: false);
    }
    return null;
  }

  Future<bool> _canGaplesslyPreloadTrack(AudioItem nextTrack) async {
    if (_disposed || !ref.mounted) return false;
    if (_activeRuntimeVolumeDb.abs() >= 0.05) return false;
    final currentSpeed = state.speed;
    final normMode = state.normalizationMode;
    // Require pre-open pipeline reconfiguration if next track has a different
    // folder custom speed, custom saved track speed, or unapplied cached loudness.
    final nextSpeedInfo = await _resolveTrackPlaybackSpeed(nextTrack);
    if (_disposed || !ref.mounted) return false;
    if ((nextSpeedInfo.speed - currentSpeed).abs() > 0.01) {
      return false;
    }
    if (normMode != AudioNormalizationMode.off) {
      final cached = await _getCachedLoudnessInfo(nextTrack);
      if (_disposed || !ref.mounted) return false;
      if (cached != null && !cached.hasReplayGainTag) {
        if ((cached.recommendedGainDb - _appliedPreOpenFallbackDb).abs() >
            0.05) {
          return false;
        }
      }
    }
    return true;
  }

  Future<void> _syncGaplessPreload() async {
    if (_disposed || !ref.mounted) return;
    final preloadGen = ++_preloadGen;
    final engine = _engine;
    if (engine == null) {
      _preloadedNextUri = null;
      _preloadedNextTrackIndex = null;
      _preloadedNextFromShuffleBag = false;
      return;
    }

    final gen = _playGen;
    final candidate = _peekNextTrack();
    final gaplessAllowed = state.gaplessPlaybackEnabled &&
        state.crossfadeDurationSec == 0 &&
        candidate != null;

    if (!gaplessAllowed) {
      if (_preloadedNextUri != null || _preloadedNextTrackIndex != null) {
        _preloadedNextUri = null;
        _preloadedNextTrackIndex = null;
        _preloadedNextFromShuffleBag = false;
      }
      await engine.preloadNextUri(null).catchError((_) {});
      return;
    }

    final canPreload = await _canGaplesslyPreloadTrack(candidate.track);
    if (_disposed ||
        !ref.mounted ||
        preloadGen != _preloadGen ||
        gen != _playGen ||
        !identical(_engine, engine)) {
      return;
    }

    if (!canPreload) {
      _preloadedNextUri = null;
      _preloadedNextTrackIndex = null;
      _preloadedNextFromShuffleBag = false;
      await engine.preloadNextUri(null).catchError((_) {});
      return;
    }

    _preloadedNextUri = candidate.track.contentUri;
    _preloadedNextTrackIndex = candidate.index;
    _preloadedNextFromShuffleBag = candidate.fromShuffleBag;
    await engine.preloadNextUri(candidate.track.contentUri).catchError((_) {});
  }

  Future<void> setGaplessPlaybackEnabled(
    bool enabled, {
    bool persistPref = true,
  }) async {
    if (_disposed) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserGaplessOverride = true;
    }
    state = state.copyWith(gaplessPlaybackEnabled: enabled);
    final engine = _engine;
    if (engine != null) {
      await engine.setGaplessAudio(enabled).catchError((_) {});
    }
    await _syncGaplessPreload();
    if (persistPref) {
      unawaited(
        ref
            .read(userPreferencesProvider.notifier)
            .setGaplessPlaybackEnabled(enabled),
      );
    }
  }

  Future<void> setCrossfadeDurationSec(
    int seconds, {
    bool persistPref = true,
  }) async {
    if (_disposed) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserCrossfadeOverride = true;
    }
    final safe = seconds.clamp(0, 12);
    state = state.copyWith(crossfadeDurationSec: safe);
    if (safe == 0) {
      _cancelCrossfade(restoreDeckAVolume: true);
    }
    await _syncGaplessPreload();
    if (persistPref) {
      unawaited(
        ref
            .read(userPreferencesProvider.notifier)
            .setCrossfadeDurationSec(safe),
      );
    }
  }

  int _computeEffectiveCrossfadeMs(int trackDurationMs) {
    final requestedMs = state.crossfadeDurationSec * 1000;
    if (requestedMs <= 0 || trackDurationMs <= 1000) return 0;
    if (trackDurationMs < requestedMs * 2) {
      final clamped = (trackDurationMs ~/ 3).clamp(0, requestedMs);
      return clamped >= 250 ? clamped : 0;
    }
    return requestedMs;
  }

  void _evaluateCrossfadeAtPosition(int positionMs) {
    if (_disposed || !state.isPlaying || state.isCompleted) return;
    if (state.crossfadeDurationSec <= 0) return;

    final track = state.activeTrack;
    if (track == null) return;
    final durMs = state.durationMs > 0 ? state.durationMs : track.durationMs;
    final effectiveMs = _computeEffectiveCrossfadeMs(durMs);
    if (effectiveMs <= 0) {
      if (_crossfadeDeckEngine != null || state.isCrossfading) {
        _cancelCrossfade(restoreDeckAVolume: true);
      }
      return;
    }

    final candidate = _peekNextTrack();
    if (candidate == null) {
      if (_crossfadeDeckEngine != null || state.isCrossfading) {
        _cancelCrossfade(restoreDeckAVolume: true);
      }
      return;
    }

    final remainingMs = durMs - positionMs;
    // If user sought backward outside crossfade window, cancel active/warmed deck
    if (remainingMs > effectiveMs + 1500) {
      if (_crossfadeDeckEngine != null || state.isCrossfading) {
        _cancelCrossfade(restoreDeckAVolume: true);
      }
      return;
    }

    if (remainingMs <= effectiveMs + 1000 && remainingMs > 0) {
      if (_crossfadeDeckEngine == null &&
          !_isWarmingCrossfadeDeck &&
          _crossfadeWarmFailedGen != _playGen) {
        unawaited(_warmCrossfadeDeck(candidate));
      }
      if (_crossfadeDeckEngine != null &&
          !state.isCrossfading &&
          remainingMs <= effectiveMs) {
        _startCrossfadeTransition(effectiveMs);
      }
    }
  }

  PlayerEngineAdapter _createEngineInstance(
    AudioItem track, {
    PlayerEngineFactory? factoryOverride,
  }) {
    final factory = factoryOverride ?? _lastEngineFactory;
    if (factory != null) {
      return factory(DecoderMode.autoHwPlus);
    }
    if (!_deviceCapsProbed) {
      _deviceCapsProbed = true;
      unawaited(
        _bridge.getDeviceCapabilities().then((caps) {
          _isLowRamDevice = !caps.isFlagship && caps.refreshRateHz <= 60;
        }).catchError((_) {}),
      );
    }
    return MpvPlayerEngineAdapter(
      initialDecoder: DecoderMode.autoHwPlus,
      audioOnly: true,
      lowRamDevice: _isLowRamDevice,
    );
  }

  /// Plays an isolated `[startMs, endMs]` segment preview for Audio Cutter
  /// without mutating the active queue, active track, or user A-B Repeat state,
  /// and automatically stops cleanly upon reaching [endMs].
  Future<void> startPreviewSegment(
    AudioItem track,
    int startMs,
    int endMs, {
    PlayerEngineFactory? engineFactory,
    VoidCallback? onPreviewEnded,
  }) async {
    if (_disposed || endMs <= startMs) return;
    final safeStart = startMs < 0 ? 0 : startMs;
    final safeEnd = endMs;
    final gen = ++_previewGen;

    _disposePreviewEngine();

    // Pause main playback temporarily while previewing so audio never collides.
    if (state.isPlaying && _engine != null) {
      await togglePlayPause();
    }
    if (_disposed || gen != _previewGen) return;

    PlayerEngineAdapter? preview;
    try {
      final factory = engineFactory ?? _lastEngineFactory;
      preview = _createEngineInstance(track, factoryOverride: factory);
      if (identical(preview, _engine)) {
        // Test mocks returning a singleton engine cannot run dual instances.
        _setPreviewActive(true);
        final spanMs = (safeEnd - safeStart).clamp(50, 600000);
        _previewAutoStopTimer = Timer(Duration(milliseconds: spanMs), () {
          if (_disposed || gen != _previewGen) return;
          unawaited(stopPreviewSegment().whenComplete(() {
            onPreviewEnded?.call();
          }));
        });
        return;
      }

      _previewEngine = preview;
      _setPreviewActive(true);

      _previewPosSub = preview.positionStream.listen((pos) {
        if (_disposed || gen != _previewGen) return;
        if (pos.inMilliseconds >= safeEnd) {
          unawaited(stopPreviewSegment().whenComplete(() {
            onPreviewEnded?.call();
          }));
        }
      });
      _previewCompletedSub = preview.completedStream.listen((completed) {
        if (_disposed || gen != _previewGen || !completed) return;
        unawaited(stopPreviewSegment().whenComplete(() {
          onPreviewEnded?.call();
        }));
      });

      final spanMs = (safeEnd - safeStart).clamp(50, 600000);
      _previewAutoStopTimer = Timer(Duration(milliseconds: spanMs + 150), () {
        if (_disposed || gen != _previewGen) return;
        unawaited(stopPreviewSegment().whenComplete(() {
          onPreviewEnded?.call();
        }));
      });

      await preview.open(
        track.contentUri,
        decoderMode: DecoderMode.autoHwPlus,
        startPosition: Duration(milliseconds: safeStart),
        speed: 1.0,
        autoPlay: true,
      );
    } catch (_) {
      _disposePreviewEngine();
      onPreviewEnded?.call();
    }
  }

  /// Stops any active isolated segment preview without mutating main queue or
  /// inadvertently resuming main playback.
  Future<void> stopPreviewSegment() async {
    _previewGen++;
    _disposePreviewEngine();
  }

  void _disposePreviewEngine() {
    _previewAutoStopTimer?.cancel();
    _previewAutoStopTimer = null;
    final posSub = _previewPosSub;
    final compSub = _previewCompletedSub;
    _previewPosSub = null;
    _previewCompletedSub = null;
    if (posSub != null) unawaited(posSub.cancel());
    if (compSub != null) unawaited(compSub.cancel());
    final preview = _previewEngine;
    _previewEngine = null;
    _setPreviewActive(false);
    if (preview != null && !identical(preview, _engine)) {
      unawaited(preview.pause().catchError((_) {}));
      unawaited(preview.dispose().catchError((_) {}));
    }
  }

  Future<void> _warmCrossfadeDeck(
    ({int index, AudioItem track, bool fromShuffleBag}) candidate,
  ) async {
    final gen = _playGen;
    _isWarmingCrossfadeDeck = true;
    PlayerEngineAdapter? deckB;
    try {
      final deckBFactory =
          crossfadeEngineFactoryOverride ?? _lastEngineFactory;
      deckB = _createEngineInstance(
        candidate.track,
        factoryOverride: deckBFactory,
      );
      if (identical(deckB, _engine)) {
        // Single-instance mock without a distinct Deck B factory cannot run
        // dual-deck crossfade simultaneously without clobbering Deck A.
        _crossfadeWarmFailedGen = gen;
        return;
      }

      final prefs = _effectiveNormPrefs();
      final nextSpeedInfo = await _resolveTrackPlaybackSpeed(candidate.track);
      final cachedLoudness = await _getCachedLoudnessInfo(candidate.track);
      if (_disposed || !ref.mounted || gen != _playGen || state.crossfadeDurationSec <= 0) {
        unawaited(deckB.dispose().catchError((_) {}));
        return;
      }

      await deckB.setGaplessAudio(state.gaplessPlaybackEnabled).catchError((_) {});
      final preNorm = _computePreOpenNormalization(cachedLoudness, prefs);
      await MpvAudioPipeline.applyReplayGain(
        deckB,
        mode: prefs.audioNormalizationMode,
        preampDb: prefs.replayGainPreampDb,
        fallbackGainDb: preNorm.fallbackDb,
        preventClipping: prefs.replayGainPreventClipping,
      ).catchError((_) {});
      await deckB.setMpvProperty('volume', '0.00').catchError((_) {});
      await deckB.setVolume(0.0).catchError((_) {});

      await deckB.open(
        candidate.track.contentUri,
        decoderMode: DecoderMode.autoHwPlus,
        speed: nextSpeedInfo.speed,
        autoPlay: false,
      );
      if (_disposed || gen != _playGen || state.crossfadeDurationSec <= 0) {
        unawaited(deckB.dispose().catchError((_) {}));
        return;
      }

      await _applyPlaybackChainToEngine(
        deckB,
        speedOverride: nextSpeedInfo.speed,
        runtimeVolumeDbOverride: 0.0,
      ).catchError((_) {});
      await MpvAudioPipeline.applyAudioDelay(deckB, state.bluetoothDelayMs)
          .catchError((_) {});
      await deckB.setMpvProperty('volume', '0.00').catchError((_) {});
      await deckB.setVolume(0.0).catchError((_) {});

      _crossfadeDeckEngine = deckB;
      _crossfadeTargetIndex = candidate.index;
      _crossfadeTargetTrack = candidate.track;
      _crossfadeTargetSpeed = nextSpeedInfo.speed;
      _crossfadeTargetFromShuffleBag = candidate.fromShuffleBag;
      _crossfadeTargetFolderSpeedSource = nextSpeedInfo.fromFolderConfig;
      _crossfadeTargetFolderId = nextSpeedInfo.folderId;
    } catch (_) {
      _crossfadeWarmFailedGen = gen;
      if (deckB != null && !identical(deckB, _engine)) {
        unawaited(deckB.dispose().catchError((_) {}));
      }
    } finally {
      _isWarmingCrossfadeDeck = false;
    }
  }

  void _startCrossfadeTransition(int effectiveMs) {
    final deckB = _crossfadeDeckEngine;
    if (deckB == null || _disposed || state.isCrossfading) return;

    _crossfadeElapsedMs = 0;
    _crossfadeEffectiveDurationMs = effectiveMs;
    _crossfadeStopwatch
      ..reset()
      ..start();
    _deckAFadeMultiplier = 1.0;
    _deckBFadeMultiplier = 0.0;
    state = state.copyWith(isCrossfading: true);

    unawaited(deckB.play().catchError((_) {}));
    _crossfadeTimer?.cancel();
    _crossfadeTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      _tickCrossfade();
    });
  }

  void _tickCrossfade() {
    if (_disposed || !state.isCrossfading) return;
    final deckA = _engine;
    final deckB = _crossfadeDeckEngine;
    if (deckA == null || deckB == null) {
      _cancelCrossfade(restoreDeckAVolume: true);
      return;
    }

    _crossfadeElapsedMs = _crossfadeStopwatch.elapsedMilliseconds;
    final t = (_crossfadeElapsedMs / _crossfadeEffectiveDurationMs)
        .clamp(0.0, 1.0);
    _deckAFadeMultiplier = math.cos(t * math.pi / 2.0);
    _deckBFadeMultiplier = math.sin(t * math.pi / 2.0);

    final volA = _computeEffectiveVolume(deckMultiplier: _deckAFadeMultiplier);
    final volB = _computeEffectiveVolume(deckMultiplier: _deckBFadeMultiplier);

    if (!_volumeUpdateInFlightA) {
      _volumeUpdateInFlightA = true;
      unawaited(
        deckA
            .setMpvProperty('volume', volA.toStringAsFixed(2))
            .catchError((_) {})
            .whenComplete(() => _volumeUpdateInFlightA = false),
      );
    }
    if (!_volumeUpdateInFlightB) {
      _volumeUpdateInFlightB = true;
      unawaited(
        deckB
            .setMpvProperty('volume', volB.toStringAsFixed(2))
            .catchError((_) {})
            .whenComplete(() => _volumeUpdateInFlightB = false),
      );
    }

    if (t >= 1.0) {
      unawaited(_completeCrossfadePromotion());
    }
  }

  Future<void> _completeCrossfadePromotion() async {
    if (_disposed || !state.isCrossfading) return;
    if (state.repeatMode == AudioRepeatMode.one ||
        state.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
      _cancelCrossfade(restoreDeckAVolume: true);
      if (state.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
        await _executeSleepTimerExpiry();
      }
      return;
    }
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _crossfadeStopwatch.stop();
    _crossfadeStopwatch.reset();

    final oldDeckA = _engine;
    final deckB = _crossfadeDeckEngine;
    final nextTrack = _crossfadeTargetTrack;
    final nextIdx = _crossfadeTargetIndex;
    if (deckB == null || nextTrack == null || nextIdx == null) {
      _cancelCrossfade(restoreDeckAVolume: true);
      return;
    }

    // Handle Sleep Timer track count on natural transition BEFORE promoting
    if (state.sleepTimerMode == AudioSleepTimerMode.afterTracks) {
      final dec = SleepTimerController.decrementTrack(_sleepControllerMode);
      _sleepControllerMode = dec.mode;
      if (dec.shouldPause) {
        // Dispose Deck B cleanly without switching activeTrack or leaking Deck A streams
        _cancelCrossfade(restoreDeckAVolume: false);
        _persistAudioHistory(isCompleted: true, forceWidgetSync: true);
        await _executeSleepTimerExpiry();
        return;
      }
      final rem = (_sleepControllerMode as SleepTimerTrackCount).remainingTracks;
      state = state.copyWith(sleepRemainingTracks: rem);
    }

    // Clear Deck B refs before mutating state so _cancelCrossfade won't dispose it
    _crossfadeDeckEngine = null;
    _crossfadeTargetTrack = null;
    _crossfadeTargetIndex = null;
    final fromShuffle = _crossfadeTargetFromShuffleBag;
    final nextSpeed = _crossfadeTargetSpeed;
    final nextFolderSource = _crossfadeTargetFolderSpeedSource;
    final nextFolderId = _crossfadeTargetFolderId;
    _crossfadeTargetFromShuffleBag = false;
    _crossfadeTargetFolderSpeedSource = false;
    _crossfadeTargetFolderId = null;

    // Persist outgoing track as completed and flush outgoing listening stats
    _flushAudioListeningStats();
    _persistAudioHistory(isCompleted: true, forceWidgetSync: true);

    final prevIndex = state.currentIndex;
    if (state.shuffleEnabled &&
        prevIndex >= 0 &&
        prevIndex < state.queue.length &&
        prevIndex != nextIdx) {
      _shuffleHistory.add(prevIndex);
      if (_shuffleHistory.length > 200) _shuffleHistory.removeAt(0);
      if (fromShuffle) {
        if (_shuffleBag.isEmpty && state.repeatMode == AudioRepeatMode.all) {
          _rebuildShuffleBag(excludeIndex: nextIdx);
        } else {
          _shuffleBag.remove(nextIdx);
        }
        _clearShuffleWrapPreview();
      }
    }
    if (state.hasShuffleRemaining != _shuffleBag.isNotEmpty) {
      state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    }

    final gen = ++_playGen;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _activeRuntimeVolumeDb = 0.0;
    _cancelSilenceAnalysis();

    // Unbind Deck A streams and promote Deck B -> _engine
    await _unbindEngineStreams();
    _engine = deckB;
    _lastPlaylistIndex = 0;
    _preloadedNextUri = null;
    _preloadedNextTrackIndex = null;
    _preloadedNextFromShuffleBag = false;
    _deckAFadeMultiplier = 1.0;
    _deckBFadeMultiplier = 0.0;

    if (nextFolderId != null) {
      if (_lastResolvedFolderId != nextFolderId) {
        _sessionSpeedOverrideInFolder = false;
      }
      _lastResolvedFolderId = nextFolderId;
    }

    final fullVol = _computeEffectiveVolume(deckMultiplier: 1.0);
    await deckB.setMpvProperty('volume', fullVol.toStringAsFixed(2)).catchError((_) {});
    await deckB.setVolume(fullVol).catchError((_) {});

    _bindEngineStreams(deckB, ++_engineSessionGen);

    final prefs = _effectiveNormPrefs();
    final cached = await _getCachedLoudnessInfo(nextTrack);
    if (_disposed || !ref.mounted || gen != _playGen) {
      if (oldDeckA != null && !identical(oldDeckA, deckB)) {
        unawaited(oldDeckA.dispose().catchError((_) {}));
      }
      return;
    }
    final preNorm = _computePreOpenNormalization(cached, prefs);
    _appliedPreOpenFallbackDb =
        prefs.audioNormalizationMode == AudioNormalizationMode.off
            ? 0.0
            : preNorm.fallbackDb;

    final updatedQueues = _snapshotActiveQueue(
      currentIndexOverride: nextIdx,
      lastPlayedTrackUriOverride: nextTrack.contentUri,
      lastPositionMsOverride: 0,
    );
    _lastActiveTrackForStats = nextTrack;
    _setPositionTick(0);
    state = state.copyWith(
      queues: updatedQueues,
      activeTrack: nextTrack,
      currentIndex: nextIdx,
      positionMs: 0,
      durationMs: nextTrack.durationMs,
      speed: nextSpeed,
      activeFolderSpeedSource: nextFolderSource,
      isPlaying: true,
      isCompleted: false,
      isCrossfading: false,
      abRepeat: const ABRepeatState(),
      hasShuffleHistory: _shuffleHistory.isNotEmpty,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
      skipSilenceUnsupported: false,
      isSkippingSilenceActive: false,
      activeTrackGainDb: preNorm.activeGainDb,
      clearActiveTrackGainDb: preNorm.activeGainDb == null,
    );
    _startListeningTimer();
    _recordPlayCountForTrack(nextTrack);
    _syncNowPlaying();
    _scheduleSessionPersist();

    if (oldDeckA != null && !identical(oldDeckA, deckB)) {
      unawaited(oldDeckA.dispose().catchError((_) {}));
    }

    _historyReadyForGen = gen;
    _startSilenceAnalysisIfNeeded(nextTrack);
    _persistAudioHistory(forceWidgetSync: true);
    await _inspectAndAnalyzeTrackLoudness(
      engine: deckB,
      track: nextTrack,
      preCached: cached,
      prefs: prefs,
      gen: gen,
    );
    await _syncGaplessPreload();
  }

  void _cancelCrossfade({required bool restoreDeckAVolume}) {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _crossfadeStopwatch.stop();
    _crossfadeStopwatch.reset();
    _crossfadeElapsedMs = 0;
    _crossfadeEffectiveDurationMs = 0;
    _deckAFadeMultiplier = 1.0;
    _deckBFadeMultiplier = 0.0;
    _volumeUpdateInFlightA = false;
    _volumeUpdateInFlightB = false;

    _disposeCrossfadeDeck();
    if (!_disposed && ref.mounted && state.isCrossfading) {
      state = state.copyWith(isCrossfading: false);
    }
    if (restoreDeckAVolume && _engine != null && !_disposed) {
      final vol = _computeEffectiveVolume(deckMultiplier: 1.0);
      unawaited(
        _engine!.setMpvProperty('volume', vol.toStringAsFixed(2)).catchError((_) {}),
      );
      unawaited(_engine!.setVolume(vol).catchError((_) {}));
    }
  }

  void _disposeCrossfadeDeck() {
    final deckB = _crossfadeDeckEngine;
    _crossfadeDeckEngine = null;
    _crossfadeTargetIndex = null;
    _crossfadeTargetTrack = null;
    _crossfadeTargetFromShuffleBag = false;
    _crossfadeTargetFolderSpeedSource = false;
    _crossfadeTargetFolderId = null;
    if (deckB != null && !identical(deckB, _engine)) {
      unawaited(deckB.dispose().catchError((_) {}));
    }
  }

  // --- Playback Lifecycle ---

  Future<void> playVideoAsAudio(
    VideoItem video, {
    PlayerEngineFactory? engineFactory,
  }) {
    final audio = AudioItem(
      id: video.id,
      contentUri: video.contentUri,
      title: video.title,
      artist: video.folderName,
      album: video.folderName,
      durationMs: video.durationMs,
      sizeBytes: video.sizeBytes,
      formatBadge: video.containerBadge,
      filePath: video.filePath,
      folderId: video.folderId,
      folderName: video.folderName,
      dateAddedSec: video.dateAddedSec,
      dateModifiedSec: video.dateModifiedSec,
      mimeType: video.mimeType,
    );
    return playTrack(
      audio,
      engineFactory: engineFactory,
      queue: [audio],
      startIndex: 0,
    );
  }

  Future<void> _unbindEngineStreams() async {
    final playingSub = _playingSub;
    final posSub = _posSub;
    final durSub = _durSub;
    final completedSub = _completedSub;
    final playlistPosSub = _playlistPosSub;
    _playingSub = null;
    _posSub = null;
    _durSub = null;
    _completedSub = null;
    _playlistPosSub = null;
    if (playingSub != null) unawaited(playingSub.cancel());
    if (posSub != null) unawaited(posSub.cancel());
    if (durSub != null) unawaited(durSub.cancel());
    if (completedSub != null) unawaited(completedSub.cancel());
    if (playlistPosSub != null) unawaited(playlistPosSub.cancel());
  }

  void _bindEngineStreams(PlayerEngineAdapter engine, int engineGen) {
    _playingSub = engine.playingStream.listen((p) {
      if (_disposed || engineGen != _engineSessionGen) return;
      if (_isReopeningEngine && !p) return;
      final wasPlaying = state.isPlaying;
      if (wasPlaying != p) {
        state = state.copyWith(isPlaying: p);
      }
      if (p) {
        if (_historyTimer == null || !_historyTimer!.isActive) {
          _startHistoryTimer();
        }
        _startListeningTimer();
        if (!_bgAudioActive) {
          unawaited(_startForegroundMediaService(moveToBack: false));
        }
      } else {
        _stopListeningTimer();
        _flushAudioListeningStats();
        _exitSilenceSkip(restoreRate: false);
        if (_historyReadyForGen == _playGen && wasPlaying) {
          _persistAudioHistory(forceWidgetSync: true);
        }
        if (wasPlaying) {
          _scheduleSessionPersist();
        }
      }
      if (wasPlaying != p) {
        _syncNowPlaying();
      }
    });

    _posSub = engine.positionStream.listen((pos) {
      if (_disposed || engineGen != _engineSessionGen) return;
      final ms = pos.inMilliseconds < 0 ? 0 : pos.inMilliseconds;
      if (_isReopeningEngine) {
        final pendingTarget = _pendingSeekTargetMs;
        if (pendingTarget == null) {
          if (ms != 0) return;
        } else if (ms == 0 || (ms - pendingTarget).abs() > 1500) {
          return;
        }
      }
      final pendingTarget = _pendingSeekTargetMs;
      final pendingUntil = _pendingSeekUntil;
      if (pendingTarget != null && pendingUntil != null) {
        if (DateTime.now().isBefore(pendingUntil)) {
          final isStale = _pendingSeekAllowForwardPast
              ? ms < pendingTarget - 1500
              : (ms - pendingTarget).abs() > 1500;
          if (isStale) {
            return;
          }
        }
        _pendingSeekTargetMs = null;
        _pendingSeekUntil = null;
        _pendingSeekAllowForwardPast = false;
      }

      if (state.isPlaying) {
        final abTargetA = ABRepeatController.shouldLoopBack(state.abRepeat, ms);
        if (abTargetA != null) {
          _performAbLoopBack(abTargetA);
          return;
        }
      }

      _setPositionTick(ms);
      // Throttle Riverpod state.positionMs updates to >=1s deltas so rapid
      // native libmpv position ticks (4-10 Hz) never trigger app-wide selector
      // churn while seekbars/mini-bars stay 120fps via positionNotifier.
      if ((ms == 0 && state.positionMs != 0) ||
          (ms - state.positionMs).abs() >= 1000) {
        state = state.copyWith(positionMs: ms);
      }
      _evaluateSkipSilence(ms);
      _evaluateCrossfadeAtPosition(ms);
    });

    _durSub = engine.durationStream.listen((dur) {
      if (_disposed || engineGen != _engineSessionGen) return;
      if (dur.inMilliseconds > 0 && dur.inMilliseconds != state.durationMs) {
        state = state.copyWith(durationMs: dur.inMilliseconds);
        _syncNowPlaying();
      }
    });

    _completedSub = engine.completedStream.listen((completed) {
      if (_disposed || engineGen != _engineSessionGen || !completed) return;
      if (state.isCrossfading && _crossfadeDeckEngine != null) {
        unawaited(_completeCrossfadePromotion());
        return;
      }
      _onTrackCompleted();
    });

    _playlistPosSub = engine.playlistPositionStream.listen((playlistIdx) {
      if (_disposed || engineGen != _engineSessionGen) return;
      if (_isReopeningEngine) {
        _lastPlaylistIndex = playlistIdx;
        return;
      }
      if (playlistIdx < _lastPlaylistIndex) {
        // Prior item was pruned by MpvPlayerEngineAdapter after gapless advance.
        _lastPlaylistIndex = playlistIdx;
        return;
      }
      if (playlistIdx > _lastPlaylistIndex &&
          _preloadedNextTrackIndex != null &&
          _preloadedNextUri != null) {
        _lastPlaylistIndex = playlistIdx;
        unawaited(_handleGaplessPlaylistAdvance());
      }
    });
  }

  Future<void> _handleGaplessPlaylistAdvance() async {
    final nextIdx = _preloadedNextTrackIndex;
    final nextUri = _preloadedNextUri;
    final fromShuffle = _preloadedNextFromShuffleBag;
    _preloadedNextUri = null;
    _preloadedNextTrackIndex = null;
    _preloadedNextFromShuffleBag = false;

    if (_disposed || nextIdx == null || nextUri == null) return;
    if (nextIdx < 0 || nextIdx >= state.queue.length) return;
    final nextTrack = state.queue[nextIdx];
    if (nextTrack.contentUri != nextUri) return;

    final engine = _engine;
    if (engine == null) return;

    // Persist outgoing track as completed and flush outgoing listening stats
    _flushAudioListeningStats();
    _persistAudioHistory(isCompleted: true, forceWidgetSync: true);

    // Defensive Sleep Timer track count decrement
    if (state.sleepTimerMode == AudioSleepTimerMode.afterTracks) {
      final dec = SleepTimerController.decrementTrack(_sleepControllerMode);
      _sleepControllerMode = dec.mode;
      if (dec.shouldPause) {
        await _executeSleepTimerExpiry();
        return;
      }
      final rem = (_sleepControllerMode as SleepTimerTrackCount).remainingTracks;
      state = state.copyWith(sleepRemainingTracks: rem);
    }

    final prevIndex = state.currentIndex;
    if (state.shuffleEnabled &&
        prevIndex >= 0 &&
        prevIndex < state.queue.length &&
        prevIndex != nextIdx) {
      _shuffleHistory.add(prevIndex);
      if (_shuffleHistory.length > 200) _shuffleHistory.removeAt(0);
      if (fromShuffle) {
        if (_shuffleBag.isEmpty && state.repeatMode == AudioRepeatMode.all) {
          _rebuildShuffleBag(excludeIndex: nextIdx);
        } else {
          _shuffleBag.remove(nextIdx);
        }
        _clearShuffleWrapPreview();
      }
    }
    if (state.hasShuffleRemaining != _shuffleBag.isNotEmpty) {
      state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    }

    final gen = ++_playGen;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _cancelSilenceAnalysis();

    final speedInfo = await _resolveTrackPlaybackSpeed(nextTrack);
    if (_disposed || gen != _playGen) return;
    if (_lastResolvedFolderId != speedInfo.folderId) {
      _sessionSpeedOverrideInFolder = false;
    }
    _lastResolvedFolderId = speedInfo.folderId;

    final updatedQueues = _snapshotActiveQueue(
      currentIndexOverride: nextIdx,
      lastPlayedTrackUriOverride: nextTrack.contentUri,
      lastPositionMsOverride: 0,
    );
    _lastActiveTrackForStats = nextTrack;
    _setPositionTick(0);
    state = state.copyWith(
      queues: updatedQueues,
      activeTrack: nextTrack,
      currentIndex: nextIdx,
      positionMs: 0,
      durationMs: nextTrack.durationMs,
      speed: speedInfo.speed,
      activeFolderSpeedSource: speedInfo.fromFolderConfig,
      isPlaying: true,
      isCompleted: false,
      abRepeat: const ABRepeatState(),
      hasShuffleHistory: _shuffleHistory.isNotEmpty,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
      skipSilenceUnsupported: false,
      isSkippingSilenceActive: false,
    );
    _startListeningTimer();
    _recordPlayCountForTrack(nextTrack);
    _syncNowPlaying();
    _scheduleSessionPersist();

    _historyReadyForGen = gen;
    _startSilenceAnalysisIfNeeded(nextTrack);
    _persistAudioHistory(forceWidgetSync: true);

    final prefs = _effectiveNormPrefs();
    final cached = await _getCachedLoudnessInfo(nextTrack);
    if (_disposed || !ref.mounted || gen != _playGen) return;
    await _inspectAndAnalyzeTrackLoudness(
      engine: engine,
      track: nextTrack,
      preCached: cached,
      prefs: prefs,
      gen: gen,
    );
    await _syncGaplessPreload();
  }

  Future<void> playTrack(
    AudioItem track, {
    PlayerEngineFactory? engineFactory,
    List<AudioItem>? queue,
    int? startIndex,
    bool recordShuffleHistory = false,
    int? searchPositionMs,
  }) =>
      _playTrackInternal(
        track,
        engineFactory: engineFactory,
        queue: queue,
        startIndex: startIndex,
        recordShuffleHistory: recordShuffleHistory,
        searchPositionMs: searchPositionMs,
      );

  Future<void> _playTrackInternal(
    AudioItem track, {
    PlayerEngineFactory? engineFactory,
    List<AudioItem>? queue,
    int? startIndex,
    bool recordShuffleHistory = false,
    int? searchPositionMs,
    bool preserveQueuePosition = false,
  }) async {
    _queuesMutatedByUser = true;
    _hasActiveSessionForStorage = true;
    ref.read(miniPlayerProvider.notifier).close();

    final prevEngineFactory = _lastEngineFactory;
    if (engineFactory != null) {
      _lastEngineFactory = engineFactory;
    }

    _cancelCrossfade(restoreDeckAVolume: false);

    final prevIndex = state.currentIndex;
    if (state.activeTrack != null &&
        state.activeTrack!.contentUri != track.contentUri) {
      _stopListeningTimer();
      _flushAudioListeningStats();
      _persistAudioHistory(forceWidgetSync: true);
    }

    List<AudioItem> nextQueue;
    int nextIndex;
    var queueChanged = false;
    if (queue != null) {
      nextQueue = List<AudioItem>.of(queue);
      final found = startIndex ??
          nextQueue.indexWhere((t) => t.contentUri == track.contentUri);
      nextIndex = found >= 0 ? found.clamp(0, nextQueue.length - 1) : 0;
      queueChanged = !_sameQueueUris(state.queue, nextQueue);
    } else {
      final existingIdx =
          state.queue.indexWhere((t) => t.contentUri == track.contentUri);
      if (existingIdx >= 0) {
        nextQueue = state.queue;
        nextIndex = existingIdx;
      } else {
        nextQueue = [track];
        nextIndex = 0;
        queueChanged = true;
      }
    }

    if (queueChanged) {
      _shuffleHistory.clear();
      _rebuildShuffleBag(queueOverride: nextQueue, excludeIndex: nextIndex);
    } else if (recordShuffleHistory &&
        prevIndex >= 0 &&
        prevIndex < nextQueue.length &&
        prevIndex != nextIndex) {
      _shuffleHistory.add(prevIndex);
      if (_shuffleHistory.length > 200) {
        _shuffleHistory.removeAt(0);
      }
      _shuffleBag.remove(nextIndex);
    } else if (state.shuffleEnabled) {
      _shuffleBag.remove(nextIndex);
    }

    if (state.activeTrack?.contentUri == track.contentUri && _engine != null) {
      final updatedQueues = _snapshotActiveQueue(
        tracksOverride: nextQueue,
        currentIndexOverride: nextIndex,
        lastPlayedTrackUriOverride: track.contentUri,
      );
      state = state.copyWith(
        queues: updatedQueues,
        queue: nextQueue,
        currentIndex: nextIndex,
        hasShuffleHistory: _shuffleHistory.isNotEmpty,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );
      if (searchPositionMs != null) {
        seekTo(searchPositionMs);
        if (!state.isPlaying) await togglePlayPause();
      } else {
        await togglePlayPause();
      }
      return;
    }

    final gen = ++_playGen;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _pausedByTransientFocusLoss = false;
    _crossfadeWarmFailedGen = -1;
    _preloadedNextUri = null;
    _preloadedNextTrackIndex = null;
    _preloadedNextFromShuffleBag = false;
    _cancelSilenceAnalysis();

    final canReuseEngine = state.gaplessPlaybackEnabled &&
        _engine != null &&
        (engineFactory == null || identical(engineFactory, prevEngineFactory));

    if (!canReuseEngine) {
      _disposeEngine();
    }
    if (_disposed || gen != _playGen) return;

    _isReopeningEngine = canReuseEngine;
    _activeRuntimeVolumeDb = 0.0;
    _appliedPreOpenFallbackDb = 0.0;

    final initialMs = (searchPositionMs ?? 0).clamp(
      0,
      track.durationMs > 0 ? track.durationMs : 1 << 31,
    );
    if (initialMs > 0) {
      _pendingSeekTargetMs = initialMs;
      _pendingSeekUntil = DateTime.now().add(const Duration(seconds: 2));
      _pendingSeekAllowForwardPast = true;
    } else {
      _pendingSeekAllowForwardPast = false;
    }

    final updatedQueues = _snapshotActiveQueue(
      tracksOverride: nextQueue,
      currentIndexOverride: nextIndex,
      lastPlayedTrackUriOverride: track.contentUri,
      lastPositionMsOverride: initialMs,
    );

    _lastActiveTrackForStats = track;
    state = state.copyWith(
      queues: updatedQueues,
      activeTrack: track,
      positionMs: initialMs,
      durationMs: track.durationMs,
      isPlaying: false,
      isCompleted: false,
      skipSilenceUnsupported: false,
      isSkippingSilenceActive: false,
      queue: nextQueue,
      currentIndex: nextIndex,
      abRepeat: const ABRepeatState(),
      hasShuffleHistory: _shuffleHistory.isNotEmpty,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
      isCrossfading: false,
      clearActiveTrackGainDb: true,
      isAnalyzingLoudness: false,
    );
    _setPositionTick(initialMs);
    _syncNowPlaying();
    _scheduleSessionPersist();

    final prefs = _effectiveNormPrefs();
    final histFuture = ref
        .read(dataStoreProvider)
        .getHistory(track.contentUri)
        .catchError((_) => null);
    final loudnessFuture = _getCachedLoudnessInfo(track);

    final hist = await histFuture;
    if (_disposed || gen != _playGen) {
      _isReopeningEngine = false;
      return;
    }

    final speedInfo = await _resolveTrackPlaybackSpeed(track, history: hist);
    if (_disposed || gen != _playGen) {
      _isReopeningEngine = false;
      return;
    }

    if (_lastResolvedFolderId != speedInfo.folderId) {
      _sessionSpeedOverrideInFolder = false;
    }
    _lastResolvedFolderId = speedInfo.folderId;

    final cachedLoudness = await loudnessFuture;
    if (_disposed || gen != _playGen) {
      _isReopeningEngine = false;
      return;
    }

    final preNorm = _computePreOpenNormalization(cachedLoudness, prefs);
    _hasUserSpeedOverride = true;
    state = state.copyWith(
      speed: speedInfo.speed,
      activeFolderSpeedSource: speedInfo.fromFolderConfig,
      activeTrackGainDb: preNorm.activeGainDb,
    );

    final PlayerEngineAdapter engine;
    if (canReuseEngine && _engine != null) {
      engine = _engine!;
    } else {
      engine = _createEngineInstance(track, factoryOverride: engineFactory);
      _engine = engine;
      _bindEngineStreams(engine, ++_engineSessionGen);
    }

    _lastPlaylistIndex = 0;
    _isReopeningEngine = true;

    try {
      await engine.setGaplessAudio(state.gaplessPlaybackEnabled).catchError((_) {});
      if (canReuseEngine) {
        await _applyPlaybackChainToEngine(
          engine,
          speedOverride: speedInfo.speed,
          runtimeVolumeDbOverride: 0.0,
        ).catchError((_) {});
      }
      await _applyPreOpenReplayGain(engine, cachedLoudness, prefs)
          .catchError((_) {});

      await engine.open(
        track.contentUri,
        decoderMode: DecoderMode.autoHwPlus,
        startPosition: initialMs > 0 ? Duration(milliseconds: initialMs) : null,
        speed: speedInfo.speed,
      );
      _isReopeningEngine = false;
      if (_disposed || gen != _playGen) {
        if (!canReuseEngine) {
          await _cancelAndDisposeIfCurrent(engine);
        }
        return;
      }

      // Apply audio pipeline asynchronously (non-blocking) so open() returns promptly
      unawaited(_applyAudioPipelineToEngine(engine));

      // Smart Resume from OHDataStore (never clobber explicit searchPositionMs / queue position!)
      if (searchPositionMs == null &&
          !preserveQueuePosition &&
          hist != null &&
          !hist.isCompleted) {
        final dur = state.durationMs > 0 ? state.durationMs : track.durationMs;
        if (hist.lastPositionMs > 5000 &&
            (dur <= 0 || hist.lastPositionMs < dur - 5000)) {
          _pendingSeekTargetMs = hist.lastPositionMs;
          _pendingSeekUntil =
              DateTime.now().add(const Duration(milliseconds: 1200));
          _pendingSeekAllowForwardPast = true;
          _setPositionTick(hist.lastPositionMs);
          state = state.copyWith(positionMs: hist.lastPositionMs);
          await engine.seek(Duration(milliseconds: hist.lastPositionMs));
        }
      }

      if (!_disposed && gen == _playGen) {
        _historyReadyForGen = gen;
        _recordPlayCountForTrack(track);
        _startSilenceAnalysisIfNeeded(track);
        _persistAudioHistory(forceWidgetSync: true);
        _scheduleSessionPersist();
        unawaited(
          _inspectAndAnalyzeTrackLoudness(
            engine: engine,
            track: track,
            preCached: cachedLoudness,
            prefs: prefs,
            gen: gen,
          ).then((_) {
            if (!_disposed && gen == _playGen) {
              unawaited(_syncGaplessPreload());
            }
          }),
        );
      }
    } catch (_) {
      _isReopeningEngine = false;
      if (_disposed || gen != _playGen) {
        if (!canReuseEngine) {
          await _cancelAndDisposeIfCurrent(engine);
        }
        return;
      }
      await _cancelAndDisposeIfCurrent(engine);
      state = state.copyWith(isPlaying: false);
    }
  }

  Future<void> _cancelAndDisposeIfCurrent(PlayerEngineAdapter engine) async {
    if (identical(_engine, engine)) {
      _engine = null;
      _engineSessionGen++;
      await _unbindEngineStreams();
    }
    unawaited(engine.dispose().catchError((_) {}));
  }

  void _onTrackCompleted() {
    _exitSilenceSkip(restoreRate: false);

    // Feature 3: A-B Repeat takes precedence on track completion
    final ab = state.abRepeat;
    if (ab.isActive && ab.pointAMs != null) {
      _performAbLoopBack(ab.pointAMs!);
      unawaited(_engine?.play().catchError((_) {}));
      return;
    }

    _flushAudioListeningStats();
    _persistAudioHistory(isCompleted: true, forceWidgetSync: true);

    if (state.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
      final action = state.sleepStopAction;
      if (action == SleepTimerStopAction.stopServiceAndClose) {
        unawaited(_executeSleepTimerExpiry());
      } else {
        _stopListeningTimer();
        setSleepTimer(AudioSleepTimerMode.off);
        state = state.copyWith(isPlaying: false, isCompleted: true);
        _syncNowPlaying();
      }
      return;
    }

    // Feature 4: Stop after N tracks (decrements ONLY on natural track completion)
    if (state.sleepTimerMode == AudioSleepTimerMode.afterTracks) {
      final dec = SleepTimerController.decrementTrack(_sleepControllerMode);
      _sleepControllerMode = dec.mode;
      if (dec.shouldPause) {
        if (state.sleepStopAction == SleepTimerStopAction.stopServiceAndClose) {
          unawaited(_executeSleepTimerExpiry());
        } else {
          _stopListeningTimer();
          setSleepTimer(AudioSleepTimerMode.off);
          state = state.copyWith(isPlaying: false, isCompleted: true);
          _syncNowPlaying();
        }
        return;
      }
      final rem = (_sleepControllerMode as SleepTimerTrackCount).remainingTracks;
      state = state.copyWith(sleepRemainingTracks: rem);
      if (rem <= 1) {
        unawaited(_syncGaplessPreload());
      }
    }

    if (state.repeatMode == AudioRepeatMode.one ||
        (state.repeatMode == AudioRepeatMode.all && state.queue.length == 1)) {
      seekTo(0);
      _recordPlayCountForTrack(state.activeTrack);
      unawaited(_engine?.play());
      return;
    }
    if (state.hasNext) {
      unawaited(skipToNext());
      return;
    }
    _stopListeningTimer();
    state = state.copyWith(isPlaying: false, isCompleted: true);
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  // --- Feature 3: Audio A-B Repeat ---

  void _performAbLoopBack(int targetAMs) {
    _exitSilenceSkip(restoreRate: true);
    _pendingSeekTargetMs = targetAMs;
    _pendingSeekUntil =
        DateTime.now().add(const Duration(milliseconds: 1400));
    _pendingSeekAllowForwardPast = false;
    _setPositionTick(targetAMs);
    state = state.copyWith(positionMs: targetAMs, isCompleted: false);
    unawaited(_engine?.seek(Duration(milliseconds: targetAMs)).catchError((_) {}));
    _syncNowPlaying();
  }

  void setAbPointA() {
    if (_disposed || state.activeTrack == null) return;
    final dur = state.durationMs > 0
        ? state.durationMs
        : state.activeTrack!.durationMs;
    final nextAb = ABRepeatController.setPointA(
      state.abRepeat,
      state.positionMs,
      durationMs: dur > 0 ? dur : null,
    );
    state = state.copyWith(abRepeat: nextAb);
    if (nextAb.isActive) {
      _cancelCrossfade(restoreDeckAVolume: true);
    }
    unawaited(_syncGaplessPreload());
  }

  void setAbPointB() {
    if (_disposed || state.activeTrack == null) return;
    final dur = state.durationMs > 0
        ? state.durationMs
        : state.activeTrack!.durationMs;
    final nextAb = ABRepeatController.setPointB(
      state.abRepeat,
      state.positionMs,
      durationMs: dur > 0 ? dur : null,
    );
    state = state.copyWith(abRepeat: nextAb);
    if (nextAb.isActive) {
      _cancelCrossfade(restoreDeckAVolume: true);
      final targetA = ABRepeatController.shouldLoopBack(nextAb, state.positionMs);
      if (targetA != null) {
        _performAbLoopBack(targetA);
      }
    }
    unawaited(_syncGaplessPreload());
  }

  void clearAbRepeat() {
    if (_disposed) return;
    if (state.abRepeat == const ABRepeatState()) return;
    state = state.copyWith(abRepeat: ABRepeatController.clear());
    unawaited(_syncGaplessPreload());
  }

  void setAbRepeatRange(int startMs, int endMs) {
    if (_disposed || state.activeTrack == null) return;
    if (endMs <= startMs) return;
    final dur = state.durationMs > 0
        ? state.durationMs
        : state.activeTrack!.durationMs;
    final safeStart = startMs < 0
        ? 0
        : (dur > 0 ? startMs.clamp(0, dur) : startMs);
    final safeEnd = dur > 0 ? endMs.clamp(0, dur) : endMs;
    if (safeEnd <= safeStart) return;

    final nextAb = ABRepeatState(pointAMs: safeStart, pointBMs: safeEnd);
    state = state.copyWith(abRepeat: nextAb);
    _cancelCrossfade(restoreDeckAVolume: true);
    if (state.positionMs < safeStart || state.positionMs >= safeEnd) {
      seekTo(safeStart);
    }
    unawaited(_syncGaplessPreload());
  }

  static AudioItem _applyTagOverrideToTrack(
    AudioItem track,
    AudioCustomizationState customization,
  ) {
    final ov = customization.tagOverrideFor(track.contentUri);
    if (ov == null || ov.isEmpty) return track;
    return track.copyWith(
      title: ov.title ?? track.title,
      artist: ov.artist ?? track.artist,
      album: ov.album ?? track.album,
      albumArtist: ov.albumArtist ?? track.albumArtist,
      genre: ov.genre ?? track.genre,
      year: ov.year ?? track.year,
      trackNumber: ov.trackNumber ?? track.trackNumber,
      comment: ov.comment ?? track.comment,
    );
  }

  static bool _sameAudioMetadata(AudioItem a, AudioItem b) {
    return a.contentUri == b.contentUri &&
        a.title == b.title &&
        a.artist == b.artist &&
        a.album == b.album &&
        a.albumArtist == b.albumArtist &&
        a.genre == b.genre &&
        a.year == b.year &&
        a.trackNumber == b.trackNumber &&
        a.comment == b.comment;
  }

  void applyTagOverridesToActiveAndQueue(
    AudioCustomizationState customization,
  ) {
    if (_disposed || !ref.mounted || customization.tagOverrides.isEmpty) return;

    var changed = false;
    AudioItem? nextActive = state.activeTrack;
    if (nextActive != null) {
      final updated = _applyTagOverrideToTrack(nextActive, customization);
      if (!_sameAudioMetadata(nextActive, updated)) {
        nextActive = updated;
        changed = true;
      }
    }

    final nextQueue = <AudioItem>[];
    for (final item in state.queue) {
      final updated = _applyTagOverrideToTrack(item, customization);
      if (!_sameAudioMetadata(item, updated)) {
        changed = true;
      }
      nextQueue.add(updated);
    }

    final nextQueues = <AudioQueueEntry>[];
    for (final q in state.queues) {
      var qChanged = false;
      final updatedTracks = <AudioItem>[];
      for (final item in q.tracks) {
        final updated = _applyTagOverrideToTrack(item, customization);
        if (!_sameAudioMetadata(item, updated)) {
          qChanged = true;
          changed = true;
        }
        updatedTracks.add(updated);
      }
      nextQueues.add(qChanged ? q.copyWith(tracks: updatedTracks) : q);
    }

    if (!changed) return;
    _lastActiveTrackForStats = nextActive ?? _lastActiveTrackForStats;
    state = state.copyWith(
      activeTrack: nextActive,
      queue: nextQueue,
      queues: nextQueues,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  // --- Queue & Playback Modes (Shuffle Bag w/ Previous History) ---

  static bool _sameQueueUris(List<AudioItem> a, List<AudioItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].contentUri != b[i].contentUri) return false;
    }
    return true;
  }

  void _rebuildShuffleBag({
    List<AudioItem>? queueOverride,
    int? excludeIndex,
  }) {
    _shuffleBag.clear();
    _clearShuffleWrapPreview();
    final q = queueOverride ?? state.queue;
    if (q.length <= 1) return;
    final excluded = excludeIndex ?? state.currentIndex;
    for (var i = 0; i < q.length; i++) {
      if (i != excluded) _shuffleBag.add(i);
    }
    _shuffleBag.shuffle(_random);
  }

  void playNext(AudioItem track) {
    _queuesMutatedByUser = true;
    final q = List<AudioItem>.of(state.queue);
    if (q.isEmpty || state.currentIndex < 0) {
      final queues = _snapshotActiveQueue(
        tracksOverride: [track],
        currentIndexOverride: 0,
      );
      state = state.copyWith(
        queues: queues,
        queue: [track],
        currentIndex: 0,
        hasShuffleRemaining: false,
      );
      _scheduleSessionPersist();
      unawaited(_syncGaplessPreload());
      return;
    }
    final existingIdx = q.indexWhere((t) => t.contentUri == track.contentUri);
    var cur = state.currentIndex;
    if (existingIdx == cur) return;
    if (existingIdx >= 0) {
      q.removeAt(existingIdx);
      if (existingIdx < cur) cur--;
    }
    final insertAt = (cur + 1).clamp(0, q.length);
    q.insert(insertAt, track);
    if (state.shuffleEnabled) {
      _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      // Place the explicitly requested "Play Next" track at the top of the bag
      // so Next immediately plays it even while Shuffle is active!
      _shuffleBag.remove(insertAt);
      _shuffleBag.add(insertAt);
    }
    final queues = _snapshotActiveQueue(
      tracksOverride: q,
      currentIndexOverride: cur,
    );
    state = state.copyWith(
      queues: queues,
      queue: q,
      currentIndex: cur,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void addToQueue(AudioItem track) {
    _queuesMutatedByUser = true;
    final q = List<AudioItem>.of(state.queue);
    if (q.any((t) => t.contentUri == track.contentUri)) return;
    q.add(track);
    final nextIndex = state.currentIndex < 0 ? 0 : state.currentIndex;
    final queues = _snapshotActiveQueue(
      tracksOverride: q,
      currentIndexOverride: nextIndex,
    );
    state = state.copyWith(
      queues: queues,
      queue: q,
      currentIndex: nextIndex,
    );
    if (state.shuffleEnabled && q.length - 1 != nextIndex) {
      _shuffleBag.add(q.length - 1);
      _shuffleBag.shuffle(_random);
    }
    if (state.hasShuffleRemaining != _shuffleBag.isNotEmpty) {
      state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void removeFromQueue(int index) {
    _queuesMutatedByUser = true;
    if (index < 0 || index >= state.queue.length) return;
    final q = List<AudioItem>.of(state.queue)..removeAt(index);
    final oldCur = state.currentIndex;
    _shuffleHistory.clear();
    if (q.isEmpty) {
      _shuffleBag.clear();
      _clearShuffleWrapPreview();
      final queues = _snapshotActiveQueue(
        tracksOverride: const [],
        currentIndexOverride: -1,
      );
      state = state.copyWith(
        queues: queues,
        queue: const [],
        currentIndex: -1,
        hasShuffleHistory: false,
        hasShuffleRemaining: false,
      );
      if (index == oldCur && state.activeTrack != null) {
        unawaited(stopAndClear());
      } else {
        _scheduleSessionPersist(immediate: true);
      }
      return;
    }
    var cur = oldCur;
    if (index < oldCur) {
      cur--;
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
      final queues = _snapshotActiveQueue(
        tracksOverride: q,
        currentIndexOverride: cur,
      );
      state = state.copyWith(
        queues: queues,
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );
    } else if (index == oldCur) {
      cur = oldCur.clamp(0, q.length - 1);
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
      final queues = _snapshotActiveQueue(
        tracksOverride: q,
        currentIndexOverride: cur,
      );
      state = state.copyWith(
        queues: queues,
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );
      if (state.activeTrack != null) {
        unawaited(
          playTrack(
            q[cur],
            engineFactory: _lastEngineFactory,
            queue: q,
            startIndex: cur,
          ),
        );
      }
    } else {
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
      final queues = _snapshotActiveQueue(
        tracksOverride: q,
        currentIndexOverride: cur,
      );
      state = state.copyWith(
        queues: queues,
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
        hasShuffleRemaining: _shuffleBag.isNotEmpty,
      );
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void reorderQueue(int oldIndex, int newIndex) {
    _queuesMutatedByUser = true;
    if (oldIndex < 0 || oldIndex >= state.queue.length) return;
    final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    if (target < 0 || target >= state.queue.length || target == oldIndex) return;
    final q = List<AudioItem>.of(state.queue);
    final item = q.removeAt(oldIndex);
    q.insert(target, item);
    var cur = state.currentIndex;
    if (oldIndex == cur) {
      cur = target;
    } else if (oldIndex < cur && target >= cur) {
      cur--;
    } else if (oldIndex > cur && target <= cur) {
      cur++;
    }
    _shuffleHistory.clear();
    if (state.shuffleEnabled) {
      _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
    }
    final queues = _snapshotActiveQueue(
      tracksOverride: q,
      currentIndexOverride: cur,
    );
    state = state.copyWith(
      queues: queues,
      queue: q,
      currentIndex: cur,
      hasShuffleHistory: false,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void clearUpcomingQueue() {
    _queuesMutatedByUser = true;
    _shuffleBag.clear();
    _shuffleHistory.clear();
    _clearShuffleWrapPreview();
    if (state.currentIndex < 0 || state.currentIndex >= state.queue.length) {
      final queues = _snapshotActiveQueue(
        tracksOverride: const [],
        currentIndexOverride: -1,
      );
      state = state.copyWith(
        queues: queues,
        queue: const [],
        currentIndex: -1,
        hasShuffleHistory: false,
        hasShuffleRemaining: false,
      );
      _scheduleSessionPersist(immediate: true);
      unawaited(_syncGaplessPreload());
      return;
    }
    final active = state.queue[state.currentIndex];
    final queues = _snapshotActiveQueue(
      tracksOverride: [active],
      currentIndexOverride: 0,
    );
    state = state.copyWith(
      queues: queues,
      queue: [active],
      currentIndex: 0,
      hasShuffleHistory: false,
      hasShuffleRemaining: false,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void cycleRepeatMode() {
    _queuesMutatedByUser = true;
    final next = switch (state.repeatMode) {
      AudioRepeatMode.off => AudioRepeatMode.all,
      AudioRepeatMode.all => AudioRepeatMode.one,
      AudioRepeatMode.one => AudioRepeatMode.off,
    };
    if (next != AudioRepeatMode.all) {
      _clearShuffleWrapPreview();
    }
    if (next == AudioRepeatMode.one ||
        (next == AudioRepeatMode.off &&
            state.shuffleEnabled &&
            _shuffleBag.isEmpty)) {
      _cancelCrossfade(restoreDeckAVolume: true);
    }
    final queues = _snapshotActiveQueue(repeatModeOverride: next);
    state = state.copyWith(
      queues: queues,
      repeatMode: next,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void toggleShuffle() {
    _queuesMutatedByUser = true;
    final next = !state.shuffleEnabled;
    _shuffleHistory.clear();
    if (next) {
      _rebuildShuffleBag(excludeIndex: state.currentIndex);
    } else {
      _shuffleBag.clear();
    }
    final queues = _snapshotActiveQueue(shuffleEnabledOverride: next);
    state = state.copyWith(
      queues: queues,
      shuffleEnabled: next,
      hasShuffleHistory: false,
      hasShuffleRemaining: _shuffleBag.isNotEmpty,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  Future<void> playShuffled(
    List<AudioItem> tracks, {
    PlayerEngineFactory? engineFactory,
  }) async {
    if (_disposed || tracks.isEmpty) return;
    _queuesMutatedByUser = true;
    _shuffleHistory.clear();

    final int startIdx;
    final curUri = state.activeTrack?.contentUri;
    if (tracks.length == 1) {
      startIdx = 0;
    } else {
      final candidates = <int>[
        for (var i = 0; i < tracks.length; i++)
          if (curUri == null || tracks[i].contentUri != curUri) i,
      ];
      if (candidates.isNotEmpty) {
        startIdx = candidates[_random.nextInt(candidates.length)];
      } else {
        startIdx = _random.nextInt(tracks.length);
      }
    }

    final chosenTrack = tracks[startIdx];
    if (curUri == chosenTrack.contentUri && _engine != null) {
      final wasAtEof = state.isCompleted ||
          ((state.durationMs > 0 ? state.durationMs : chosenTrack.durationMs) >
                  0 &&
              state.positionMs >=
                  (state.durationMs > 0
                          ? state.durationMs
                          : chosenTrack.durationMs) -
                      300);
      final updatedQueues = _snapshotActiveQueue(
        tracksOverride: tracks,
        currentIndexOverride: startIdx,
        lastPlayedTrackUriOverride: chosenTrack.contentUri,
        shuffleEnabledOverride: true,
      );
      state = state.copyWith(
        queues: updatedQueues,
        queue: List<AudioItem>.of(tracks),
        currentIndex: startIdx,
        shuffleEnabled: true,
        hasShuffleHistory: false,
      );
      _rebuildShuffleBag(queueOverride: tracks, excludeIndex: startIdx);
      state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
      seekTo(0);
      if (!state.isPlaying) {
        if (wasAtEof) {
          _recordPlayCountForTrack(chosenTrack);
        }
        await togglePlayPause();
      } else {
        _syncNowPlaying();
        _scheduleSessionPersist();
        unawaited(_syncGaplessPreload());
      }
      return;
    }

    final updatedQueues = _snapshotActiveQueue(
      shuffleEnabledOverride: true,
    );
    state = state.copyWith(
      queues: updatedQueues,
      shuffleEnabled: true,
      hasShuffleHistory: false,
    );

    await playTrack(
      chosenTrack,
      engineFactory: engineFactory,
      queue: tracks,
      startIndex: startIdx,
    );

    if (_disposed) return;
    _rebuildShuffleBag(queueOverride: tracks, excludeIndex: startIdx);
    state = state.copyWith(hasShuffleRemaining: _shuffleBag.isNotEmpty);
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  Future<void> jumpToQueueIndex(
    int index, {
    PlayerEngineFactory? engineFactory,
  }) async {
    if (index < 0 || index >= state.queue.length) return;
    _cancelCrossfade(restoreDeckAVolume: false);
    await playTrack(
      state.queue[index],
      engineFactory: engineFactory ?? _lastEngineFactory,
      queue: state.queue,
      startIndex: index,
      recordShuffleHistory: state.shuffleEnabled,
    );
  }

  Future<void> skipToNext({PlayerEngineFactory? engineFactory}) async {
    _cancelCrossfade(restoreDeckAVolume: false);
    final q = state.queue;
    if (q.isEmpty) return;
    int target;
    if (state.shuffleEnabled && q.length > 1) {
      if (_shuffleBag.isNotEmpty) {
        target = _shuffleBag.removeLast();
      } else if (state.repeatMode == AudioRepeatMode.all ||
          state.repeatMode == AudioRepeatMode.one) {
        // Spotify standard: start a fresh N-track shuffled cycle whose first
        // track differs from the outgoing track so there is never an immediate
        // back-to-back repeat across cycle boundaries, while keeping all N-1
        // remaining tracks (including the outgoing track) in the new cycle bag.
        final nextCycleFirst = _resolveWrapShuffleNextIndex(
          q.length,
          state.currentIndex,
        );
        if (nextCycleFirst == null) return;
        target = nextCycleFirst;
        _rebuildShuffleBag(excludeIndex: target);
      } else {
        // Spotify standard: Shuffle ON + Repeat OFF finishes at end of bag.
        if (state.hasShuffleRemaining) {
          state = state.copyWith(hasShuffleRemaining: false);
        }
        return;
      }
    } else if (state.currentIndex < q.length - 1) {
      target = state.currentIndex + 1;
    } else if (state.repeatMode == AudioRepeatMode.all) {
      target = 0;
    } else {
      return;
    }
    await playTrack(
      q[target],
      engineFactory: engineFactory ?? _lastEngineFactory,
      queue: q,
      startIndex: target,
      recordShuffleHistory: state.shuffleEnabled,
    );
  }

  Future<void> skipToPrevious({PlayerEngineFactory? engineFactory}) async {
    _cancelCrossfade(restoreDeckAVolume: false);
    if (state.positionMs > 4000) {
      seekTo(0);
      return;
    }
    final q = state.queue;
    if (q.isEmpty) return;
    int target;
    if (state.shuffleEnabled && _shuffleHistory.isNotEmpty) {
      target = _shuffleHistory.removeLast().clamp(0, q.length - 1);
      // Put current index back into bag so next can visit it again
      if (state.currentIndex >= 0 &&
          state.currentIndex < q.length &&
          !_shuffleBag.contains(state.currentIndex)) {
        _shuffleBag.add(state.currentIndex);
      }
      await playTrack(
        q[target],
        engineFactory: engineFactory ?? _lastEngineFactory,
        queue: q,
        startIndex: target,
        recordShuffleHistory: false,
      );
      return;
    }
    if (state.currentIndex > 0) {
      target = state.currentIndex - 1;
    } else if (state.repeatMode == AudioRepeatMode.all) {
      target = q.length - 1;
    } else {
      seekTo(0);
      return;
    }
    await playTrack(
      q[target],
      engineFactory: engineFactory ?? _lastEngineFactory,
      queue: q,
      startIndex: target,
    );
  }

  // --- Feature 4: Advanced Sleep Timer ---

  void setSleepTimer(
    AudioSleepTimerMode mode, {
    SleepTimerStopAction? action,
  }) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepFadeMultiplier < 1.0) {
      _sleepFadeMultiplier = 1.0;
      unawaited(_applyEffectiveEngineVolume());
    }
    final nextAction = action ?? state.sleepStopAction;
    if (mode == AudioSleepTimerMode.off) {
      _sleepControllerMode = const SleepTimerOff();
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
        sleepTotalSec: 0,
        sleepRemainingTracks: 0,
        sleepTargetTracks: 0,
        sleepStopAction: nextAction,
      );
      unawaited(_syncGaplessPreload());
      return;
    }
    if (mode == AudioSleepTimerMode.endOfTrack) {
      _cancelCrossfade(restoreDeckAVolume: true);
      _sleepControllerMode = SleepTimerController.startEndOfVideo();
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.endOfTrack,
        sleepRemainingSec: 0,
        sleepTotalSec: 0,
        sleepRemainingTracks: 0,
        sleepTargetTracks: 0,
        sleepStopAction: nextAction,
      );
      unawaited(_syncGaplessPreload());
      return;
    }
    if (mode == AudioSleepTimerMode.customDuration ||
        mode == AudioSleepTimerMode.afterTracks) {
      return;
    }
    final durationSec = mode.durationSeconds;
    final minutes = durationSec ~/ 60;
    _sleepControllerMode = SleepTimerController.startMinutes(minutes);
    state = state.copyWith(
      sleepTimerMode: mode,
      sleepRemainingSec: durationSec,
      sleepTotalSec: durationSec,
      sleepRemainingTracks: 0,
      sleepTargetTracks: 0,
      sleepStopAction: nextAction,
    );
    _startSleepTimerTicker();
    unawaited(_syncGaplessPreload());
  }

  void setCustomSleepTimer({
    required int hours,
    required int minutes,
    SleepTimerStopAction? action,
  }) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepFadeMultiplier < 1.0) {
      _sleepFadeMultiplier = 1.0;
      unawaited(_applyEffectiveEngineVolume());
    }
    final totalMinutes = (hours * 60 + minutes).clamp(0, 24 * 60 - 1);
    if (totalMinutes <= 0) {
      setSleepTimer(AudioSleepTimerMode.off, action: action);
      return;
    }
    final totalSec = totalMinutes * 60;
    final nextAction = action ?? state.sleepStopAction;
    _sleepControllerMode = SleepTimerController.startMinutes(totalMinutes);
    state = state.copyWith(
      sleepTimerMode: AudioSleepTimerMode.customDuration,
      sleepRemainingSec: totalSec,
      sleepTotalSec: totalSec,
      sleepRemainingTracks: 0,
      sleepTargetTracks: 0,
      sleepStopAction: nextAction,
    );
    _startSleepTimerTicker();
    unawaited(_syncGaplessPreload());
  }

  void setSleepAfterTracks(
    int count, {
    SleepTimerStopAction? action,
  }) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepFadeMultiplier < 1.0) {
      _sleepFadeMultiplier = 1.0;
      unawaited(_applyEffectiveEngineVolume());
    }
    final safeCount = count.clamp(1, 99);
    if (safeCount <= 1) {
      _cancelCrossfade(restoreDeckAVolume: true);
    }
    final nextAction = action ?? state.sleepStopAction;
    _sleepControllerMode = SleepTimerController.startTrackCount(safeCount);
    state = state.copyWith(
      sleepTimerMode: AudioSleepTimerMode.afterTracks,
      sleepRemainingSec: 0,
      sleepTotalSec: 0,
      sleepRemainingTracks: safeCount,
      sleepTargetTracks: safeCount,
      sleepStopAction: nextAction,
    );
    unawaited(_syncGaplessPreload());
  }

  void setSleepStopAction(SleepTimerStopAction action) {
    if (_disposed) return;
    state = state.copyWith(sleepStopAction: action);
  }

  @visibleForTesting
  void startSleepTimerSecondsForTest(int seconds) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepFadeMultiplier = 1.0;
    _sleepControllerMode = SleepTimerCountdown(
      remainingMs: seconds * 1000,
      totalMinutes: (seconds / 60).ceil(),
    );
    state = state.copyWith(
      sleepTimerMode: AudioSleepTimerMode.minutes15,
      sleepRemainingSec: seconds,
      sleepTotalSec: seconds,
    );
    _startSleepTimerTicker();
  }

  void _startSleepTimerTicker() {
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _tickSleepTimer(1000);
    });
  }

  @visibleForTesting
  void tickSleepTimerForTest(int elapsedMs) => _tickSleepTimer(elapsedMs);

  void _tickSleepTimer(int elapsedMs) {
    if (_sleepControllerMode is! SleepTimerCountdown) return;
    final result = SleepTimerController.tick(_sleepControllerMode, elapsedMs);
    _sleepControllerMode = result.mode;

    if (result.shouldPause) {
      _sleepTimer?.cancel();
      _sleepTimer = null;
      unawaited(_executeSleepTimerExpiry());
      return;
    }

    final remainingMs =
        (_sleepControllerMode as SleepTimerCountdown).remainingMs;
    final fadeEnabled = _prefsOrNull?.sleepTimerFadeOut ?? true;
    final nextFade = SleepTimerController.computeFadeMultiplier(
      _sleepControllerMode,
      fadeOutEnabled: fadeEnabled,
    );
    if ((nextFade - _sleepFadeMultiplier).abs() > 0.005) {
      _sleepFadeMultiplier = nextFade;
      unawaited(_applyEffectiveEngineVolume());
    }
    state = state.copyWith(
      sleepRemainingSec: (remainingMs / 1000).ceil().clamp(0, 1 << 30),
    );
  }

  Future<void> _executeSleepTimerExpiry() async {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepControllerMode = const SleepTimerOff();
    final action = state.sleepStopAction;

    if (action == SleepTimerStopAction.stopServiceAndClose) {
      await stopAndClear();
      return;
    }

    state = state.copyWith(
      sleepTimerMode: AudioSleepTimerMode.off,
      sleepRemainingSec: 0,
      sleepTotalSec: 0,
      sleepRemainingTracks: 0,
      sleepTargetTracks: 0,
    );
    _cancelCrossfade(restoreDeckAVolume: false);
    final engine = _engine;
    if (state.isPlaying && engine != null) {
      await engine.pause().whenComplete(() {
        _sleepFadeMultiplier = 1.0;
        if (!_disposed) {
          unawaited(_applyEffectiveEngineVolume());
        }
      });
      _persistAudioHistory(forceWidgetSync: true);
    } else {
      _sleepFadeMultiplier = 1.0;
      unawaited(_applyEffectiveEngineVolume());
    }
  }

  void toggleSkipSilence() {
    final next = !state.skipSilenceEnabled;
    if (!next) _exitSilenceSkip(restoreRate: true);
    state = state.copyWith(
      skipSilenceEnabled: next,
      skipSilenceUnsupported: false,
      isSkippingSilenceActive: false,
    );
    final track = state.activeTrack;
    if (next && track != null) {
      _startSilenceAnalysisIfNeeded(track);
    } else {
      _cancelSilenceAnalysis();
      _exitSilenceSkip(restoreRate: true);
    }
  }

  Future<void> togglePlayPause() async {
    if (_isTogglingPlayPause) return;
    final track = state.activeTrack;
    if (track == null) return;
    _isTogglingPlayPause = true;
    try {
      final engine = _engine;
      if (engine == null) {
        final restoredPos = state.positionMs;
        await _playTrackInternal(
          track,
          engineFactory: _lastEngineFactory,
          queue: state.queue.isNotEmpty ? state.queue : [track],
          startIndex: state.currentIndex >= 0 ? state.currentIndex : 0,
          searchPositionMs: restoredPos,
          preserveQueuePosition: true,
        );
        return;
      }
      if (state.isPlaying) {
        _cancelCrossfade(restoreDeckAVolume: true);
        _stopListeningTimer();
        _flushAudioListeningStats();
        _exitSilenceSkip(restoreRate: false);
        state = state.copyWith(isPlaying: false);
        _persistAudioHistory(forceWidgetSync: true);
        _scheduleSessionPersist();
        _syncNowPlaying();
        await engine.pause();
        return;
      }
      ref.read(miniPlayerProvider.notifier).close();
      final effectiveDur =
          state.durationMs > 0 ? state.durationMs : track.durationMs;
      final atEof = state.isCompleted ||
          (effectiveDur > 0 && state.positionMs >= effectiveDur - 300);
      if (atEof) {
        _pendingSeekTargetMs = 0;
        _pendingSeekUntil =
            DateTime.now().add(const Duration(milliseconds: 450));
        state = state.copyWith(positionMs: 0, isCompleted: false);
        await engine.seek(Duration.zero);
        _recordPlayCountForTrack(track);
      }
      state = state.copyWith(isPlaying: true, isCompleted: false);
      _startListeningTimer();
      if (!_bgAudioActive) {
        unawaited(_startForegroundMediaService(moveToBack: false));
      } else {
        _syncNowPlaying();
      }
      await _applyPlaybackChainToEngine(engine);
      await engine.play();
    } finally {
      _isTogglingPlayPause = false;
    }
  }

  // --- Feature 5: Fine Speed (0.25x..3.00x), Pitch (0.50x..2.00x) & Per-Folder Speed ---

  void setSpeed(double speed) {
    final safe = speed.clamp(0.25, 3.0).toDouble();
    _hasUserSpeedOverride = true;
    _sessionSpeedOverrideInFolder = true;
    _exitSilenceSkip(restoreRate: false);
    state = state.copyWith(
      speed: safe,
      activeFolderSpeedSource: false,
    );
    final engine = _engine;
    if (engine != null) {
      unawaited(
        _applyPlaybackChainToEngine(engine, speedOverride: safe)
            .catchError((_) {}),
      );
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
    unawaited(_syncGaplessPreload());
  }

  void cycleSpeed() {
    final s = state.speed;
    final next = s < 1.2 ? 1.25 : (s < 1.4 ? 1.5 : (s < 1.9 ? 2.0 : 1.0));
    setSpeed(next);
  }

  Future<void> setPitch(
    double pitch, {
    bool persistPref = true,
  }) async {
    if (_disposed) return;
    if (!_isSyncingFromPrefsListener) {
      _hasUserPitchOverride = true;
    }
    final safe = pitch.clamp(0.50, 2.0).toDouble();
    state = state.copyWith(pitch: safe);
    final engine = _engine;
    if (engine != null) {
      await _applyPlaybackChainToEngine(engine, pitchOverride: safe)
          .catchError((_) {});
    }
    if (persistPref) {
      unawaited(ref.read(userPreferencesProvider.notifier).setAudioPitch(safe));
    }
  }

  Future<void> setAudioFolderSpeed(
    String folderId,
    double? speed, {
    String? folderName,
    String? folderPath,
  }) async {
    if (_disposed || folderId.trim().isEmpty) return;
    final safeSpeed = speed?.clamp(0.25, 3.0).toDouble();
    await ref.read(dataStoreProvider).setAudioFolderSpeed(
          folderId,
          folderName: (folderName != null && folderName.trim().isNotEmpty)
              ? folderName
              : folderId,
          folderPath: folderPath ?? '',
          customSpeed: safeSpeed,
        );
    if (_disposed) return;

    final active = state.activeTrack;
    if (active != null &&
        _trackBelongsToFolder(active, folderId, folderPath: folderPath)) {
      _hasUserSpeedOverride = true;
      if (safeSpeed != null) {
        _sessionSpeedOverrideInFolder = false;
        _exitSilenceSkip(restoreRate: false);
        state = state.copyWith(
          speed: safeSpeed,
          activeFolderSpeedSource: true,
        );
        final engine = _engine;
        if (engine != null) {
          await _applyPlaybackChainToEngine(engine, speedOverride: safeSpeed)
              .catchError((_) {});
        }
        _syncNowPlaying();
        _scheduleSessionPersist();
      } else {
        _sessionSpeedOverrideInFolder = false;
        final fallbackSpeed =
            (_prefsOrNull?.defaultAudioSpeed ?? 1.0).clamp(0.25, 3.0).toDouble();
        _exitSilenceSkip(restoreRate: false);
        state = state.copyWith(
          speed: fallbackSpeed,
          activeFolderSpeedSource: false,
        );
        final engine = _engine;
        if (engine != null) {
          await _applyPlaybackChainToEngine(engine, speedOverride: fallbackSpeed)
              .catchError((_) {});
        }
        _syncNowPlaying();
        _scheduleSessionPersist();
      }
    }
    unawaited(_syncGaplessPreload());
  }

  void seekRelative(int deltaMs) {
    final effectiveDur = state.durationMs > 0
        ? state.durationMs
        : (state.activeTrack?.durationMs ?? 0);
    final maxMs = effectiveDur > 0 ? effectiveDur : (1 << 31);
    final basePos = _pendingSeekTargetMs ?? state.positionMs;
    final target = (basePos + deltaMs).clamp(0, maxMs);
    seekTo(target);
  }

  void seekTo(int positionMs) {
    _silenceController.notifySeek();
    _exitSilenceSkip(restoreRate: true);
    final effectiveDur = state.durationMs > 0
        ? state.durationMs
        : (state.activeTrack?.durationMs ?? 0);
    final maxMs = effectiveDur > 0 ? effectiveDur : (1 << 31);
    final target = positionMs.clamp(0, maxMs);
    _pendingSeekTargetMs = target;
    _pendingSeekUntil = DateTime.now().add(const Duration(milliseconds: 450));
    _pendingSeekAllowForwardPast = false;
    _setPositionTick(target);
    state = state.copyWith(positionMs: target, isCompleted: false);
    if (state.isCrossfading || _crossfadeDeckEngine != null) {
      final durMs = effectiveDur > 0 ? effectiveDur : 0;
      final effectiveCrossfadeMs = _computeEffectiveCrossfadeMs(durMs);
      if (durMs <= 0 ||
          effectiveCrossfadeMs <= 0 ||
          (durMs - target) > effectiveCrossfadeMs + 1500) {
        _cancelCrossfade(restoreDeckAVolume: true);
      }
    }
    unawaited(_engine?.seek(Duration(milliseconds: target)).catchError((_) {}));
    _syncNowPlaying(force: true);
  }

  Future<void> onAppPaused() async {
    final track = state.activeTrack;
    if (_disposed || track == null) return;
    _flushAudioListeningStats(immediatePersist: true);
    _persistAudioHistory(forceWidgetSync: true);
    _scheduleSessionPersist(immediate: true);
    if (!state.isPlaying) return;
    if (!_bgAudioActive) {
      await _startForegroundMediaService(moveToBack: false);
    } else {
      _syncNowPlaying();
    }
  }

  /// Keep the foreground MediaSession service alive while audio is playing
  /// so the lockscreen/notification does not flicker on every app resume.
  /// Only stop if audio is no longer active.
  Future<void> onAppResumed() async {
    if (_disposed) return;
    if (state.activeTrack == null && _bgAudioActive) {
      _bgAudioActive = false;
      state = state.copyWith(bgAudioActive: false);
      unawaited(_bridge.stopBackgroundAudio());
      return;
    }
    if (_bgAudioActive) {
      _syncNowPlaying();
    }
  }

  Future<void> stopAndClear() async {
    _playGen++;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _pausedByTransientFocusLoss = false;
    _audioFocusDuckMultiplier = 1.0;
    _sleepFadeMultiplier = 1.0;
    _sleepControllerMode = const SleepTimerOff();
    _activeRuntimeVolumeDb = 0.0;
    _appliedPreOpenFallbackDb = 0.0;
    _preloadedNextUri = null;
    _preloadedNextTrackIndex = null;
    _preloadedNextFromShuffleBag = false;

    _cancelCrossfade(restoreDeckAVolume: false);
    _stopListeningTimer();
    _flushAudioListeningStats(immediatePersist: true);
    _persistAudioHistory(forceWidgetSync: true);

    _sleepTimer?.cancel();
    _sleepTimer = null;
    _historyTimer?.cancel();
    _historyTimer = null;
    _silenceExitTimer?.cancel();
    _silenceExitTimer = null;
    _cancelSilenceAnalysis();
    _shuffleBag.clear();
    _shuffleHistory.clear();

    final wasBg =
        _bgAudioActive || (!_disposed && ref.mounted && state.bgAudioActive);
    _bgAudioActive = false;
    _lastNowPlayingSig = null;

    // Snapshot activeTrack & positionMs into active AudioQueueEntry BEFORE
    // clearing activeTrack/positionMs, so switching back to this queue
    // restores the exact track & playback position.
    if (!_disposed && ref.mounted) {
      final snapshottedQueues = _snapshotActiveQueue(
        lastPlayedTrackUriOverride:
            state.activeTrack?.contentUri ?? state.activeQueue?.lastPlayedTrackUri,
        lastPositionMsOverride: state.activeTrack != null
            ? state.positionMs
            : (state.activeQueue?.lastPositionMs ?? 0),
      );
      _hasActiveSessionForStorage = false;
      _lastActiveTrackForStats = null;

      // Clear activeTrack synchronously before async engine teardown so UI
      // listeners (including Dismissible swipe-to-dismiss and video handoff)
      // immediately remove the global mini-bar on the very next frame.
      state = state.copyWith(
        queues: snapshottedQueues,
        clearActiveTrack: true,
        isPlaying: false,
        isCompleted: false,
        bgAudioActive: false,
        positionMs: 0,
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
        sleepTotalSec: 0,
        sleepRemainingTracks: 0,
        sleepTargetTracks: 0,
        isSkippingSilenceActive: false,
        skipSilenceUnsupported: false,
        hasShuffleHistory: false,
        hasShuffleRemaining: false,
        abRepeat: const ABRepeatState(),
        isCrossfading: false,
        clearActiveTrackGainDb: true,
        isAnalyzingLoudness: false,
      );
      _setPositionTick(0);
      _sessionPersistTimer?.cancel();
      _sessionPersistTimer = null;
      unawaited(_writeSessionToPrefs(hasActiveSessionOverride: false));
    }

    _disposeEngine();

    if (wasBg) {
      unawaited(_bridge.stopBackgroundAudio());
    }
    _syncNotificationAndWidget();
  }

  void _disposeEngine() {
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _isReopeningEngine = false;
    _engineSessionGen++;
    final old = _engine;
    _engine = null;
    unawaited(_unbindEngineStreams());
    if (old != null) {
      unawaited(old.dispose().catchError((_) {}));
    }
  }

  // --- Audio Listening Stats & Silence-Saved Tracking ---

  void _startListeningTimer() {
    if (_disposed || !state.isPlaying || state.activeTrack == null || state.isCompleted) {
      return;
    }
    if (_listeningTimer != null && _listeningTimer!.isActive) return;
    _listeningTimer?.cancel();
    _listeningTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) {
        _listeningTimer?.cancel();
        _listeningTimer = null;
        return;
      }
      _onListeningTick();
    });
  }

  void _stopListeningTimer() {
    _listeningTimer?.cancel();
    _listeningTimer = null;
  }

  @visibleForTesting
  void tickListeningStatsForTest({int seconds = 1}) {
    if (_disposed || seconds <= 0) return;
    for (var i = 0; i < seconds; i++) {
      _onListeningTick();
    }
  }

  void _onListeningTick() {
    if (_disposed || !ref.mounted) return;
    final track = state.activeTrack;
    if (!state.isPlaying || state.isCompleted || track == null) {
      _stopListeningTimer();
      return;
    }

    if (_isIncognitoActive()) {
      _unflushedListeningSec = 0;
      _unflushedSavedSilenceMs = 0;
      _unflushedSavedSilenceFracMs = 0.0;
      return;
    }

    _unflushedListeningSec++;

    if (state.isSkippingSilenceActive &&
        _activeSilenceRemainingMs > 0 &&
        _activeSilenceSkipRate > state.speed) {
      final audioTraversed = math.min(
        _activeSilenceRemainingMs.toDouble(),
        1000.0 * _activeSilenceSkipRate,
      );
      final savedMs = audioTraversed *
          ((1.0 / state.speed) - (1.0 / _activeSilenceSkipRate));
      _activeSilenceRemainingMs =
          math.max(0, _activeSilenceRemainingMs - audioTraversed.round());
      if (_activeSilenceRemainingMs == 0) {
        _activeSilenceStopwatch.stop();
        _activeSilenceStopwatch.reset();
      } else if (_activeSilenceStopwatch.isRunning) {
        _activeSilenceStopwatch.reset();
      }
      if (savedMs > 0) {
        _recordSmoothRampSavedMs(savedMs);
      }
    }

    if (_unflushedListeningSec >= 5) {
      _flushAudioListeningStats();
    } else if (_unflushedSavedSilenceMs >= 1000) {
      _flushSavedSilenceIfReady(trackOverride: track);
    }
  }

  void _recordSmoothRampSavedMs(double savedDeltaMs) {
    if (savedDeltaMs <= 0 || _disposed || !ref.mounted) return;
    _unflushedSavedSilenceFracMs += savedDeltaMs;
    final wholeMs = _unflushedSavedSilenceFracMs.floor();
    if (wholeMs <= 0) return;
    _unflushedSavedSilenceFracMs -= wholeMs;
    _unflushedSavedSilenceMs += wholeMs;
    state = state.copyWith(
      savedSilenceMs: state.savedSilenceMs + wholeMs,
    );
  }

  bool _isIncognitoActive() {
    if (!_disposed && ref.mounted) {
      final inc = ref.read(extendedMetadataProvider).incognitoMode;
      _lastKnownIncognito = inc;
      return inc;
    }
    return _lastKnownIncognito;
  }

  void _recordPlayCountForTrack(AudioItem? track) {
    if (_disposed || track == null || track.contentUri.isEmpty) return;
    if (_isIncognitoActive()) return;
    final folderId = folderIdForTrack(track);
    final folderName = track.folderName.isNotEmpty
        ? track.folderName
        : (track.album.isNotEmpty ? track.album : folderId);
    try {
      _statsNotifier.recordTrackPlayStart(
        track: track,
        folderId: folderId,
        folderName: folderName,
      );
    } catch (_) {}
  }

  void _flushSavedSilenceIfReady({AudioItem? trackOverride}) {
    final track = trackOverride ?? state.activeTrack ?? _lastActiveTrackForStats;
    if (_isIncognitoActive() || track == null || track.contentUri.isEmpty) {
      _unflushedSavedSilenceMs = 0;
      _unflushedSavedSilenceFracMs = 0.0;
      return;
    }
    final savedWholeSec = _unflushedSavedSilenceMs ~/ 1000;
    if (savedWholeSec <= 0) return;
    _unflushedSavedSilenceMs -= savedWholeSec * 1000;
    final folderId = folderIdForTrack(track);
    final folderName = track.folderName.isNotEmpty
        ? track.folderName
        : (track.album.isNotEmpty ? track.album : folderId);
    try {
      _statsNotifier.recordTimeSaved(
        track: track,
        folderId: folderId,
        folderName: folderName,
        seconds: savedWholeSec,
      );
    } catch (_) {}
  }

  void _flushAudioListeningStats({
    AudioItem? trackOverride,
    bool forDispose = false,
    bool immediatePersist = false,
  }) {
    final track = trackOverride ??
        (forDispose
            ? _lastActiveTrackForStats
            : (state.activeTrack ?? _lastActiveTrackForStats));
    final incognito = forDispose ? _lastKnownIncognito : _isIncognitoActive();
    if (incognito || track == null || track.contentUri.isEmpty) {
      _unflushedListeningSec = 0;
      _unflushedSavedSilenceMs = 0;
      _unflushedSavedSilenceFracMs = 0.0;
      if (immediatePersist) {
        try {
          unawaited(_statsNotifier.flushNow());
        } catch (_) {}
      }
      return;
    }

    final folderId = folderIdForTrack(track);
    final folderName = track.folderName.isNotEmpty
        ? track.folderName
        : (track.album.isNotEmpty ? track.album : folderId);

    final sec = _unflushedListeningSec;
    if (sec > 0) {
      _unflushedListeningSec = 0;
      try {
        _statsNotifier.recordListeningTime(
          track: track,
          folderId: folderId,
          folderName: folderName,
          seconds: sec,
        );
      } catch (_) {}
    }

    final savedWholeSec = _unflushedSavedSilenceMs ~/ 1000;
    if (savedWholeSec > 0) {
      _unflushedSavedSilenceMs -= savedWholeSec * 1000;
      try {
        _statsNotifier.recordTimeSaved(
          track: track,
          folderId: folderId,
          folderName: folderName,
          seconds: savedWholeSec,
        );
      } catch (_) {}
    }

    if (immediatePersist) {
      try {
        unawaited(_statsNotifier.flushNow());
      } catch (_) {}
    }
  }
}

final audioPlaybackProvider =
    NotifierProvider<AudioPlaybackNotifier, AudioPlaybackState>(
  AudioPlaybackNotifier.new,
);
