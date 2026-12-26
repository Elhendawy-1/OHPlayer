import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../core/security/app_update_security.dart';

class AppUpdateCancelledException implements Exception {
  const AppUpdateCancelledException();
}

class AppUpdatePausedException implements Exception {
  const AppUpdatePausedException({
    required this.downloadedBytes,
    required this.totalBytes,
  });

  final int downloadedBytes;
  final int totalBytes;
}

class AppUpdateInsufficientStorageException implements Exception {
  const AppUpdateInsufficientStorageException({
    this.requiredBytes = 0,
    this.availableBytes = 0,
  });

  final int requiredBytes;
  final int availableBytes;
}

abstract class AppUpdateTransport {
  Future<String?> fetchText(String url);

  Future<String> downloadApk({
    required String url,
    required String fileName,
    required void Function(int received, int total) onProgress,
    required bool Function() isCancelled,
    bool Function()? isPaused,
    int resumeFromBytes = 0,
  });
}

AppUpdateTransport createPlatformUpdateTransport() => _IoUpdateTransport();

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

class _IoUpdateTransport implements AppUpdateTransport {
  static const int _maxMetadataBytes = 512 * 1024;
  static const int _maxRedirects = 5;

  @override
  Future<String?> fetchText(String url) async {
    if (!AppUpdateSecurity.isAllowedMetadataUrl(url)) {
      return null;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'OHPlayer-Updater';
    try {
      var currentUrl = url;
      HttpClientResponse? response;
      for (var hop = 0; hop <= _maxRedirects; hop++) {
        if (!AppUpdateSecurity.isAllowedMetadataUrl(currentUrl)) {
          return null;
        }
        final request = await client.getUrl(Uri.parse(currentUrl));
        request.followRedirects = false;
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/json, text/plain, */*',
        );
        final res = await request.close();
        if (res.statusCode == HttpStatus.movedPermanently ||
            res.statusCode == HttpStatus.found ||
            res.statusCode == HttpStatus.seeOther ||
            res.statusCode == HttpStatus.temporaryRedirect ||
            res.statusCode == HttpStatus.permanentRedirect) {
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
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory('${tempDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    final partFile = File('${updatesDir.path}/$safeName.part');
    final targetFile = File('${updatesDir.path}/$safeName');

    var existingBytes = 0;
    if (resumeFromBytes > 0 && await partFile.exists()) {
      existingBytes = await partFile.length();
    } else if (await partFile.exists() && resumeFromBytes <= 0) {
      await partFile.delete().catchError((_) => partFile);
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'OHPlayer-Updater';

    var paused = false;
    try {
      var currentUrl = url;
      HttpClientResponse? response;
      for (var hop = 0; hop <= _maxRedirects; hop++) {
        if (!AppUpdateSecurity.isAllowedApkDownloadUrl(currentUrl)) {
          throw const HttpException('Blocked untrusted update download URL.');
        }
        final request = await client.getUrl(Uri.parse(currentUrl));
        request.followRedirects = false;
        if (existingBytes > 0) {
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingBytes-');
        }
        final res = await request.close();
        if (res.statusCode == HttpStatus.movedPermanently ||
            res.statusCode == HttpStatus.found ||
            res.statusCode == HttpStatus.seeOther ||
            res.statusCode == HttpStatus.temporaryRedirect ||
            res.statusCode == HttpStatus.permanentRedirect) {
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
      final sink = partFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );
      try {
        await for (final chunk in response) {
          if (isCancelled()) {
            throw const AppUpdateCancelledException();
          }
          if (isPaused != null && isPaused()) {
            paused = true;
            await sink.flush();
            throw AppUpdatePausedException(
              downloadedBytes: received,
              totalBytes: total,
            );
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (isCancelled()) {
        throw const AppUpdateCancelledException();
      }

      // Clean up older APKs in cache/updates/
      await for (final entity in updatesDir.list()) {
        if (entity is File &&
            entity.path.toLowerCase().endsWith('.apk') &&
            entity.path != targetFile.path) {
          await entity.delete().catchError((_) => entity);
        }
      }
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);
      return targetFile.path;
    } catch (_) {
      if (!paused && await partFile.exists()) {
        await partFile.delete().catchError((_) => partFile);
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }
}
