import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/config/app_config.dart';
import '../subtitle/arabic_subtitle_normalizer.dart';
import '../tracks/track_label_formatter.dart';

abstract class PlayerEngineAdapter {
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<({int width, int height})> get videoSizeStream;
  Stream<bool> get completedStream;
  Stream<String> get errorStream;
  Stream<List<MediaTrackOption>> get audioTracksStream;
  Stream<List<MediaTrackOption>> get subtitleTracksStream;
  Stream<String?> get embeddedSubtitleStream;

  VideoController? get videoController;

  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
  });

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setRate(double speed);
  Future<void> setVolume(double volumePercent);
  Future<void> selectAudioTrack(String trackId);
  Future<void> selectSubtitleTrack(String? trackId);
  Future<Uint8List?> captureScreenshot();
  Future<void> setMpvProperty(String key, String value);
  Future<String?> getMpvProperty(String key);
  Future<void> dispose();
}

/// Real cross-platform libmpv + FFmpeg engine (Android MediaCodec / iOS VideoToolbox).
class MpvPlayerEngineAdapter implements PlayerEngineAdapter {
  MpvPlayerEngineAdapter({
    DecoderMode initialDecoder = DecoderMode.autoHwPlus,
    bool useMediaCodecEmbed = false,
  })  : _useMediaCodecEmbed = useMediaCodecEmbed,
        _player = Player(),
        _videoSizeCtrl =
            StreamController<({int width, int height})>.broadcast(),
        _audioTracksCtrl =
            StreamController<List<MediaTrackOption>>.broadcast(),
        _subTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast(),
        _embeddedSubCtrl = StreamController<String?>.broadcast() {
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
          if (aid != null && aid.trim().isNotEmpty && aid.trim() != _activeAudioId) {
            _activeAudioId = aid.trim();
            changed = true;
          }
          if (sid != null && sid.trim().isNotEmpty && sid.trim() != _activeSubtitleId) {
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
  }

  final bool _useMediaCodecEmbed;
  final Player _player;
  late final VideoController _controller;
  final StreamController<({int width, int height})> _videoSizeCtrl;
  final StreamController<List<MediaTrackOption>> _audioTracksCtrl;
  final StreamController<List<MediaTrackOption>> _subTracksCtrl;
  final StreamController<String?> _embeddedSubCtrl;

  StreamSubscription<int?>? _widthSub;
  StreamSubscription<int?>? _heightSub;
  StreamSubscription<Tracks>? _tracksSub;
  StreamSubscription<Track>? _trackSub;
  StreamSubscription<List<String>>? _subtitleSub;

  Tracks _latestTracks = const Tracks();
  Track _selectedTrack = const Track();
  String? _activeAudioId;
  String? _activeSubtitleId;
  bool _observedTracksProps = false;
  int _lastWidth = 0;
  int _lastHeight = 0;
  bool _disposed = false;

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
  Stream<String> get errorStream => _player.stream.error;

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
    if (!kIsWeb) {
      try {
        await _controller.platform.future.timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    if (_disposed) return;
    final explicitHwdec = decoderMode.explicitMpvHwdec;
    if (!_useMediaCodecEmbed && explicitHwdec != null) {
      await setMpvProperty('hwdec', explicitHwdec);
    }
    await setMpvProperty('volume-max', '200');
    await setMpvProperty('keep-open', 'yes');
    await setMpvProperty('sub-auto', 'no');
    await setMpvProperty('hr-seek', 'yes');
    await setMpvProperty('hr-seek-framedrop', 'yes');
    if (!_observedTracksProps && !kIsWeb) {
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
          _observedTracksProps = true;
        } catch (_) {}
      }
    }
    if (_disposed) return;
    await _player.open(Media(uri, start: startPosition), play: true);
    if (_disposed) return;
    if ((speed - 1.0).abs() > 0.01) {
      await _player.setRate(speed.clamp(0.25, 3.0));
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
    await _player.setRate(speed.clamp(0.25, 3.0));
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
    await _widthSub?.cancel();
    await _heightSub?.cancel();
    await _tracksSub?.cancel();
    await _trackSub?.cancel();
    await _subtitleSub?.cancel();
    await _videoSizeCtrl.close();
    await _audioTracksCtrl.close();
    await _subTracksCtrl.close();
    await _embeddedSubCtrl.close();
    await _player.dispose();
  }
}

/// Deterministic preview adapter for Web QA (`qa://` URIs) and unit/widget tests.
class QaPreviewPlayerEngineAdapter implements PlayerEngineAdapter {
  QaPreviewPlayerEngineAdapter({
    Duration? initialDuration,
  }) : _duration = initialDuration ?? const Duration(seconds: 25);

  final _playingCtrl = StreamController<bool>.broadcast();
  final _bufferingCtrl = StreamController<bool>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration>.broadcast();
  final _videoSizeCtrl =
      StreamController<({int width, int height})>.broadcast();
  final _completedCtrl = StreamController<bool>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _audioTracksCtrl =
      StreamController<List<MediaTrackOption>>.broadcast();
  final _subTracksCtrl = StreamController<List<MediaTrackOption>>.broadcast();
  final _embeddedSubCtrl = StreamController<String?>.broadcast();

  Timer? _tickTimer;
  Duration _duration;
  Duration _position = Duration.zero;
  double _rate = 1.0;
  bool _isPlaying = false;
  bool _disposed = false;
  String _selectedAudioId = 'en';
  String? _selectedSubId;
  final Map<String, String> _props = {};

  void _emitQaTracks() {
    if (_disposed) return;
    _audioTracksCtrl.add([
      MediaTrackOption(
        id: 'en',
        label: 'English · AAC · Stereo',
        language: 'en',
        isSelected: _selectedAudioId == 'en',
      ),
      MediaTrackOption(
        id: 'ar',
        label: 'Arabic · AC3 · 5.1',
        language: 'ar',
        isSelected: _selectedAudioId == 'ar',
      ),
    ]);
    _subTracksCtrl.add([
      MediaTrackOption(
        id: 'ar',
        label: 'Arabic (AR)',
        language: 'ar',
        isSelected: _selectedSubId == 'ar',
      ),
      MediaTrackOption(
        id: 'en',
        label: 'English (EN)',
        language: 'en',
        isSelected: _selectedSubId == 'en',
      ),
    ]);
  }

  @override
  Stream<bool> get playingStream => _playingCtrl.stream;

  @override
  Stream<bool> get bufferingStream => _bufferingCtrl.stream;

  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;

  @override
  Stream<Duration> get durationStream => _durationCtrl.stream;

  @override
  Stream<({int width, int height})> get videoSizeStream =>
      _videoSizeCtrl.stream;

  @override
  Stream<bool> get completedStream => _completedCtrl.stream;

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
  VideoController? get videoController => null;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
  }) async {
    if (_disposed) return;
    _rate = speed.clamp(0.25, 3.0);
    _position = startPosition ?? Duration.zero;
    _props['hwdec'] = decoderMode.mpvHwdec;
    _props.putIfAbsent('video-codec', () => 'hevc');
    _props.putIfAbsent('audio-codec', () => 'ac3');
    _props.putIfAbsent('estimated-vf-fps', () => '60');
    _props.putIfAbsent('frame-drop-count', () => '0');
    _props.putIfAbsent('video-params/primaries', () => 'bt.709');
    _durationCtrl.add(_duration);
    _positionCtrl.add(_position);
    _videoSizeCtrl.add((width: 1280, height: 720));
    _bufferingCtrl.add(false);
    _emitQaTracks();
    await play();
  }

  @override
  Future<void> play() async {
    if (_disposed) return;
    _isPlaying = true;
    _playingCtrl.add(true);
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!_isPlaying || _disposed) return;
      final stepMs = (100 * _rate).round();
      final next = _position + Duration(milliseconds: stepMs);
      if (next >= _duration) {
        _position = _duration;
        _positionCtrl.add(_position);
        _isPlaying = false;
        _playingCtrl.add(false);
        _completedCtrl.add(true);
        _tickTimer?.cancel();
      } else {
        _position = next;
        _positionCtrl.add(_position);
      }
    });
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    _isPlaying = false;
    _tickTimer?.cancel();
    _playingCtrl.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    final ms = position.inMilliseconds.clamp(0, _duration.inMilliseconds);
    _position = Duration(milliseconds: ms);
    _positionCtrl.add(_position);
  }

  @override
  Future<void> setRate(double speed) async {
    _rate = speed.clamp(0.25, 3.0);
  }

  @override
  Future<void> setVolume(double volumePercent) async {
    _props['volume'] = volumePercent.clamp(0.0, 200.0).toString();
  }

  @override
  Future<void> selectAudioTrack(String trackId) async {
    _selectedAudioId = trackId;
    _emitQaTracks();
  }

  @override
  Future<void> selectSubtitleTrack(String? trackId) async {
    _selectedSubId = trackId;
    _emitQaTracks();
    if (_disposed) return;
    if (trackId == 'ar') {
      _embeddedSubCtrl.add(
        ArabicSubtitleNormalizer.fixRtlLine('مرحباً بك في مشغل OH Player'),
      );
    } else if (trackId == 'en') {
      _embeddedSubCtrl.add('Welcome to OH Player OLED Cinema');
    } else {
      _embeddedSubCtrl.add(null);
    }
  }

  @override
  Future<Uint8List?> captureScreenshot() async {
    // Minimal 1x1 transparent PNG for deterministic tests / Web QA
    return Uint8List.fromList(const [
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);
  }

  @override
  Future<void> setMpvProperty(String key, String value) async {
    _props[key] = value;
  }

  @override
  Future<String?> getMpvProperty(String key) async => _props[key];

  void emitError(String message) {
    if (!_disposed) _errorCtrl.add(message);
  }

  void setTestDuration(Duration d) {
    _duration = d;
    if (!_disposed) _durationCtrl.add(d);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _tickTimer?.cancel();
    await _playingCtrl.close();
    await _bufferingCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _videoSizeCtrl.close();
    await _completedCtrl.close();
    await _errorCtrl.close();
    await _audioTracksCtrl.close();
    await _subTracksCtrl.close();
    await _embeddedSubCtrl.close();
  }
}
