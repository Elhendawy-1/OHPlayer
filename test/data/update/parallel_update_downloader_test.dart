import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/update/app_update_io.dart';
import 'package:oh_player/data/update/app_update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _generateDeterministicPayload(int length) {
  final bytes = Uint8List(length);
  var state = 0x13579BDF;
  for (var i = 0; i < length; i++) {
    state = ((state * 1103515245) + 12345) & 0x7FFFFFFF;
    bytes[i] = (state >> 16) & 0xFF;
  }
  return bytes;
}

class _FakeBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<String>> getDeviceAbis() async => const ['arm64-v8a'];

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<bool> installDownloadedApk(String filePath) async => true;

  @override
  Future<bool> startUpdateDownload({
    required String url,
    required String version,
    required String fileName,
    String sha256 = '',
  }) async =>
      false;

  @override
  Future<bool> resumeUpdateDownload({
    String? url,
    String? version,
    String? fileName,
    String? sha256,
  }) async =>
      false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  HttpOverrides? previousHttpOverrides;

  setUp(() async {
    previousHttpOverrides = HttpOverrides.current;
    // Allow real loopback HttpClient connections to local dart:io HttpServer.
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('oh_fast_updater_test_');
  });

  tearDown(() async {
    HttpOverrides.global = previousHttpOverrides;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true).catchError((_) => tempDir);
    }
  });

  group('IoUpdateTransport Parallel Multi-Connection Range Downloader', () {
    test(
      'assembles multi-chunk Range download with redirect, byte-for-byte integrity, and SHA-256 verification',
      () async {
        // 512 KB deterministic payload split across 4 parallel connections.
        final payload = _generateDeterministicPayload(512 * 1024);
        final expectedSha256 = await AppUpdateSecurity.computeSha256Hex(payload);

        final seenRanges = <String>[];
        final seenAcceptEncodings = <String?>[];
        var redirectHits = 0;
        var activeRangeStreams = 0;
        var peakConcurrentRangeStreams = 0;
        final twoConcurrentReached = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          seenAcceptEncodings.add(
            req.headers.value(HttpHeaders.acceptEncodingHeader),
          );
          if (req.uri.path == '/releases/OH-Player.apk') {
            redirectHits++;
            req.response.statusCode = HttpStatus.found;
            req.response.headers.set(
              HttpHeaders.locationHeader,
              '/cdn/signed-oh-player.apk?sig=ok',
            );
            await req.response.close();
            return;
          }

          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
            seenRanges.add(rangeHeader);
            final parts = rangeHeader.substring(6).split('-');
            final start = int.parse(parts[0]);
            final end = parts[1].isEmpty
                ? payload.length - 1
                : int.parse(parts[1]).clamp(0, payload.length - 1);
            final slice = payload.sublist(start, end + 1);

            final isProbe = start == 0 && end == 0;
            if (!isProbe) {
              activeRangeStreams++;
              if (activeRangeStreams > peakConcurrentRangeStreams) {
                peakConcurrentRangeStreams = activeRangeStreams;
              }
              if (activeRangeStreams >= 2 && !twoConcurrentReached.isCompleted) {
                twoConcurrentReached.complete();
              }
            }

            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
            req.response.headers.set(HttpHeaders.etagHeader, '"v4.2.0-test"');
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-$end/${payload.length}',
            );
            req.response.headers.contentLength = slice.length;

            if (!isProbe) {
              // Hold briefly until at least 2 parallel Range streams overlap
              await twoConcurrentReached.future.timeout(
                const Duration(seconds: 2),
                onTimeout: () {},
              );
              req.response.add(slice);
              await req.response.flush();
              activeRangeStreams--;
            } else {
              req.response.add(slice);
            }
            await req.response.close();
            return;
          }

          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentLength = payload.length;
          req.response.add(payload);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 64 * 1024,
          maxConnections: 4,
          ioBufferBytes: 32 * 1024,
        );

        var lastReceived = 0;
        var lastTotal = 0;
        final url =
            'http://127.0.0.1:${server.port}/releases/OH-Player.apk';
        final outPath = await transport.downloadApk(
          url: url,
          fileName: 'OH-Player-v4.2.0-Universal.apk',
          onProgress: (received, total) {
            lastReceived = received;
            lastTotal = total;
          },
          isCancelled: () => false,
        );

        // Redirect resolved once (probe), then chunks fetched directly from CDN
        expect(redirectHits, 1);
        // Probe (0-0) + 4 parallel chunk range requests
        expect(seenRanges.length, 5);
        expect(seenRanges.first, 'bytes=0-0');
        expect(peakConcurrentRangeStreams, greaterThanOrEqualTo(2));
        expect(
          seenAcceptEncodings.every((v) => v == 'identity'),
          isTrue,
        );
        expect(lastReceived, payload.length);
        expect(lastTotal, payload.length);

        final assembled = await File(outPath).readAsBytes();
        expect(assembled.length, payload.length);
        expect(assembled, orderedEquals(payload));

        // Streaming SHA-256 verification succeeds
        expect(
          await verifyDownloadedApkFileSha256(outPath, expectedSha256),
          isTrue,
        );

        // Temp .part and .chunks.json cleaned up
        final updatesDir = Directory('${tempDir.path}/updates');
        final files = await updatesDir.list().map((e) => e.path).toList();
        expect(files.any((p) => p.endsWith('.part')), isFalse);
        expect(files.any((p) => p.endsWith('.chunks.json')), isFalse);
      },
    );

    test(
      'pause and resume preserves per-chunk offsets without redownloading completed bytes',
      () async {
        final payload = _generateDeterministicPayload(384 * 1024);
        final expectedSha256 = await AppUpdateSecurity.computeSha256Hex(payload);

        final resumedChunkStarts = <int>[];
        var phase = 1; // 1 = initial download (deterministically paused), 2 = resume
        var shouldPause = false;
        final pauseTriggered = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
            final parts = rangeHeader.substring(6).split('-');
            final start = int.parse(parts[0]);
            final end = parts[1].isEmpty
                ? payload.length - 1
                : int.parse(parts[1]).clamp(0, payload.length - 1);
            final isProbe = start == 0 && end == 0;
            if (phase == 2 && !isProbe) {
              resumedChunkStarts.add(start);
            }

            final slice = payload.sublist(start, end + 1);
            req.response.bufferOutput = false;
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
            req.response.headers.set(HttpHeaders.etagHeader, '"resume-v1"');
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-$end/${payload.length}',
            );
            req.response.headers.contentLength = slice.length;

            try {
              if (isProbe || phase == 2) {
                req.response.add(slice);
                await req.response.flush();
                await req.response.close();
                return;
              }

              // Phase 1 deterministic barrier: send at most half of each 96 KB chunk
              // (32 KB immediately + 16 KB after progress throttle) and NEVER finish
              // the chunk before `shouldPause` triggers on the client.
              final firstBurstEnd = 32 * 1024;
              req.response.add(slice.sublist(0, firstBurstEnd));
              await req.response.flush();

              // Wait past IoUpdateTransport's 120ms progress throttle so the next
              // 16 KB flush reliably fires `onProgress`.
              await Future<void>.delayed(const Duration(milliseconds: 160));
              final secondBurstEnd = 48 * 1024;
              req.response.add(slice.sublist(firstBurstEnd, secondBurstEnd));
              await req.response.flush();

              // Wait until client flips `shouldPause = true`, then send 1 tiny wakeup
              // packet so every chunk worker immediately observes `isPaused() == true`
              // without ever transferring the remaining half of the file.
              await pauseTriggered.future.timeout(const Duration(seconds: 5));
              req.response.add(slice.sublist(secondBurstEnd, secondBurstEnd + 16));
              await req.response.flush();
            } catch (_) {
              // Client forcefully aborts socket on pause
            }
            return;
          }
          req.response.statusCode = HttpStatus.ok;
          req.response.add(payload);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 64 * 1024,
          maxConnections: 4,
          ioBufferBytes: 16 * 1024,
        );

        final url = 'http://127.0.0.1:${server.port}/apk/app.apk';
        AppUpdatePausedException? pausedException;

        try {
          await transport.downloadApk(
            url: url,
            fileName: 'OH-Player-Resume.apk',
            onProgress: (received, total) {
              if (received >= 64 * 1024 && !shouldPause) {
                shouldPause = true;
                if (!pauseTriggered.isCompleted) {
                  pauseTriggered.complete();
                }
              }
            },
            isCancelled: () => false,
            isPaused: () => shouldPause,
          );
        } on AppUpdatePausedException catch (e) {
          pausedException = e;
        }

        expect(pausedException, isNotNull);
        expect(pausedException!.downloadedBytes, greaterThan(0));
        expect(pausedException.downloadedBytes, lessThan(payload.length));
        expect(pausedException.totalBytes, payload.length);

        // Verify .chunks.json sidecar persisted exact non-zero progress
        final chunksFile = File(
          '${tempDir.path}/updates/OH-Player-Resume.apk.chunks.json',
        );
        expect(await chunksFile.exists(), isTrue);
        final savedJson =
            jsonDecode(await chunksFile.readAsString()) as Map<String, dynamic>;
        final savedChunks =
            (savedJson['chunks'] as List).cast<Map<String, dynamic>>();
        expect(savedChunks.length, 4);
        final anyAdvanced = savedChunks.any(
          (c) => (c['current'] as int) > (c['start'] as int),
        );
        expect(anyAdvanced, isTrue);

        // Record expected remaining starts before resuming
        final expectedResumeStarts = savedChunks
            .where((c) => (c['current'] as int) <= (c['end'] as int))
            .map((c) => c['current'] as int)
            .toList()
          ..sort();

        // Phase 2: Resume and verify zero re-download of saved offsets
        phase = 2;
        final outPath = await transport.downloadApk(
          url: url,
          fileName: 'OH-Player-Resume.apk',
          resumeFromBytes: pausedException.downloadedBytes,
          onProgress: (_, _) {},
          isCancelled: () => false,
          isPaused: () => false,
        );

        resumedChunkStarts.sort();
        expect(resumedChunkStarts, orderedEquals(expectedResumeStarts));

        final assembled = await File(outPath).readAsBytes();
        expect(assembled.length, payload.length);
        expect(assembled, orderedEquals(payload));
        expect(
          await verifyDownloadedApkFileSha256(outPath, expectedSha256),
          isTrue,
        );
      },
    );

    test(
      'completes cleanly instead of throwing Paused when pause triggers at 100%',
      () async {
        final payload = _generateDeterministicPayload(128 * 1024);
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader)!;
          final parts = rangeHeader.substring(6).split('-');
          final start = int.parse(parts[0]);
          final end = int.parse(parts[1]).clamp(0, payload.length - 1);
          final slice = payload.sublist(start, end + 1);
          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$end/${payload.length}',
          );
          req.response.headers.contentLength = slice.length;
          req.response.add(slice);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 32 * 1024,
          maxConnections: 4,
        );

        var pauseFlag = false;
        final outPath = await transport.downloadApk(
          url: 'http://127.0.0.1:${server.port}/complete-race.apk',
          fileName: 'OH-Player-CompleteRace.apk',
          onProgress: (received, total) {
            if (total > 0 && received >= total) {
              pauseFlag = true;
            }
          },
          isCancelled: () => false,
          isPaused: () => pauseFlag,
        );

        expect(await File(outPath).readAsBytes(), orderedEquals(payload));
      },
    );

    test(
      'single-stream fallback rejects truncated response and cleans up .part file',
      () async {
        final payload = _generateDeterministicPayload(128 * 1024);
        final serverSocket =
            await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => serverSocket.close());

        serverSocket.listen((Socket socket) async {
          try {
            // Read incoming HTTP request headers then send a 200 OK declaring
            // full 128 KB Content-Length, write only 32 KB, and drop the socket.
            await socket.first.timeout(const Duration(seconds: 2));
            final headers = 'HTTP/1.1 200 OK\r\n'
                'Content-Type: application/octet-stream\r\n'
                'Content-Length: ${payload.length}\r\n'
                'Connection: close\r\n\r\n';
            socket.add(ascii.encode(headers));
            socket.add(payload.sublist(0, 32 * 1024));
            await socket.flush();
            await socket.close();
          } catch (_) {
            socket.destroy();
          }
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 64 * 1024,
          maxConnections: 4,
        );

        await expectLater(
          transport.downloadApk(
            url: 'http://127.0.0.1:${serverSocket.port}/truncated.apk',
            fileName: 'OH-Player-Truncated.apk',
            onProgress: (_, _) {},
            isCancelled: () => false,
          ),
          throwsA(isA<HttpException>()),
        );

        expect(
          await File('${tempDir.path}/updates/OH-Player-Truncated.apk').exists(),
          isFalse,
        );
        expect(
          await File('${tempDir.path}/updates/OH-Player-Truncated.apk.part')
              .exists(),
          isFalse,
        );
      },
    );

    test(
      'gracefully falls back to single-stream download when server returns 200 (no Range support)',
      () async {
        final payload = _generateDeterministicPayload(192 * 1024);
        final expectedSha256 = await AppUpdateSecurity.computeSha256Hex(payload);
        var requestCount = 0;

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          requestCount++;
          // Ignore Range header and return full 200 OK
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentLength = payload.length;
          req.response.add(payload);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 64 * 1024,
          maxConnections: 4,
          ioBufferBytes: 32 * 1024,
        );

        var finalReceived = 0;
        final outPath = await transport.downloadApk(
          url: 'http://127.0.0.1:${server.port}/no-range.apk',
          fileName: 'OH-Player-Fallback.apk',
          onProgress: (received, _) => finalReceived = received,
          isCancelled: () => false,
        );

        // Consumes the 200 OK response from probe directly in 1 request!
        expect(requestCount, 1);
        expect(finalReceived, payload.length);
        final assembled = await File(outPath).readAsBytes();
        expect(assembled, orderedEquals(payload));
        expect(
          await verifyDownloadedApkFileSha256(outPath, expectedSha256),
          isTrue,
        );
        expect(
          await File(
            '${tempDir.path}/updates/OH-Player-Fallback.apk.chunks.json',
          ).exists(),
          isFalse,
        );
      },
    );

    test(
      'falls back cleanly when probe returns 206 but chunk Range request returns 200',
      () async {
        final payload = _generateDeterministicPayload(160 * 1024);
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          if (rangeHeader == 'bytes=0-0') {
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes 0-0/${payload.length}',
            );
            req.response.headers.contentLength = 1;
            req.response.add([payload[0]]);
            await req.response.close();
            return;
          }
          // Misbehaving CDN returns 200 OK on chunk requests
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentLength = payload.length;
          req.response.add(payload);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 64 * 1024,
          maxConnections: 4,
        );

        final outPath = await transport.downloadApk(
          url: 'http://127.0.0.1:${server.port}/flaky-range.apk',
          fileName: 'OH-Player-FlakyRange.apk',
          onProgress: (_, _) {},
          isCancelled: () => false,
        );

        expect(await File(outPath).readAsBytes(), orderedEquals(payload));
      },
    );

    test(
      'SHA-256 mismatch rejects file, deletes it from disk, and surfaces error in AppUpdateNotifier',
      () async {
        final payload = _generateDeterministicPayload(128 * 1024);
        const wrongSha256 =
            '0000000000000000000000000000000000000000000000000000000000000000';

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
            final parts = rangeHeader.substring(6).split('-');
            final start = int.parse(parts[0]);
            final end = parts[1].isEmpty
                ? payload.length - 1
                : int.parse(parts[1]).clamp(0, payload.length - 1);
            final slice = payload.sublist(start, end + 1);
            req.response.bufferOutput = false;
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-$end/${payload.length}',
            );
            req.response.headers.contentLength = slice.length;
            req.response.add(slice);
            await req.response.close();
            return;
          }
          req.response.statusCode = HttpStatus.ok;
          req.response.add(payload);
          await req.response.close();
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 32 * 1024,
          maxConnections: 4,
        );

        final filePath = await transport.downloadApk(
          url: 'http://127.0.0.1:${server.port}/tampered.apk',
          fileName: 'OH-Player-Tampered.apk',
          onProgress: (_, _) {},
          isCancelled: () => false,
        );
        expect(await File(filePath).exists(), isTrue);

        final ok = await verifyDownloadedApkFileSha256(filePath, wrongSha256);
        expect(ok, isFalse);
        expect(await File(filePath).exists(), isFalse);

        // End-to-end via AppUpdateNotifier
        final manifestTransport = _ManifestOverridingTransport(
          inner: transport,
          manifest: {
            'version': '9.9.9',
            'priority': 'routine',
            'arm64Url':
                'https://github.com/Elhendawy-1/OHPlayer/releases/download/v9.9.9/OH-Player.apk',
            'arm64Sha256': wrongSha256,
          },
          downloadRedirectUrl: 'http://127.0.0.1:${server.port}/tampered.apk',
        );

        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(InMemoryOHStore()),
            platformBridgeProvider.overrideWithValue(_FakeBridge()),
            appUpdateTransportProvider.overrideWithValue(manifestTransport),
            appUpdateCurrentVersionProvider.overrideWithValue('1.0.0'),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appUpdateProvider.notifier);
        await notifier.checkForUpdate(manual: true);
        await notifier.downloadAndInstallUpdate();

        final st = container.read(appUpdateProvider);
        expect(st.phase, AppUpdatePhase.error);
        expect(st.errorMessage, 'sha256_mismatch');
        expect(st.downloadedApkPath, isNull);
      },
    );

    test(
      'cancellation deletes .part and .chunks.json sidecar cleanly',
      () async {
        final payload = _generateDeterministicPayload(256 * 1024);
        var cancelled = false;
        final cancelTriggered = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((HttpRequest req) async {
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          final parts = rangeHeader!.substring(6).split('-');
          final start = int.parse(parts[0]);
          final end = int.parse(parts[1]).clamp(0, payload.length - 1);
          final isProbe = start == 0 && end == 0;
          final slice = payload.sublist(start, end + 1);
          req.response.bufferOutput = false;
          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$end/${payload.length}',
          );
          req.response.headers.contentLength = slice.length;
          try {
            if (isProbe) {
              req.response.add(slice);
              await req.response.close();
              return;
            }
            // Deterministic barrier: send 16 KB, wait past 120ms throttle, send 8 KB
            // to fire onProgress, hold remaining bytes until cancel is signalled.
            req.response.add(slice.sublist(0, 16 * 1024));
            await req.response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 160));
            req.response.add(slice.sublist(16 * 1024, 24 * 1024));
            await req.response.flush();
            await cancelTriggered.future.timeout(const Duration(seconds: 5));
            req.response.add(slice.sublist(24 * 1024, 24 * 1024 + 16));
            await req.response.flush();
          } catch (_) {}
        });

        final transport = IoUpdateTransport(
          apkUrlValidator: (_) => true,
          tempDirectoryProvider: () async => tempDir,
          parallelThresholdBytes: 32 * 1024,
          maxConnections: 4,
          ioBufferBytes: 8 * 1024,
        );

        await expectLater(
          transport.downloadApk(
            url: 'http://127.0.0.1:${server.port}/cancel.apk',
            fileName: 'OH-Player-Cancel.apk',
            onProgress: (received, _) {
              if (received >= 32 * 1024 && !cancelled) {
                cancelled = true;
                if (!cancelTriggered.isCompleted) {
                  cancelTriggered.complete();
                }
              }
            },
            isCancelled: () => cancelled,
          ),
          throwsA(isA<AppUpdateCancelledException>()),
        );

        expect(
          await File('${tempDir.path}/updates/OH-Player-Cancel.apk.part')
              .exists(),
          isFalse,
        );
        expect(
          await File('${tempDir.path}/updates/OH-Player-Cancel.apk.chunks.json')
              .exists(),
          isFalse,
        );
      },
    );

    test(
      'default production IoUpdateTransport rejects untrusted HTTP & non-GitHub URLs',
      () async {
        final productionTransport = IoUpdateTransport(
          tempDirectoryProvider: () async => tempDir,
        );

        for (final badUrl in const [
          'http://127.0.0.1:8080/OH-Player.apk',
          'http://github.com/Elhendawy-1/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
          'https://evil.example.com/OH-Player.apk',
          'https://github.com/other-owner/OHPlayer/releases/download/v4.2.0/OH-Player.apk',
        ]) {
          await expectLater(
            productionTransport.downloadApk(
              url: badUrl,
              fileName: 'blocked.apk',
              onProgress: (_, _) {},
              isCancelled: () => false,
            ),
            throwsA(isA<HttpException>()),
          );
        }
      },
    );
  });
}

class _ManifestOverridingTransport implements AppUpdateTransport {
  _ManifestOverridingTransport({
    required this.inner,
    required this.manifest,
    required this.downloadRedirectUrl,
  });

  final IoUpdateTransport inner;
  final Map<String, dynamic> manifest;
  final String downloadRedirectUrl;

  @override
  Future<String?> fetchText(String url) async {
    if (url == AppUpdateSecurity.manifestUrl) {
      return jsonEncode(manifest);
    }
    return null;
  }

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) {
    return inner.downloadApk(
      url: downloadRedirectUrl,
      fileName: fileName,
      onProgress: onProgress,
      isCancelled: isCancelled,
      isPaused: isPaused,
      resumeFromBytes: resumeFromBytes,
    );
  }
}
