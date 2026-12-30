import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/config/app_config.dart';
import '../tracks/track_label_formatter.dart';

export 'mpv_player_engine_adapter.dart';
export 'qa_preview_player_engine_adapter.dart';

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
  Stream<int> get playlistPositionStream;

  VideoController? get videoController;

  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
    bool autoPlay = true,
  });

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setRate(double speed);
  Future<void> setPitch(double pitch);
  Future<void> setVolume(double volumePercent);
  Future<void> setGaplessAudio(bool enabled);
  Future<void> preloadNextUri(String? uri);
  Future<void> selectAudioTrack(String trackId);
  Future<void> selectSubtitleTrack(String? trackId);
  Future<Uint8List?> captureScreenshot();
  Future<void> setMpvProperty(String key, String value);
  Future<String?> getMpvProperty(String key);
  Future<void> dispose();
}
