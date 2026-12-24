/// Strict read-only HTTPS allowlist and SemVer helpers for GitHub updates.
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

  static const Set<String> _allowedAssetCdnHosts = {
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'github-releases.githubusercontent.com',
  };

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
    if (host == 'github.com') {
      final path = uri.path;
      return path.startsWith('/$repoOwner/$repoName/releases/download/') &&
          path.toLowerCase().endsWith('.apk');
    }
    return _allowedAssetCdnHosts.contains(host);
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
