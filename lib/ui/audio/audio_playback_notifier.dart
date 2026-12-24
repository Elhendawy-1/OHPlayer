import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../player/engine/player_engine_adapter.dart';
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

  bool get hasSleepTimer => sleepTimerMode != AudioSleepTimerMode.off;

  bool get hasNext {
    if (queue.isEmpty) return false;
    if (shuffleEnabled && queue.length > 1) return true;
    if (repeatMode == AudioRepeatMode.all && queue.length > 1) return true;
    return currentIndex >= 0 && currentIndex < queue.length - 1;
  }

  bool get hasPrevious {
    if (queue.isEmpty) return false;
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
    );
  }
}

class AudioPlaybackNotifier extends Notifier<AudioPlaybackState> {
  PlayerEngineAdapter? _engine;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<Map<String, dynamic>>? _eventSub;
  Timer? _sleepTimer;
  Timer? _historyTimer;
  PlayerEngineFactory? _lastEngineFactory;
  int _playGen = 0;
  bool _disposed = false;
  bool _bgAudioActive = false;
  int? _pendingSeekTargetMs;
  DateTime? _pendingSeekUntil;
  bool _isTogglingPlayPause = false;

  String? _activeSilenceAnalysisId;
  final List<(int startMs, int endMs)> _silenceIntervals = [];
  int _lastSilenceJumpAtMs = 0;

  late OHPlatformBridge _cachedBridge;
  OHPlatformBridge get _bridge => _cachedBridge;

  @override
  AudioPlaybackState build() {
    _disposed = false;
    final bridge = ref.watch(platformBridgeProvider);
    _cachedBridge = bridge;
    _eventSub?.cancel();
    _eventSub = bridge.events.listen((event) {
      if (_disposed) return;
      final type = event['type'];
      if (type == 'silenceIntervals') {
        final id = event['analysisId'] as String?;
        if (id != null && id == _activeSilenceAnalysisId) {
          final raw = event['intervals'];
          if (raw is List) {
            for (final item in raw) {
              if (item is List && item.length >= 2) {
                final s = (item[0] as num?)?.toInt() ?? 0;
                final e = (item[1] as num?)?.toInt() ?? 0;
                if (e - s >= 250) {
                  _silenceIntervals.add((s, e));
                }
              }
            }
          }
        }
        return;
      }
      if (state.activeTrack == null || type != 'remoteCommand') return;
      switch (event['command']) {
        case 'play':
          if (!state.isPlaying) unawaited(togglePlayPause());
        case 'pause':
          if (state.isPlaying) unawaited(togglePlayPause());
        case 'togglePlayPause':
          unawaited(togglePlayPause());
        case 'skipForward':
          seekRelative(state.skipForwardSeconds * 1000);
        case 'skipBackward':
          seekRelative(-state.skipBackwardSeconds * 1000);
        case 'seekTo':
          final posMs = (event['positionMs'] as num?)?.toInt() ?? 0;
          seekTo(posMs);
        case 'next':
          unawaited(skipToNext());
        case 'previous':
          unawaited(skipToPrevious());
        case 'stop':
          unawaited(stopAndClear());
      }
    });

    ref.listen<int>(audioStopSignalProvider, (_, _) {
      if (state.activeTrack != null) {
        unawaited(stopAndClear());
      }
    });

    ref.onDispose(() {
      _disposed = true;
      _sleepTimer?.cancel();
      _sleepTimer = null;
      _historyTimer?.cancel();
      _historyTimer = null;
      _cancelSilenceAnalysis();
      _eventSub?.cancel();
      _eventSub = null;
      if (_bgAudioActive) {
        _bgAudioActive = false;
        unawaited(_bridge.stopBackgroundAudio());
      }
      unawaited(_disposeEngine());
    });

    return const AudioPlaybackState();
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

  void _syncNowPlaying() {
    final track = state.activeTrack;
    if (!state.bgAudioActive || track == null) return;
    unawaited(
      _bridge.updateNowPlaying(
        title: track.title,
        isPlaying: state.isPlaying,
        positionMs: state.positionMs,
        durationMs: state.durationMs,
      ),
    );
  }

  void _persistAudioHistory({bool isCompleted = false}) {
    final track = state.activeTrack;
    if (track == null || _disposed) return;
    final incognito = ref.read(extendedMetadataProvider).incognitoMode;
    if (incognito) return;
    final pos = isCompleted
        ? (state.durationMs > 0 ? state.durationMs : state.positionMs)
        : state.positionMs;
    unawaited(
      ref.read(dataStoreProvider).upsertHistory(
            VideoHistoriesCompanion.insert(
              contentUri: track.contentUri,
              title: track.title,
              lastPositionMs: pos < 0 ? 0 : pos,
              durationMs: state.durationMs > 0
                  ? state.durationMs
                  : track.durationMs,
              savedSpeed: Value(state.speed),
              lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
              isCompleted: Value(isCompleted),
            ),
          ).catchError((_) {}),
    );
  }

  void _startHistoryTimer() {
    _historyTimer?.cancel();
    _historyTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_disposed || !state.isPlaying || state.activeTrack == null) return;
      _persistAudioHistory();
    });
  }

  void _startSilenceAnalysisIfNeeded(AudioItem track) {
    _cancelSilenceAnalysis();
    if (!state.skipSilenceEnabled || kIsWeb) return;
    final id = 'audio_sil_${++_playGen}_${DateTime.now().millisecondsSinceEpoch}';
    _activeSilenceAnalysisId = id;
    unawaited(
      _bridge.startSilenceAnalysis(
        analysisId: id,
        uri: track.contentUri,
        startFromMs: state.positionMs,
      ),
    );
  }

  void _cancelSilenceAnalysis() {
    final id = _activeSilenceAnalysisId;
    _activeSilenceAnalysisId = null;
    _silenceIntervals.clear();
    if (id != null && !kIsWeb) {
      unawaited(_bridge.cancelSilenceAnalysis(id));
    }
  }

  void _maybeSkipSilence(int positionMs) {
    if (!state.skipSilenceEnabled || _silenceIntervals.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSilenceJumpAtMs < 150) return;
    for (final (s, e) in _silenceIntervals) {
      if (positionMs >= s && positionMs < e - 80) {
        _lastSilenceJumpAtMs = now;
        seekTo(e);
        return;
      }
    }
  }

  Future<void> playVideoAsAudio(
    VideoItem video, {
    PlayerEngineFactory? engineFactory,
  }) {
    final audio = AudioItem(
      id: video.id,
      contentUri: video.contentUri,
      title: video.title,
      artist: video.folderName,
      album: 'Video Audio',
      durationMs: video.durationMs,
      sizeBytes: video.sizeBytes,
      formatBadge: video.containerBadge,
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
  }) async {
    ref.read(miniPlayerProvider.notifier).close();
    if (engineFactory != null) {
      _lastEngineFactory = engineFactory;
    }

    if (state.activeTrack != null &&
        state.activeTrack!.contentUri != track.contentUri) {
      _persistAudioHistory();
    }

    List<AudioItem> nextQueue;
    int nextIndex;
    if (queue != null) {
      nextQueue = List<AudioItem>.of(queue);
      final found = startIndex ??
          nextQueue.indexWhere((t) => t.contentUri == track.contentUri);
      nextIndex = found >= 0 ? found.clamp(0, nextQueue.length - 1) : 0;
    } else {
      final existingIdx =
          state.queue.indexWhere((t) => t.contentUri == track.contentUri);
      if (existingIdx >= 0) {
        nextQueue = state.queue;
        nextIndex = existingIdx;
      } else {
        nextQueue = [track];
        nextIndex = 0;
      }
    }

    if (state.activeTrack?.contentUri == track.contentUri && _engine != null) {
      state = state.copyWith(queue: nextQueue, currentIndex: nextIndex);
      await togglePlayPause();
      return;
    }

    final gen = ++_playGen;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _cancelSilenceAnalysis();
    await _disposeEngine();
    if (_disposed || gen != _playGen) return;

    state = state.copyWith(
      activeTrack: track,
      positionMs: 0,
      durationMs: track.durationMs,
      isPlaying: false,
      isCompleted: false,
      queue: nextQueue,
      currentIndex: nextIndex,
    );
    _syncNowPlaying();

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
      } else {
        _persistAudioHistory();
      }
      _syncNowPlaying();
    });
    _posSub = engine.positionStream.listen((pos) {
      if (_disposed || gen != _playGen) return;
      final ms = pos.inMilliseconds;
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
      state = state.copyWith(positionMs: ms);
      _maybeSkipSilence(ms);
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
        speed: state.speed,
      );
      if (_disposed || gen != _playGen) {
        await _cancelAndDisposeIfCurrent(engine);
        return;
      }
      // Smart Resume from OHDataStore
      final hist = await ref.read(dataStoreProvider).getHistory(track.contentUri);
      if (!_disposed && gen == _playGen && hist != null && !hist.isCompleted) {
        final dur = state.durationMs > 0 ? state.durationMs : track.durationMs;
        if (hist.lastPositionMs > 5000 &&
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
        _startSilenceAnalysisIfNeeded(track);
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
    _persistAudioHistory(isCompleted: true);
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
  }

  // --- Queue & Playback Modes (8.3) ---

  void playNext(AudioItem track) {
    final q = List<AudioItem>.of(state.queue);
    if (q.isEmpty || state.currentIndex < 0) {
      state = state.copyWith(queue: [track], currentIndex: 0);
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
  }

  void addToQueue(AudioItem track) {
    final q = List<AudioItem>.of(state.queue);
    if (q.any((t) => t.contentUri == track.contentUri)) return;
    q.add(track);
    final nextIndex = state.currentIndex < 0 ? 0 : state.currentIndex;
    state = state.copyWith(queue: q, currentIndex: nextIndex);
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;
    final q = List<AudioItem>.of(state.queue)..removeAt(index);
    final oldCur = state.currentIndex;
    if (q.isEmpty) {
      state = state.copyWith(queue: const [], currentIndex: -1);
      if (index == oldCur && state.activeTrack != null) {
        unawaited(stopAndClear());
      }
      return;
    }
    var cur = oldCur;
    if (index < oldCur) {
      cur--;
      state = state.copyWith(queue: q, currentIndex: cur);
    } else if (index == oldCur) {
      cur = oldCur.clamp(0, q.length - 1);
      state = state.copyWith(queue: q, currentIndex: cur);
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
      state = state.copyWith(queue: q, currentIndex: cur);
    }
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
    state = state.copyWith(queue: q, currentIndex: cur);
  }

  void clearUpcomingQueue() {
    if (state.currentIndex < 0 || state.currentIndex >= state.queue.length) {
      state = state.copyWith(queue: const [], currentIndex: -1);
      return;
    }
    final active = state.queue[state.currentIndex];
    state = state.copyWith(queue: [active], currentIndex: 0);
  }

  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      AudioRepeatMode.off => AudioRepeatMode.all,
      AudioRepeatMode.all => AudioRepeatMode.one,
      AudioRepeatMode.one => AudioRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
  }

  void toggleShuffle() {
    state = state.copyWith(shuffleEnabled: !state.shuffleEnabled);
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
    );
  }

  Future<void> skipToNext({PlayerEngineFactory? engineFactory}) async {
    final q = state.queue;
    if (q.isEmpty) return;
    int target;
    if (state.shuffleEnabled && q.length > 1) {
      target = (state.currentIndex + 1 + (DateTime.now().microsecond % (q.length - 1))) % q.length;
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

  // --- Podcast Controls (8.4) ---

  void setSleepTimer(AudioSleepTimerMode mode) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (mode == AudioSleepTimerMode.off) {
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
      );
      return;
    }
    if (mode == AudioSleepTimerMode.endOfTrack) {
      state = state.copyWith(
        sleepTimerMode: AudioSleepTimerMode.endOfTrack,
        sleepRemainingSec: 0,
      );
      return;
    }
    final seconds = mode.durationSeconds;
    state = state.copyWith(
      sleepTimerMode: mode,
      sleepRemainingSec: seconds,
    );
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      final next = state.sleepRemainingSec - 1;
      if (next <= 0) {
        _sleepTimer?.cancel();
        _sleepTimer = null;
        state = state.copyWith(
          sleepTimerMode: AudioSleepTimerMode.off,
          sleepRemainingSec: 0,
        );
        if (state.isPlaying) {
          unawaited(_engine?.pause());
          _persistAudioHistory();
        }
      } else {
        state = state.copyWith(sleepRemainingSec: next);
      }
    });
  }

  void toggleSkipSilence() {
    final next = !state.skipSilenceEnabled;
    state = state.copyWith(skipSilenceEnabled: next);
    final track = state.activeTrack;
    if (next && track != null) {
      _startSilenceAnalysisIfNeeded(track);
    } else {
      _cancelSilenceAnalysis();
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
        await playTrack(
          track,
          engineFactory: _lastEngineFactory,
          queue: state.queue.isNotEmpty ? state.queue : [track],
          startIndex: state.currentIndex >= 0 ? state.currentIndex : 0,
        );
        return;
      }
      if (state.isPlaying) {
        state = state.copyWith(isPlaying: false);
        _persistAudioHistory();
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
        _pendingSeekUntil = DateTime.now().add(const Duration(milliseconds: 450));
        state = state.copyWith(positionMs: 0, isCompleted: false);
        await engine.seek(Duration.zero);
      }
      state = state.copyWith(isPlaying: true, isCompleted: false);
      _syncNowPlaying();
      await engine.play();
    } finally {
      _isTogglingPlayPause = false;
    }
  }

  void cycleSpeed() {
    final s = state.speed;
    final next = s < 1.2 ? 1.25 : (s < 1.4 ? 1.5 : (s < 1.9 ? 2.0 : 1.0));
    state = state.copyWith(speed: next);
    unawaited(_engine?.setRate(next).catchError((_) {}));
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
    final effectiveDur = state.durationMs > 0
        ? state.durationMs
        : (state.activeTrack?.durationMs ?? 0);
    final maxMs = effectiveDur > 0 ? effectiveDur : (1 << 31);
    final target = positionMs.clamp(0, maxMs);
    _pendingSeekTargetMs = target;
    _pendingSeekUntil = DateTime.now().add(const Duration(milliseconds: 450));
    state = state.copyWith(positionMs: target, isCompleted: false);
    unawaited(_engine?.seek(Duration(milliseconds: target)).catchError((_) {}));
    _syncNowPlaying();
  }

  Future<void> onAppPaused() async {
    final track = state.activeTrack;
    if (_disposed || track == null || !state.isPlaying || state.bgAudioActive) {
      return;
    }
    _persistAudioHistory();
    if (_disposed ||
        state.activeTrack == null ||
        !state.isPlaying ||
        state.bgAudioActive) {
      return;
    }
    _bgAudioActive = true;
    state = state.copyWith(bgAudioActive: true);
    unawaited(
      _bridge.startBackgroundAudio(
        title: state.activeTrack!.title,
        isPlaying: true,
        positionMs: state.positionMs,
        durationMs: state.durationMs,
        moveToBack: false,
      ),
    );
  }

  Future<void> onAppResumed() async {
    if (_disposed || !state.bgAudioActive) return;
    _bgAudioActive = false;
    state = state.copyWith(bgAudioActive: false);
    unawaited(_bridge.stopBackgroundAudio());
  }

  Future<void> stopAndClear() async {
    _playGen++;
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    _persistAudioHistory();
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _historyTimer?.cancel();
    _historyTimer = null;
    _cancelSilenceAnalysis();
    await _disposeEngine();
    final wasBg = _bgAudioActive || (!_disposed && ref.mounted && state.bgAudioActive);
    _bgAudioActive = false;
    if (!_disposed && ref.mounted) {
      state = state.copyWith(
        clearActiveTrack: true,
        isPlaying: false,
        isCompleted: false,
        bgAudioActive: false,
        positionMs: 0,
        sleepTimerMode: AudioSleepTimerMode.off,
        sleepRemainingSec: 0,
      );
    }
    if (wasBg) {
      unawaited(_bridge.stopBackgroundAudio());
    }
  }

  Future<void> _disposeEngine() async {
    _pendingSeekTargetMs = null;
    _pendingSeekUntil = null;
    final old = _engine;
    _engine = null;
    if (old != null) {
      unawaited(old.dispose().catchError((_) {}));
    }
    await _playingSub?.cancel();
    await _posSub?.cancel();
    await _durSub?.cancel();
    await _completedSub?.cancel();
    _playingSub = null;
    _posSub = null;
    _durSub = null;
    _completedSub = null;
  }
}

final audioPlaybackProvider =
    NotifierProvider<AudioPlaybackNotifier, AudioPlaybackState>(
  AudioPlaybackNotifier.new,
);
