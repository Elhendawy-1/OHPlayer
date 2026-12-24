import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capability/device_capabilities.dart';

export '../capability/device_capabilities.dart';

class OHPlatformBridge {
  static const MethodChannel _channel =
      MethodChannel('com.ohplayer.app/platform');
  static const EventChannel _events = EventChannel('com.ohplayer.app/events');

  StreamController<Map<String, dynamic>>? _eventController;
  StreamSubscription<dynamic>? _nativeEventSub;
  final Set<String> _secureScreenTokens = <String>{};
  bool _disposed = false;

  @visibleForTesting
  int get activeSecureScreenTokenCount => _secureScreenTokens.length;

  Stream<Map<String, dynamic>> get events {
    if (kIsWeb || _disposed) {
      return const Stream<Map<String, dynamic>>.empty();
    }
    if (_eventController == null) {
      _eventController = StreamController<Map<String, dynamic>>.broadcast();
      _nativeEventSub = _events.receiveBroadcastStream().listen(
        (event) {
          if (event is Map) {
            _eventController?.add(
              event.map((k, v) => MapEntry(k.toString(), v)),
            );
          }
        },
        onError: (_) {},
      );
    }
    return _eventController!.stream;
  }

  void dispose() {
    _disposed = true;
    unawaited(_nativeEventSub?.cancel());
    _nativeEventSub = null;
    unawaited(_eventController?.close());
    _eventController = null;
  }

  Future<bool> isAndroidEmulator() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('isAndroidEmulator') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<DeviceCapabilities> getDeviceCapabilities() async {
    if (kIsWeb) return DeviceCapabilities.fallback();
    try {
      final res = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getDeviceCapabilities');
      if (res != null) {
        return DeviceCapabilities.fromMap(res);
      }
    } catch (_) {}
    return DeviceCapabilities.fallback();
  }

  Future<void> setSecureScreen(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel
          .invokeMethod<void>('setSecureScreen', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> acquireSecureScreen(String token) async {
    if (token.isEmpty) return;
    final wasEmpty = _secureScreenTokens.isEmpty;
    _secureScreenTokens.add(token);
    if (wasEmpty) {
      await setSecureScreen(true);
    }
  }

  Future<void> releaseSecureScreen(String token) async {
    if (token.isEmpty) return;
    final removed = _secureScreenTokens.remove(token);
    if (removed && _secureScreenTokens.isEmpty) {
      await setSecureScreen(false);
    }
  }

  Future<String?> resolveUriDisplayName(String uri) async {
    if (kIsWeb || uri.trim().isEmpty) return null;
    try {
      final name = await _channel.invokeMethod<String>(
        'resolveUriDisplayName',
        {'uri': uri},
      );
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } catch (_) {}
    return null;
  }

  Future<List<String>> getDeviceAbis() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const ['arm64-v8a'];
    }
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('getDeviceAbis');
      if (list != null) {
        return list.whereType<String>().toList();
      }
    } catch (_) {}
    return const ['arm64-v8a'];
  }

  Future<bool> canInstallPackages() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openInstallUnknownAppsSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel
              .invokeMethod<bool>('openInstallUnknownAppsSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> installDownloadedApk(String filePath) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        filePath.trim().isEmpty) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'installDownloadedApk',
            {'filePath': filePath},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setKidsLock(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setKidsLock', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setHdrMode({required bool forceSdr}) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setHdrMode', {'forceSdr': forceSdr});
    } catch (_) {}
  }

  Future<Map<String, dynamic>> enterPip({
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {
    if (kIsWeb) {
      return {'supported': false, 'fallback': 'in_app_mini_player'};
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'enterPip',
        {'aspectWidth': aspectWidth, 'aspectHeight': aspectHeight},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {'supported': false, 'fallback': 'in_app_mini_player'};
  }

  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setAutoPip', {
        'enabled': enabled,
        'aspectWidth': aspectWidth,
        'aspectHeight': aspectHeight,
      });
    } catch (_) {}
  }

  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updatePipState', {
        'isPlaying': isPlaying,
        'aspectWidth': aspectWidth,
        'aspectHeight': aspectHeight,
        'playbackSpeed': playbackSpeed,
        'skipBackwardSeconds': skipBackwardSeconds,
        'skipForwardSeconds': skipForwardSeconds,
        'title': title,
      });
    } catch (_) {}
  }

  Future<void> startBackgroundAudio({
    required String title,
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    bool moveToBack = false,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('startBackgroundAudio', {
        'title': title,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'moveToBack': moveToBack,
      });
    } catch (_) {}
  }

  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updateNowPlaying', {
        'title': title,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
      });
    } catch (_) {}
  }

  Future<void> stopBackgroundAudio() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('stopBackgroundAudio');
    } catch (_) {}
  }

  Future<void> startSilenceAnalysis({
    required String analysisId,
    required String uri,
    int startFromMs = 0,
    int audioTrackIndex = 1,
  }) async {
    if (kIsWeb || analysisId.isEmpty || uri.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('startSilenceAnalysis', {
        'analysisId': analysisId,
        'uri': uri,
        'startFromMs': startFromMs,
        'audioTrackIndex': audioTrackIndex,
      });
    } catch (_) {}
  }

  Future<void> cancelSilenceAnalysis(String analysisId) async {
    if (kIsWeb || analysisId.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('cancelSilenceAnalysis', {
        'analysisId': analysisId,
      });
    } catch (_) {}
  }

  Future<String?> trimVideoClip({
    required String uri,
    required int startMs,
    required int endMs,
    required String outputPath,
  }) async {
    if (kIsWeb || uri.isEmpty || outputPath.isEmpty) return null;
    try {
      return await _channel.invokeMethod<String>('trimVideoClip', {
        'uri': uri,
        'startMs': startMs,
        'endMs': endMs,
        'outputPath': outputPath,
      });
    } catch (_) {
      return null;
    }
  }

  Future<String?> extractAudioTrack({
    required String uri,
    required String outputFileName,
  }) async {
    if (uri.isEmpty || outputFileName.isEmpty) return null;
    if (kIsWeb) return 'qa://audio/$outputFileName';
    try {
      return await _channel.invokeMethod<String>('extractAudioTrack', {
        'uri': uri,
        'outputFileName': outputFileName,
      });
    } catch (_) {
      return null;
    }
  }

  Future<List<Uint8List>> extractClipFrames({
    required String uri,
    required int startMs,
    required int endMs,
    int fps = 8,
    int maxWidth = 360,
  }) async {
    if (kIsWeb || uri.isEmpty) return const [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'extractClipFrames',
        {
          'uri': uri,
          'startMs': startMs,
          'endMs': endMs,
          'fps': fps,
          'maxWidth': maxWidth,
        },
      );
      if (res == null) return const [];
      return res.whereType<Uint8List>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<String> getAudioOutputName() async {
    if (kIsWeb) return 'Speaker';
    try {
      final name = await _channel.invokeMethod<String>('getAudioOutputName');
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } catch (_) {}
    return 'Speaker';
  }

  Future<String?> getInitialExternalUri() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialExternalUri');
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> getInitialExternalUriQueue() async {
    if (kIsWeb) return const [];
    try {
      final res = await _channel
          .invokeMethod<List<dynamic>>('getInitialExternalUriQueue');
      if (res == null) return const [];
      return res.whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<String?> getInitialQuickAction() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialQuickAction');
    } catch (_) {
      return null;
    }
  }

  Future<void> updateContinueWatchingWidget({
    required String uri,
    required String title,
    required int positionMs,
    required int durationMs,
    String folderName = '',
  }) async {
    if (kIsWeb || uri.trim().isEmpty) return;
    try {
      await _channel.invokeMethod<void>('updateContinueWatchingWidget', {
        'uri': uri,
        'title': title,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'folderName': folderName,
      });
    } catch (_) {}
  }

  Future<void> setWidgetAccentColor(int colorInt) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setWidgetAccentColor', {
        'colorInt': colorInt,
      });
    } catch (_) {}
  }

  Future<bool> pinContinueWatchingWidget() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('pinContinueWatchingWidget') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getExternalStorageVolumes() async {
    if (kIsWeb) {
      return const [
        {
          'name': 'USB Flash Drive (OTG)',
          'path': '/storage/USB-OTG',
          'isRemovable': true,
          'isPrimary': false,
        },
      ];
    }
    try {
      final res = await _channel
          .invokeMethod<List<dynamic>>('getExternalStorageVolumes');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> browseDirectory(String path) async {
    if (path.trim().isEmpty) return const [];
    if (kIsWeb) {
      if (path == '/storage/USB-OTG') {
        return const [
          {
            'name': 'Trips 4K',
            'path': '/storage/USB-OTG/Trips 4K',
            'contentUri': 'file:///storage/USB-OTG/Trips%204K',
            'isDirectory': true,
            'sizeBytes': 0,
            'modifiedAtSec': 1700000000,
          },
          {
            'name': 'Direct_USB_Sample.mkv',
            'path': '/storage/USB-OTG/Direct_USB_Sample.mkv',
            'contentUri': 'qa://video/usb_direct.mkv',
            'isDirectory': false,
            'sizeBytes': 420000000,
            'modifiedAtSec': 1700001000,
          },
        ];
      }
      return const [
        {
          'name': 'Sunset_Clip_4K.mp4',
          'path': '/storage/USB-OTG/Trips 4K/Sunset_Clip_4K.mp4',
          'contentUri': 'qa://video/sunset_4k.mp4',
          'isDirectory': false,
          'sizeBytes': 185000000,
          'modifiedAtSec': 1700002000,
        },
      ];
    }
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'browseDirectory',
        {'path': path},
      );
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<String?> getIosDocumentsDirectory() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getIosDocumentsDirectory');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, int>> getIosPhotosSizes(List<String> assetIds) async {
    if (kIsWeb || assetIds.isEmpty) return const {};
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getIosPhotosSizes',
        {'ids': assetIds},
      );
      if (res == null) return const {};
      return {
        for (final entry in res.entries)
          if (entry.value is num)
            entry.key.toString(): (entry.value as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<List<Map<String, dynamic>>> scanLocalVideos() async {
    if (kIsWeb) return const [];
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('scanLocalVideos');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> scanLocalAudio() async {
    if (kIsWeb) return const [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>('scanLocalAudio');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async {
    if (kIsWeb) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'findSidecarSubtitle',
        {'title': title},
      );
      return res?.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> getVideoThumbnail({
    required String uri,
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<Uint8List>(
        'getVideoThumbnail',
        {
          'uri': uri,
          'timeMs': timeMs,
          'width': width,
          'height': height,
        },
      );
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readUriBytes(String uri) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<Uint8List>(
        'readUriBytes',
        {'uri': uri},
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getTargetFolders() async {
    if (kIsWeb) {
      return const [
        {
          'path': '/storage/emulated/0/Movies',
          'displayName': 'Movies',
          'relativePath': 'Movies',
          'videoCount': 0,
        },
        {
          'path': '/storage/emulated/0/Download',
          'displayName': 'Download',
          'relativePath': 'Download',
          'videoCount': 0,
        },
        {
          'path': '/storage/emulated/0/DCIM',
          'displayName': 'DCIM',
          'relativePath': 'DCIM',
          'videoCount': 0,
        },
      ];
    }
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('getTargetFolders');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async {
    if (kIsWeb) {
      final base = parentPath.trim().isEmpty
          ? '/storage/emulated/0/Movies'
          : parentPath.trim().replaceAll(RegExp(r'/+$'), '');
      final clean = folderName.trim();
      if (clean.isEmpty) return null;
      return {
        'path': '$base/$clean',
        'displayName': clean,
        'relativePath': clean,
        'videoCount': 0,
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'createVideoFolder',
        {'parentPath': parentPath, 'folderName': folderName},
      );
      return res?.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> moveFolder({
    required String sourceFolderPath,
    required String folderName,
    required String targetParentPath,
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      final base = targetParentPath.trim().replaceAll(RegExp(r'/+$'), '');
      final newPath = base.isEmpty
          ? '/storage/emulated/0/Movies/$folderName'
          : '$base/$folderName';
      return {
        'success': true,
        'succeededCount': items.length,
        'failedCount': 0,
        'newFolderPath': newPath,
        'movedUriMap': <String, String>{},
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveFolder',
        {
          'sourceFolderPath': sourceFolderPath,
          'folderName': folderName,
          'targetParentPath': targetParentPath,
          'items': items,
        },
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {
      'success': false,
      'succeededCount': 0,
      'failedCount': items.length,
      'movedUriMap': <String, String>{},
    };
  }

  Future<Map<String, dynamic>> moveVideos({
    required List<Map<String, String>> items,
    required String targetDirPath,
  }) async {
    if (kIsWeb) {
      return {'succeededCount': items.length, 'failedCount': 0, 'movedUriMap': <String, String>{}};
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveVideos',
        {'items': items, 'targetDirPath': targetDirPath},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {'succeededCount': 0, 'failedCount': items.length, 'movedUriMap': <String, String>{}};
  }

  Future<Map<String, dynamic>> deleteVideos({
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      return {
        'succeededCount': items.length,
        'failedCount': 0,
        'deletedUris': items.map((e) => e['contentUri'] ?? '').toList(),
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteVideos',
        {'items': items},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {'succeededCount': 0, 'failedCount': items.length, 'deletedUris': const <String>[]};
  }

  Future<({bool success, String? newUri, String? newPath, String? errorMessage})>
      renameVideo({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
  }) async {
    if (kIsWeb) {
      return (success: false, newUri: null, newPath: null, errorMessage: 'alias_only');
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameVideo',
        {
          'contentUri': contentUri,
          'newDisplayName': newDisplayName,
          'filePath': ?filePath,
        },
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          newUri: res['newUri']?.toString(),
          newPath: res['newPath']?.toString(),
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (success: false, newUri: null, newPath: null, errorMessage: e.toString());
    }
    return (success: false, newUri: null, newPath: null, errorMessage: 'unsupported');
  }

  Future<({bool success, String? newPath, String? errorMessage})> renameFolder({
    required String folderPath,
    required String newFolderName,
  }) async {
    if (kIsWeb) {
      return (success: false, newPath: null, errorMessage: 'alias_only');
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameFolder',
        {'folderPath': folderPath, 'newFolderName': newFolderName},
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          newPath: res['newPath']?.toString(),
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (success: false, newPath: null, errorMessage: e.toString());
    }
    return (success: false, newPath: null, errorMessage: 'unsupported');
  }

  Future<({bool success, int deletedCount, int failedCount, String? errorMessage})>
      deleteFolder({
    required String folderPath,
    required bool deleteDirectory,
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      return (
        success: true,
        deletedCount: items.length,
        failedCount: 0,
        errorMessage: null,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteFolder',
        {
          'folderPath': folderPath,
          'deleteDirectory': deleteDirectory,
          'items': items,
        },
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          deletedCount: (res['deletedCount'] as num?)?.toInt() ?? 0,
          failedCount: (res['failedCount'] as num?)?.toInt() ?? 0,
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (success: false, deletedCount: 0, failedCount: items.sizeOrZero, errorMessage: e.toString());
    }
    return (success: false, deletedCount: 0, failedCount: items.length, errorMessage: 'unsupported');
  }
}

extension on List<Map<String, String>> {
  int get sizeOrZero => length;
}

final platformBridgeProvider = Provider<OHPlatformBridge>((ref) {
  final bridge = OHPlatformBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
});

final deviceCapabilitiesProvider = FutureProvider<DeviceCapabilities>((ref) {
  return ref.read(platformBridgeProvider).getDeviceCapabilities();
});
