import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';

class _QueuedVideoThumbJob {
  _QueuedVideoThumbJob({
    required this.key,
    required this.uri,
    required this.timeMs,
    required this.width,
    required this.height,
    required this.gen,
    required this.completer,
  });

  final String key;
  final String uri;
  final int timeMs;
  final int width;
  final int height;
  final int gen;
  final Completer<Uint8List?> completer;
}

/// Byte-budgeted LRU thumbnail cache with memory-pressure eviction and bounded
/// LIFO concurrency so fast scrolling never saturates Android's thumbnail
/// decoder pool.
class VideoThumbnailProvider {
  VideoThumbnailProvider(
    this._bridge, {
    int maxBytes = defaultMaxBytes,
    int maxEntries = defaultMaxEntries,
    this.maxConcurrent = 3,
  })  : _maxBytes = maxBytes,
        _maxEntries = maxEntries;

  final OHPlatformBridge _bridge;

  static const int defaultMaxBytes = 24 * 1024 * 1024; // 24 MB cap
  static const int defaultMaxEntries = 140;
  static const int _maxFailedEntries = 500;
  static const int _maxPendingBacklog = 24;
  static const Duration _failureTtl = Duration(seconds: 30);

  final int _maxBytes;
  final int _maxEntries;
  final int maxConcurrent;

  final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, DateTime> _failedKeys = <String, DateTime>{};
  final Map<String, Future<Uint8List?>> _inFlight = {};
  final List<_QueuedVideoThumbJob> _pendingQueue = <_QueuedVideoThumbJob>[];
  int _activeLoads = 0;
  int _currentBytes = 0;
  int _generation = 0;

  int get cachedBytes => _currentBytes;
  int get cachedCount => _memoryCache.length;

  /// Quantizes thumbnail request dimensions into clean buckets so list rows
  /// (e.g., 60×38) never waste RAM decoding 480×270 frames while maximizing
  /// cache hit rates across slightly varying layout widths.
  static ({int width, int height}) bucketDimensions(
    double logicalWidth,
    double logicalHeight,
    double devicePixelRatio,
  ) {
    final safeDpr = devicePixelRatio.clamp(1.0, 3.0);
    final pxW = (logicalWidth * safeDpr).round();
    final pxH = (logicalHeight * safeDpr).round();
    if (pxW <= 0 || pxH <= 0) {
      return (width: 480, height: 270);
    }
    if (pxW <= 160 && pxH <= 120) {
      return (width: 160, height: 96);
    }
    if (pxW <= 320 && pxH <= 200) {
      return (width: 320, height: 180);
    }
    return (width: 480, height: 270);
  }

  static String _cacheKey(
    String contentUri, {
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) =>
      '$contentUri|$timeMs|$width|$height';

  Uint8List? getCached(
    String contentUri, {
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) =>
      _memoryCache[_cacheKey(
        contentUri,
        timeMs: timeMs,
        width: width,
        height: height,
      )];

  void _evictIfNeeded() {
    while (_memoryCache.isNotEmpty &&
        (_memoryCache.length > _maxEntries || _currentBytes > _maxBytes)) {
      final oldestKey = _memoryCache.keys.first;
      final removed = _memoryCache.remove(oldestKey);
      if (removed != null) {
        _currentBytes -= removed.lengthInBytes;
      }
    }
    if (_currentBytes < 0) _currentBytes = 0;
  }

  void _putCache(String key, Uint8List bytes) {
    final prev = _memoryCache.remove(key);
    if (prev != null) {
      _currentBytes -= prev.lengthInBytes;
    }
    if (bytes.lengthInBytes > _maxBytes) {
      return;
    }
    _memoryCache[key] = bytes;
    _currentBytes += bytes.lengthInBytes;
    _evictIfNeeded();
  }

  Future<Uint8List?> load(
    String contentUri, {
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) {
    if (contentUri.isEmpty || contentUri.startsWith('qa://')) {
      return Future.value(null);
    }
    final key = _cacheKey(
      contentUri,
      timeMs: timeMs,
      width: width,
      height: height,
    );
    final failedAt = _failedKeys[key];
    if (failedAt != null) {
      if (DateTime.now().difference(failedAt) < _failureTtl) {
        return Future.value(null);
      }
      _failedKeys.remove(key);
    }
    final cached = _memoryCache[key];
    if (cached != null) {
      // Touch LRU order
      _memoryCache.remove(key);
      _memoryCache[key] = cached;
      return Future.value(cached);
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final gen = _generation;
    final completer = Completer<Uint8List?>();
    final future = completer.future;
    _inFlight[key] = future;

    _pendingQueue.add(
      _QueuedVideoThumbJob(
        key: key,
        uri: contentUri,
        timeMs: timeMs,
        width: width,
        height: height,
        gen: gen,
        completer: completer,
      ),
    );
    while (_pendingQueue.length > _maxPendingBacklog) {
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
      // LIFO: serve currently visible rows first during fast flings.
      final job = _pendingQueue.removeLast();
      if (job.gen != _generation) {
        _inFlight.remove(job.key);
        if (!job.completer.isCompleted) job.completer.complete(null);
        continue;
      }
      _activeLoads++;
      _bridge
          .getVideoThumbnail(
            uri: job.uri,
            timeMs: job.timeMs,
            width: job.width,
            height: job.height,
          )
          .then((bytes) {
            if (job.gen != _generation) {
              if (!job.completer.isCompleted) job.completer.complete(null);
              return;
            }
            if (bytes != null && bytes.isNotEmpty) {
              _putCache(job.key, bytes);
            } else {
              if (_failedKeys.length >= _maxFailedEntries) {
                _failedKeys.clear();
              }
              _failedKeys[job.key] = DateTime.now();
            }
            if (!job.completer.isCompleted) {
              job.completer.complete(bytes);
            }
          })
          .catchError((Object _) {
            if (!job.completer.isCompleted) {
              job.completer.complete(null);
            }
          })
          .whenComplete(() {
            if (job.gen == _generation) {
              _inFlight.remove(job.key);
            }
            _activeLoads--;
            _pumpQueue();
          });
    }
  }

  void clear() => clearAll();

  /// Evicts all cached thumbnails and resets failure/in-flight maps (used on
  /// OS memory pressure or library rescans).
  void clearAll() {
    _generation++;
    _memoryCache.clear();
    _currentBytes = 0;
    _failedKeys.clear();
    for (final job in _pendingQueue) {
      if (!job.completer.isCompleted) {
        job.completer.complete(null);
      }
    }
    _pendingQueue.clear();
    _inFlight.clear();
  }
}

final videoThumbnailProvider = Provider<VideoThumbnailProvider>((ref) {
  return VideoThumbnailProvider(ref.read(platformBridgeProvider));
});
