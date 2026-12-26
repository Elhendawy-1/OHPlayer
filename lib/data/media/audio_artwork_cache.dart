import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';

/// Lightweight LRU in-memory cache for embedded/album audio artwork bytes.
///
/// Keyed by `(uri, albumId)` so switching tracks never flashes stale artwork
/// from a previously loaded track and avoids redundant platform channel calls.
class AudioArtworkCache {
  AudioArtworkCache({
    required OHPlatformBridge bridge,
    this.maxEntries = 48,
  }) : _bridge = bridge;

  final OHPlatformBridge _bridge;
  final int maxEntries;

  // LinkedHashMap preserves insertion order; we move accessed keys to the end
  // to maintain LRU order.
  final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};

  static String _key(String uri, int albumId) => '$uri::$albumId';

  /// Returns cached artwork bytes if available (including cached `null` misses).
  Uint8List? getCached(String uri, {int albumId = 0}) {
    final key = _key(uri, albumId);
    if (!_cache.containsKey(key)) return null;
    final value = _cache.remove(key);
    _cache[key] = value;
    return value;
  }

  /// Whether a lookup for this `(uri, albumId)` has already completed.
  bool contains(String uri, {int albumId = 0}) =>
      _cache.containsKey(_key(uri, albumId));

  /// Fetches artwork from cache or platform bridge, deduplicating concurrent
  /// requests for the same key.
  Future<Uint8List?> getArtwork(String uri, {int albumId = 0}) {
    if (uri.trim().isEmpty) return Future<Uint8List?>.value(null);
    final key = _key(uri, albumId);
    if (_cache.containsKey(key)) {
      return Future<Uint8List?>.value(getCached(uri, albumId: albumId));
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _bridge
        .getAudioArtwork(uri, albumId: albumId)
        .then((bytes) {
          _put(key, bytes);
          return bytes;
        })
        .catchError((Object _) {
          _put(key, null);
          return null;
        })
        .whenComplete(() => _inFlight.remove(key));

    _inFlight[key] = future;
    return future;
  }

  void _put(String key, Uint8List? bytes) {
    _cache.remove(key);
    _cache[key] = bytes;
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  void clear() {
    _cache.clear();
    _inFlight.clear();
  }
}

final audioArtworkCacheProvider = Provider<AudioArtworkCache>((ref) {
  final bridge = ref.watch(platformBridgeProvider);
  final cache = AudioArtworkCache(bridge: bridge);
  ref.onDispose(cache.clear);
  return cache;
});
