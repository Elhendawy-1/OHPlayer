import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/security/app_update_security.dart';
import 'app_update_transport.dart';

export 'app_update_transport.dart';

AppUpdateTransport createPlatformUpdateTransport() => IoUpdateTransport();

/// Verifies a downloaded APK file on disk against an optional expected SHA-256
/// hex digest using streaming SHA-256. When [expectedSha256] is absent/empty,
/// returns `true` (backward-compatible optional verification). When present and
/// mismatched, deletes the unverified file and returns `false`.
Future<bool> verifyDownloadedApkFileSha256(
  String filePath,
  String? expectedSha256,
) async {
  final trimmed = expectedSha256?.trim() ?? '';
  if (trimmed.isEmpty) return true;
  final file = File(filePath);
  if (!await file.exists()) return false;
  final ok = await AppUpdateSecurity.verifyStreamSha256(
    byteStream: file.openRead(),
    expectedSha256Hex: trimmed,
    allowMissingExpected: false,
  );
  if (!ok) {
    await file.delete().catchError((_) => file);
  }
  return ok;
}

class _RangeUnsupportedException implements Exception {
  const _RangeUnsupportedException();
}

class _ProbeResult {
  const _ProbeResult({
    required this.finalUrl,
    required this.supportsRanges,
    required this.totalBytes,
    this.etag,
    this.openSingleResponse,
  });

  final String finalUrl;
  final bool supportsRanges;
  final int totalBytes;
  final String? etag;
  final HttpClientResponse? openSingleResponse;
}

class _ChunkRange {
  _ChunkRange({
    required this.index,
    required this.start,
    required this.current,
    required this.end,
  });

  final int index;
  final int start;
  int current;
  final int end;

  bool get isComplete => current > end;
  int get downloadedBytes => (current - start).clamp(0, end - start + 1);

  Map<String, dynamic> toJson() => {
        'index': index,
        'start': start,
        'current': current,
        'end': end,
      };
}

/// Serializes positional writes onto a single [RandomAccessFile] so concurrent
/// chunk workers can safely write disjoint byte ranges without interleaving
/// `setPosition` and `writeFrom`.
class _PositionalFileWriter {
  _PositionalFileWriter(this._raf);

  final RandomAccessFile _raf;
  Future<void> _chain = Future<void>.value();

  Future<void> writeAt(int offset, Uint8List data) {
    final completer = Completer<void>();
    _chain = _chain.then((_) async {
      try {
        await _raf.setPosition(offset);
        await _raf.writeFrom(data);
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> flush() async {
    await _chain;
    await _raf.flush();
  }

  Future<void> close() async {
    await _chain;
    await _raf.flush();
    await _raf.close();
  }
}

/// High-speed Dart `HttpClient` update transport featuring:
/// - Strict HTTPS & GitHub host validation on every redirect hop
/// - Parallel multi-connection HTTP Range chunked downloads (default 4 streams
///   when server supports `206` / byte ranges and file >= 4 MB)
/// - Sidecar `.chunks.json` persistence for zero-waste Pause & Resume
/// - 256 KB buffered disk I/O and `Accept-Encoding: identity`
/// - Automatic single-stream fallback when `Range` is unsupported or file < 4 MB
class IoUpdateTransport implements AppUpdateTransport {
  IoUpdateTransport({
    @visibleForTesting bool Function(String url)? apkUrlValidator,
    @visibleForTesting bool Function(String url)? metadataUrlValidator,
    @visibleForTesting Future<Directory> Function()? tempDirectoryProvider,
    @visibleForTesting this.parallelThresholdBytes = defaultParallelThresholdBytes,
    @visibleForTesting this.maxConnections = defaultMaxConnections,
    @visibleForTesting this.ioBufferBytes = defaultIoBufferBytes,
  })  : _apkUrlValidator =
            apkUrlValidator ?? AppUpdateSecurity.isAllowedApkDownloadUrl,
        _metadataUrlValidator =
            metadataUrlValidator ?? AppUpdateSecurity.isAllowedMetadataUrl,
        _tempDirectoryProvider =
            tempDirectoryProvider ?? getTemporaryDirectory;

  static const int defaultParallelThresholdBytes = 4 * 1024 * 1024;
  static const int defaultMaxConnections = 4;
  static const int defaultIoBufferBytes = 256 * 1024;
  static const int _maxMetadataBytes = 512 * 1024;
  static const int _maxRedirects = 5;
  static const int _maxChunkRetries = 3;
  static const Duration _progressInterval = Duration(milliseconds: 120);
  static const Duration _checkpointInterval = Duration(milliseconds: 1000);
  static final RegExp _contentRangeRegex =
      RegExp(r'^bytes\s+(\d+)-(\d+)/(\d+|\*)$', caseSensitive: false);

  final bool Function(String url) _apkUrlValidator;
  final bool Function(String url) _metadataUrlValidator;
  final Future<Directory> Function() _tempDirectoryProvider;
  final int parallelThresholdBytes;
  final int maxConnections;
  final int ioBufferBytes;

  @override
  Future<String?> fetchText(String url) async {
    if (!_metadataUrlValidator(url)) {
      return null;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'OHPlayer-Updater';
    try {
      var currentUrl = url;
      HttpClientResponse? response;
      for (var hop = 0; hop <= _maxRedirects; hop++) {
        if (!_metadataUrlValidator(currentUrl)) {
          return null;
        }
        final request = await client.getUrl(Uri.parse(currentUrl));
        request.followRedirects = false;
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/json, text/plain, */*',
        );
        final res = await request.close();
        if (_isRedirectStatus(res.statusCode)) {
          final location = res.headers.value(HttpHeaders.locationHeader);
          await res.drain<void>();
          if (location == null || location.isEmpty) return null;
          currentUrl = Uri.parse(currentUrl).resolve(location).toString();
          continue;
        }
        response = res;
        break;
      }
      if (response == null || response.statusCode != HttpStatus.ok) {
        if (response != null) await response.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
        if (builder.length > _maxMetadataBytes) {
          return null;
        }
      }
      return utf8.decode(builder.takeBytes(), allowMalformed: true);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  }) async {
    if (!_apkUrlValidator(url)) {
      throw const HttpException('Blocked untrusted update download URL.');
    }

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final tempDir = await _tempDirectoryProvider();
    final updatesDir = Directory('${tempDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    final partFile = File('${updatesDir.path}/$safeName.part');
    final chunksFile = File('${updatesDir.path}/$safeName.chunks.json');
    final targetFile = File('${updatesDir.path}/$safeName');

    if (resumeFromBytes <= 0) {
      await _deleteIfExists(partFile);
      await _deleteIfExists(chunksFile);
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 30)
      ..maxConnectionsPerHost = math.max(maxConnections + 2, 6)
      ..autoUncompress = false
      ..userAgent = 'OHPlayer-Updater';

    var paused = false;
    try {
      final probe = await _resolveAndProbe(client, url);
      final canParallel = probe.supportsRanges &&
          probe.totalBytes >= parallelThresholdBytes &&
          maxConnections > 1;

      if (canParallel) {
        try {
          await _downloadParallel(
            client: client,
            originalUrl: url,
            resolvedUrl: probe.finalUrl,
            etag: probe.etag,
            totalBytes: probe.totalBytes,
            partFile: partFile,
            chunksFile: chunksFile,
            resumeFromBytes: resumeFromBytes,
            onProgress: onProgress,
            isCancelled: isCancelled,
            isPaused: isPaused,
          );
        } on _RangeUnsupportedException {
          await _deleteIfExists(partFile);
          await _deleteIfExists(chunksFile);
          final fallbackClient = HttpClient()
            ..connectionTimeout = const Duration(seconds: 15)
            ..idleTimeout = const Duration(seconds: 30)
            ..autoUncompress = false
            ..userAgent = 'OHPlayer-Updater';
          try {
            await _downloadSingleStream(
              client: fallbackClient,
              url: url,
              openResponse: null,
              partFile: partFile,
              chunksFile: chunksFile,
              resumeFromBytes: 0,
              onProgress: onProgress,
              isCancelled: isCancelled,
              isPaused: isPaused,
            );
          } finally {
            fallbackClient.close(force: true);
          }
        }
      } else {
        await _deleteIfExists(chunksFile);
        await _downloadSingleStream(
          client: client,
          url: url,
          openResponse: resumeFromBytes > 0 ? null : probe.openSingleResponse,
          partFile: partFile,
          chunksFile: chunksFile,
          resumeFromBytes: resumeFromBytes,
          onProgress: onProgress,
          isCancelled: isCancelled,
          isPaused: isPaused,
        );
        // If we skipped the open response because we needed Range resume, drain it.
        if (resumeFromBytes > 0 && probe.openSingleResponse != null) {
          unawaited(
            probe.openSingleResponse!.drain<void>().catchError((_) {}),
          );
        }
      }

      if (isCancelled()) {
        throw const AppUpdateCancelledException();
      }

      // Clean up older APKs and chunk sidecars in cache/updates/
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path != targetFile.path) {
          final lower = entity.path.toLowerCase();
          if (lower.endsWith('.apk') ||
              lower.endsWith('.chunks.json') ||
              lower.endsWith('.chunks.json.tmp')) {
            await entity.delete().catchError((_) => entity);
          }
        }
      }
      await _deleteIfExists(chunksFile);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);
      return targetFile.path;
    } on AppUpdatePausedException {
      paused = true;
      rethrow;
    } catch (_) {
      if (!paused) {
        await _deleteIfExists(partFile);
        await _deleteIfExists(chunksFile);
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<_ProbeResult> _resolveAndProbe(
    HttpClient client,
    String initialUrl,
  ) async {
    var currentUrl = initialUrl;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!_apkUrlValidator(currentUrl)) {
        throw const HttpException('Blocked untrusted update download URL.');
      }
      final request = await client.getUrl(Uri.parse(currentUrl));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');

      final res = await request.close();
      if (_isRedirectStatus(res.statusCode)) {
        final location = res.headers.value(HttpHeaders.locationHeader);
        await res.drain<void>();
        if (location == null || location.isEmpty) {
          throw const HttpException('Redirect missing Location header.');
        }
        currentUrl = Uri.parse(currentUrl).resolve(location).toString();
        continue;
      }

      final etag = res.headers.value(HttpHeaders.etagHeader)?.trim();

      if (res.statusCode == HttpStatus.partialContent) {
        final total = _parseTotalFromContentRange(
          res.headers.value(HttpHeaders.contentRangeHeader),
        );
        await res.drain<void>();
        return _ProbeResult(
          finalUrl: currentUrl,
          supportsRanges: total > 0,
          totalBytes: total > 0 ? total : 0,
          etag: etag,
        );
      }

      if (res.statusCode == HttpStatus.ok) {
        final total = res.contentLength > 0 ? res.contentLength : 0;
        return _ProbeResult(
          finalUrl: currentUrl,
          supportsRanges: false,
          totalBytes: total,
          etag: etag,
          openSingleResponse: res,
        );
      }

      if (res.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
        await res.drain<void>();
        return _ProbeResult(
          finalUrl: currentUrl,
          supportsRanges: false,
          totalBytes: 0,
          etag: etag,
        );
      }

      final code = res.statusCode;
      await res.drain<void>();
      throw HttpException('Update probe failed with HTTP $code.');
    }
    throw const HttpException('Too many redirects while probing update URL.');
  }

  Future<void> _downloadParallel({
    required HttpClient client,
    required String originalUrl,
    required String resolvedUrl,
    required String? etag,
    required int totalBytes,
    required File partFile,
    required File chunksFile,
    required int resumeFromBytes,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    required bool Function()? isPaused,
  }) async {
    List<_ChunkRange>? chunks;
    var openingExistingFile = false;

    if (resumeFromBytes > 0) {
      chunks = await _loadChunkPlanIfValid(
        chunksFile: chunksFile,
        partFile: partFile,
        expectedUrl: originalUrl,
        expectedTotalBytes: totalBytes,
        expectedEtag: etag,
      );
      if (chunks != null) {
        openingExistingFile = true;
      }
    }

    chunks ??= _createFreshChunks(totalBytes, maxConnections);

    final RandomAccessFile raf;
    if (openingExistingFile) {
      raf = await partFile.open(mode: FileMode.append);
    } else {
      await _deleteIfExists(partFile);
      raf = await partFile.open(mode: FileMode.write);
      await raf.truncate(totalBytes);
      await _saveChunkPlanAtomically(
        chunksFile: chunksFile,
        url: originalUrl,
        totalBytes: totalBytes,
        etag: etag,
        chunks: chunks,
      );
    }

    final writer = _PositionalFileWriter(raf);
    var totalReceived =
        chunks.fold<int>(0, (sum, c) => sum + c.downloadedBytes);
    var lastProgressAt = DateTime.fromMillisecondsSinceEpoch(0);
    var lastCheckpointAt = DateTime.now();
    var savingCheckpoint = false;
    var activeUrl = resolvedUrl;
    var aborted = false;
    var sawRangeUnsupported = false;
    final activeAborters = <void Function()>{};
    Object? firstError;
    StackTrace? firstStackTrace;

    void abortAllWorkers() {
      aborted = true;
      for (final abort in activeAborters.toList()) {
        abort();
      }
      activeAborters.clear();
      client.close(force: true);
    }

    void maybeEmitProgress({bool force = false}) {
      final now = DateTime.now();
      if (force || now.difference(lastProgressAt) >= _progressInterval) {
        lastProgressAt = now;
        onProgress(totalReceived.clamp(0, totalBytes), totalBytes);
      }
    }

    Future<void> maybeSaveCheckpoint() async {
      if (savingCheckpoint) return;
      final now = DateTime.now();
      if (now.difference(lastCheckpointAt) >= _checkpointInterval) {
        savingCheckpoint = true;
        lastCheckpointAt = now;
        try {
          await _saveChunkPlanAtomically(
            chunksFile: chunksFile,
            url: originalUrl,
            totalBytes: totalBytes,
            etag: etag,
            chunks: chunks!,
          );
        } finally {
          savingCheckpoint = false;
        }
      }
    }

    Future<void> runChunkWorker(_ChunkRange chunk) async {
      var attempt = 0;
      while (!chunk.isComplete) {
        if (aborted || isCancelled() || (isPaused != null && isPaused())) {
          return;
        }
        final startOffset = chunk.current;
        if (startOffset > chunk.end) return;

        HttpClientResponse? res;
        try {
          res = await _openValidatedRangeRequest(
            client: client,
            initialUrl: activeUrl,
            rangeStart: startOffset,
            rangeEnd: chunk.end,
          );

          if (res.statusCode == HttpStatus.ok) {
            sawRangeUnsupported = true;
            abortAllWorkers();
            return;
          }

          if (res.statusCode == HttpStatus.forbidden ||
              res.statusCode == HttpStatus.notFound ||
              res.statusCode == HttpStatus.gone) {
            await res.drain<void>();
            final refreshed = await _resolveAndProbe(client, originalUrl);
            if (refreshed.openSingleResponse != null) {
              await refreshed.openSingleResponse!.drain<void>();
            }
            activeUrl = refreshed.finalUrl;
            throw HttpException('CDN URL expired (HTTP ${res.statusCode})');
          }

          if (res.statusCode != HttpStatus.partialContent) {
            final code = res.statusCode;
            await res.drain<void>();
            throw HttpException('Chunk ${chunk.index} failed with HTTP $code');
          }

          _validateContentRangeHeader(
            header: res.headers.value(HttpHeaders.contentRangeHeader),
            expectedStart: startOffset,
            expectedTotal: totalBytes,
          );

          final buffer = BytesBuilder(copy: false);
          var writePos = startOffset;

          Future<void> flushBuffer() async {
            if (buffer.isEmpty) return;
            final data = buffer.takeBytes();
            await writer.writeAt(writePos, data);
            writePos += data.length;
            chunk.current = writePos;
            totalReceived += data.length;
            maybeEmitProgress();
            await maybeSaveCheckpoint();
          }

          await _readStreamUntilDone(
            res: res,
            activeAborters: activeAborters,
            onPacket: (packet) async {
              if (aborted || isCancelled() || (isPaused != null && isPaused())) {
                await flushBuffer();
                abortAllWorkers();
                return false;
              }
              final remaining = chunk.end - writePos - buffer.length + 1;
              if (remaining <= 0) return false;
              if (packet.length <= remaining) {
                buffer.add(packet);
              } else {
                buffer.add(packet.sublist(0, remaining));
              }
              if (buffer.length >= ioBufferBytes) {
                await flushBuffer();
                if (aborted ||
                    isCancelled() ||
                    (isPaused != null && isPaused())) {
                  abortAllWorkers();
                  return false;
                }
              }
              return true;
            },
          );

          await flushBuffer();

          if (aborted || isCancelled() || (isPaused != null && isPaused())) {
            abortAllWorkers();
            return;
          }
          if (chunk.isComplete) return;
          throw HttpException(
            'Premature EOF on chunk ${chunk.index} at ${chunk.current}/${chunk.end}',
          );
        } catch (e, st) {
          if (aborted || isCancelled() || (isPaused != null && isPaused())) {
            return;
          }
          if (e is HttpException &&
              e.message.contains('Blocked untrusted')) {
            firstError ??= e;
            firstStackTrace ??= st;
            aborted = true;
            return;
          }
          attempt++;
          if (attempt > _maxChunkRetries) {
            firstError ??= e;
            firstStackTrace ??= st;
            aborted = true;
            return;
          }
          final delayMs = math.min(4000, 250 * (1 << (attempt - 1)));
          await Future<void>.delayed(Duration(milliseconds: delayMs));
        }
      }
    }

    try {
      final pending = chunks.where((c) => !c.isComplete).toList();
      if (pending.isNotEmpty) {
        maybeEmitProgress(force: true);
        await Future.wait(pending.map(runChunkWorker));
      }
      await writer.flush();
    } finally {
      await writer.close();
    }

    if (sawRangeUnsupported) {
      throw const _RangeUnsupportedException();
    }
    if (isCancelled()) {
      throw const AppUpdateCancelledException();
    }
    final allComplete =
        chunks.every((c) => c.isComplete) && await partFile.length() == totalBytes;
    if (allComplete) {
      maybeEmitProgress(force: true);
      return;
    }
    if (isPaused != null && isPaused()) {
      await _saveChunkPlanAtomically(
        chunksFile: chunksFile,
        url: originalUrl,
        totalBytes: totalBytes,
        etag: etag,
        chunks: chunks,
      );
      throw AppUpdatePausedException(
        downloadedBytes: totalReceived.clamp(0, totalBytes),
        totalBytes: totalBytes,
      );
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStackTrace ?? StackTrace.current);
    }
    throw const HttpException('Parallel update download incomplete.');
  }

  Future<void> _downloadSingleStream({
    required HttpClient client,
    required String url,
    required HttpClientResponse? openResponse,
    required File partFile,
    required File chunksFile,
    required int resumeFromBytes,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    required bool Function()? isPaused,
  }) async {
    await _deleteIfExists(chunksFile);

    var existingBytes = 0;
    if (openResponse == null && resumeFromBytes > 0 && await partFile.exists()) {
      existingBytes = await partFile.length();
    } else if (openResponse == null &&
        resumeFromBytes <= 0 &&
        await partFile.exists()) {
      await partFile.delete().catchError((_) => partFile);
    }

    HttpClientResponse? response = openResponse;
    if (response == null) {
      var currentUrl = url;
      for (var hop = 0; hop <= _maxRedirects; hop++) {
        if (!_apkUrlValidator(currentUrl)) {
          throw const HttpException('Blocked untrusted update download URL.');
        }
        final request = await client.getUrl(Uri.parse(currentUrl));
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        request.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
        if (existingBytes > 0) {
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingBytes-');
        }
        final res = await request.close();
        if (_isRedirectStatus(res.statusCode)) {
          final location = res.headers.value(HttpHeaders.locationHeader);
          await res.drain<void>();
          if (location == null || location.isEmpty) {
            throw const HttpException('Redirect missing Location header.');
          }
          currentUrl = Uri.parse(currentUrl).resolve(location).toString();
          continue;
        }
        response = res;
        break;
      }
    }

    if (response == null ||
        (response.statusCode != HttpStatus.ok &&
            response.statusCode != HttpStatus.partialContent)) {
      final code = response?.statusCode ?? 0;
      if (response != null) await response.drain<void>();
      throw HttpException('Update download failed with HTTP $code.');
    }

    final isPartial = response.statusCode == HttpStatus.partialContent;
    if (!isPartial && existingBytes > 0) {
      existingBytes = 0;
    }
    final contentLen = response.contentLength;
    final total = contentLen > 0
        ? (isPartial ? existingBytes + contentLen : contentLen)
        : 0;
    var received = existingBytes;
    var lastProgressAt = DateTime.fromMillisecondsSinceEpoch(0);
    final buffer = BytesBuilder(copy: false);

    final sink = partFile.openWrite(
      mode: isPartial ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk in response) {
        if (isCancelled()) {
          client.close(force: true);
          throw const AppUpdateCancelledException();
        }
        if (isPaused != null && isPaused()) {
          if (buffer.isNotEmpty) {
            sink.add(buffer.takeBytes());
          }
          await sink.flush();
          if (total <= 0 || received < total) {
            client.close(force: true);
            throw AppUpdatePausedException(
              downloadedBytes: received,
              totalBytes: total,
            );
          }
          break;
        }
        buffer.add(chunk);
        received += chunk.length;
        if (buffer.length >= ioBufferBytes) {
          sink.add(buffer.takeBytes());
        }
        final now = DateTime.now();
        if (now.difference(lastProgressAt) >= _progressInterval) {
          lastProgressAt = now;
          onProgress(received, total);
        }
      }
      if (buffer.isNotEmpty) {
        sink.add(buffer.takeBytes());
      }
      await sink.flush();
      if (total > 0 && received < total) {
        throw HttpException(
          'Truncated single-stream update download: received $received of $total bytes.',
        );
      }
      onProgress(received, total > 0 ? total : received);
    } finally {
      await sink.close();
    }
  }

  Future<void> _readStreamUntilDone({
    required HttpClientResponse res,
    required Future<bool> Function(List<int> packet) onPacket,
    required Set<void Function()> activeAborters,
  }) {
    final completer = Completer<void>();
    late StreamSubscription<List<int>> sub;

    void abort() {
      if (!completer.isCompleted) {
        completer.complete();
      }
      unawaited(sub.cancel().catchError((_) {}));
    }

    activeAborters.add(abort);
    sub = res.listen(
      (packet) {
        if (completer.isCompleted) return;
        sub.pause();
        onPacket(packet).then((shouldContinue) {
          if (!shouldContinue) {
            abort();
          } else if (!completer.isCompleted) {
            sub.resume();
          }
        }).catchError((Object e, StackTrace st) {
          if (!completer.isCompleted) {
            completer.completeError(e, st);
          }
          unawaited(sub.cancel().catchError((_) {}));
        });
      },
      onError: (Object e, StackTrace st) {
        if (!completer.isCompleted) {
          completer.completeError(e, st);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      cancelOnError: true,
    );

    return completer.future.whenComplete(() {
      activeAborters.remove(abort);
    });
  }

  Future<HttpClientResponse> _openValidatedRangeRequest({
    required HttpClient client,
    required String initialUrl,
    required int rangeStart,
    required int rangeEnd,
  }) async {
    var currentUrl = initialUrl;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!_apkUrlValidator(currentUrl)) {
        throw const HttpException('Blocked untrusted update download URL.');
      }
      final request = await client.getUrl(Uri.parse(currentUrl));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
      request.headers.set(
        HttpHeaders.rangeHeader,
        'bytes=$rangeStart-$rangeEnd',
      );
      final res = await request.close();
      if (_isRedirectStatus(res.statusCode)) {
        final location = res.headers.value(HttpHeaders.locationHeader);
        await res.drain<void>();
        if (location == null || location.isEmpty) {
          throw const HttpException('Redirect missing Location header.');
        }
        currentUrl = Uri.parse(currentUrl).resolve(location).toString();
        continue;
      }
      return res;
    }
    throw const HttpException('Too many redirects on range request.');
  }

  List<_ChunkRange> _createFreshChunks(int totalBytes, int count) {
    final safeCount = count.clamp(1, totalBytes);
    final chunkSize = totalBytes ~/ safeCount;
    return List<_ChunkRange>.generate(safeCount, (i) {
      final start = i * chunkSize;
      final end = (i == safeCount - 1) ? totalBytes - 1 : (start + chunkSize - 1);
      return _ChunkRange(index: i, start: start, current: start, end: end);
    });
  }

  Future<List<_ChunkRange>?> _loadChunkPlanIfValid({
    required File chunksFile,
    required File partFile,
    required String expectedUrl,
    required int expectedTotalBytes,
    required String? expectedEtag,
  }) async {
    if (!await chunksFile.exists() || !await partFile.exists()) return null;
    if (await partFile.length() != expectedTotalBytes) return null;
    try {
      final decoded = jsonDecode(await chunksFile.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['url']?.toString() != expectedUrl) return null;
      if ((decoded['totalBytes'] as num?)?.toInt() != expectedTotalBytes) {
        return null;
      }
      final savedEtag = decoded['etag']?.toString().trim();
      if (savedEtag != null &&
          savedEtag.isNotEmpty &&
          expectedEtag != null &&
          expectedEtag.isNotEmpty &&
          savedEtag != expectedEtag) {
        return null;
      }
      final rawChunks = decoded['chunks'];
      if (rawChunks is! List || rawChunks.isEmpty) return null;
      final parsed = <_ChunkRange>[];
      for (var i = 0; i < rawChunks.length; i++) {
        final item = rawChunks[i];
        if (item is! Map) return null;
        final start = (item['start'] as num?)?.toInt();
        final current = (item['current'] as num?)?.toInt();
        final end = (item['end'] as num?)?.toInt();
        if (start == null ||
            current == null ||
            end == null ||
            start < 0 ||
            end < start ||
            current < start ||
            current > end + 1) {
          return null;
        }
        parsed.add(
          _ChunkRange(index: i, start: start, current: current, end: end),
        );
      }
      parsed.sort((a, b) => a.start.compareTo(b.start));
      if (parsed.first.start != 0 || parsed.last.end != expectedTotalBytes - 1) {
        return null;
      }
      for (var i = 0; i < parsed.length - 1; i++) {
        if (parsed[i].end + 1 != parsed[i + 1].start) return null;
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveChunkPlanAtomically({
    required File chunksFile,
    required String url,
    required int totalBytes,
    required String? etag,
    required List<_ChunkRange> chunks,
  }) async {
    try {
      final payload = jsonEncode({
        'url': url,
        'totalBytes': totalBytes,
        if (etag != null && etag.isNotEmpty) 'etag': etag,
        'chunks': chunks.map((c) => c.toJson()).toList(),
      });
      final tmp = File('${chunksFile.path}.tmp');
      await tmp.writeAsString(payload, flush: true);
      if (await chunksFile.exists()) {
        await chunksFile.delete().catchError((_) => chunksFile);
      }
      await tmp.rename(chunksFile.path);
    } catch (_) {
      // Non-fatal sidecar save failure
    }
  }

  void _validateContentRangeHeader({
    required String? header,
    required int expectedStart,
    required int expectedTotal,
  }) {
    if (header == null || header.trim().isEmpty) return;
    final match = _contentRangeRegex.firstMatch(header.trim());
    if (match == null) return;
    final respStart = int.tryParse(match.group(1)!);
    final respTotal = int.tryParse(match.group(3)!);
    if (respStart != null && respStart != expectedStart) {
      throw HttpException(
        'Mismatched Content-Range start: expected $expectedStart, got $respStart',
      );
    }
    if (respTotal != null && expectedTotal > 0 && respTotal != expectedTotal) {
      throw HttpException(
        'Mismatched Content-Range total: expected $expectedTotal, got $respTotal',
      );
    }
  }

  int _parseTotalFromContentRange(String? header) {
    if (header == null || header.trim().isEmpty) return 0;
    final match = _contentRangeRegex.firstMatch(header.trim());
    if (match == null) return 0;
    return int.tryParse(match.group(3)!) ?? 0;
  }

  bool _isRedirectStatus(int code) {
    return code == HttpStatus.movedPermanently ||
        code == HttpStatus.found ||
        code == HttpStatus.seeOther ||
        code == HttpStatus.temporaryRedirect ||
        code == HttpStatus.permanentRedirect;
  }

  Future<void> _deleteIfExists(File file) async {
    if (await file.exists()) {
      await file.delete().catchError((_) => file);
    }
  }
}
