import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/folder_tree_builder.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/oh_dialogs.dart';
import 'package:oh_player/ui/components/smart_library_hint_banner.dart';
import 'package:oh_player/ui/folders/folder_actions_sheet.dart';
import 'package:oh_player/ui/folders/folder_settings_sheet.dart';
import 'package:oh_player/ui/folders/folder_tree_view.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/playlists/playlists_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestVaultPrefsNotifier extends UserPreferencesNotifier {
  static const _initial = UserPreferences();
  @override
  Future<UserPreferences> build() async => _initial;
  @override
  Future<void> setVaultPin(String pin) async {
    state = AsyncData(
      (state.value ?? _initial).copyWith(vaultPinHash: 'mock_hash_$pin'),
    );
  }
}

class _FakeFolderBridge extends OHPlatformBridge {
  int moveFolderCalls = 0;
  String? lastMoveTargetParent;
  String? lastMoveFolderName;
  int deleteFolderCalls = 0;
  bool? lastDeleteDirectory;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<List<Map<String, dynamic>>> getTargetFolders() async => const [
        {
          'path': '/storage/emulated/0/Movies',
          'displayName': 'Movies',
          'relativePath': 'Movies',
          'videoCount': 2,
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
        {
          'path': '/storage/emulated/0/Movies/Course',
          'displayName': 'Course',
          'relativePath': 'Movies/Course',
          'videoCount': 2,
        },
        {
          'path': '/storage/emulated/0/Movies/Course/Sub',
          'displayName': 'Sub',
          'relativePath': 'Movies/Course/Sub',
          'videoCount': 0,
        },
      ];

  @override
  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async =>
      {
        'path': '${parentPath.isEmpty ? "/storage/emulated/0/Movies" : parentPath}/$folderName',
        'displayName': folderName,
        'relativePath': folderName,
        'videoCount': 0,
      };

  @override
  Future<Map<String, dynamic>> moveFolder({
    required String sourceFolderPath,
    required String folderName,
    required String targetParentPath,
    required List<Map<String, String>> items,
  }) async {
    moveFolderCalls++;
    lastMoveTargetParent = targetParentPath;
    lastMoveFolderName = folderName;
    return {
      'success': true,
      'succeededCount': items.length,
      'failedCount': 0,
      'newFolderPath': '$targetParentPath/$folderName',
      'movedUriMap': <String, String>{},
    };
  }

  @override
  Future<({bool success, int deletedCount, int failedCount, String? errorMessage})>
      deleteFolder({
    required String folderPath,
    required bool deleteDirectory,
    required List<Map<String, String>> items,
  }) async {
    deleteFolderCalls++;
    lastDeleteDirectory = deleteDirectory;
    return (
      success: true,
      deletedCount: items.length,
      failedCount: 0,
      errorMessage: null,
    );
  }
}

class _FakeMediaService extends MediaSourceService {
  _FakeMediaService(super.bridge, this._videos);

  final List<VideoItem> _videos;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => _videos;
}

const _courseVideos = [
  VideoItem(
    id: 1,
    contentUri: 'file:///storage/emulated/0/Movies/Course/L1.mp4',
    displayName: 'L1.mp4',
    title: 'Lesson 1',
    folderId: 'course_id',
    folderName: 'Course',
    durationMs: 600000,
    sizeBytes: 25000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/mp4',
    dateAddedSec: 200,
    filePath: '/storage/emulated/0/Movies/Course/L1.mp4',
  ),
  VideoItem(
    id: 2,
    contentUri: 'file:///storage/emulated/0/Movies/Course/L2.mp4',
    displayName: 'L2.mp4',
    title: 'Lesson 2',
    folderId: 'course_id',
    folderName: 'Course',
    durationMs: 600000,
    sizeBytes: 25000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/mp4',
    dateAddedSec: 190,
    filePath: '/storage/emulated/0/Movies/Course/L2.mp4',
  ),
  VideoItem(
    id: 3,
    contentUri: 'file:///storage/emulated/0/Movies/Course/L3.mp4',
    displayName: 'L3.mp4',
    title: 'Lesson 3',
    folderId: 'course_id',
    folderName: 'Course',
    durationMs: 600000,
    sizeBytes: 25000000,
    width: 1920,
    height: 1080,
    mimeType: 'video/mp4',
    dateAddedSec: 180,
    filePath: '/storage/emulated/0/Movies/Course/L3.mp4',
  ),
];

Widget _wrapFolders({
  required _FakeFolderBridge bridge,
  required InMemoryOHStore store,
  required List<VideoItem> videos,
  Locale locale = const Locale('en'),
  VoidCallback? onOpenVault,
  _TestVaultPrefsNotifier? prefsNotifier,
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider
          .overrideWithValue(_FakeMediaService(bridge, videos)),
      userPreferencesProvider
          .overrideWith(() => prefsNotifier ?? _TestVaultPrefsNotifier()),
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
      home: Scaffold(
        body: FoldersScreen(
          onOpenVault: onOpenVault ?? () {},
          onOpenPlaylists: () {},
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Folder Long-Press Actions', () {
    testWidgets(
      'Long-press & overflow button open FolderActionsBottomSheet in EN and AR RTL without overflow',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();

        for (final cfg in const [
          (size: Size(360, 800), locale: Locale('en'), label: 'Course'),
          (size: Size(360, 800), locale: Locale('ar'), label: 'Course'),
          (size: Size(844, 390), locale: Locale('ar'), label: 'Course'),
        ]) {
          tester.view.physicalSize = cfg.size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapFolders(
              bridge: bridge,
              store: store,
              videos: _courseVideos,
              locale: cfg.locale,
            ),
          );
          await tester.pumpAndSettle();

          await tester.longPress(find.text(cfg.label).first);
          await tester.pumpAndSettle();

          expect(find.byType(FolderActionsBottomSheet), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Dismiss sheet
          await tester.tap(find.byIcon(Icons.close_rounded).last);
          await tester.pumpAndSettle();
        }

        // Verify overflow button also opens the sheet
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await tester.pumpAndSettle();
        expect(find.byType(FolderActionsBottomSheet), findsOneWidget);

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      },
    );

    testWidgets('FolderTreeView long-press triggers callback', (tester) async {
      FolderTreeNode? pressedNode;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: FolderTreeView(
              videos: _courseVideos,
              folders: const [],
              onPlayVideo: (_) {},
              onFolderLongPress: (node) => pressedNode = node,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Movies'));
      await tester.pumpAndSettle();
      expect(pressedNode?.name, 'Movies');
    });

    testWidgets(
      'Add to Playlist pre-fills folder name and adds all folder videos',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          _wrapFolders(bridge: bridge, store: store, videos: _courseVideos),
        );
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Course'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to Playlist'));
        await tester.pumpAndSettle();

        expect(find.byType(AddToPlaylistBottomSheet), findsOneWidget);
        final field = tester.widget<TextField>(find.byType(TextField).last);
        expect(field.controller?.text, 'Course');

        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();

        final playlists = await store.watchPlaylists().first;
        expect(playlists.length, 1);
        expect(playlists.first.name, 'Course');
        final items = await store.watchAllPlaylistItems().first;
        expect(items.length, 3);
      },
    );

    testWidgets(
      'Move Folder filters out self, descendants, and current parent, then calls bridge.moveFolder',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          _wrapFolders(bridge: bridge, store: store, videos: _courseVideos),
        );
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Course'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move Folder'));
        await tester.pumpAndSettle();

        expect(find.byType(MoveToFolderBottomSheet), findsOneWidget);
        // Self ("Course"), descendant ("Sub"), and current parent ("Movies") are filtered out
        expect(find.text('Movies/Course'), findsNothing);
        expect(find.text('Movies/Course/Sub'), findsNothing);
        expect(find.text('Movies'), findsNothing);
        expect(find.text('Download'), findsWidgets);

        await tester.tap(find.text('Download').first);
        await tester.pumpAndSettle();

        expect(bridge.moveFolderCalls, 1);
        expect(bridge.lastMoveFolderName, 'Course');
        expect(bridge.lastMoveTargetParent, '/storage/emulated/0/Download');
      },
    );

    testWidgets(
      'Move to Vault prompts PIN setup when missing, and locks folder when PIN is configured',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();
        var openedVault = false;

        await tester.pumpWidget(
          _wrapFolders(
            bridge: bridge,
            store: store,
            videos: _courseVideos,
            onOpenVault: () => openedVault = true,
          ),
        );
        await tester.pumpAndSettle();

        // No PIN yet -> snackbar prompts setup
        await tester.longPress(find.text('Course'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move to Private Vault'));
        await tester.pumpAndSettle();
        expect(find.text('Set up a Private Vault PIN first'), findsOneWidget);
        await tester.tap(find.text('Set Vault PIN'));
        await tester.pumpAndSettle();
        expect(openedVault, isTrue);

        // Configure PIN and lock folder
        final container = ProviderScope.containerOf(
          tester.element(find.byType(FoldersScreen)),
        );
        await container.read(userPreferencesProvider.notifier).setVaultPin('1234');
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Course'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move to Private Vault'));
        await tester.pumpAndSettle();

        expect(
          container.read(extendedMetadataProvider).folderFor('course_id').isVaultLocked,
          isTrue,
        );
        expect(
          container.read(libraryProvider).lockedVaultFolders.map((f) => f.folderId),
          contains('course_id'),
        );
      },
    );

    testWidgets(
      'Delete Folder opens double-confirm for non-empty folder and calls bridge.deleteFolder',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();
        await tester.pumpWidget(
          _wrapFolders(bridge: bridge, store: store, videos: _courseVideos),
        );
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Course'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Folder'));
        await tester.pumpAndSettle();

        expect(find.byType(OhDangerDoubleConfirmDialog), findsOneWidget);
        await tester.tap(find.text('I understand these videos will be removed'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete folder & all videos'));
        await tester.pumpAndSettle();

        expect(bridge.deleteFolderCalls, 1);
        expect(bridge.lastDeleteDirectory, isTrue);
      },
    );

    testWidgets(
      'SmartLibraryHintBanner is relocated below Device Folders and Configure opens FolderSettingsSheet',
      (tester) async {
        final bridge = _FakeFolderBridge();
        final store = InMemoryOHStore();
        final uniqueVideos = [
          _courseVideos[0].copyWith(sizeBytes: 25000000),
          _courseVideos[1].copyWith(sizeBytes: 30000000),
          _courseVideos[2].copyWith(sizeBytes: 35000000),
        ];
        await tester.pumpWidget(
          _wrapFolders(bridge: bridge, store: store, videos: uniqueVideos),
        );
        await tester.pumpAndSettle();

        final folderCardY = tester.getTopLeft(find.text('Course')).dy;
        final bannerY = tester.getTopLeft(find.byType(SmartLibraryHintBanner)).dy;
        expect(bannerY, greaterThan(folderCardY));

        await tester.tap(find.text('Configure'));
        await tester.pumpAndSettle();
        expect(find.byType(FolderSettingsSheet), findsOneWidget);
      },
    );
  });
}
