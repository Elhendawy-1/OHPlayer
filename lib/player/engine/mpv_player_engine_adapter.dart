import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/config/app_config.dart';
import '../../core/security/media_uri_guard.dart';
import '../subtitle/arabic_subtitle_normalizer.dart';
import '../tracks/track_label_formatter.dart';
import 'player_engine_adapter.dart';

/// Real cross-platform libmpv + FFmpeg engine (Android MediaCodec / iOS VideoToolbox).
class MpvPlayerEngineAdapter implements PlayerEngineAdapter {
  MpvPlayerEngineAdapter({
    DecoderMode initialDecoder = DecoderMode.autoHwPlus,
    bool useMediaCodecEmbed = false,
    bool audioOnly = false,
    this.lowRamDevice = false,
    this.stallTimeout = const Duration(seconds: 12),
  })  : _useMediaCodecEmbed = useMediaCodecEmbed,
        _audioOnly = audioOnly,
        _player = Player(),
        _videoSizeCtrl =
            StreamController<({int width, int height})>.broadcast(),
        _audioTracksCtrl =
            StreamController<List<MediaTrackOption>>.broadcast(),
        _subTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast(),
        _embeddedSubCtrl = StreamController<String?>.broadcast(),
        _errorCtrl = StreamController<String>.broadcast() {
    if (!_audioOnly) {
      _controller = VideoController(
        _player,
        configuration: useMediaCodecEmbed
            ? const VideoControllerConfiguration(
                vo: 'mediacodec_embed',
                hwdec: 'mediacodec',
                enableHardwareAcceleration: true,
              )
            : VideoControllerConfiguration(
                enableHardwareAcceleration:
                    initialDecoder != DecoderMode.software,
                hwdec: initialDecoder.explicitMpvHwdec,
              ),
      );
    }
    _widthSub = _player.stream.width.listen((w) {
      if (_disposed) return;
      if (w != null && w > 0) {
        _lastWidth = w;
        if (_lastHeight > 0) {
          _videoSizeCtrl.add((width: _lastWidth, height: _lastHeight));
        }
      }
    });
    _heightSub = _player.stream.height.listen((h) {
      if (_disposed) return;
      if (h != null && h > 0) {
        _lastHeight = h;
        if (_lastWidth > 0) {
          _videoSizeCtrl.add((width: _lastWidth, height: _lastHeight));
        }
      }
    });
    _tracksSub = _player.stream.tracks.listen((tracks) {
      if (_disposed) return;
      _latestTracks = tracks;
      _emitTracks();
      if (_activeAudioId == null || _activeAudioId == 'auto') {
        unawaited(() async {
          final aid = await getMpvProperty('aid');
          final sid = await getMpvProperty('sid');
          if (_disposed) return;
          var changed = false;
          if (aid != null &&
              aid.trim().isNotEmpty &&
              aid.trim() != _activeAudioId) {
            _activeAudioId = aid.trim();
            changed = true;
          }
          if (sid != null &&
              sid.trim().isNotEmpty &&
              sid.trim() != _activeSubtitleId) {
            _activeSubtitleId = sid.trim();
            changed = true;
          }
          if (changed) _emitTracks();
        }());
      }
    });
    _trackSub = _player.stream.track.listen((track) {
      if (_disposed) return;
      _selectedTrack = track;
      _emitTracks();
    });
    _subtitleSub = _player.stream.subtitle.listen((lines) {
      if (_disposed) return;
      final cleaned = lines
          .expand((l) => l.split('\n'))
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .map(ArabicSubtitleNormalizer.fixRtlLine)
          .join('\n');
      _embeddedSubCtrl.add(cleaned.isEmpty ? null : cleaned);
    });
    _errorSub = _player.stream.error.listen((err) {
      if (_disposed || err.trim().isEmpty) return;
      _errorCtrl.add(err);
    });
    _bufferingWatchSub = _player.stream.buffering.listen((buffering) {
      if (_disposed) return;
      _isBuffering = buffering;
      _syncStallWatchdog();
    });
    _playingWatchSub = _player.stream.playing.listen((playing) {
      if (_disposed) return;
      _isPlaying = playing;
      _syncStallWatchdog();
    });
    _positionWatchSub = _player.stream.position.listen((pos) {
      if (_disposed) return;
      if (pos != _lastObservedPosition) {
        _lastObservedPosition = pos;
        _stallWatchdog?.cancel();
        _stallWatchdog = null;
      }
    });
  }

  final bool _useMediaCodecEmbed;
  final bool _audioOnly;
  final bool lowRamDevice;
  final Duration stallTimeout;
  final Player _player;
  VideoController? _controller;
  final StreamController<({int width, int height})> _videoSizeCtrl;
  final StreamController<List<MediaTrackOption>> _audioTracksCtrl;
  final StreamController<List<MediaTrackOption>> _subTracksCtrl;
  final StreamController<String?> _embeddedSubCtrl;
  final StreamController<String> _errorCtrl;

  StreamSubscription<int?>? _widthSub;
  StreamSubscription<int?>? _heightSub;
  StreamSubscription<Tracks>? _tracksSub;
  StreamSubscription<Track>? _trackSub;
  StreamSubscription<List<String>>? _subtitleSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<bool>? _bufferingWatchSub;
  StreamSubscription<bool>? _playingWatchSub;
  StreamSubscription<Duration>? _positionWatchSub;

  Timer? _stallWatchdog;
  bool _isBuffering = false;
  bool _isPlaying = false;
  bool _currentUriIsExternal = false;
  Duration _lastObservedPosition = Duration.zero;

  static bool isRemovableOrSafUri(String uri) {
    final lower = uri.trim().toLowerCase();
    if (lower.startsWith('content://com.android.externalstorage.documents')) {
      return true;
    }
    if (lower.startsWith('content://com.android.mtp.documents')) {
      return true;
    }
    if (RegExp(r'^(file://)?/storage/[0-9a-f]{4}-[0-9a-f]{4}(/|$)')
        .hasMatch(lower)) {
      return true;
    }
    return false;
  }

  /// Computes adaptive libmpv streaming cache properties so USB/SD/SAF streams
  /// seek smoothly without loading whole files into RAM.
  static Map<String, String> computeStreamingCacheProperties({
    required String uri,
    required bool audioOnly,
    bool lowRamDevice = false,
  }) {
    final isExternal = isRemovableOrSafUri(uri);
    if (audioOnly) {
      return {
        'cache': 'yes',
        'cache-secs': isExternal ? '20' : '12',
        'demuxer-readahead-secs': isExternal ? '15' : '8',
        'demuxer-max-bytes': lowRamDevice ? '8MiB' : '16MiB',
        'demuxer-max-back-bytes': lowRamDevice ? '4MiB' : '8MiB',
      };
    }
    if (lowRamDevice) {
      return {
        'cache': 'yes',
        'cache-secs': isExternal ? '12' : '8',
        'demuxer-readahead-secs': isExternal ? '10' : '6',
        'demuxer-max-bytes': isExternal ? '32MiB' : '24MiB',
        'demuxer-max-back-bytes': '12MiB',
      };
    }
    return {
      'cache': 'yes',
      'cache-secs': isExternal ? '20' : '12',
      'demuxer-readahead-secs': isExternal ? '16' : '10',
      'demuxer-max-bytes': isExternal ? '64MiB' : '48MiB',
      'demuxer-max-back-bytes': isExternal ? '24MiB' : '16MiB',
    };
  }

  void _syncStallWatchdog() {
    if (_disposed || !_currentUriIsExternal || !_isBuffering || !_isPlaying) {
      _stallWatchdog?.cancel();
      _stallWatchdog = null;
      return;
    }
    if (_stallWatchdog != null) return;
    _stallWatchdog = Timer(stallTimeout, () {
      _stallWatchdog = null;
      if (_disposed || !_isBuffering || !_isPlaying || !_currentUriIsExternal) {
        return;
      }
      _errorCtrl.add('storage_disconnected: External storage read stalled');
    });
  }

  Tracks _latestTracks = const Tracks();
  Track _selectedTrack = const Track();
  String? _activeAudioId;
  String? _activeSubtitleId;
  bool _observedTracksProps = false;
  int _lastWidth = 0;
  int _lastHeight = 0;
  bool _disposed = false;

  static bool _hasControlChars(String raw) {
    for (var i = 0; i < raw.length; i++) {
      final code = raw.codeUnitAt(i);
      if (code == 0x00 || code == 0x0A || code == 0x0D) return true;
    }
    return false;
  }

  void _emitTracks() {
    if (_disposed) return;
    final realAudioTracks = _latestTracks.audio
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    String? effectiveAudioId;
    if (_activeAudioId != null && _activeAudioId != 'auto') {
      effectiveAudioId = _activeAudioId;
    } else if (_selectedTrack.audio.id != 'auto') {
      effectiveAudioId = _selectedTrack.audio.id;
    } else if (realAudioTracks.isNotEmpty) {
      effectiveAudioId = realAudioTracks
          .firstWhere(
            (t) => t.isDefault == true,
            orElse: () => realAudioTracks.first,
          )
          .id;
    }

    final effectiveSubId =
        (_activeSubtitleId != null && _activeSubtitleId != 'auto')
            ? _activeSubtitleId
            : _selectedTrack.subtitle.id;

    var audioIdx = 1;
    final audioList = <MediaTrackOption>[];
    for (final t in realAudioTracks) {
      audioList.add(
        MediaTrackOption(
          id: t.id,
          label: TrackLabelFormatter.formatAudioTrackLabel(
            label: t.title,
            language: t.language,
            codec: t.codec,
            channelCount: t.channelscount ?? t.audiochannels,
            fallbackIndex: audioIdx++,
          ),
          language: t.language,
          isSelected: t.id == effectiveAudioId,
        ),
      );
    }
    _audioTracksCtrl.add(audioList);

    var subIdx = 1;
    final subList = <MediaTrackOption>[];
    for (final t in _latestTracks.subtitle) {
      if (t.id == 'auto' || t.id == 'no') continue;
      subList.add(
        MediaTrackOption(
          id: t.id,
          label: TrackLabelFormatter.formatSubtitleTrackLabel(
            label: t.title,
            language: t.language,
            codec: t.codec,
            fallbackIndex: subIdx++,
          ),
          language: t.language,
          isSelected: t.id == effectiveSubId,
        ),
      );
    }
    _subTracksCtrl.add(subList);
  }

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<bool> get bufferingStream => _player.stream.buffering;

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  @override
  Stream<({int width, int height})> get videoSizeStream =>
      _videoSizeCtrl.stream;

  @override
  Stream<bool> get completedStream => _player.stream.completed;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<List<MediaTrackOption>> get audioTracksStream =>
      _audioTracksCtrl.stream;

  @override
  Stream<List<MediaTrackOption>> get subtitleTracksStream =>
      _subTracksCtrl.stream;

  @override
  Stream<String?> get embeddedSubtitleStream => _embeddedSubCtrl.stream;

  @override
  VideoController? get videoController => _controller;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
  }) async {
    if (_disposed) return;
    if (!MediaUriGuard.isPlayableLocalUri(uri)) {
      throw ArgumentError('Blocked unsupported or non-local media URI.');
    }
    if (!kIsWeb && !_audioOnly && _controller != null) {
      try {
        await _controller!.platform.future.timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    if (_disposed) return;
    if (_audioOnly) {
      await setMpvProperty('vid', 'no');
    } else {
      final explicitHwdec = decoderMode.explicitMpvHwdec;
      if (!_useMediaCodecEmbed && explicitHwdec != null) {
        await setMpvProperty('hwdec', explicitHwdec);
      }
      await setMpvProperty('hwdec-codecs', 'all');
      await setMpvProperty('framedrop', 'vo');
      await setMpvProperty('video-sync', 'audio');
      // Shorten the queue of old-rate audio on local Android videos. Leave
      // more headroom on low-memory phones and preserve audio-only defaults.
      if (defaultTargetPlatform == TargetPlatform.android) {
        await setMpvProperty('audio-buffer', lowRamDevice ? '0.15' : '0.08');
      }
    }
    _currentUriIsExternal = isRemovableOrSafUri(uri);
    _stallWatchdog?.cancel();
    _stallWatchdog = null;
    await setMpvProperty('volume-max', '200');
    await setMpvProperty('keep-open', 'yes');
    await setMpvProperty('sub-auto', 'no');
    await setMpvProperty('hr-seek', 'yes');
    await setMpvProperty('hr-seek-framedrop', 'yes');
    await setMpvProperty('audio-pitch-correction', 'yes');
    final cacheProps = computeStreamingCacheProperties(
      uri: uri,
      audioOnly: _audioOnly,
      lowRamDevice: lowRamDevice,
    );
    for (final entry in cacheProps.entries) {
      await setMpvProperty(entry.key, entry.value);
    }
    if (!_observedTracksProps && !kIsWeb && !_disposed) {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        try {
          await (platform as dynamic).observeProperty(
            'aid',
            (String val) async {
              if (_disposed) return;
              final trimmed = val.trim();
              if (trimmed.isNotEmpty && trimmed != _activeAudioId) {
                _activeAudioId = trimmed;
                _emitTracks();
              }
            },
          );
          if (_disposed) {
            await (platform as dynamic).unobserveProperty('aid');
            return;
          }
          await (platform as dynamic).observeProperty(
            'sid',
            (String val) async {
              if (_disposed) return;
              final trimmed = val.trim();
              if (trimmed.isNotEmpty && trimmed != _activeSubtitleId) {
                _activeSubtitleId = trimmed;
                _emitTracks();
              }
            },
          );
          if (_disposed) {
            await (platform as dynamic).unobserveProperty('aid');
            await (platform as dynamic).unobserveProperty('sid');
            return;
          }
          _observedTracksProps = true;
        } catch (_) {}
      }
    }
    if (_disposed) return;
    await _player.open(Media(uri, start: startPosition), play: true);
    if (_disposed) return;
    if ((speed - 1.0).abs() > 0.01) {
      await _player.setRate(speed.clamp(0.25, 4.0));
    }
  }

  @override
  Future<void> play() async {
    if (_disposed) return;
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    await _player.seek(position);
  }

  @override
  Future<void> setRate(double speed) async {
    if (_disposed) return;
    await _player.setRate(speed.clamp(0.25, 4.0));
  }

  @override
  Future<void> setVolume(double volumePercent) async {
    if (_disposed) return;
    await _player.setVolume(volumePercent.clamp(0.0, 200.0));
  }

  @override
  Future<void> selectAudioTrack(String trackId) async {
    if (_disposed) return;
    _activeAudioId = trackId;
    _emitTracks();
    for (final t in _latestTracks.audio) {
      if (t.id == trackId) {
        await _player.setAudioTrack(t);
        return;
      }
    }
  }

  @override
  Future<void> selectSubtitleTrack(String? trackId) async {
    if (_disposed) return;
    _activeSubtitleId = trackId ?? 'no';
    _emitTracks();
    if (trackId == null) {
      await _player.setSubtitleTrack(SubtitleTrack.no());
      return;
    }
    for (final t in _latestTracks.subtitle) {
      if (t.id == trackId) {
        await _player.setSubtitleTrack(t);
        return;
      }
    }
  }

  @override
  Future<Uint8List?> captureScreenshot() async {
    if (_disposed || kIsWeb) return null;
    try {
      return await _player.screenshot(
        format: 'image/png',
        includeLibassSubtitles: false,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setMpvProperty(String key, String value) async {
    if (_disposed || kIsWeb) return;
    if (key.isEmpty || _hasControlChars(key) || _hasControlChars(value)) return;
    final platform = _player.platform;
    if (platform is NativePlayer) {
      try {
        await (platform as dynamic).setProperty(key, value);
      } catch (_) {}
    }
  }

  @override
  Future<String?> getMpvProperty(String key) async {
    if (_disposed || kIsWeb) return null;
    if (key.isEmpty || _hasControlChars(key)) return null;
    final platform = _player.platform;
    if (platform is NativePlayer) {
      try {
        final val = await (platform as dynamic).getProperty(key) as String?;
        return (val == null || val.trim().isEmpty) ? null : val;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (_observedTracksProps && !kIsWeb) {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        try {
          await (platform as dynamic).unobserveProperty('aid');
          await (platform as dynamic).unobserveProperty('sid');
        } catch (_) {}
      }
      _observedTracksProps = false;
    }
    _stallWatchdog?.cancel();
    _stallWatchdog = null;
    await _widthSub?.cancel();
    await _heightSub?.cancel();
    await _tracksSub?.cancel();
    await _trackSub?.cancel();
    await _subtitleSub?.cancel();
    await _errorSub?.cancel();
    await _bufferingWatchSub?.cancel();
    await _playingWatchSub?.cancel();
    await _positionWatchSub?.cancel();
    await _videoSizeCtrl.close();
    await _audioTracksCtrl.close();
    await _subTracksCtrl.close();
    await _embeddedSubCtrl.close();
    await _errorCtrl.close();
    await _player.dispose();
  }
}
