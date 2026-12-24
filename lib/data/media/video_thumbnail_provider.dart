import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/platform/oh_platform_bridge.dart';

class VideoThumbnailProvider {
  VideoThumbnailProvider(this._bridge);

  final OHPlatformBridge _bridge;
  static const int _maxEntries = 80;
  static const int _maxFailedEntries = 500;
  static const Duration _failureTtl = Duration(seconds: 30);

  final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, DateTime> _failedKeys = <String, DateTime>{};
  final Map<String, Future<Uint8List?>> _inFlight = {};
  int _generation = 0;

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

  Future<Uint8List?> load(
    String contentUri, {
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) {
    if (kIsWeb || contentUri.isEmpty || contentUri.startsWith('qa://')) {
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
    final gen = _generation;
    return _inFlight.putIfAbsent(key, () async {
      try {
        Uint8List? bytes;
        if (contentUri.startsWith('ph://')) {
          final id = contentUri.substring(5);
          final entity = await AssetEntity.fromId(id);
          bytes = await entity?.thumbnailDataWithSize(
            ThumbnailSize(width, height),
          );
        } else {
          bytes = await _bridge.getVideoThumbnail(
            uri: contentUri,
            timeMs: timeMs,
            width: width,
            height: height,
          );
        }
        if (gen != _generation) return null;
        if (bytes != null && bytes.isNotEmpty) {
          if (_memoryCache.length >= _maxEntries) {
            _memoryCache.remove(_memoryCache.keys.first);
          }
          _memoryCache[key] = bytes;
        } else {
          if (_failedKeys.length >= _maxFailedEntries) {
            _failedKeys.clear();
          }
          _failedKeys[key] = DateTime.now();
        }
        return bytes;
      } catch (_) {
        return null;
      } finally {
        if (gen == _generation) {
          _inFlight.remove(key);
        }
      }
    });
  }

  void clear() {
    _generation++;
    _memoryCache.clear();
    _failedKeys.clear();
    _inFlight.clear();
  }
}

final videoThumbnailProvider = Provider<VideoThumbnailProvider>((ref) {
  return VideoThumbnailProvider(ref.read(platformBridgeProvider));
});
