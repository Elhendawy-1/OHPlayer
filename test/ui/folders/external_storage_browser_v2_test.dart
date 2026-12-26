import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart'
    show VideoFileOperationMath;
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/folders/external_storage_browser_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FullExternalBridge extends OHPlatformBridge {
  final StreamController<Map<String, dynamic>> eventCtrl =
      StreamController<Map<String, dynamic>>.broadcast();

  List<StorageVolumeInfo> volumes = const [
    StorageVolumeInfo(
      name: 'SanDisk USB 128GB',
      path: '/storage/USB-128',
      uuid: 'USB-128',
      isRemovable: true,
      isPrimary: false,
      storageType: 'usb_flash',
      totalBytes: 128000000000,
      availableBytes: 64000000000,
      hasSafAccess: true,
      treeUri: 'content://ext/tree/USB-128',
    ),
    StorageVolumeInfo(
      name: 'Galaxy S23 (MTP)',
      path: '',
      uuid: 'MTP-1',
      isRemovable: true,
      isPrimary: false,
      storageType: 'mtp',
      isMtp: true,
      requiresSafGrant: true,
    ),
  ];

  List<SafTreeGrantInfo> grants = [
    const SafTreeGrantInfo(
      treeUri: 'content://ext/tree/SD-CARD',
      uuid: 'SD-CARD',
      displayName: 'Camera SD Card',
      isAccessible: true,
      canWrite: true,
      storageType: 'sd_card',
    ),
  ];

  final Map<String, List<DirectoryEntryInfo>> dirEntries = {
    '/storage/USB-128': [
      const DirectoryEntryInfo(
        name: 'Trips',
        path: '/storage/USB-128/Trips',
        contentUri: 'content://ext/tree/USB-128/doc/Trips',
        treeUri: 'content://ext/tree/USB-128',
        documentId: 'doc_trips',
        isDirectory: true,
        mediaType: 'folder',
      ),
      const DirectoryEntryInfo(
        name: 'Zeta_4K.mkv',
        path: '/storage/USB-128/Zeta_4K.mkv',
        contentUri: 'content://ext/tree/USB-128/doc/Zeta_4K.mkv',
        treeUri: 'content://ext/tree/USB-128',
        isDirectory: false,
        mediaType: 'video',
        mimeType: 'video/x-matroska',
        sizeBytes: 500000000,
        modifiedAtSec: 1700001000,
      ),
      const DirectoryEntryInfo(
        name: 'Alpha_Podcast.mp3',
        path: '/storage/USB-128/Alpha_Podcast.mp3',
        contentUri: 'content://ext/tree/USB-128/doc/Alpha_Podcast.mp3',
        treeUri: 'content://ext/tree/USB-128',
        isDirectory: false,
        mediaType: 'audio',
        mimeType: 'audio/mpeg',
        sizeBytes: 12000000,
        modifiedAtSec: 1700002000,
      ),
    ],
    '/storage/USB-128/Trips': [
      const DirectoryEntryInfo(
        name: 'Beach.mp4',
        path: '/storage/USB-128/Trips/Beach.mp4',
        contentUri: 'content://ext/tree/USB-128/doc/Beach.mp4',
        treeUri: 'content://ext/tree/USB-128',
        isDirectory: false,
        mediaType: 'video',
        mimeType: 'video/mp4',
        sizeBytes: 80000000,
        modifiedAtSec: 1700003000,
      ),
    ],
    '/storage/emulated/0': [
      const DirectoryEntryInfo(
        name: 'Movies',
        path: '/storage/emulated/0/Movies',
        isDirectory: true,
        mediaType: 'folder',
      ),
    ],
  };

  int safGrantRequests = 0;
  int releaseGrantCalls = 0;
  int createFolderCalls = 0;
  int renameFileCalls = 0;
  int copyCalls = 0;
  int moveCalls = 0;
  int recycleBinCalls = 0;
  int shareCalls = 0;
  int widgetSyncCalls = 0;
  bool simulateConflictOnNextTransfer = false;
  String? lastConflictPolicyUsed;
  bool sawLegacyUriKey = false;
  final List<String> seenContentUris = [];

  @override
  Stream<Map<String, dynamic>> get events => eventCtrl.stream;

  @override
  Future<List<StorageVolumeInfo>> getExternalStorageVolumesTyped() async =>
      volumes;

  @override
  Future<List<SafTreeGrantInfo>> listPersistedSafTrees() async => grants;

  @override
  Future<SafTreeGrantInfo?> requestSafTreeAccess({String? volumeUuid}) async {
    safGrantRequests++;
    const newGrant = SafTreeGrantInfo(
      treeUri: 'content://ext/tree/NEW-USB',
      uuid: 'NEW-USB',
      displayName: 'New USB Folder',
      isAccessible: true,
      canWrite: true,
      storageType: 'usb_otg',
    );
    grants = [...grants, newGrant];
    dirEntries['content://ext/tree/NEW-USB'] = const [];
    return newGrant;
  }

  @override
  Future<List<StreamableUriInfo>> pickDocumentZeroCopy({
    bool allowMultiple = false,
    List<String>? mimeTypes,
  }) async {
    return const [
      StreamableUriInfo(
        uri: 'content://com.android.externalstorage/document/ZeroCopy.mp4',
        displayName: 'ZeroCopy.mp4',
        mimeType: 'video/mp4',
        mediaType: 'video',
        sizeBytes: 50000000,
      ),
    ];
  }

  @override
  Future<bool> releaseSafTreeAccess(String treeUri) async {
    releaseGrantCalls++;
    grants = grants.where((g) => g.treeUri != treeUri).toList();
    return true;
  }

  @override
  Future<List<DirectoryEntryInfo>> browseDirectoryEnhanced({
    required String dirPath,
    String? treeUri,
    String? parentDocumentId,
    bool includeNonMedia = false,
  }) async {
    if (dirPath.isNotEmpty && dirEntries.containsKey(dirPath)) {
      return dirEntries[dirPath]!;
    }
    if (treeUri != null && dirEntries.containsKey(treeUri)) {
      return dirEntries[treeUri]!;
    }
    return const [];
  }

  @override
  Future<NativeFolderCreateResult> createFolder({
    required String parentPath,
    required String folderName,
    String? parentTreeUri,
    String? parentDocumentId,
  }) async {
    createFolderCalls++;
    final newPath = '$parentPath/$folderName';
    dirEntries[parentPath] = [
      ...(dirEntries[parentPath] ?? const []),
      DirectoryEntryInfo(
        name: folderName,
        path: newPath,
        contentUri: 'content://ext/doc/$folderName',
        treeUri: parentTreeUri ?? '',
        isDirectory: true,
        mediaType: 'folder',
      ),
    ];
    return NativeFolderCreateResult(
      success: true,
      path: newPath,
      treeUri: parentTreeUri ?? '',
      displayName: folderName,
      relativePath: folderName,
    );
  }

  @override
  Future<NativeRenameResult> renameFile({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
    String? treeUri,
  }) async {
    renameFileCalls++;
    return NativeRenameResult(
      success: true,
      newUri: contentUri,
      newDisplayName: newDisplayName,
    );
  }

  void _recordItemKeys(List<Map<String, dynamic>> items) {
    for (final item in items) {
      if (item.containsKey('uri')) sawLegacyUriKey = true;
      final cu = item['contentUri']?.toString() ?? '';
      if (cu.isNotEmpty) seenContentUris.add(cu);
    }
  }

  @override
  Future<FileConflictCheckResult> checkFileConflicts({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
  }) async {
    _recordItemKeys(items);
    if (simulateConflictOnNextTransfer) {
      simulateConflictOnNextTransfer = false;
      return FileConflictCheckResult(
        hasConflicts: true,
        conflicts: [
          FileConflictItem(
            sourceUri: items.first['contentUri'] ?? '',
            sourcePath: items.first['filePath'] ?? '',
            displayName: items.first['displayName'] ?? 'Zeta_4K.mkv',
          ),
        ],
      );
    }
    return const FileConflictCheckResult(hasConflicts: false);
  }

  @override
  Future<NativeFileBatchResult> copyFiles({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    _recordItemKeys(items);
    copyCalls++;
    lastConflictPolicyUsed = conflictPolicy;
    return NativeFileBatchResult(
      success: true,
      succeededCount: items.length,
    );
  }

  @override
  Future<NativeFileBatchResult> moveItems({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    _recordItemKeys(items);
    moveCalls++;
    lastConflictPolicyUsed = conflictPolicy;
    return NativeFileBatchResult(
      success: true,
      succeededCount: items.length,
    );
  }

  @override
  Future<NativeRecycleMoveResult> moveToRecycleBin({
    required List<Map<String, dynamic>> items,
    String? opId,
  }) async {
    _recordItemKeys(items);
    recycleBinCalls++;
    final now = DateTime.now().millisecondsSinceEpoch;
    return NativeRecycleMoveResult(
      success: true,
      succeededCount: items.length,
      stagedEntries: [
        for (var i = 0; i < items.length; i++)
          NativeRecycleStagedEntry(
            id: 'ext_rb_$i',
            originalUri: items[i]['contentUri']?.toString() ?? '',
            originalPath: items[i]['filePath']?.toString() ?? '',
            originalParentPath: '/storage/USB-128',
            originalFolderName: 'SanDisk USB 128GB',
            displayName: items[i]['displayName']?.toString() ?? 'item',
            itemType: items[i]['itemType']?.toString() ?? 'video',
            storageVolumeId: 'USB-128',
            storageTreeUri: 'content://ext/tree/USB-128',
            stagedPath: '/app/.recycle_bin/ext_rb_$i',
            deletedAt: now,
            expiresAt: VideoFileOperationMath.computeExpiresAtMs(now),
          ),
      ],
    );
  }

  @override
  Future<NativeShareResult> shareMedia({
    required List<Map<String, String>> items,
    String chooserTitle = 'Share',
  }) async {
    _recordItemKeys(items);
    shareCalls++;
    return NativeShareResult(success: true, sharedCount: items.length);
  }

  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    widgetSyncCalls++;
    return true;
  }

  @override
  Future<bool> clearContinueWatchingWidget() async {
    widgetSyncCalls++;
    return true;
  }

  @override
  Future<FolderStatsInfo> getFolderStats({
    required String folderPath,
    String? treeUri,
    String? documentId,
  }) async {
    return const FolderStatsInfo(
      videoCount: 3,
      audioCount: 1,
      totalSizeBytes: 250000000,
    );
  }

  @override
  void dispose() {
    unawaited(eventCtrl.close());
    super.dispose();
  }
}

Widget _wrapScreen({
  required _FullExternalBridge bridge,
  required InMemoryOHStore store,
  Locale locale = const Locale('en'),
  void Function(VideoItem, List<VideoItem>)? onPlayVideo,
  void Function(AudioItem, List<AudioItem>)? onPlayAudio,
}) {
  return ProviderScope(
    overrides: [
      platformBridgeProvider.overrideWithValue(bridge),
      dataStoreProvider.overrideWithValue(store),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ExternalStorageBrowserScreen(
        key: ValueKey('ext_${locale.languageCode}'),
        onPlayVideo: onPlayVideo,
        onPlayAudio: onPlayAudio,
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ExternalStorageBrowserScreen V2 (Phase 2)', () {
    testWidgets(
      'shows volume cards w/ type & capacity, MTP banner, SAF grant & revoke in EN and AR RTL',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _FullExternalBridge();
        final store = InMemoryOHStore();
        addTearDown(bridge.dispose);
        addTearDown(store.close);

        await tester.pumpWidget(
          _wrapScreen(bridge: bridge, store: store, locale: const Locale('en')),
        );
        await tester.pumpAndSettle();

        expect(find.text('SanDisk USB 128GB'), findsOneWidget);
        expect(find.text('USB Flash Drive'), findsOneWidget);
        expect(find.text('MTP Device Detected'), findsOneWidget);
        expect(find.text('Camera SD Card'), findsOneWidget);

        // Revoke persisted SAF grant
        await tester.tap(find.byTooltip('Disconnect Folder'));
        await tester.pumpAndSettle();
        expect(bridge.releaseGrantCalls, 1);
        expect(find.text('Camera SD Card'), findsNothing);

        // Request new SAF grant -> persists in OHDataStore
        await tester.tap(find.text('Connect Storage / Grant Folder Access'));
        await tester.pumpAndSettle();
        expect(bridge.safGrantRequests, 1);
        expect(
          await store.getExternalStorageGrant('content://ext/tree/NEW-USB'),
          isNotNull,
        );

        // Arabic RTL render
        await tester.pumpWidget(
          _wrapScreen(bridge: bridge, store: store, locale: const Locale('ar')),
        );
        await tester.pumpAndSettle();
        expect(find.text('فلاشة USB وكارت الذاكرة'), findsOneWidget);
        expect(find.text('تم اكتشاف جهاز MTP'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'navigates directories with Back/Forward & PopScope, plays video/audio, and recovers on live disconnect',
      (tester) async {
        final bridge = _FullExternalBridge();
        final store = InMemoryOHStore();
        addTearDown(bridge.dispose);
        addTearDown(store.close);

        VideoItem? playedVideo;
        AudioItem? playedAudio;

        await tester.pumpWidget(
          _wrapScreen(
            bridge: bridge,
            store: store,
            onPlayVideo: (v, _) => playedVideo = v,
            onPlayAudio: (a, _) => playedAudio = a,
          ),
        );
        await tester.pumpAndSettle();

        // Enter USB volume -> enter Trips subfolder
        await tester.tap(find.text('SanDisk USB 128GB'));
        await tester.pumpAndSettle();
        expect(find.text('Zeta_4K.mkv'), findsOneWidget);
        expect(find.text('Alpha_Podcast.mp3'), findsOneWidget);

        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        expect(find.text('Beach.mp4'), findsOneWidget);

        // System back (PopScope) steps up to USB root without closing screen
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Zeta_4K.mkv'), findsOneWidget);

        // Forward button returns to Trips
        await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Beach.mp4'), findsOneWidget);

        // Step back to USB root and tap video + audio
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Zeta_4K.mkv'));
        await tester.pump();
        expect(playedVideo?.displayName, 'Zeta_4K.mkv');

        await tester.tap(find.text('Alpha_Podcast.mp3'));
        await tester.pump();
        expect(playedAudio?.title, 'Alpha Podcast');

        // Live storageDisconnected pops cleanly back to volume list
        bridge.eventCtrl.add({
          'type': 'storageVolumeChanged',
          'event': 'storageDisconnected',
          'uuid': 'USB-128',
          'path': '/storage/USB-128',
        });
        await tester.pumpAndSettle();
        expect(find.text('External storage disconnected'), findsOneWidget);
        expect(find.text('Connect Storage / Grant Folder Access'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports multi-select staying active at 0, sorting, create folder, rename, copy w/ conflict dialog, share & Recycle Bin delete',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _FullExternalBridge();
        final store = InMemoryOHStore();
        addTearDown(bridge.dispose);
        addTearDown(store.close);

        await tester.pumpWidget(_wrapScreen(bridge: bridge, store: store));
        await tester.pumpAndSettle();

        await tester.tap(find.text('SanDisk USB 128GB'));
        await tester.pumpAndSettle();

        // Create folder inside external USB root
        await tester.tap(find.byIcon(Icons.create_new_folder_rounded));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Clips');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(bridge.createFolderCalls, 1);
        expect(find.text('Clips'), findsOneWidget);

        // Wait for top toast auto-dismiss so AppBar controls are unobstructed
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Open Sort sheet and sort by Size descending
        await tester.tap(find.byIcon(Icons.sort_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Size'));
        await tester.pump();
        await tester.tap(find.text('Descending'));
        await tester.pump();
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();

        // Rename via three-dot context menu
        final zetaMore = find
            .descendant(
              of: find.ancestor(
                of: find.text('Zeta_4K.mkv'),
                matching: find.byType(InkWell),
              ),
              matching: find.byIcon(Icons.more_vert_rounded),
            )
            .first;
        await tester.tap(zetaMore);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Zeta_4K_Renamed.mkv');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(bridge.renameFileCalls, 1);

        // Dismiss top toast before subsequent taps
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Long-press enters multi-select; toggling again stays active at 0!
        await tester.longPress(find.text('Zeta_4K.mkv'));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);

        await tester.tap(find.text('Zeta_4K.mkv'));
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);

        // Re-select Zeta_4K.mkv and tap Share
        await tester.tap(find.text('Zeta_4K.mkv'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(bridge.shareCalls, 1);

        // Copy with conflict -> triggers conflict dialog -> Keep Both
        bridge.simulateConflictOnNextTransfer = true;
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy · Internal Storage'));
        await tester.pumpAndSettle();
        expect(find.text('Name Conflict'), findsOneWidget);
        await tester.tap(find.text('Keep Both'));
        await tester.pumpAndSettle();
        expect(bridge.copyCalls, 1);
        expect(bridge.lastConflictPolicyUsed, 'keepBoth');

        // Delete through Recycle Bin -> stores staged item in OHDataStore
        await tester.longPress(find.text('Zeta_4K.mkv'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(bridge.recycleBinCalls, 1);
        expect(bridge.sawLegacyUriKey, isFalse);
        expect(bridge.seenContentUris, isNotEmpty);
        expect(bridge.widgetSyncCalls, greaterThanOrEqualTo(1));
        expect((await store.getAllRecycleBinItems()).length, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports zero-copy Open External File, revoked SAF permission re-grant prompt, and Folder Info',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _FullExternalBridge();
        bridge.grants = const [
          SafTreeGrantInfo(
            treeUri: 'content://ext/tree/REVOKED',
            uuid: 'REVOKED',
            displayName: 'Expired SD Card',
            isAccessible: false,
            canWrite: false,
            storageType: 'sd_card',
          ),
        ];
        final store = InMemoryOHStore();
        addTearDown(bridge.dispose);
        addTearDown(store.close);

        VideoItem? zeroCopyVideo;
        await tester.pumpWidget(
          _wrapScreen(
            bridge: bridge,
            store: store,
            onPlayVideo: (v, _) => zeroCopyVideo = v,
          ),
        );
        await tester.pumpAndSettle();

        // Revoked SAF grant shows permission-expired confirmation dialog
        await tester.tap(find.text('Expired SD Card'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Folder access permission expired. Re-grant access to restore here.',
          ),
          findsWidgets,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Zero-copy Open External File launches video directly without copying
        await tester.tap(find.text('Open from System Files / USB'));
        await tester.pumpAndSettle();
        expect(zeroCopyVideo?.displayName, 'ZeroCopy.mp4');
        expect(
          zeroCopyVideo?.contentUri,
          'content://com.android.externalstorage/document/ZeroCopy.mp4',
        );

        // Open USB root -> Folder Info on Trips subfolder
        await tester.tap(find.text('SanDisk USB 128GB'));
        await tester.pumpAndSettle();
        final tripsMore = find
            .descendant(
              of: find.ancestor(
                of: find.text('Trips'),
                matching: find.byType(InkWell),
              ),
              matching: find.byIcon(Icons.more_vert_rounded),
            )
            .first;
        await tester.tap(tripsMore);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Folder Info'));
        await tester.pumpAndSettle();
        expect(find.text('Folder Info'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
