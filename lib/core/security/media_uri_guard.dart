/// Strict local-only URI and path allowlist guard.
///
/// Enforces OH Player's 100% offline contract by blocking network protocols,
/// dangerous `libmpv` pseudo-protocols, self-FileProvider loopback URIs, and
/// app-private Android storage paths before URIs reach the media engine or
/// platform channels.
abstract final class MediaUriGuard {
  MediaUriGuard._();

  static const Set<String> _allowedSchemes = {
    'content',
    'file',
    'ph',
    'qa',
  };

  static const Set<String> _blockedSchemes = {
    'http',
    'https',
    'rtsp',
    'rtsps',
    'rtmp',
    'rtmps',
    'ftp',
    'ftps',
    'edl',
    'lavfi',
    'av',
    'fd',
    'fdclose',
    'memory',
    'archive',
    'slice',
    'appending',
    'javascript',
    'data',
  };

  static final RegExp _windowsDrivePrefix = RegExp(r'^[a-zA-Z]:[\\/]');

  /// Strict canonical prefix for OH Player's dedicated incoming-share cache
  /// directory only (never databases/, files/, shared_prefs/, or other apps).
  static final RegExp _canonicalOpenInCachePath = RegExp(
    r'^/data/(?:data|user/\d+|user_de/\d+)/com\.ohplayer\.app(?:\.debug)?/cache/oh_open_in/[^/].*$',
  );

  static bool _hasControlChars(String raw) {
    for (var i = 0; i < raw.length; i++) {
      final code = raw.codeUnitAt(i);
      if (code <= 0x1F || code == 0x7F) return true;
    }
    return false;
  }

  static bool _hasTraversalSegment(String path) {
    final normalized = path.replaceAll('\\', '/').toLowerCase();
    return normalized.split('/').any(
          (segment) =>
              segment == '..' ||
              segment == '%2e%2e' ||
              segment == '.%2e' ||
              segment == '%2e.',
        );
  }

  static bool _isAllowedCanonicalOpenInCachePath(String normalizedLowerPath) {
    if (normalizedLowerPath.contains('//') || normalizedLowerPath.endsWith('/')) {
      return false;
    }
    return _canonicalOpenInCachePath.hasMatch(normalizedLowerPath);
  }

  static bool _isSelfFileProviderAuthority(String authority) {
    final lower = authority.trim().toLowerCase();
    if (lower.isEmpty) return false;
    return lower == 'com.ohplayer.app.fileprovider' ||
        lower == 'com.ohplayer.app.debug.fileprovider' ||
        lower.startsWith('com.ohplayer.app.');
  }

  static bool _isAppPrivateAndroidPath(String path) {
    final lower = path.replaceAll('\\', '/').toLowerCase();
    if (lower.startsWith('/data/data/') ||
        lower.startsWith('/data/user/') ||
        lower.startsWith('/data/user_de/')) {
      if (_isAllowedCanonicalOpenInCachePath(lower)) {
        return false;
      }
      return true;
    }
    return false;
  }

  /// Returns `true` only if [raw] is a safe, local-only playable URI or path.
  static bool isPlayableLocalUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) return false;

    final schemeMatch =
        RegExp(r'^([a-zA-Z][a-zA-Z0-9+.\-]*):').firstMatch(trimmed);
    if (schemeMatch != null && !_windowsDrivePrefix.hasMatch(trimmed)) {
      final scheme = schemeMatch.group(1)!.toLowerCase();
      if (_blockedSchemes.contains(scheme)) return false;
      if (!_allowedSchemes.contains(scheme)) return false;

      if (scheme == 'content') {
        if (_hasTraversalSegment(trimmed)) return false;
        final uri = Uri.tryParse(trimmed);
        if (uri == null) return false;
        final authority = uri.authority;
        final host = uri.host;
        if (authority.isEmpty && host.isEmpty) return false;
        if (_isSelfFileProviderAuthority(authority) ||
            _isSelfFileProviderAuthority(host)) {
          return false;
        }
        return true;
      }

      if (scheme == 'file') {
        // Check raw string BEFORE Uri.tryParse normalizes away `..` segments.
        if (_hasTraversalSegment(trimmed)) return false;
        final uri = Uri.tryParse(trimmed);
        if (uri == null) return false;
        final filePath = uri.path;
        if (filePath.isEmpty || _hasTraversalSegment(filePath)) return false;
        if (_isAppPrivateAndroidPath(filePath)) return false;
      }
      return true;
    }

    // Bare absolute filesystem path (Unix/Android/iOS or Windows drive).
    if (trimmed.startsWith('/') || _windowsDrivePrefix.hasMatch(trimmed)) {
      return isSafeExternalPath(trimmed);
    }

    return false;
  }

  /// Returns `true` if [raw] is a non-empty local path without control chars,
  /// `..` traversal segments, or Android app-private storage roots.
  static bool isSafeExternalPath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) return false;
    if (_hasTraversalSegment(trimmed)) return false;
    if (_isAppPrivateAndroidPath(trimmed)) return false;
    return true;
  }
}
