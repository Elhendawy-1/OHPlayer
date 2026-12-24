import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../core/platform/oh_platform_bridge.dart';

class SeekbarThumbnailCache {
  SeekbarThumbnailCache({
    required OHPlatformBridge bridge,
    this.maxBytes = 6 * 1024 * 1024, // 6 MB LRU cap
  }) : _bridge = bridge;

  final OHPlatformBridge _bridge;
  final int maxBytes;

  final LinkedHashMap<String, Uint8List> _lru =
      LinkedHashMap<String, Uint8List>();
  final Map<String, Future<Uint8List?>> _inFlight = {};
  int _totalBytes = 0;
  int _generation = 0;

  int get totalBytes => _totalBytes;
  int get entryCount => _lru.length;

  void putForTest(String uri, int timeMs, Uint8List bytes) {
    final key = '$uri:${timeMs ~/ 1000}';
    _insert(key, bytes);
  }

  Future<Uint8List?> getFrameAt(String uri, int timeMs) async {
    if (kIsWeb || uri.isEmpty || uri.startsWith('qa://')) return null;
    final key = '$uri:${timeMs ~/ 1000}';
    final cached = _lru.remove(key);
    if (cached != null) {
      _lru[key] = cached; // Move to MRU
      return cached;
    }
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final gen = _generation;
    final future = _bridge
        .getVideoThumbnail(
          uri: uri,
          timeMs: timeMs,
          width: 240,
          height: 136,
        )
        .then((bytes) {
      if (gen != _generation) return null;
      _inFlight.remove(key);
      if (bytes != null && bytes.isNotEmpty) {
        _insert(key, bytes);
      }
      return bytes;
    }).catchError((_) {
      if (gen == _generation) {
        _inFlight.remove(key);
      }
      return null;
    });
    _inFlight[key] = future;
    return future;
  }

  void _insert(String key, Uint8List bytes) {
    final existing = _lru.remove(key);
    if (existing != null) _totalBytes -= existing.length;
    if (bytes.length > maxBytes) return;
    _lru[key] = bytes;
    _totalBytes += bytes.length;
    while (_totalBytes > maxBytes && _lru.isNotEmpty) {
      final oldestKey = _lru.keys.first;
      final removed = _lru.remove(oldestKey);
      if (removed != null) _totalBytes -= removed.length;
    }
  }

  void clear() {
    _generation++;
    _lru.clear();
    _inFlight.clear();
    _totalBytes = 0;
  }
}
