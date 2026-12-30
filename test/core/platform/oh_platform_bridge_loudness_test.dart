import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const platformChannel = MethodChannel('com.ohplayer.app/platform');
  late OHPlatformBridge bridge;
  late List<MethodCall> recordedCalls;
  late Future<Object?> Function(MethodCall call) mockHandler;

  setUp(() {
    bridge = OHPlatformBridge();
    recordedCalls = [];
    mockHandler = (_) async => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, (call) async {
      recordedCalls.add(call);
      return mockHandler(call);
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, null);
    bridge.dispose();
  });

  group('AudioLoudnessScanResult', () {
    test('fromMap, toJson, and equality handle ReplayGain tags and numeric types', () {
      final result = AudioLoudnessScanResult.fromMap({
        'hasReplayGainTag': true,
        'tagTrackGainDb': -6.42,
        'tagAlbumGainDb': -7,
        'measuredRmsDbfs': -12.5,
        'peakDbfs': -0.8,
        'recommendedGainDb': -5.5,
      });

      expect(result.hasReplayGainTag, isTrue);
      expect(result.tagTrackGainDb, -6.42);
      expect(result.tagAlbumGainDb, -7.0);
      expect(result.measuredRmsDbfs, -12.5);
      expect(result.peakDbfs, -0.8);
      expect(result.recommendedGainDb, -5.5);

      final roundTripped = AudioLoudnessScanResult.fromMap(result.toJson());
      expect(roundTripped, equals(result));
      expect(roundTripped.hashCode, equals(result.hashCode));
    });

    test('fromMap handles absent ReplayGain tags and defaults gracefully', () {
      final result = AudioLoudnessScanResult.fromMap({
        'hasReplayGainTag': false,
        'tagTrackGainDb': null,
        'tagAlbumGainDb': null,
        'measuredRmsDbfs': -22.0,
        'peakDbfs': -3.2,
        'recommendedGainDb': 2.7,
      });

      expect(result.hasReplayGainTag, isFalse);
      expect(result.tagTrackGainDb, isNull);
      expect(result.tagAlbumGainDb, isNull);
      expect(result.measuredRmsDbfs, -22.0);
      expect(result.peakDbfs, -3.2);
      expect(result.recommendedGainDb, 2.7);
    });
  });

  group('OHPlatformBridge.analyzeAudioLoudness', () {
    test('invokes analyzeAudioLoudness with default and custom targetDbfs', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      mockHandler = (call) async {
        expect(call.method, 'analyzeAudioLoudness');
        return {
          'hasReplayGainTag': false,
          'tagTrackGainDb': null,
          'tagAlbumGainDb': null,
          'measuredRmsDbfs': -24.0,
          'peakDbfs': -4.0,
          'recommendedGainDb': 3.5,
        };
      };

      final res1 = await bridge.analyzeAudioLoudness(
        'content://media/external/audio/media/101',
      );
      expect(res1, isNotNull);
      expect(res1!.hasReplayGainTag, isFalse);
      expect(res1.measuredRmsDbfs, -24.0);
      expect(res1.peakDbfs, -4.0);
      expect(res1.recommendedGainDb, 3.5);
      expect(recordedCalls.last.arguments, {
        'uri': 'content://media/external/audio/media/101',
        'targetDbfs': -18.0,
      });

      await bridge.analyzeAudioLoudness(
        '  /storage/emulated/0/Music/song.flac  ',
        targetDbfs: -16.0,
      );
      expect(recordedCalls.last.arguments, {
        'uri': '/storage/emulated/0/Music/song.flac',
        'targetDbfs': -16.0,
      });

      await bridge.analyzeAudioLoudness(
        '/storage/emulated/0/Music/nan.mp3',
        targetDbfs: double.nan,
      );
      expect(recordedCalls.last.arguments, {
        'uri': '/storage/emulated/0/Music/nan.mp3',
        'targetDbfs': -18.0,
      });
    });

    test('returns null without channel call on empty URI or desktop platforms', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      // Empty URI returns null without invoking the channel.
      expect(await bridge.analyzeAudioLoudness('   '), isNull);
      expect(recordedCalls, isEmpty);

      for (final platform in const [
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.macOS,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          await bridge.analyzeAudioLoudness('/music/track.mp3'),
          isNull,
        );
      }
      expect(recordedCalls, isEmpty);
    });

    test('returns null gracefully on null response, MissingPluginException, and PlatformException', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      mockHandler = (_) async => null;
      expect(await bridge.analyzeAudioLoudness('content://audio/1'), isNull);

      mockHandler = (_) async => throw MissingPluginException('not registered');
      expect(await bridge.analyzeAudioLoudness('content://audio/2'), isNull);

      mockHandler = (_) async => throw PlatformException(
            code: 'NATIVE_ERROR',
            message: 'Codec unavailable',
          );
      expect(await bridge.analyzeAudioLoudness('content://audio/3'), isNull);
    });
  });
}
