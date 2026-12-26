// Standalone Android fixture runner. See engineering/verification.md.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/transcription/transcription_service.dart';
import 'package:oh_player/ui/audio/audio_playback_notifier.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/player/engine/mpv_player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';

class QuietPlayer extends MpvPlayerEngineAdapter {
  QuietPlayer({required super.audioOnly});
  @override
  Future<void> setVolume(double v) => super.setVolume(0);
  @override
  Future<void> open(
    String uri, {
    required DecoderMode decoderMode,
    Duration? startPosition,
    double speed = 1,
  }) async {
    await setVolume(0);
    await super.open(
      uri,
      decoderMode: decoderMode,
      startPosition: startPosition,
      speed: speed,
    );
  }
}

final notice = ValueNotifier('Preparing local test files');
void log(String s) {
  debugPrint('MEASURE $s');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(
    MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        body: Center(
          child: ValueListenableBuilder(
            valueListenable: notice,
            builder: (context, s, _) => Text(
              'OH Player · Media Lab\n\n$s',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );
  try {
    await runChecks();
  } catch (e, st) {
    log('ERROR $e $st');
    notice.value = 'Checks stopped';
  }
}

Future<void> runChecks() async {
  final c = ProviderContainer();
  final b = c.read(platformBridgeProvider);
  final stt = c.read(transcriptionServiceProvider.notifier);
  final dir = (await getExternalStorageDirectory())!;
  if (!dir.path.endsWith('/com.ohplayer.app.medialab/files')) {
    throw StateError('Run with OH_PLAYER_TRIAL=medialab');
  }
  final prefs = await c.read(userPreferencesProvider.future);
  b.events.listen((e) {
    if (e['type'].toString().startsWith('silence')) log('$e');
  });
  await stt.listDownloadedModels();
  log('READY');
  for (int i = 0; i < 240; i++) {
    if (await File('${dir.path}/go').exists()) break;
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  if (!(await stt.listDownloadedModels()).contains('base-q5_1')) {
    throw StateError('Missing model');
  }
  String uri(String name) => File('${dir.path}/$name').uri.toString();
  notice.value = 'Testing silence skipping · audio';
  final p = c.read(audioPlaybackProvider.notifier);
  p.requestNotificationPermissionOverride = () async => false;
  if (!c.read(audioPlaybackProvider).skipSilenceEnabled) p.toggleSkipSilence();
  final t = AudioItem(
    id: 100,
    contentUri: uri('Physics.m4a'),
    title: 'Physics',
    artist: '',
    album: '',
    durationMs: 17816,
    sizeBytes: 90417,
    formatBadge: 'M4A',
  );
  await p.playTrack(
    t,
    searchPositionMs: 0,
    engineFactory: (_) => QuietPlayer(audioOnly: true),
  );
  final timer = Stopwatch()..start();
  for (int i = 0; i < 80; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final s = c.read(audioPlaybackProvider);
    log(
      'audio t=${timer.elapsedMilliseconds} pos=${s.positionMs} saved=${s.savedSilenceMs}',
    );
    if (s.isCompleted) break;
  }
  await p.stopAndClear();
  notice.value = 'Testing silence skipping · video';
  final ctrl = PlayerController(
    args: PlayerLaunchArgs(
      contentUri: uri('Lecture.mp4'),
      title: 'Lecture',
      searchPositionMs: 0,
      initialDurationMs: 17816,
    ),
    dataStore: c.read(dataStoreProvider),
    initialPreferences: prefs,
    preferencesNotifier: c.read(userPreferencesProvider.notifier),
    platformBridge: b,
    hardwareController: NoopSystemHardwareController(),
    engineFactory: (_) => QuietPlayer(audioOnly: false),
  );
  await ctrl.init();
  if (!ctrl.state.skipSilenceEnabled) await ctrl.toggleSkipSilence(true);
  timer.reset();
  for (int i = 0; i < 80; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    log(
      'video t=${timer.elapsedMilliseconds} pos=${ctrl.state.positionMs} ramp=${ctrl.state.isSkippingSilenceActive}',
    );
    if (ctrl.state.isEnded) break;
  }
  ctrl.dispose();
  for (final f in [
    'Physics.m4a',
    'Cairo.m4a',
    'Lecture.mp4',
    'jfk.wav',
    'FiveMinutes.m4a',
  ]) {
    notice.value = 'Offline transcription · $f';
    final watch = Stopwatch()..start();
    final j = await stt.startTranscription(
      contentUri: uri(f),
      title: f,
      languageMode: f.contains('Cairo')
          ? TranscriptionLanguageMode.egyptianArabic
          : TranscriptionLanguageMode.english,
      modelId: 'base-q5_1',
    );
    log(
      '$f elapsed=${watch.elapsedMilliseconds} duration=${j.durationMs} status=${j.status} err=${j.errorMessage} segments=${j.segments.length} ${TranscriptSegment.encodeList(j.segments.take(4).toList())}',
    );
  }
  log('END');
  notice.value = 'Checks finished';
}
