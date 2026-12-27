import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'vault_pin_crypto.dart';

/// Strict read-only HTTPS allowlist, SemVer, and optional SHA-256 verification
/// helpers for GitHub updates.
///
/// Media playback stays 100% offline/local. Only these exact GitHub hosts are
/// permitted when checking for or downloading signed OH Player APK updates.
abstract final class AppUpdateSecurity {
  static const String repoOwner = 'Elhendawy-1';
  static const String repoName = 'OHPlayer';

  static const String manifestUrl =
      'https://raw.githubusercontent.com/Elhendawy-1/OHPlayer/main/update.json';
  static const String pagesManifestUrl =
      'https://elhendawy-1.github.io/OHPlayer/update.json';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/Elhendawy-1/OHPlayer/releases/latest';
  static const String latestReleasePageUrl =
      'https://github.com/Elhendawy-1/OHPlayer/releases/latest';

  static const Set<String> allowedAssetCdnHosts = {
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'github-releases.githubusercontent.com',
  };

  static final RegExp _sha256HexPattern = RegExp(r'^[0-9a-fA-F]{64}$');

  static bool isAllowedMetadataUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (_hasControlChars(trimmed)) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    return trimmed == manifestUrl ||
        trimmed == pagesManifestUrl ||
        trimmed == latestReleaseApiUrl;
  }

  static bool isAllowedApkDownloadUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (_hasControlChars(trimmed)) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    final path = uri.path;
    if (host == 'github.com') {
      return path.startsWith('/$repoOwner/$repoName/releases/download/') &&
          path.toLowerCase().endsWith('.apk');
    }
    if (host == 'raw.githubusercontent.com') {
      return path.startsWith('/$repoOwner/$repoName/') &&
          path.toLowerCase().endsWith('.apk');
    }
    return allowedAssetCdnHosts.contains(host);
  }

  /// Validates an HTTPS URL before opening it in the system browser for
  /// manual APK download. Permits verified APK release URLs and official
  /// OH Player GitHub release pages only.
  static bool isAllowedBrowserUpdateUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (_hasControlChars(trimmed)) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (isAllowedApkDownloadUrl(trimmed)) return true;
    final host = uri.host.toLowerCase();
    if (host == 'github.com') {
      final path = uri.path;
      return path == '/$repoOwner/$repoName/releases' ||
          path == '/$repoOwner/$repoName/releases/latest' ||
          path.startsWith('/$repoOwner/$repoName/releases/tag/');
    }
    return false;
  }

  /// Returns `true` if [raw] is a valid 64-character hexadecimal SHA-256 hash.
  static bool isValidSha256Hex(String? raw) {
    if (raw == null) return false;
    return _sha256HexPattern.hasMatch(raw.trim());
  }

  /// Computes lowercase hexadecimal SHA-256 digest for [bytes].
  static Future<String> computeSha256Hex(List<int> bytes) async {
    final digest = await Sha256().hash(bytes);
    return _bytesToLowerHex(digest.bytes);
  }

  /// Computes lowercase hexadecimal SHA-256 digest from a streamed source
  /// (suitable for large APK files without buffering everything into RAM).
  static Future<String> computeSha256HexStream(
    Stream<List<int>> byteStream,
  ) async {
    final sink = Sha256().newHashSink();
    await for (final chunk in byteStream) {
      sink.add(chunk);
    }
    sink.close();
    final digest = await sink.hash();
    return _bytesToLowerHex(digest.bytes);
  }

  /// Verifies [bytes] against optional [expectedSha256Hex] using constant-time
  /// comparison. When [expectedSha256Hex] is absent/empty, returns
  /// [allowMissingExpected] (defaults to `true` for optional verification).
  static Future<bool> verifyBytesSha256({
    required List<int> bytes,
    required String? expectedSha256Hex,
    bool allowMissingExpected = true,
  }) async {
    final normalizedExpected = expectedSha256Hex?.trim().toLowerCase() ?? '';
    if (normalizedExpected.isEmpty) return allowMissingExpected;
    if (!isValidSha256Hex(normalizedExpected)) return false;
    final actualHex = await computeSha256Hex(bytes);
    return VaultPinCrypto.constantTimeEquals(
      utf8.encode(actualHex),
      utf8.encode(normalizedExpected),
    );
  }

  /// Streamed variant of [verifyBytesSha256] for downloaded APK files on disk.
  static Future<bool> verifyStreamSha256({
    required Stream<List<int>> byteStream,
    required String? expectedSha256Hex,
    bool allowMissingExpected = true,
  }) async {
    final normalizedExpected = expectedSha256Hex?.trim().toLowerCase() ?? '';
    if (normalizedExpected.isEmpty) return allowMissingExpected;
    if (!isValidSha256Hex(normalizedExpected)) return false;
    final actualHex = await computeSha256HexStream(byteStream);
    return VaultPinCrypto.constantTimeEquals(
      utf8.encode(actualHex),
      utf8.encode(normalizedExpected),
    );
  }

  static String _bytesToLowerHex(List<int> bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      buf.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  /// Compares two semantic version strings (e.g. `2.5.0` vs `v2.4.0+6`).
  /// Returns `> 0` if `a > b`, `0` if equal, `< 0` if `a < b`.
  static int compareSemVer(String a, String b) {
    final pa = _parseSemVer(a);
    final pb = _parseSemVer(b);
    for (var i = 0; i < 3; i++) {
      final diff = pa[i] - pb[i];
      if (diff != 0) return diff;
    }
    return 0;
  }

  static List<int> _parseSemVer(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1);
    }
    final cut = s.indexOf(RegExp(r'[-+]'));
    if (cut >= 0) {
      s = s.substring(0, cut);
    }
    final parts = s.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i].trim()) ?? 0) : 0,
    );
  }

  static bool detectUrgentFromReleaseText(String title, String body) {
    final combined = '$title\n$body'.toLowerCase();
    return combined.contains('[urgent]') ||
        combined.contains('[critical]') ||
        combined.contains('[important]') ||
        combined.contains('تحديث ضروري') ||
        combined.contains('تحديث هام');
  }

  static bool _hasControlChars(String raw) {
    for (var i = 0; i < raw.length; i++) {
      final c = raw.codeUnitAt(i);
      if (c <= 0x1F || c == 0x7F) return true;
    }
    return false;
  }
}
