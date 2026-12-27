import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/library/home_library_screen.dart';
import 'package:oh_player/ui/library/video_actions_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();
}

class _FakeMediaService extends MediaSourceService {
  _FakeMediaService() : super(_NoopBridge());

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [
        VideoItem(
          id: 1,
          contentUri: 'file:///storage/Movies/Dune.4K.mkv',
          filePath: '/storage/Movies/Dune.4K.mkv',
          displayName: 'Dune.4K.mkv',
          title: 'Dune Part Two 4K',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 120000,
          sizeBytes: 5000000,
          width: 3840,
          height: 2160,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1000,
        ),
        VideoItem(
          id: 2,
          contentUri: 'ph://ios-asset-001',
          filePath: '',
          displayName: 'IMG_001.MOV',
          title: 'Photos Clip',
          folderId: 'photos',
          folderName: 'Photos',
          durationMs: 30000,
          sizeBytes: 1000000,
          width: 1920,
          height: 1080,
          mimeType: 'video/quicktime',
          dateAddedSec: 900,
        ),
      ];
}

Widget _wrap(Widget child, SharedPreferences prefs, {Locale locale = const Locale('en')}) {
  return ProviderScope(
    key: ValueKey('scope_${locale.languageCode}'),
    overrides: [
      platformBridgeProvider.overrideWithValue(_NoopBridge()),
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      mediaSourceServiceProvider.overrideWithValue(_FakeMediaService()),
      preferencesRepositoryProvider.overrideWithValue(
        UserPreferencesRepository(prefs: prefs),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'VideoActionsBottomSheet hides secondary actions until More options is tapped',
    (tester) async {
      var played = false;
      var deleted = false;
      const video = VideoItem(
        id: 1,
        contentUri: 'file:///storage/Movies/Dune.4K.mkv',
        displayName: 'Dune.4K.mkv',
        title: 'Dune Part Two',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 120000,
        sizeBytes: 5000000,
        width: 3840,
        height: 2160,
        mimeType: 'video/x-matroska',
        dateAddedSec: 1000,
      );

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        _wrap(
          VideoActionsBottomSheet(
            video: video,
            onPlay: () => played = true,
            onToggleFavorite: () {},
            onAddToPlaylist: () {},
            onStartOver: () {},
            onMarkWatched: () {},
            onMoveToVault: () {},
            onMoveToFolder: () {},
            onDelete: () => deleted = true,
          ),
          prefs,
        ),
      );
      await tester.pumpAndSettle();

      // Primary actions visible immediately
      expect(find.text('Play Now'), findsOneWidget);
      expect(find.text('Favorite'), findsOneWidget);
      expect(find.text('Add to Playlist'), findsOneWidget);
      expect(find.text('More options'), findsOneWidget);

      // Expand More options
      await tester.tap(find.text('More options'));
      await tester.pumpAndSettle();
      expect(find.text('Less options'), findsOneWidget);
      expect(find.text('Start Over'), findsOneWidget);
      expect(find.text('Mark Watched'), findsOneWidget);
      expect(find.text('Move to Private Vault'), findsOneWidget);
      expect(find.text('Move'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Play Now'));
      await tester.pumpAndSettle();
      expect(played, isTrue);
      expect(deleted, isFalse);
    },
  );

  testWidgets(
    'HomeLibraryScreen shows single unified category bar and opens Filter & Sort sheet (EN & AR)',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        _wrap(
          HomeLibraryScreen(
            language: AppLanguage.english,
            onToggleLanguage: (_) {},
          ),
          prefs,
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      // No unlabeled refresh icon button on Home
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      // Unified category strip includes Favorites
      expect(find.text('Favorites'), findsOneWidget);
      // Filter & Sort pill present
      expect(find.text('Filter & Sort'), findsOneWidget);

      // Open unified Filter & Sort sheet
      await tester.tap(find.text('Filter & Sort'));
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Rescan Device Videos'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // Test Arabic RTL zero overflow on compact phone
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          HomeLibraryScreen(
            language: AppLanguage.arabic,
            onToggleLanguage: (_) {},
          ),
          prefs,
          locale: const Locale('ar'),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('تصفية وترتيب'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
