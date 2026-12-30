import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';

class _QueuedArtworkJob {
  _QueuedArtworkJob({
    required this.key,
    required this.uri,
    required this.albumId,
    required this.maxDim,
    required this.completer,
  });

  final String key;
  final String uri;
  final int albumId;
  final int maxDim;
  final Completer<Uint8List?> completer;
}

/// High-throughput LRU in-memory cache for embedded/album audio artwork bytes.
///
/// Keyed by `(uri, albumId, maxDim)` with a LIFO bounded concurrency queue
/// (`maxConcurrent = 4`) so fast flinging through thousands of audio tracks
/// prioritizes currently visible rows without saturating Android I/O or binder
/// threads.
class AudioArtworkCache {
  AudioArtworkCache({
    required OHPlatformBridge bridge,
    this.maxEntries = 300,
    this.maxConcurrent = 4,
  }) : _bridge = bridge;

  final OHPlatformBridge _bridge;
  final int maxEntries;
  final int maxConcurrent;

  // LinkedHashMap preserves insertion order; accessed keys move to the end
  // to maintain LRU order.
  final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};
  final List<_QueuedArtworkJob> _pendingQueue = <_QueuedArtworkJob>[];
  int _activeLoads = 0;

  static String _key(String uri, int albumId, int maxDim) =>
      '$uri::$albumId::$maxDim';

  /// Returns cached artwork bytes if available (including cached `null` misses).
  Uint8List? getCached(String uri, {int albumId = 0, int maxDim = 512}) {
    final key = _key(uri, albumId, maxDim);
    if (!_cache.containsKey(key)) return null;
    final value = _cache.remove(key);
    _cache[key] = value;
    return value;
  }

  /// Whether a lookup for this `(uri, albumId, maxDim)` has already completed.
  bool contains(String uri, {int albumId = 0, int maxDim = 512}) =>
      _cache.containsKey(_key(uri, albumId, maxDim));

  /// Fetches artwork from cache or platform bridge with LIFO concurrency
  /// throttling and request deduplication.
  Future<Uint8List?> getArtwork(
    String uri, {
    int albumId = 0,
    int maxDim = 512,
  }) {
    if (uri.trim().isEmpty) return Future<Uint8List?>.value(null);
    final key = _key(uri, albumId, maxDim);
    if (_cache.containsKey(key)) {
      return Future<Uint8List?>.value(
        getCached(uri, albumId: albumId, maxDim: maxDim),
      );
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final completer = Completer<Uint8List?>();
    final future = completer.future;
    _inFlight[key] = future;

    _pendingQueue.add(
      _QueuedArtworkJob(
        key: key,
        uri: uri,
        albumId: albumId,
        maxDim: maxDim,
        completer: completer,
      ),
    );
    // Cap backlog so rapid scrolling past hundreds of rows never accumulates
    // stale off-screen disk reads behind visible rows.
    while (_pendingQueue.length > 36) {
      final stale = _pendingQueue.removeAt(0);
      _inFlight.remove(stale.key);
      if (!stale.completer.isCompleted) {
        stale.completer.complete(null);
      }
    }
    _pumpQueue();
    return future;
  }

  void _pumpQueue() {
    while (_activeLoads < maxConcurrent && _pendingQueue.isNotEmpty) {
      // LIFO: serve the most recently requested (currently visible) row first.
      final job = _pendingQueue.removeLast();
      _activeLoads++;
      _bridge
          .getAudioArtwork(job.uri, albumId: job.albumId, maxDim: job.maxDim)
          .then((bytes) {
            _put(job.key, bytes);
            if (!job.completer.isCompleted) {
              job.completer.complete(bytes);
            }
          })
          .catchError((Object _) {
            _put(job.key, null);
            if (!job.completer.isCompleted) {
              job.completer.complete(null);
            }
          })
          .whenComplete(() {
            _inFlight.remove(job.key);
            _activeLoads--;
            _pumpQueue();
          });
    }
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
    for (final job in _pendingQueue) {
      if (!job.completer.isCompleted) {
        job.completer.complete(null);
      }
    }
    _pendingQueue.clear();
    _inFlight.clear();
  }

  /// Evicts cached artwork entries for [uri] (all albumIds & sizes) so updated
  /// covers reload immediately without waiting for app restart.
  void evictUri(String uri) {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) return;
    final prefix = '$trimmed::';
    _cache.removeWhere((k, _) => k.startsWith(prefix));
    _pendingQueue.removeWhere((job) {
      if (job.key.startsWith(prefix)) {
        if (!job.completer.isCompleted) {
          job.completer.complete(null);
        }
        return true;
      }
      return false;
    });
    _inFlight.removeWhere((k, _) => k.startsWith(prefix));
  }
}

final audioArtworkCacheProvider = Provider<AudioArtworkCache>((ref) {
  final bridge = ref.watch(platformBridgeProvider);
  final cache = AudioArtworkCache(bridge: bridge);
  ref.onDispose(cache.clear);
  return cache;
});
