import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../player/audio/mpv_audio_pipeline.dart';
import '../../player/audio/silence_skip_controller.dart';
import '../../player/engine/player_engine_adapter.dart';
import '../../player/tools/sleep_timer_controller.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';

enum AudioRepeatMode { off, all, one }

enum AudioSleepTimerMode {
  off,
  minutes15,
  minutes30,
  minutes45,
  minutes60,
  endOfTrack,
}

extension AudioSleepTimerModeX on AudioSleepTimerMode {
  int get durationSeconds => switch (this) {
        AudioSleepTimerMode.off => 0,
        AudioSleepTimerMode.minutes15 => 15 * 60,
        AudioSleepTimerMode.minutes30 => 30 * 60,
        AudioSleepTimerMode.minutes45 => 45 * 60,
        AudioSleepTimerMode.minutes60 => 60 * 60,
        AudioSleepTimerMode.endOfTrack => 0,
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

  bool get hasSleepTimer => sleepTimerMode != AudioSleepTimerMode.off;

  bool get hasNext {
    if (queue.isEmpty) return false;
    if (shuffleEnabled && queue.length > 1) return true;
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
    );
  }
}

class AudioPlaybackNotifier extends Notifier<AudioPlaybackState> {
  static const String _persistedSessionKey = 'oh_audio_session_v2';
  static const int _maxPersistedQueueItems = 150;

  PlayerEngineAdapter? _engine;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<Map<String, dynamic>>? _eventSub;
  Timer? _sleepTimer;
  Timer? _historyTimer;
  Timer? _silenceExitTimer;
  Timer? _sessionPersistTimer;
  Timer? _noticeTimer;
  PlayerEngineFactory? _lastEngineFactory;

  int _playGen = 0;
  int _silenceGen = 0;
  int _seekGen = 0;
  int _historyReadyForGen = -1;

  ValueNotifier<int> _positionNotifier = ValueNotifier<int>(0);
  bool _positionNotifierDisposed = false;

  /// High-frequency playback position ticks (ms) so seekbars/timers update
  /// without rebuilding the entire track list.
  ValueNotifier<int> get positionNotifier => _positionNotifier;

  void _setPositionTick(int ms) {
    if (!_positionNotifierDisposed) {
      _positionNotifier.value = ms;
    }
  }
  bool _disposed = false;
  bool _bgAudioActive = false;
  bool _isNotificationPermRequested = false;
  int? _pendingSeekTargetMs;
  DateTime? _pendingSeekUntil;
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

  // Proper Shuffle Bag + Previous History stack
  final List<int> _shuffleBag = <int>[];
  final List<int> _shuffleHistory = <int>[];
  final math.Random _random = math.Random();

  // Optional test hook for notification permission
  @visibleForTesting
  Future<bool> Function()? requestNotificationPermissionOverride;

  late OHPlatformBridge _cachedBridge;
  OHPlatformBridge get _bridge => _cachedBridge;

  @visibleForTesting
  PlayerEngineAdapter? get activeEngineForTest => _engine;

  @override
  AudioPlaybackState build() {
    _disposed = false;
    if (_positionNotifierDisposed) {
      _positionNotifier = ValueNotifier<int>(0);
      _positionNotifierDisposed = false;
    }
    final activePosNotifier = _positionNotifier;
    final bridge = ref.watch(platformBridgeProvider);
    _cachedBridge = bridge;

    final prefs = ref.read(userPreferencesProvider).asData?.value;
    final initialSoundMode = prefs?.audioSoundMode ?? AudioSoundMode.standard;
    final initialBackSec =
        prefs?.skipBackwardSeconds ?? AppConstants.defaultSkipBackwardSeconds;
    final initialFwdSec =
        prefs?.skipForwardSeconds ?? AppConstants.defaultSkipForwardSeconds;

    _eventSub?.cancel();
    _eventSub = bridge.events.listen(_handlePlatformEvent);

    ref.listen<AsyncValue<UserPreferences>>(userPreferencesProvider, (previous, next) {
      final p = next.asData?.value;
      if (p == null || _disposed) return;
      final old = previous?.value?.skipSilenceConfig;
      if (old != p.skipSilenceConfig && (old != null || !state.skipSilenceEnabled)) {
        final enabled = old?.enabled != p.skipSilenceEnabled ? p.skipSilenceEnabled : state.skipSilenceEnabled;
        _exitSilenceSkip(restoreRate: true);
        _cancelSilenceAnalysis();
        state = state.copyWith(skipSilenceEnabled: enabled);
        final track = state.activeTrack;
        if (enabled && track != null) _startSilenceAnalysisIfNeeded(track);
      }
      syncSkipSeconds(p.skipBackwardSeconds, p.skipForwardSeconds);
      if (p.audioSoundMode != state.audioSoundMode) {
        unawaited(setAudioSoundMode(p.audioSoundMode, persistPref: false));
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
      _cancelSilenceAnalysis();
      _eventSub?.cancel();
      _eventSub = null;
      if (!_positionNotifierDisposed &&
          identical(_positionNotifier, activePosNotifier)) {
        _positionNotifierDisposed = true;
        activePosNotifier.dispose();
      }
      if (_bgAudioActive) {
        _bgAudioActive = false;
        unawaited(_bridge.stopBackgroundAudio());
      }
      _disposeEngine();
    });

    // Restore persisted audio queue + active index + position lazily
    Future.microtask(restorePersistedSession);

    return AudioPlaybackState(
      skipBackwardSeconds: initialBackSec,
      skipForwardSeconds: initialFwdSec,
      audioSoundMode: initialSoundMode,
      skipSilenceEnabled: prefs?.skipSilenceEnabled ?? false,
    );
  }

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
    state = state.copyWith(audioSoundMode: mode);
    final engine = _engine;
    if (engine != null) {
      await MpvAudioPipeline.applySoundMode(engine, mode);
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

  double _computeEffectiveVolume() {
    return (state.volumeBoostPercent *
            _audioFocusDuckMultiplier *
            _sleepFadeMultiplier)
        .clamp(0.0, 200.0);
  }

  Future<void> _applyEffectiveEngineVolume() async {
    final engine = _engine;
    if (engine == null || _disposed) return;
    await engine.setVolume(_computeEffectiveVolume()).catchError((_) {});
  }

  Future<void> _applyAudioPipelineToEngine(PlayerEngineAdapter engine) async {
    try {
      final outputName = await _bridge.getAudioOutputName();
      final btDelay = await ref.read(dataStoreProvider).getBluetoothDelay(
            outputName,
          );
      if (!_disposed && btDelay != state.bluetoothDelayMs) {
        state = state.copyWith(bluetoothDelayMs: btDelay);
      }
      await MpvAudioPipeline.apply(
        engine,
        mode: state.audioSoundMode,
        skipSilence: state.skipSilenceEnabled,
        bluetoothDelayMs: state.bluetoothDelayMs,
      );
      await engine.setVolume(_computeEffectiveVolume());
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
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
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
  }

  void _syncNowPlaying() {
    final track = state.activeTrack;
    if (!_bgAudioActive || track == null) return;
    unawaited(
      _bridge.updateBackgroundNowPlaying(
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
      ),
    );
  }

  void _persistAudioHistory({
    bool isCompleted = false,
    bool forceWidgetSync = false,
  }) {
    final track = state.activeTrack;
    if (track == null || _disposed) return;
    final incognito = ref.read(extendedMetadataProvider).incognitoMode;
    if (incognito) return;
    final dur = state.durationMs > 0 ? state.durationMs : track.durationMs;
    final rawPos = isCompleted && dur > 0 ? dur : state.positionMs;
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
            if (!_disposed) {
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
    _historyTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_disposed || !state.isPlaying || state.activeTrack == null) return;
      _persistAudioHistory();
      _scheduleSessionPersist();
    });
  }

  // --- Session Persistence (Queue + Index + Position + Modes) ---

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

  Future<void> _writeSessionToPrefs() async {
    if (_disposed) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final track = state.activeTrack;
      if (ref.read(extendedMetadataProvider).incognitoMode) return;
      if (track == null && state.queue.isEmpty) {
        await prefs.remove(_persistedSessionKey);
        return;
      }
      final offset = (state.currentIndex - _maxPersistedQueueItems ~/ 2)
          .clamp(0, state.queue.length > _maxPersistedQueueItems ? state.queue.length - _maxPersistedQueueItems : 0);
      final cappedQueue = state.queue.skip(offset).take(_maxPersistedQueueItems).toList();
      final idx = (state.currentIndex - offset).clamp(-1, cappedQueue.length - 1);
      final payload = jsonEncode({
        'version': 1,
        'currentIndex': idx,
        'positionMs': state.positionMs,
        'speed': state.speed,
        'repeatMode': state.repeatMode.name,
        'shuffleEnabled': state.shuffleEnabled,
        'activeTrack': track == null ? null : _audioToJson(track),
        'queue': [for (final item in cappedQueue) _audioToJson(item)],
      });
      await prefs.setString(_persistedSessionKey, payload);
    } catch (_) {}
  }

  /// Restores previously saved audio queue/index/position on cold start without
  /// auto-playing audio unexpectedly.
  Future<void> restorePersistedSession() async {
    if (_disposed || state.activeTrack != null || state.queue.isNotEmpty) {
      return;
    }
    final gen = _playGen;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistedSessionKey);
      if (raw == null || raw.trim().isEmpty || _disposed || gen != _playGen) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final rawQueue = decoded['queue'];
      final queue = <AudioItem>[];
      if (rawQueue is List) {
        for (final entry in rawQueue) {
          if (entry is Map) {
            final parsed = _audioFromJson(
              entry.map((k, v) => MapEntry(k.toString(), v)),
            );
            if (parsed.contentUri.isNotEmpty) {
              queue.add(parsed);
            }
          }
        }
      }
      AudioItem? active;
      final rawActive = decoded['activeTrack'];
      final hasExplicitNullActive =
          decoded.containsKey('activeTrack') && rawActive == null;
      if (rawActive is Map) {
        final parsed = _audioFromJson(
          rawActive.map((k, v) => MapEntry(k.toString(), v)),
        );
        if (parsed.contentUri.isNotEmpty) active = parsed;
      }
      var idx = (decoded['currentIndex'] as num?)?.toInt() ?? -1;
      if (queue.isNotEmpty) {
        if (idx < 0 || idx >= queue.length) idx = 0;
        if (!hasExplicitNullActive) {
          active ??= queue[idx];
        }
      } else if (active != null) {
        queue.add(active);
        idx = 0;
      }
      if (_disposed || gen != _playGen || state.activeTrack != null) return;
      if (active == null) {
        if (queue.isNotEmpty && state.queue.isEmpty) {
          state = state.copyWith(queue: queue, currentIndex: -1);
        }
        return;
      }

      final posMs = ((decoded['positionMs'] as num?)?.toInt() ?? 0)
          .clamp(0, active.durationMs > 0 ? active.durationMs : 1 << 31);
      final speed = ((decoded['speed'] as num?)?.toDouble() ?? 1.0)
          .clamp(0.25, 3.0);
      final repeatName = decoded['repeatMode']?.toString() ?? 'off';
      final repeatMode = AudioRepeatMode.values.firstWhere(
        (m) => m.name == repeatName,
        orElse: () => AudioRepeatMode.off,
      );
      final shuffle = decoded['shuffleEnabled'] == true;

      _setPositionTick(posMs);
      state = state.copyWith(
        activeTrack: active,
        queue: queue,
        currentIndex: idx,
        positionMs: posMs,
        durationMs: active.durationMs,
        speed: speed,
        repeatMode: repeatMode,
        shuffleEnabled: shuffle,
        isPlaying: false,
      );
      if (shuffle) {
        _rebuildShuffleBag(excludeIndex: idx);
      }
    } catch (_) {}
  }

  static Map<String, dynamic> _audioToJson(AudioItem a) => {
        'id': a.id,
        'contentUri': a.contentUri,
        'title': a.title,
        'artist': a.artist,
        'album': a.album,
        'durationMs': a.durationMs,
        'sizeBytes': a.sizeBytes,
        'formatBadge': a.formatBadge,
        'filePath': a.filePath,
        'folderId': a.folderId,
        'folderName': a.folderName,
        'dateAddedSec': a.dateAddedSec,
        'dateModifiedSec': a.dateModifiedSec,
        'albumId': a.albumId,
        'mimeType': a.mimeType,
      };

  static AudioItem _audioFromJson(Map<String, dynamic> m) => AudioItem(
        id: (m['id'] as num?)?.toInt() ?? 0,
        contentUri: m['contentUri']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        artist: m['artist']?.toString() ?? '',
        album: m['album']?.toString() ?? '',
        durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
        sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
        formatBadge: m['formatBadge']?.toString() ?? 'AUDIO',
        filePath: m['filePath']?.toString() ?? '',
        folderId: m['folderId']?.toString() ?? '',
        folderName: m['folderName']?.toString() ?? '',
        dateAddedSec: (m['dateAddedSec'] as num?)?.toInt() ?? 0,
        dateModifiedSec: (m['dateModifiedSec'] as num?)?.toInt() ?? 0,
        albumId: (m['albumId'] as num?)?.toInt() ?? 0,
        mimeType: m['mimeType']?.toString() ?? '',
      );

  // --- Skip Silence (Separate _silenceGen + SilenceSkipController smooth ramp) ---

  void _startSilenceAnalysisIfNeeded(AudioItem track) {
    _cancelSilenceAnalysis();
    if (!state.skipSilenceEnabled || kIsWeb) return;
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
        config: ref.read(userPreferencesProvider).value?.skipSilenceConfig.toMap(),
        startFromMs: state.positionMs,
      ),
    );
  }

  void _cancelSilenceAnalysis() {
    final id = _activeSilenceAnalysisId;
    _activeSilenceAnalysisId = null;
    _silenceController.clear();
    _exitSilenceSkip(restoreRate: false);
    if (id != null && !kIsWeb) {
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
    final prefs = ref.read(userPreferencesProvider).value;
    final skipCfg = prefs?.skipSilenceConfig ?? const SkipSilenceConfig();
    final action = _silenceController.evaluateAudioAction(
      positionMs: positionMs,
      baseSpeed: state.speed,
      config: skipCfg,
    );
    if (action.shouldJump && action.jumpToMs != null) {
      final targetMs = action.jumpToMs!;
      if (state.isSkippingSilenceActive) {
        _exitSilenceSkip(restoreRate: true);
      }
      state = state.copyWith(
        savedSilenceMs: state.savedSilenceMs + action.savedDeltaMs,
      );
      unawaited(
        _engine?.seek(Duration(milliseconds: targetMs)).catchError((_) {}),
      );
      return;
    }
    final interval = _silenceController.findContaining(positionMs);
    if (interval != null && (interval.endMs - positionMs) >= 120) {
      final remainingMs = interval.endMs - positionMs;
      final rate = action.targetRate ??
          SilenceSkipController.computeSkipRate(
            state.speed,
            remainingMs,
          );
      if (!state.isSkippingSilenceActive) {
        state = state.copyWith(isSkippingSilenceActive: true);
        unawaited(_engine?.setRate(rate).catchError((_) {}));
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
    if (_disposed || !ref.mounted) return;
    final wasSkipping = state.isSkippingSilenceActive;
    if (wasSkipping) {
      state = state.copyWith(isSkippingSilenceActive: false);
    }
    if (wasSkipping && restoreRate) {
      unawaited(_engine?.setRate(state.speed).catchError((_) {}));
    }
  }

  @visibleForTesting
  void ingestSilenceIntervalsForTest(List<SilenceInterval> intervals) {
    _silenceController.addIntervals(intervals);
    if (state.isPlaying) {
      _evaluateSkipSilence(state.positionMs);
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

  Future<void> playTrack(
    AudioItem track, {
    PlayerEngineFactory? engineFactory,
    List<AudioItem>? queue,
    int? startIndex,
    bool recordShuffleHistory = false,
    int? searchPositionMs,
  }) async {
    ref.read(miniPlayerProvider.notifier).close();
    if (engineFactory != null) {
      _lastEngineFactory = engineFactory;
    }

    final prevIndex = state.currentIndex;
    if (state.activeTrack != null &&
        state.activeTrack!.contentUri != track.contentUri) {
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
      state = state.copyWith(
        queue: nextQueue,
        currentIndex: nextIndex,
        hasShuffleHistory: _shuffleHistory.isNotEmpty,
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
    _cancelSilenceAnalysis();
    _disposeEngine();
    if (_disposed || gen != _playGen) return;

    // Start at the spoken word even when the media session starts before
    // mpv reports its first position. Ignore initial zero ticks during open.
    final initialMs = (searchPositionMs ?? 0).clamp(
      0,
      track.durationMs > 0 ? track.durationMs : 1 << 31,
    );
    if (initialMs > 0) {
      _pendingSeekTargetMs = initialMs;
      _pendingSeekUntil = DateTime.now().add(const Duration(seconds: 2));
    }
    state = state.copyWith(
      activeTrack: track,
      positionMs: initialMs,
      durationMs: track.durationMs,
      isPlaying: false,
      isCompleted: false,
      skipSilenceUnsupported: false,
      isSkippingSilenceActive: false,
      queue: nextQueue,
      currentIndex: nextIndex,
      hasShuffleHistory: _shuffleHistory.isNotEmpty,
    );
    _setPositionTick(initialMs);
    _syncNowPlaying();
    _scheduleSessionPersist();

    final factory = engineFactory ?? _lastEngineFactory;
    final engine = factory != null
        ? factory(DecoderMode.autoHwPlus)
        : (kIsWeb
            ? QaPreviewPlayerEngineAdapter(
                initialDuration: Duration(
                  milliseconds:
                      track.durationMs > 0 ? track.durationMs : 185000,
                ),
              )
            : MpvPlayerEngineAdapter(
                initialDecoder: DecoderMode.autoHwPlus,
                audioOnly: true,
              ));

    _engine = engine;
    _playingSub = engine.playingStream.listen((p) {
      if (_disposed || gen != _playGen) return;
      state = state.copyWith(isPlaying: p);
      if (p) {
        _startHistoryTimer();
        if (!_bgAudioActive) {
          unawaited(_startForegroundMediaService(moveToBack: false));
        }
      } else {
        _exitSilenceSkip(restoreRate: false);
        if (_historyReadyForGen == gen) {
          _persistAudioHistory(forceWidgetSync: true);
        }
        _scheduleSessionPersist();
      }
      _syncNowPlaying();
    });
    final posSeekGen = _seekGen;
    _posSub = engine.positionStream.listen((pos) {
      if (_disposed || gen != _playGen) return;
      if (posSeekGen != _seekGen) {
        // An in-flight seek started after this listener was created; guard against
        // stale pre-seek ticks snapping backward.
        final pendingTarget = _pendingSeekTargetMs;
        final pendingUntil = _pendingSeekUntil;
        final ms = pos.inMilliseconds < 0 ? 0 : pos.inMilliseconds;
        if (pendingTarget != null &&
            pendingUntil != null &&
            DateTime.now().isBefore(pendingUntil) &&
            (ms - pendingTarget).abs() > 1500) {
          return;
        }
      }
      final ms = pos.inMilliseconds < 0 ? 0 : pos.inMilliseconds;
      final pendingTarget = _pendingSeekTargetMs;
      final pendingUntil = _pendingSeekUntil;
      if (pendingTarget != null && pendingUntil != null) {
        if (DateTime.now().isBefore(pendingUntil) &&
            (ms - pendingTarget).abs() > 1500) {
          return;
        }
        _pendingSeekTargetMs = null;
        _pendingSeekUntil = null;
      }
      _setPositionTick(ms);
      state = state.copyWith(positionMs: ms);
      _evaluateSkipSilence(ms);
    });
    _durSub = engine.durationStream.listen((dur) {
      if (_disposed || gen != _playGen) return;
      if (dur.inMilliseconds > 0) {
        state = state.copyWith(durationMs: dur.inMilliseconds);
        _syncNowPlaying();
      }
    });
    _completedSub = engine.completedStream.listen((completed) {
      if (_disposed || gen != _playGen || !completed) return;
      _onTrackCompleted();
    });

    try {
      await engine.open(
        track.contentUri,
        decoderMode: DecoderMode.autoHwPlus,
        startPosition: initialMs > 0 ? Duration(milliseconds: initialMs) : null,
        speed: state.speed,
      );
      if (_disposed || gen != _playGen) {
        await _cancelAndDisposeIfCurrent(engine);
        return;
      }
      // Apply audio pipeline asynchronously (non-blocking) so open() returns promptly
      // without waiting on extra MethodChannel hops before user seeks.
      unawaited(_applyAudioPipelineToEngine(engine));

      // Smart Resume from OHDataStore (load BEFORE first history write!)
      final hist = await ref.read(dataStoreProvider).getHistory(track.contentUri);
      if (!_disposed && gen == _playGen && hist != null && !hist.isCompleted) {
        final dur = state.durationMs > 0 ? state.durationMs : track.durationMs;
        if (searchPositionMs == null && hist.lastPositionMs > 5000 &&
            (dur <= 0 || hist.lastPositionMs < dur - 5000)) {
          state = state.copyWith(positionMs: hist.lastPositionMs);
          await engine.seek(Duration(milliseconds: hist.lastPositionMs));
        }
        if (hist.savedSpeed >= 0.5 && hist.savedSpeed <= 3.0) {
          state = state.copyWith(speed: hist.savedSpeed);
          await engine.setRate(hist.savedSpeed);
        }
      }
      if (!_disposed && gen == _playGen) {
        _historyReadyForGen = gen;
        _startSilenceAnalysisIfNeeded(track);
        _persistAudioHistory(forceWidgetSync: true);
        _scheduleSessionPersist();
      }
    } catch (_) {
      if (_disposed || gen != _playGen) {
        await _cancelAndDisposeIfCurrent(engine);
        return;
      }
      await _cancelAndDisposeIfCurrent(engine);
      state = state.copyWith(isPlaying: false);
    }
  }

  Future<void> _cancelAndDisposeIfCurrent(PlayerEngineAdapter engine) async {
    if (identical(_engine, engine)) {
      _engine = null;
      await _playingSub?.cancel();
      await _posSub?.cancel();
      await _durSub?.cancel();
      await _completedSub?.cancel();
      _playingSub = null;
      _posSub = null;
      _durSub = null;
      _completedSub = null;
    }
    unawaited(engine.dispose().catchError((_) {}));
  }

  void _onTrackCompleted() {
    _exitSilenceSkip(restoreRate: false);
    _persistAudioHistory(isCompleted: true, forceWidgetSync: true);
    if (state.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
      setSleepTimer(AudioSleepTimerMode.off);
      state = state.copyWith(isPlaying: false, isCompleted: true);
      _syncNowPlaying();
      return;
    }
    if (state.repeatMode == AudioRepeatMode.one) {
      seekTo(0);
      unawaited(_engine?.play());
      return;
    }
    if (state.hasNext) {
      unawaited(skipToNext());
      return;
    }
    state = state.copyWith(isPlaying: false, isCompleted: true);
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
    final q = queueOverride ?? state.queue;
    if (q.length <= 1) return;
    final excluded = excludeIndex ?? state.currentIndex;
    for (var i = 0; i < q.length; i++) {
      if (i != excluded) _shuffleBag.add(i);
    }
    _shuffleBag.shuffle(_random);
  }

  void playNext(AudioItem track) {
    final q = List<AudioItem>.of(state.queue);
    if (q.isEmpty || state.currentIndex < 0) {
      state = state.copyWith(queue: [track], currentIndex: 0);
      _scheduleSessionPersist();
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
    state = state.copyWith(queue: q, currentIndex: cur);
    if (state.shuffleEnabled) {
      _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void addToQueue(AudioItem track) {
    final q = List<AudioItem>.of(state.queue);
    if (q.any((t) => t.contentUri == track.contentUri)) return;
    q.add(track);
    final nextIndex = state.currentIndex < 0 ? 0 : state.currentIndex;
    state = state.copyWith(queue: q, currentIndex: nextIndex);
    if (state.shuffleEnabled) {
      _shuffleBag.add(q.length - 1);
      _shuffleBag.shuffle(_random);
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;
    final q = List<AudioItem>.of(state.queue)..removeAt(index);
    final oldCur = state.currentIndex;
    _shuffleHistory.clear();
    if (q.isEmpty) {
      _shuffleBag.clear();
      state = state.copyWith(
        queue: const [],
        currentIndex: -1,
        hasShuffleHistory: false,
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
      state = state.copyWith(
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
      );
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
    } else if (index == oldCur) {
      cur = oldCur.clamp(0, q.length - 1);
      state = state.copyWith(
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
      );
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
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
      state = state.copyWith(
        queue: q,
        currentIndex: cur,
        hasShuffleHistory: false,
      );
      if (state.shuffleEnabled) {
        _rebuildShuffleBag(queueOverride: q, excludeIndex: cur);
      }
    }
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void reorderQueue(int oldIndex, int newIndex) {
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
    state = state.copyWith(
      queue: q,
      currentIndex: cur,
      hasShuffleHistory: false,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void clearUpcomingQueue() {
    _shuffleBag.clear();
    _shuffleHistory.clear();
    if (state.currentIndex < 0 || state.currentIndex >= state.queue.length) {
      state = state.copyWith(
        queue: const [],
        currentIndex: -1,
        hasShuffleHistory: false,
      );
      _scheduleSessionPersist(immediate: true);
      return;
    }
    final active = state.queue[state.currentIndex];
    state = state.copyWith(
      queue: [active],
      currentIndex: 0,
      hasShuffleHistory: false,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      AudioRepeatMode.off => AudioRepeatMode.all,
      AudioRepeatMode.all => AudioRepeatMode.one,
      AudioRepeatMode.one => AudioRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void toggleShuffle() {
    final next = !state.shuffleEnabled;
    _shuffleHistory.clear();
    if (next) {
      _rebuildShuffleBag(excludeIndex: state.currentIndex);
    } else {
      _shuffleBag.clear();
    }
    state = state.copyWith(
      shuffleEnabled: next,
      hasShuffleHistory: false,
    );
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  Future<void> jumpToQueueIndex(
    int index, {
    PlayerEngineFactory? engineFactory,
  }) async {
    if (index < 0 || index >= state.queue.length) return;
    await playTrack(
      state.queue[index],
      engineFactory: engineFactory ?? _lastEngineFactory,
      queue: state.queue,
      startIndex: index,
      recordShuffleHistory: state.shuffleEnabled,
    );
  }

  Future<void> skipToNext({PlayerEngineFactory? engineFactory}) async {
    final q = state.queue;
    if (q.isEmpty) return;
    int target;
    if (state.shuffleEnabled && q.length > 1) {
      if (_shuffleBag.isEmpty) {
        if (state.repeatMode == AudioRepeatMode.all) {
          _rebuildShuffleBag(excludeIndex: state.currentIndex);
        } else {
          // Refill once if bag was empty before first shuffle advance
          _rebuildShuffleBag(excludeIndex: state.currentIndex);
        }
      }
      if (_shuffleBag.isEmpty) return;
      target = _shuffleBag.removeLast();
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

  // --- Sleep Timer (Reusing SleepTimerController w/ 10s Fade-Out) ---

  void setSleepTimer(AudioSleepTimerMode mode) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepFadeMultiplier < 1.0) {
      _sleepFadeMultiplier = 1.0;
      unawaited(_applyEffectiveEngineVolume());
    }
    if (mode == AudioSleepTimerMode.off) {
      _sleepControllerMode = const SleepTimerOff();
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
      );
      return;
    }
    if (mode == AudioSleepTimerMode.endOfTrack) {
      _sleepControllerMode = SleepTimerController.startEndOfVideo();
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.endOfTrack,
        sleepRemainingSec: 0,
      );
      return;
    }
    final minutes = mode.durationSeconds ~/ 60;
    _sleepControllerMode = SleepTimerController.startMinutes(minutes);
    state = state.copyWith(
      sleepTimerMode: mode,
      sleepRemainingSec: mode.durationSeconds,
    );
    _startSleepTimerTicker();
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
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
      );
      final engine = _engine;
      if (state.isPlaying && engine != null) {
        unawaited(
          engine.pause().whenComplete(() {
            _sleepFadeMultiplier = 1.0;
            if (!_disposed) {
              unawaited(_applyEffectiveEngineVolume());
            }
          }),
        );
        _persistAudioHistory(forceWidgetSync: true);
      } else {
        _sleepFadeMultiplier = 1.0;
        unawaited(_applyEffectiveEngineVolume());
      }
      return;
    }

    final remainingMs =
        (_sleepControllerMode as SleepTimerCountdown).remainingMs;
    final fadeEnabled = ref
            .read(userPreferencesProvider)
            .asData
            ?.value
            .sleepTimerFadeOut ??
        true;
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
        await playTrack(
          track,
          engineFactory: _lastEngineFactory,
          queue: state.queue.isNotEmpty ? state.queue : [track],
          startIndex: state.currentIndex >= 0 ? state.currentIndex : 0,
        );
        if (restoredPos > 0 && !_disposed && _engine != null) {
          seekTo(restoredPos);
        }
        return;
      }
      if (state.isPlaying) {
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
      }
      state = state.copyWith(isPlaying: true, isCompleted: false);
      if (!_bgAudioActive) {
        unawaited(_startForegroundMediaService(moveToBack: false));
      } else {
        _syncNowPlaying();
      }
      await engine.setRate(state.speed);
      await engine.play();
    } finally {
      _isTogglingPlayPause = false;
    }
  }

  void setSpeed(double speed) {
    final safe = speed.clamp(0.5, 3.0);
    _exitSilenceSkip(restoreRate: false);
    state = state.copyWith(speed: safe);
    unawaited(_engine?.setRate(safe).catchError((_) {}));
    _syncNowPlaying();
    _scheduleSessionPersist();
  }

  void cycleSpeed() {
    final s = state.speed;
    final next = s < 1.2 ? 1.25 : (s < 1.4 ? 1.5 : (s < 1.9 ? 2.0 : 1.0));
    setSpeed(next);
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
    _seekGen++;
    _pendingSeekTargetMs = target;
    _pendingSeekUntil = DateTime.now().add(const Duration(milliseconds: 450));
    _setPositionTick(target);
    state = state.copyWith(positionMs: target, isCompleted: false);
    unawaited(_engine?.seek(Duration(milliseconds: target)).catchError((_) {}));
    _syncNowPlaying();
  }

  Future<void> onAppPaused() async {
    final track = state.activeTrack;
    if (_disposed || track == null) return;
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

    // Clear activeTrack synchronously before async engine teardown so UI
    // listeners (including Dismissible swipe-to-dismiss and video handoff)
    // immediately remove the global mini-bar on the very next frame.
    if (!_disposed && ref.mounted) {
      state = state.copyWith(
        clearActiveTrack: true,
        isPlaying: false,
        isCompleted: false,
        bgAudioActive: false,
        positionMs: 0,
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
        isSkippingSilenceActive: false,
        skipSilenceUnsupported: false,
        hasShuffleHistory: false,
      );
      _setPositionTick(0);
      _scheduleSessionPersist(immediate: true);
    }

    _disposeEngine();

    if (wasBg) {
      unawaited(_bridge.stopBackgroundAudio());
    }
  }

  void _disposeEngine() {
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    final old = _engine;
    _engine = null;
    final playingSub = _playingSub;
    final posSub = _posSub;
    final durSub = _durSub;
    final completedSub = _completedSub;
    _playingSub = null;
    _posSub = null;
    _durSub = null;
    _completedSub = null;
    if (playingSub != null) unawaited(playingSub.cancel());
    if (posSub != null) unawaited(posSub.cancel());
    if (durSub != null) unawaited(durSub.cancel());
    if (completedSub != null) unawaited(completedSub.cancel());
    if (old != null) {
      unawaited(old.dispose().catchError((_) {}));
    }
  }
}

final audioPlaybackProvider =
    NotifierProvider<AudioPlaybackNotifier, AudioPlaybackState>(
  AudioPlaybackNotifier.new,
);
