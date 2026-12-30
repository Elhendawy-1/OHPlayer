import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/player/audio/mpv_audio_pipeline.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/tracks/track_label_formatter.dart';

class _MinimalFakeEngine implements PlayerEngineAdapter {
  final Map<String, String> props = {};

  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<bool> get bufferingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration> get durationStream => const Stream.empty();
  @override
  Stream<({int width, int height})> get videoSizeStream =>
      const Stream.empty();
  @override
  Stream<bool> get completedStream => const Stream.empty();
  @override
  Stream<String> get errorStream => const Stream.empty();
  @override
  Stream<List<MediaTrackOption>> get audioTracksStream => const Stream.empty();
  @override
  Stream<List<MediaTrackOption>> get subtitleTracksStream =>
      const Stream.empty();
  @override
  Stream<String?> get embeddedSubtitleStream => const Stream.empty();
  @override
  Stream<int> get playlistPositionStream => const Stream.empty();
  @override
  VideoController? get videoController => null;

  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1.0,
    bool autoPlay = true,
  }) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setRate(double speed) async {}
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  Future<void> setVolume(double volumePercent) async {}
  @override
  Future<void> setGaplessAudio(bool enabled) async {}
  @override
  Future<void> preloadNextUri(String? uri) async {}
  @override
  Future<void> selectAudioTrack(String trackId) async {}
  @override
  Future<void> selectSubtitleTrack(String? trackId) async {}
  @override
  Future<Uint8List?> captureScreenshot() async => null;
  @override
  Future<void> setMpvProperty(String key, String value) async {
    props[key] = value;
  }

  @override
  Future<String?> getMpvProperty(String key) async => props[key];
  @override
  Future<void> dispose() async {}
}

void main() {
  group('MpvAudioPipeline', () {
    test('builds verified compiled equalizer lavfi chains and decoder DRC', () {
      expect(
        MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.standard,
        ),
        isEmpty,
      );
      expect(
        MpvAudioPipeline.buildDecoderOptions(AudioSoundMode.standard),
        isEmpty,
      );

      final dialogue = MpvAudioPipeline.buildAudioFilterChain(
        mode: AudioSoundMode.dialogue,
      );
      expect(dialogue, contains('equalizer=f=1800'));
      expect(dialogue, isNot(contains('highpass')));
      expect(dialogue, isNot(contains('alimiter')));
      expect(dialogue, isNot(contains('silenceremove')));
      expect(
        MpvAudioPipeline.buildDecoderOptions(AudioSoundMode.dialogue),
        isEmpty,
      );

      final night = MpvAudioPipeline.buildAudioFilterChain(
        mode: AudioSoundMode.night,
      );
      expect(night, contains('equalizer=f=65'));
      expect(night, contains('equalizer=f=1500'));
      expect(night, isNot(contains('acompressor')));
      expect(night, isNot(contains('silenceremove')));
      expect(
        MpvAudioPipeline.buildDecoderOptions(AudioSoundMode.night),
        'drc_scale=1.0',
      );
    });

    test('composes scaletempo, equalizer, and runtime volume dB cleanly', () {
      // Pitch only
      expect(
        MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.standard,
          speed: 1.5,
          pitch: 1.25,
        ),
        'scaletempo:scale=1.200000',
      );

      // Runtime volume dB only (deadzone < 0.05 produces empty string)
      expect(
        MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.standard,
          runtimeVolumeDb: 0.03,
        ),
        isEmpty,
      );
      expect(
        MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.standard,
          runtimeVolumeDb: -3.5,
        ),
        'lavfi=[volume=-3.50dB]',
      );

      // Clamping of speed, pitch, and runtimeVolumeDb
      expect(
        MpvAudioPipeline.buildAudioFilterChain(
          mode: AudioSoundMode.standard,
          speed: 10.0,
          pitch: 0.1,
          runtimeVolumeDb: 50.0,
        ),
        'scaletempo:scale=8.000000,lavfi=[volume=24.00dB]',
      );

      // Combined pitch + equalizer + runtime volume dB
      final combined = MpvAudioPipeline.buildAudioFilterChain(
        mode: AudioSoundMode.dialogue,
        speed: 1.25,
        pitch: 1.0,
        runtimeVolumeDb: 4.25,
      );
      expect(combined, isNot(contains('scaletempo')));
      expect(combined, startsWith('lavfi=[equalizer=f=90'));
      expect(combined, endsWith(',volume=4.25dB]'));

      final full = MpvAudioPipeline.buildAudioFilterChain(
        mode: AudioSoundMode.night,
        speed: 1.0,
        pitch: 1.25,
        runtimeVolumeDb: -2.0,
      );
      expect(full, startsWith('scaletempo:scale=0.800000,lavfi=[equalizer=f=65'));
      expect(full, endsWith(',volume=-2.00dB]'));
    });

    test('clamps Bluetooth and subtitle delays and formats seconds', () {
      expect(AudioProfileMath.clampBluetoothDelayMs(5000), 2000);
      expect(AudioProfileMath.clampBluetoothDelayMs(-5000), -2000);
      expect(AudioProfileMath.clampSubtitleDelayMs(20000), 10000);
      expect(MpvAudioPipeline.formatAudioDelaySeconds(250), '0.250');
      expect(MpvAudioPipeline.formatAudioDelaySeconds(-125), '-0.125');
    });

    test('applyAudioDelay updates only audio-delay without touching af', () async {
      final engine = QaPreviewPlayerEngineAdapter();
      addTearDown(engine.dispose);

      await MpvAudioPipeline.applySoundMode(engine, AudioSoundMode.dialogue);
      final initialAf = await engine.getMpvProperty('af');
      expect(initialAf, contains('equalizer=f=1800'));

      await MpvAudioPipeline.applyAudioDelay(engine, 175);
      expect(await engine.getMpvProperty('audio-delay'), '0.175');
      expect(await engine.getMpvProperty('af'), initialAf);
    });

    test('apply writes af, ad-lavc-o, and audio-delay properties to engine', () async {
      final engine = QaPreviewPlayerEngineAdapter();
      addTearDown(engine.dispose);

      await MpvAudioPipeline.apply(
        engine,
        mode: AudioSoundMode.night,
        skipSilence: true,
        bluetoothDelayMs: 150,
      );
      expect(await engine.getMpvProperty('af'), contains('equalizer=f=65'));
      expect(await engine.getMpvProperty('ad-lavc-o'), 'drc_scale=1.0');
      expect(await engine.getMpvProperty('audio-delay'), '0.150');
    });

    test('applyPlaybackChain preserves pitch, speed, soundMode, and volume without clobbering', () async {
      final engine = QaPreviewPlayerEngineAdapter();
      addTearDown(engine.dispose);

      // With pitch != 1.0: audio-pitch-correction=no, speed=pitch, scaletempo=speed/pitch
      await MpvAudioPipeline.applyPlaybackChain(
        engine,
        speed: 1.5,
        pitch: 1.25,
        mode: AudioSoundMode.dialogue,
        runtimeVolumeDb: 3.0,
      );
      expect(await engine.getMpvProperty('audio-pitch-correction'), 'no');
      expect(await engine.getMpvProperty('speed'), '1.250000');
      expect(
        await engine.getMpvProperty('af'),
        contains('scaletempo:scale=1.200000,lavfi=[equalizer=f=90'),
      );
      expect(await engine.getMpvProperty('af'), contains('volume=3.00dB'));

      // Changing rate via setRate preserves pitch, sound mode, and runtimeVolumeDb
      await engine.setRate(2.0);
      expect(await engine.getMpvProperty('audio-pitch-correction'), 'no');
      expect(await engine.getMpvProperty('speed'), '1.250000');
      expect(
        await engine.getMpvProperty('af'),
        contains('scaletempo:scale=1.600000,lavfi=[equalizer=f=90'),
      );
      expect(await engine.getMpvProperty('af'), contains('volume=3.00dB'));

      // Changing soundMode via applySoundMode preserves pitch, rate, and runtimeVolumeDb
      await MpvAudioPipeline.applySoundMode(engine, AudioSoundMode.night);
      expect(await engine.getMpvProperty('audio-pitch-correction'), 'no');
      expect(await engine.getMpvProperty('ad-lavc-o'), 'drc_scale=1.0');
      expect(
        await engine.getMpvProperty('af'),
        contains('scaletempo:scale=1.600000,lavfi=[equalizer=f=65'),
      );
      expect(await engine.getMpvProperty('af'), contains('volume=3.00dB'));

      // Resetting pitch back to 1.0 restores audio-pitch-correction=yes and speed=rate
      await engine.setPitch(1.0);
      expect(await engine.getMpvProperty('audio-pitch-correction'), 'yes');
      expect(await engine.getMpvProperty('speed'), '2.000000');
      expect(await engine.getMpvProperty('af'), isNot(contains('scaletempo')));
      expect(await engine.getMpvProperty('af'), contains('equalizer=f=65'));
      expect(await engine.getMpvProperty('af'), contains('volume=3.00dB'));
    });

    test('applyPlaybackChain works on generic PlayerEngineAdapter implementations', () async {
      final fake = _MinimalFakeEngine();
      addTearDown(fake.dispose);

      await MpvAudioPipeline.applyPlaybackChain(
        fake,
        speed: 1.25,
        pitch: 1.1,
        mode: AudioSoundMode.standard,
        runtimeVolumeDb: -1.5,
      );
      expect(fake.props['audio-pitch-correction'], 'no');
      expect(fake.props['speed'], '1.100000');
      expect(fake.props['af'], 'scaletempo:scale=1.136364,lavfi=[volume=-1.50dB]');
      expect(fake.props['ad-lavc-o'], '');
    });

    test('applyReplayGain sets and clamps replaygain mpv properties', () async {
      final engine = QaPreviewPlayerEngineAdapter();
      addTearDown(engine.dispose);

      await MpvAudioPipeline.applyReplayGain(
        engine,
        mode: AudioNormalizationMode.track,
        preampDb: 4.5,
        fallbackGainDb: -6.0,
        preventClipping: true,
      );
      expect(await engine.getMpvProperty('replaygain'), 'track');
      expect(await engine.getMpvProperty('replaygain-preamp'), '4.50');
      expect(await engine.getMpvProperty('replaygain-fallback'), '-6.00');
      expect(await engine.getMpvProperty('replaygain-clip'), 'no');

      await MpvAudioPipeline.applyReplayGain(
        engine,
        mode: AudioNormalizationMode.album,
        preampDb: 30.0,
        fallbackGainDb: -25.0,
        preventClipping: false,
      );
      expect(await engine.getMpvProperty('replaygain'), 'album');
      expect(await engine.getMpvProperty('replaygain-preamp'), '15.00');
      expect(await engine.getMpvProperty('replaygain-fallback'), '-15.00');
      expect(await engine.getMpvProperty('replaygain-clip'), 'yes');

      await MpvAudioPipeline.applyReplayGain(
        engine,
        mode: AudioNormalizationMode.off,
        preampDb: 4.5,
        fallbackGainDb: -6.0,
        preventClipping: true,
      );
      expect(await engine.getMpvProperty('replaygain'), 'no');
      expect(await engine.getMpvProperty('replaygain-preamp'), '0.00');
      expect(await engine.getMpvProperty('replaygain-fallback'), '0.00');
      expect(await engine.getMpvProperty('replaygain-clip'), 'no');
    });

    test('QaPreviewPlayerEngineAdapter supports autoPlay=false, gapless, preloadNextUri, volume, and playlistPositionStream', () async {
      final engine = QaPreviewPlayerEngineAdapter();
      addTearDown(engine.dispose);

      final playingEvents = <bool>[];
      final playlistEvents = <int>[];
      final playSub = engine.playingStream.listen(playingEvents.add);
      final plSub = engine.playlistPositionStream.listen(playlistEvents.add);
      addTearDown(playSub.cancel);
      addTearDown(plSub.cancel);

      await engine.open(
        'qa://audio/track1.mp3',
        decoderMode: DecoderMode.autoHwPlus,
        autoPlay: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(playingEvents, [false]);
      expect(playlistEvents, [0]);

      await engine.setGaplessAudio(true);
      expect(await engine.getMpvProperty('gapless-audio'), 'yes');
      expect(await engine.getMpvProperty('prefetch-playlist'), 'yes');

      await engine.preloadNextUri('qa://audio/track2.mp3');
      expect(engine.preloadedNextUri, 'qa://audio/track2.mp3');

      await expectLater(
        () => engine.preloadNextUri('https://example.com/blocked.mp3'),
        throwsArgumentError,
      );

      await engine.preloadNextUri(null);
      expect(engine.preloadedNextUri, isNull);

      engine.emitPlaylistPosition(1);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(playlistEvents, [0, 1]);

      await engine.setVolume(75.0);
      expect(await engine.getMpvProperty('volume'), '75.0');
      await engine.setMpvProperty('volume', '42.5');
      expect(await engine.getMpvProperty('volume'), '42.5');
    });
  });
}
