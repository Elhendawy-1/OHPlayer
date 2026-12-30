import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/config/app_config.dart';
import '../../core/security/media_uri_guard.dart';
import '../audio/mpv_audio_pipeline.dart';
import '../subtitle/arabic_subtitle_normalizer.dart';
import '../tracks/track_label_formatter.dart';
import 'player_engine_adapter.dart';

/// Deterministic preview adapter for unit/widget tests (`qa://` test URIs).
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
  final _playlistPosCtrl = StreamController<int>.broadcast();

  Timer? _tickTimer;
  final Duration _duration;
  Duration _position = Duration.zero;
  double _rate = 1.0;
  double _pitch = 1.0;
  AudioSoundMode _soundMode = AudioSoundMode.standard;
  double _runtimeVolumeDb = 0.0;
  String? _preloadedNextUri;
  bool _isPlaying = false;
  bool _disposed = false;
  String _selectedAudioId = 'en';
  String? _selectedSubId;
  final Map<String, String> _props = {};

  String? get preloadedNextUri => _preloadedNextUri;
  double get currentSpeed => _rate;
  double get currentPitch => _pitch;

  void emitPlaylistPosition(int index) {
    if (_disposed) return;
    _playlistPosCtrl.add(index);
  }

  Future<void> applyAudioPipelineState({
    double? speed,
    double? pitch,
    AudioSoundMode? soundMode,
    double? runtimeVolumeDb,
  }) async {
    if (_disposed) return;
    if (speed != null) _rate = speed.clamp(0.25, 4.0);
    if (pitch != null) _pitch = pitch.clamp(0.50, 2.0);
    if (soundMode != null) _soundMode = soundMode;
    if (runtimeVolumeDb != null) {
      _runtimeVolumeDb = runtimeVolumeDb.clamp(-24.0, 24.0);
    }
    await _applyAtomicPlaybackChain();
  }

  Future<void> _applyAtomicPlaybackChain() async {
    if (_disposed) return;
    await MpvAudioPipeline.applyPlaybackChainProperties(
      this,
      speed: _rate,
      pitch: _pitch,
      mode: _soundMode,
      runtimeVolumeDb: _runtimeVolumeDb,
    );
  }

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
  Stream<int> get playlistPositionStream => _playlistPosCtrl.stream;

  @override
  VideoController? get videoController => null;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
    bool autoPlay = true,
  }) async {
    if (_disposed) return;
    _rate = speed.clamp(0.25, 4.0);
    _position = startPosition ?? Duration.zero;
    _props['hwdec'] = decoderMode.mpvHwdec;
    _props.putIfAbsent('video-codec', () => 'hevc');
    _props.putIfAbsent('audio-codec', () => 'ac3');
    _props.putIfAbsent('estimated-vf-fps', () => '60');
    _props.putIfAbsent('frame-drop-count', () => '0');
    _props.putIfAbsent('video-params/primaries', () => 'bt.709');
    await _applyAtomicPlaybackChain();
    _durationCtrl.add(_duration);
    _positionCtrl.add(_position);
    _videoSizeCtrl.add((width: 1280, height: 720));
    _bufferingCtrl.add(false);
    _playlistPosCtrl.add(0);
    _emitQaTracks();
    if (autoPlay) {
      await play();
    } else {
      _isPlaying = false;
      _tickTimer?.cancel();
      _playingCtrl.add(false);
    }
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
    final maxMs = _duration.inMilliseconds < 0 ? 0 : _duration.inMilliseconds;
    final ms = position.inMilliseconds.clamp(0, maxMs);
    _position = Duration(milliseconds: ms);
    _positionCtrl.add(_position);
  }

  @override
  Future<void> setRate(double speed) async {
    if (_disposed) return;
    _rate = speed.clamp(0.25, 4.0);
    await _applyAtomicPlaybackChain();
  }

  @override
  Future<void> setPitch(double pitch) async {
    if (_disposed) return;
    _pitch = pitch.clamp(0.50, 2.0);
    await _applyAtomicPlaybackChain();
  }

  @override
  Future<void> setVolume(double volumePercent) async {
    if (_disposed) return;
    await setMpvProperty(
      'volume',
      volumePercent.clamp(0.0, 200.0).toString(),
    );
  }

  @override
  Future<void> setGaplessAudio(bool enabled) async {
    if (_disposed) return;
    final flag = enabled ? 'yes' : 'no';
    await setMpvProperty('gapless-audio', flag);
    await setMpvProperty('prefetch-playlist', flag);
  }

  @override
  Future<void> preloadNextUri(String? uri) async {
    if (_disposed) return;
    if (uri != null && !MediaUriGuard.isPlayableLocalUri(uri)) {
      throw ArgumentError('Blocked unsupported or non-local media URI.');
    }
    _preloadedNextUri = uri;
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
    // Minimal 1x1 transparent PNG for deterministic unit/widget tests.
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
    if (_disposed) return;
    _props[key] = value;
    if (key == 'speed' && (_pitch - 1.0).abs() < 0.005) {
      final parsed = double.tryParse(value);
      if (parsed != null && parsed > 0) {
        _rate = parsed.clamp(0.25, 4.0);
      }
    }
  }

  @override
  Future<String?> getMpvProperty(String key) async => _props[key];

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
    await _playlistPosCtrl.close();
  }
}
