import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

class SubtitlePathGuard {
  const SubtitlePathGuard._();

  static const int maxSubtitleBytes = 5 * 1024 * 1024; // 5 MB hard cap

  static bool isAllowedPath(String rawPath, List<Directory> allowedRoots) {
    if (rawPath.trim().isEmpty || rawPath.contains('\u0000')) {
      return false;
    }
    try {
      final targetCanonical = _canonicalize(rawPath);
      return allowedRoots.any((root) {
        final rootCanonical = _canonicalize(root.path);
        final prefix = rootCanonical.endsWith(p.separator)
            ? rootCanonical
            : '$rootCanonical${p.separator}';
        if (!kIsWeb &&
            (Platform.isWindows || Platform.isMacOS || Platform.isIOS)) {
          return targetCanonical.toLowerCase().startsWith(prefix.toLowerCase());
        }
        return targetCanonical.startsWith(prefix);
      });
    } catch (_) {
      return false;
    }
  }

  static String _canonicalize(String path) {
    final abs = p.absolute(path);
    // Resolve symlinks BEFORE lexical normalization so paths like
    // `/allowed/symlink_to_outside/../secret` cannot collapse into `/allowed/`.
    final resolved = _resolveSymlinksFallback(abs);
    return p.normalize(resolved);
  }

  static String _resolveSymlinksFallback(String abs) {
    try {
      return FileSystemEntity.isDirectorySync(abs)
          ? Directory(abs).resolveSymbolicLinksSync()
          : File(abs).resolveSymbolicLinksSync();
    } catch (_) {
      var probe = abs;
      final tail = <String>[];
      while (true) {
        final parent = p.dirname(probe);
        if (parent == probe) return abs;
        final base = p.basename(probe);
        tail.add(base);
        probe = parent;
        if (FileSystemEntity.isDirectorySync(probe)) {
          try {
            final resolvedParent = Directory(probe).resolveSymbolicLinksSync();
            return p.joinAll([resolvedParent, ...tail.reversed]);
          } catch (_) {
            return abs;
          }
        }
      }
    }
  }

  static Future<Uint8List> readBoundedBytes(
    Stream<List<int>> stream, {
    int maxBytes = maxSubtitleBytes,
  }) async {
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in stream) {
      total += chunk.length;
      if (total > maxBytes) {
        throw ArgumentError(
          'Subtitle file exceeds ${maxBytes ~/ (1024 * 1024)} MB limit',
        );
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
