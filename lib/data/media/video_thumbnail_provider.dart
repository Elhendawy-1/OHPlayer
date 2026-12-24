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
  final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  final Set<String> _failedUris = <String>{};
  final Map<String, Future<Uint8List?>> _inFlight = {};
  int _generation = 0;

  Uint8List? getCached(String contentUri) => _memoryCache[contentUri];

  Future<Uint8List?> load(
    String contentUri, {
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) {
    if (kIsWeb ||
        contentUri.isEmpty ||
        contentUri.startsWith('qa://') ||
        _failedUris.contains(contentUri)) {
      return Future.value(null);
    }
    final cached = _memoryCache[contentUri];
    if (cached != null) {
      // Touch LRU order
      _memoryCache.remove(contentUri);
      _memoryCache[contentUri] = cached;
      return Future.value(cached);
    }
    final gen = _generation;
    return _inFlight.putIfAbsent(contentUri, () async {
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
          _memoryCache[contentUri] = bytes;
        } else {
          if (_failedUris.length >= _maxFailedEntries) {
            _failedUris.clear();
          }
          _failedUris.add(contentUri);
        }
        return bytes;
      } catch (_) {
        return null;
      } finally {
        if (gen == _generation) {
          _inFlight.remove(contentUri);
        }
      }
    });
  }

  void clear() {
    _generation++;
    _memoryCache.clear();
    _failedUris.clear();
    _inFlight.clear();
  }
}

final videoThumbnailProvider = Provider<VideoThumbnailProvider>((ref) {
  return VideoThumbnailProvider(ref.read(platformBridgeProvider));
});
