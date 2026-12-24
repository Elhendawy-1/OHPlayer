import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/player/audio/mpv_audio_pipeline.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';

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
  });
}
