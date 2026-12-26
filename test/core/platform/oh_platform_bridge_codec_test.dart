import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/media/media_source_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const platformChannel = MethodChannel('com.ohplayer.app/platform');
  late OHPlatformBridge bridge;
  late List<MethodCall> recordedCalls;
  late Future<Object?> Function(MethodCall call) mockHandler;

  setUp(() {
    bridge = OHPlatformBridge();
    recordedCalls = [];
    mockHandler = (_) async => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, (call) async {
      recordedCalls.add(call);
      return mockHandler(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, null);
    bridge.dispose();
  });

  group('OHPlatformBridge codec — Recycle Bin', () {
    test('moveToRecycleBin serializes args and decodes staged entries', () async {
      mockHandler = (call) async {
        expect(call.method, 'moveToRecycleBin');
        final args = call.arguments as Map;
        expect(args['opId'], 'op_trash_1');
        expect((args['items'] as List).length, 1);
        return {
          'success': true,
          'succeededCount': 1,
          'failedCount': 0,
          'cancelled': false,
          'stagedEntries': [
            {
              'id': 'entry_1',
              'originalUri': 'content://media/external/video/media/42',
              'originalPath': '/storage/emulated/0/Movies/clip.mp4',
              'originalParentPath': '/storage/emulated/0/Movies',
              'originalFolderName': 'Movies',
              'displayName': 'clip.mp4',
              'itemType': 'video',
              'mimeType': 'video/mp4',
              'sizeBytes': 123456,
              'durationMs': 60000,
              'storageVolumeId': 'primary',
              'storageTreeUri': null,
              'stagedPath': '/storage/emulated/0/Android/data/com.ohplayer.app/files/.recycle_bin/entry_1/clip.mp4',
              'childManifestJson': '[]',
              'metadataSnapshotJson': '{}',
              'deletedAt': 1000,
              'expiresAt': 2592001000,
            },
          ],
        };
      };

      final res = await bridge.moveToRecycleBin(
        opId: 'op_trash_1',
        items: const [
          {
            'contentUri': 'content://media/external/video/media/42',
            'filePath': '/storage/emulated/0/Movies/clip.mp4',
            'displayName': 'clip.mp4',
            'itemType': 'video',
          },
        ],
      );

      expect(res.success, isTrue);
      expect(res.succeededCount, 1);
      expect(res.failedCount, 0);
      expect(res.stagedEntries, hasLength(1));
      expect(res.stagedEntries.single.id, 'entry_1');
      expect(res.stagedEntries.single.expiresAt, 2592001000);
    });

    test('moveToRecycleBin never fakes success on PlatformException', () async {
      mockHandler = (_) async => throw PlatformException(
            code: 'IO_ERR',
            message: 'Disk full',
          );

      final res = await bridge.moveToRecycleBin(
        items: const [
          {'contentUri': 'content://media/1', 'displayName': 'a.mp4'},
        ],
      );

      expect(res.success, isFalse);
      expect(res.failedCount, 1);
      expect(res.errorCode, 'IO_ERR');
      expect(res.errorMessage, 'Disk full');
    });

    test('restoreFromRecycleBin decodes restored entries, conflicts, and failures', () async {
      mockHandler = (call) async {
        expect(call.method, 'restoreFromRecycleBin');
        final args = call.arguments as Map;
        expect(args['conflictPolicy'], 'keepBoth');
        expect(args['fallbackDir'], '/storage/emulated/0/Movies/Restored');
        return {
          'success': false,
          'succeededCount': 1,
          'skippedCount': 0,
          'failedCount': 1,
          'cancelled': false,
          'restoredEntries': [
            {
              'id': 'e1',
              'oldUri': 'content://old/1',
              'newUri': 'content://new/1',
              'newPath': '/storage/emulated/0/Movies/a (1).mp4',
              'displayName': 'a (1).mp4',
              'childRestoredMap': {'content://old/c1': 'content://new/c1'},
            },
          ],
          'conflicts': [
            {
              'id': 'e2',
              'displayName': 'b.mp4',
              'existingPath': '/storage/emulated/0/Movies/b.mp4',
              'isDirectory': false,
            },
          ],
          'failedEntries': [
            {
              'id': 'e3',
              'displayName': 'c.mp4',
              'errorCode': 'volume_disconnected',
            },
          ],
        };
      };

      final res = await bridge.restoreFromRecycleBin(
        entries: const [
          {'id': 'e1'},
          {'id': 'e2'},
          {'id': 'e3'},
        ],
        conflictPolicy: 'keepBoth',
        fallbackDir: '/storage/emulated/0/Movies/Restored',
      );

      expect(res.success, isFalse);
      expect(res.restoredEntries.single.newUri, 'content://new/1');
      expect(
        res.restoredEntries.single.childRestoredMap['content://old/c1'],
        'content://new/c1',
      );
      expect(res.conflicts.single.displayName, 'b.mp4');
      expect(res.failedEntries.single.errorCode, 'volume_disconnected');
    });

    test('permanentlyDeleteStaged and purgeExpiredRecycleBin codec round-trip', () async {
      mockHandler = (call) async {
        if (call.method == 'permanentlyDeleteStaged') {
          return {
            'deletedCount': 2,
            'failedCount': 0,
            'freedBytes': 500000,
            'deletedPaths': ['/trash/a', '/trash/b'],
          };
        }
        if (call.method == 'purgeExpiredRecycleBin') {
          final args = call.arguments as Map;
          expect(args['sweepOrphans'], isTrue);
          return {
            'expiredDeletedCount': 1,
            'expiredFailedCount': 0,
            'orphanDeletedCount': 3,
            'freedBytes': 900000,
            'deletedPaths': ['/trash/old'],
          };
        }
        return null;
      };

      final del = await bridge.permanentlyDeleteStaged(['/trash/a', '/trash/b']);
      expect(del.success, isTrue);
      expect(del.deletedCount, 2);
      expect(del.freedBytes, 500000);

      final purge = await bridge.purgeExpiredRecycleBin(
        expiredStagedPaths: const ['/trash/old'],
        activeStagedPaths: const ['/trash/keep'],
        sweepOrphans: true,
      );
      expect(purge.success, isTrue);
      expect(purge.expiredDeletedCount, 1);
      expect(purge.orphanDeletedCount, 3);
      expect(purge.freedBytes, 900000);
    });
  });

  group('OHPlatformBridge codec — SAF & External Storage', () {
    test('volume discovery, SAF grant lifecycle, directory browsing, and zero-copy probe', () async {
      mockHandler = (call) async {
        switch (call.method) {
          case 'getExternalStorageVolumes':
            return [
              {
                'name': 'SanDisk USB',
                'path': '/storage/1A2B-3C4D',
                'uuid': '1A2B-3C4D',
                'isMounted': true,
                'isRemovable': true,
                'isPrimary': false,
                'storageType': 'usb_otg',
                'totalBytes': 64000000000,
                'availableBytes': 32000000000,
                'treeUri': 'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3A',
                'hasSafAccess': true,
                'requiresSafGrant': false,
                'isMtp': false,
              },
            ];
          case 'requestSafTreeAccess':
            expect((call.arguments as Map)['volumeUuid'], '1A2B-3C4D');
            return {
              'treeUri': 'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3A',
              'uuid': '1A2B-3C4D',
              'displayName': 'SanDisk USB',
              'canRead': true,
              'canWrite': true,
              'isAccessible': true,
              'storageType': 'usb_flash',
              'totalBytes': 64000000000,
              'availableBytes': 32000000000,
            };
          case 'listPersistedSafTrees':
            return [
              {
                'treeUri': 'content://tree/1',
                'uuid': '1A2B-3C4D',
                'displayName': 'SanDisk USB',
                'canRead': true,
                'canWrite': true,
                'isAccessible': true,
              },
            ];
          case 'releaseSafTreeAccess':
            return true;
          case 'browseDirectory':
            final args = call.arguments as Map;
            expect(args['treeUri'], 'content://tree/1');
            expect(args['includeNonMedia'], isTrue);
            return [
              {
                'name': 'Movie_4K.mkv',
                'path': '1A2B-3C4D:Movies/Movie_4K.mkv',
                'contentUri': 'content://tree/1/doc/123',
                'documentId': '1A2B-3C4D:Movies/Movie_4K.mkv',
                'treeUri': 'content://tree/1',
                'isDirectory': false,
                'mediaType': 'video',
                'mimeType': 'video/x-matroska',
                'sizeBytes': 4500000000,
                'modifiedAtSec': 1700000000,
                'createdAtSec': 1700000000,
                'canWrite': true,
              },
            ];
          case 'inspectStreamableUri':
            return {
              'uri': 'content://tree/1/doc/123',
              'displayName': 'Movie_4K.mkv',
              'mimeType': 'video/x-matroska',
              'mediaType': 'video',
              'sizeBytes': 4500000000,
              'readable': true,
              'zeroCopyStreamable': true,
            };
          case 'pickDocumentZeroCopy':
            return [
              {
                'uri': 'content://com.android.providers.downloads.documents/document/77',
                'displayName': 'Large_Sample.mp4',
                'mimeType': 'video/mp4',
                'mediaType': 'video',
                'sizeBytes': 3200000000,
                'readable': true,
                'zeroCopyStreamable': true,
              },
            ];
        }
        return null;
      };

      final vols = await bridge.getExternalStorageVolumesTyped();
      expect(vols.single.storageType, 'usb_otg');
      expect(vols.single.usedBytes, 32000000000);

      final grant = await bridge.requestSafTreeAccess(volumeUuid: '1A2B-3C4D');
      expect(grant?.canWrite, isTrue);

      final grants = await bridge.listPersistedSafTrees();
      expect(grants.single.treeUri, 'content://tree/1');

      expect(await bridge.releaseSafTreeAccess('content://tree/1'), isTrue);

      final entries = await bridge.browseDirectoryEnhanced(
        dirPath: '',
        treeUri: 'content://tree/1',
        includeNonMedia: true,
      );
      expect(entries.single.isVideo, isTrue);
      expect(entries.single.sizeBytes, 4500000000);

      final probed = await bridge.inspectStreamableUri('content://tree/1/doc/123');
      expect(probed?.zeroCopyStreamable, isTrue);

      // Verify MediaSourceService.pickSingleVideoFile uses zero-copy on Android
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final service = MediaSourceService(bridge);
        final picked = await service.pickSingleVideoFile();
        expect(picked, isNotNull);
        expect(
          picked!.contentUri,
          'content://com.android.providers.downloads.documents/document/77',
        );
        expect(picked.filePath, isEmpty);
        expect(picked.sizeBytes, 3200000000);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('OHPlatformBridge codec — Unified File Ops', () {
    test('createFolder, checkFileConflicts, copyFiles, moveItems, rename, getFolderStats, cancel', () async {
      mockHandler = (call) async {
        switch (call.method) {
          case 'createFolder':
            return {
              'success': true,
              'path': '/storage/emulated/0/Movies/SciFi',
              'displayName': 'SciFi',
              'relativePath': 'Movies/SciFi',
              'videoCount': 0,
            };
          case 'checkFileConflicts':
            return {
              'hasConflicts': true,
              'conflicts': [
                {
                  'sourceUri': 'content://video/1',
                  'sourcePath': '/storage/emulated/0/Download/a.mp4',
                  'displayName': 'a.mp4',
                  'isDirectory': false,
                  'existingPath': '/storage/emulated/0/Movies/a.mp4',
                },
              ],
            };
          case 'copyFiles':
            expect((call.arguments as Map)['conflictPolicy'], 'keepBoth');
            return {
              'success': true,
              'succeededCount': 2,
              'failedCount': 0,
              'skippedCount': 0,
              'migratedUriMap': {'content://v/1': 'content://v/1_copy'},
              'migratedPathMap': {'/a.mp4': '/Movies/a (1).mp4'},
            };
          case 'moveVideos':
            return {
              'success': true,
              'succeededCount': 1,
              'failedCount': 0,
              'migratedUriMap': {'content://v/1': 'content://v/99'},
            };
          case 'renameFolder':
            return {
              'success': true,
              'newFolderPath': '/storage/emulated/0/Movies/Renamed',
              'newFolderName': 'Renamed',
              'migratedUris': {'content://v/1': 'content://v/1'},
            };
          case 'getFolderStats':
            return {
              'videoCount': 14,
              'audioCount': 6,
              'subfolderCount': 2,
              'totalSizeBytes': 840000000,
              'modifiedAtSec': 1700000500,
            };
          case 'cancelFileOperation':
            return true;
        }
        return null;
      };

      final created = await bridge.createFolder(
        parentPath: '/storage/emulated/0/Movies',
        folderName: 'SciFi',
      );
      expect(created.success, isTrue);
      expect(created.displayName, 'SciFi');

      final check = await bridge.checkFileConflicts(
        items: const [
          {'contentUri': 'content://video/1', 'displayName': 'a.mp4'},
        ],
        targetDirPath: '/storage/emulated/0/Movies',
      );
      expect(check.hasConflicts, isTrue);
      expect(check.conflicts.single.existingPath, '/storage/emulated/0/Movies/a.mp4');

      final copied = await bridge.copyFiles(
        items: const [
          {'contentUri': 'content://v/1', 'displayName': 'a.mp4'},
        ],
        targetDirPath: '/storage/emulated/0/Movies',
      );
      expect(copied.success, isTrue);
      expect(copied.migratedPathMap['/a.mp4'], '/Movies/a (1).mp4');

      final moved = await bridge.moveItems(
        items: const [
          {'contentUri': 'content://v/1', 'displayName': 'a.mp4'},
        ],
        targetDirPath: '/storage/emulated/0/Movies',
      );
      expect(moved.migratedUriMap['content://v/1'], 'content://v/99');

      // Both legacy renameFolder and V2 renameFolderV2 decode newFolderPath cleanly
      final legacyRename = await bridge.renameFolder(
        folderPath: '/storage/emulated/0/Movies/Old',
        newFolderName: 'Renamed',
      );
      expect(legacyRename.success, isTrue);
      expect(legacyRename.newPath, '/storage/emulated/0/Movies/Renamed');

      final v2Rename = await bridge.renameFolderV2(
        folderPath: '/storage/emulated/0/Movies/Old',
        newFolderName: 'Renamed',
      );
      expect(v2Rename.success, isTrue);
      expect(v2Rename.newPath, '/storage/emulated/0/Movies/Renamed');

      final stats = await bridge.getFolderStats(
        folderPath: '/storage/emulated/0/Movies',
      );
      expect(stats.totalMediaCount, 20);
      expect(stats.subfolderCount, 2);

      expect(await bridge.cancelFileOperation(opId: 'copy_1'), isTrue);
    });

    test('copyFiles and createFolder return success:false on PlatformException', () async {
      mockHandler = (_) async => throw PlatformException(
            code: 'PERM_DENIED',
            message: 'SAF tree read-only',
          );

      final created = await bridge.createFolder(
        parentPath: '/storage/USB',
        folderName: 'New',
      );
      expect(created.success, isFalse);
      expect(created.errorCode, 'PERM_DENIED');

      final copied = await bridge.copyFiles(
        items: const [
          {'contentUri': 'content://v/1', 'displayName': 'a.mp4'},
        ],
        targetDirPath: '/storage/USB',
      );
      expect(copied.success, isFalse);
      expect(copied.failedCount, 1);
      expect(copied.errorCode, 'PERM_DENIED');
    });
  });

  group('OHPlatformBridge codec — Sharesheet, Incoming Payload, Clip Export V2, Widget', () {
    test('shareMedia, shareFolderAsZip, and getInitialExternalPayload', () async {
      mockHandler = (call) async {
        switch (call.method) {
          case 'shareMedia':
            return {
              'success': true,
              'sharedCount': 2,
              'skippedCount': 0,
              'mimeType': '*/*',
            };
          case 'shareFolderAsZip':
            return {
              'success': true,
              'archivePath': '/cache/shared_archives/Trip.zip',
              'fileCount': 5,
              'sizeBytes': 12000000,
              'cancelled': false,
            };
          case 'getInitialExternalPayload':
            return {
              'source': 'widget',
              'action': 'WIDGET_RESUME',
              'isQueue': false,
              'uris': ['content://audio/99'],
              'mediaType': 'audio',
              'positionMs': 42000,
              'title': 'Podcast 99',
              'items': [
                {
                  'uri': 'content://audio/99',
                  'displayName': 'Podcast 99',
                  'mimeType': 'audio/mpeg',
                  'mediaType': 'audio',
                  'sizeBytes': 8000000,
                  'positionMs': 42000,
                },
              ],
              'rejectedCount': 0,
            };
        }
        return null;
      };

      final share = await bridge.shareMedia(
        items: const [
          {'contentUri': 'content://v/1'},
          {'contentUri': 'content://a/2'},
        ],
      );
      expect(share.success, isTrue);
      expect(share.sharedCount, 2);

      final zip = await bridge.shareFolderAsZip(
        folderPath: '/storage/emulated/0/Movies/Trip',
        archiveName: 'Trip',
      );
      expect(zip.success, isTrue);
      expect(zip.fileCount, 5);

      final payload = await bridge.getInitialExternalPayload();
      expect(payload, isNotNull);
      expect(payload!.isWidgetLaunch, isTrue);
      expect(payload.mediaType, 'audio');
      expect(payload.positionMs, 42000);
      expect(payload.items.single.isAudio, isTrue);
    });

    test('Clip Export V2 codec round-trip and PlatformException safety', () async {
      mockHandler = (call) async {
        switch (call.method) {
          case 'exportMp4Clip':
            final args = call.arguments as Map;
            expect(args['mode'], 'transcode');
            expect(args['maxHeight'], 720);
            expect(args['videoBitrateMbps'], 4.5);
            return {
              'success': true,
              'cancelled': false,
              'exportId': 'mp4_1',
              'outputPath': '/cache/exports/clip.mp4',
              'modeUsed': 'transcode',
              'sizeBytes': 2400000,
              'durationMs': 15000,
            };
          case 'exportGifToFile':
            return {
              'success': true,
              'cancelled': false,
              'exportId': 'gif_1',
              'outputPath': '/cache/exports/clip.gif',
              'frameCount': 50,
              'fps': 10,
              'width': 480,
              'height': 270,
              'sizeBytes': 950000,
            };
          case 'exportGifFramesToDisk':
            return {
              'success': true,
              'exportId': 'gif_f1',
              'workDir': '/cache/exports/gif_f1',
              'framePaths': ['/cache/exports/gif_f1/frame_0000.jpg'],
              'frameCount': 1,
              'fps': 10,
              'width': 480,
              'height': 270,
            };
          case 'extractAudioTrackV2':
            throw PlatformException(code: 'CODEC_ERR', message: 'No audio track');
          case 'cancelClipExport':
            return true;
        }
        return null;
      };

      final mp4 = await bridge.exportMp4Clip(
        uri: 'content://v/1',
        startMs: 1000,
        endMs: 16000,
        outputPath: '/cache/exports/clip.mp4',
        mode: 'transcode',
        maxHeight: 720,
        videoBitrateMbps: 4.5,
        fps: 30,
        exportId: 'mp4_1',
      );
      expect(mp4.success, isTrue);
      expect(mp4.modeUsed, 'transcode');
      expect(mp4.durationMs, 15000);

      final gif = await bridge.exportGifToFile(
        uri: 'content://v/1',
        startMs: 0,
        endMs: 5000,
        outputPath: '/cache/exports/clip.gif',
      );
      expect(gif.success, isTrue);
      expect(gif.frameCount, 50);

      final frames = await bridge.exportGifFramesToDisk(
        uri: 'content://v/1',
        startMs: 0,
        endMs: 1000,
      );
      expect(frames.framePaths, hasLength(1));

      final audioFail = await bridge.extractAudioTrackV2(
        uri: 'content://v/1',
        outputFileName: 'track.m4a',
      );
      expect(audioFail.success, isFalse);
      expect(audioFail.errorCode, 'CODEC_ERR');

      expect(await bridge.cancelClipExport(exportId: 'mp4_1'), isTrue);
    });

    test('multi-item Continue Watching widget encodes exact native JSON keys and clamps maxItems', () async {
      Map<dynamic, dynamic>? capturedWidgetArgs;
      mockHandler = (call) async {
        if (call.method == 'updateContinueWatchingWidgetItems') {
          capturedWidgetArgs = call.arguments as Map<dynamic, dynamic>;
          return null;
        }
        return null;
      };

      final ok = await bridge.updateContinueWatchingWidgetItems(
        const [
          ContinueWatchingWidgetItem(
            uri: 'content://audio/1',
            title: 'Track 1',
            positionMs: 30000,
            durationMs: 180000,
            folderName: 'Music',
            mediaType: 'audio',
          ),
          ContinueWatchingWidgetItem(
            uri: 'content://video/2',
            title: 'Movie 2',
            positionMs: 60000,
            durationMs: 3600000,
            folderName: 'Movies',
            mediaType: 'video',
          ),
        ],
        maxItems: 99, // Clamped to 10
        accentColorInt: 0xFFE5394D,
      );

      expect(ok, isTrue);
      expect(capturedWidgetArgs, isNotNull);
      expect(capturedWidgetArgs!['maxItems'], 10);
      expect(capturedWidgetArgs!['accentColorInt'], 0xFFE5394D);

      final decoded = jsonDecode(capturedWidgetArgs!['itemsJson'] as String) as List;
      expect(decoded, hasLength(2));
      expect(decoded[0], {
        'uri': 'content://audio/1',
        'title': 'Track 1',
        'positionMs': 30000,
        'durationMs': 180000,
        'folderName': 'Music',
        'mediaType': 'audio',
      });
      expect(decoded[1]['mediaType'], 'video');

      // Widget PlatformException returns false (never fake success)
      mockHandler = (_) async => throw PlatformException(code: 'ERR');
      expect(await bridge.clearContinueWatchingWidget(), isFalse);
      expect(await bridge.setWidgetMaxItems(5), isFalse);
    });
  });
}
