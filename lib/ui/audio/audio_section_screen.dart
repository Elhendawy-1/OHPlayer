import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../../player/engine/player_engine_adapter.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';

class AudioStopSignalNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final audioStopSignalProvider =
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
  int _playGen = 0;
  bool _disposed = false;
  bool _bgAudioActive = false;

  OHPlatformBridge get _bridge => ref.read(platformBridgeProvider);

  @override
  AudioPlaybackState build() {
    _disposed = false;
    _eventSub?.cancel();
    _eventSub = ref.watch(platformBridgeProvider).events.listen((event) {
      if (_disposed || state.activeTrack == null) return;
      if (event['type'] != 'remoteCommand') return;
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

  Future<void> playTrack(
    AudioItem track, {
    PlayerEngineFactory? engineFactory,
  }) async {
    ref.read(miniPlayerProvider.notifier).close();

    if (state.activeTrack?.contentUri == track.contentUri && _engine != null) {
      await togglePlayPause();
      return;
    }

    final gen = ++_playGen;
    await _disposeEngine();
    if (_disposed || gen != _playGen) return;

    state = state.copyWith(
      activeTrack: track,
      positionMs: 0,
      durationMs: track.durationMs,
      isPlaying: false,
      isCompleted: false,
    );
    _syncNowPlaying();

    final engine = engineFactory != null
        ? engineFactory(DecoderMode.autoHwPlus)
        : (kIsWeb
            ? QaPreviewPlayerEngineAdapter(
                initialDuration: Duration(
                  milliseconds:
                      track.durationMs > 0 ? track.durationMs : 185000,
                ),
              )
            : MpvPlayerEngineAdapter(initialDecoder: DecoderMode.autoHwPlus));

    _engine = engine;
    _playingSub = engine.playingStream.listen((p) {
      if (_disposed || gen != _playGen) return;
      state = state.copyWith(isPlaying: p);
      _syncNowPlaying();
    });
    _posSub = engine.positionStream.listen((pos) {
      if (_disposed || gen != _playGen) return;
      state = state.copyWith(positionMs: pos.inMilliseconds);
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
      state = state.copyWith(isPlaying: false, isCompleted: true);
      _syncNowPlaying();
    });

    try {
      await engine.open(
        track.contentUri,
        decoderMode: DecoderMode.autoHwPlus,
        speed: state.speed,
      );
      if (_disposed || gen != _playGen) {
        unawaited(engine.dispose().catchError((_) {}));
        return;
      }
    } catch (_) {
      if (_disposed || gen != _playGen) {
        unawaited(engine.dispose().catchError((_) {}));
        return;
      }
      state = state.copyWith(isPlaying: false);
    }
  }

  Future<void> togglePlayPause() async {
    final engine = _engine;
    if (engine == null || state.activeTrack == null) return;
    if (state.isPlaying) {
      await engine.pause();
      return;
    }
    ref.read(miniPlayerProvider.notifier).close();
    final atEof = state.isCompleted ||
        (state.durationMs > 0 && state.positionMs >= state.durationMs - 300);
    if (atEof) {
      state = state.copyWith(positionMs: 0, isCompleted: false);
      await engine.seek(Duration.zero);
    }
    await engine.play();
    _syncNowPlaying();
  }

  void cycleSpeed() {
    final s = state.speed;
    final next = s < 1.2 ? 1.25 : (s < 1.4 ? 1.5 : (s < 1.9 ? 2.0 : 1.0));
    state = state.copyWith(speed: next);
    _engine?.setRate(next);
  }

  void seekRelative(int deltaMs) {
    final maxMs = state.durationMs > 0 ? state.durationMs : (1 << 31);
    final target = (state.positionMs + deltaMs).clamp(0, maxMs);
    seekTo(target);
  }

  void seekTo(int positionMs) {
    final maxMs = state.durationMs > 0 ? state.durationMs : (1 << 31);
    final target = positionMs.clamp(0, maxMs);
    state = state.copyWith(positionMs: target, isCompleted: false);
    _engine?.seek(Duration(milliseconds: target));
    _syncNowPlaying();
  }

  Future<void> onAppPaused() async {
    final track = state.activeTrack;
    if (_disposed || track == null || !state.isPlaying || state.bgAudioActive) {
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final status = await Permission.notification.status;
        if (!status.isGranted) {
          await Permission.notification.request();
        }
      } catch (_) {}
    }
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
    await _disposeEngine();
    final wasBg = _bgAudioActive || state.bgAudioActive;
    _bgAudioActive = false;
    if (!_disposed) {
      state = state.copyWith(
        clearActiveTrack: true,
        isPlaying: false,
        isCompleted: false,
        bgAudioActive: false,
        positionMs: 0,
      );
    }
    if (wasBg) {
      unawaited(_bridge.stopBackgroundAudio());
    }
  }

  Future<void> _disposeEngine() async {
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

class AudioSectionScreen extends ConsumerStatefulWidget {
  const AudioSectionScreen({
    super.key,
    required this.skipBackwardSeconds,
    required this.skipForwardSeconds,
    this.engineFactory,
  });

  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final PlayerEngineFactory? engineFactory;

  @override
  ConsumerState<AudioSectionScreen> createState() => _AudioSectionScreenState();
}

class _AudioSectionScreenState extends ConsumerState<AudioSectionScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _hasPermission = false;
  bool _isLoading = true;
  List<AudioItem> _tracks = const [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
            widget.skipBackwardSeconds,
            widget.skipForwardSeconds,
          );
    });
    _checkAndLoad();
  }

  @override
  void didUpdateWidget(covariant AudioSectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.skipBackwardSeconds != widget.skipBackwardSeconds ||
        oldWidget.skipForwardSeconds != widget.skipForwardSeconds) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
              widget.skipBackwardSeconds,
              widget.skipForwardSeconds,
            );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppPaused());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppResumed());
    }
  }

  Future<void> _checkAndLoad() async {
    final service = ref.read(mediaSourceServiceProvider);
    final granted = await service.hasAudioAccess();
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _hasPermission = false;
        _isLoading = false;
      });
      return;
    }
    final list = await service.scanLocalAudio();
    if (!mounted) return;
    setState(() {
      _hasPermission = true;
      _tracks = list;
      _isLoading = false;
    });
  }

  Future<void> _requestPermission() async {
    final service = ref.read(mediaSourceServiceProvider);
    final granted = await service.requestAudioAccess();
    if (!mounted) return;
    if (granted) {
      final list = await service.scanLocalAudio();
      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _tracks = list;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);
    final activeTrack = audioState.activeTrack;
    final isPlaying = audioState.isPlaying;
    final positionMs = audioState.positionMs;
    final durationMs = audioState.durationMs;
    final speed = audioState.speed;

    final filtered = _query.trim().isEmpty
        ? _tracks
        : _tracks.where((t) {
            final q = _query.toLowerCase();
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q);
          }).toList();

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioSectionTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.iOS)
                        IconButton(
                          tooltip: l10n.iosImportFiles,
                          onPressed: () async {
                            final count = await ref
                                .read(mediaSourceServiceProvider)
                                .importFilesToIosDocuments();
                            if (count > 0 && mounted) {
                              await _checkAndLoad();
                            }
                          },
                          icon: Icon(
                            Icons.upload_file_rounded,
                            color: accent,
                          ),
                        ),
                      IconButton(
                        onPressed: _checkAndLoad,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: OHPalette.textSecondary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Text(
                          Formatters.ltrIsolate('${filtered.length}'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (_isLoading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (!_hasPermission)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.headphones_rounded,
                            color: accent,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.audioPermissionTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.audioPermissionSubtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: OHPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _requestPermission,
                            child: Text(
                              l10n.permissionGrantBtn,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(color: OHPalette.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.audioSearchHint,
                        hintStyle: const TextStyle(color: OHPalette.textMuted),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: OHPalette.textSecondary,
                        ),
                        filled: true,
                        fillColor: OHPalette.surfaceCard,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: OHPalette.borderHairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: OHPalette.borderHairline),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.music_note_rounded,
                                    color: OHPalette.textMuted,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    (!kIsWeb &&
                                            defaultTargetPlatform ==
                                                TargetPlatform.iOS)
                                        ? l10n.iosAudioEmptyHint
                                        : l10n.audioEmpty,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: OHPalette.textSecondary,
                                    ),
                                  ),
                                  if (!kIsWeb &&
                                      defaultTargetPlatform ==
                                          TargetPlatform.iOS) ...[
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: OHPalette.pureWhite,
                                        foregroundColor: Colors.black,
                                      ),
                                      onPressed: () async {
                                        final count = await ref
                                            .read(mediaSourceServiceProvider)
                                            .importFilesToIosDocuments();
                                        if (count > 0 && mounted) {
                                          await _checkAndLoad();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.upload_file_rounded,
                                        size: 18,
                                      ),
                                      label: Text(l10n.iosImportFiles),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: accent,
                            backgroundColor: OHPalette.surfaceCard,
                            onRefresh: _checkAndLoad,
                            child: ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              0,
                              20,
                              activeTrack != null ? 190 : 104,
                            ),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final track = filtered[idx];
                              final isCurrent =
                                  activeTrack?.contentUri == track.contentUri;
                              return Material(
                                color: isCurrent
                                    ? accent.withValues(alpha: 0.14)
                                    : OHPalette.surfaceCard,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: isCurrent
                                        ? accent.withValues(alpha: 0.65)
                                        : OHPalette.borderHairline,
                                  ),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => audioNotifier.playTrack(
                                    track,
                                    engineFactory: widget.engineFactory,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: isCurrent
                                                ? accent
                                                : OHPalette.surfaceElevated,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            isCurrent && isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.music_note_rounded,
                                            color: isCurrent
                                                ? Colors.black
                                                : accent,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                track.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: isCurrent
                                                      ? accent
                                                      : OHPalette.textPrimary,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${track.artist == 'Unknown Artist' ? l10n.unknownArtistLabel : track.artist} · ${Formatters.ltrIsolate(track.formatBadge)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs))}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color:
                                                      OHPalette.textSecondary,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          ),
                  ),
                ],
              ],
            ),

            // Floating Mini Audio Player
            if (activeTrack != null)
              Positioned(
                left: 20,
                right: 20,
                bottom: 84,
                child: SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    decoration: BoxDecoration(
                      color: OHPalette.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    activeTrack.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    Formatters.ltrIsolate(
                                      '${Formatters.formatDurationMs(positionMs)} / ${Formatters.formatDurationMs(durationMs)}',
                                    ),
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: audioNotifier.cycleSpeed,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: speed > 1.01
                                      ? accent.withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                child: Text(
                                  Formatters.ltrIsolate(
                                    speed % 1 == 0
                                        ? '${speed.toInt()}.0x'
                                        : '${speed}x',
                                  ),
                                  style: TextStyle(
                                    color: speed > 1.01 ? accent : Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () => audioNotifier.seekRelative(
                                      -widget.skipBackwardSeconds * 1000,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate(
                                          '-${widget.skipBackwardSeconds}s',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: audioNotifier.togglePlayPause,
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: accent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => audioNotifier.seekRelative(
                                      widget.skipForwardSeconds * 1000,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate(
                                          '+${widget.skipForwardSeconds}s',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: audioNotifier.stopAndClear,
                              icon: const Icon(
                                Icons.close_rounded,
                                color: OHPalette.textSecondary,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        if (durationMs > 0)
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                thumbColor: Colors.white,
                                activeTrackColor: accent,
                                inactiveTrackColor:
                                    Colors.white.withValues(alpha: 0.24),
                                trackHeight: 2.5,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 10,
                                ),
                              ),
                              child: Slider(
                                value:
                                    (positionMs / durationMs).clamp(0.0, 1.0),
                                onChanged: (frac) {
                                  final target = (frac * durationMs).round();
                                  audioNotifier.seekTo(target);
                                },
                              ),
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
    );
  }
}
