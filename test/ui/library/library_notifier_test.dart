import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMediaSourceService extends MediaSourceService {
  _FakeMediaSourceService(this.items) : super(OHPlatformBridge());

  final List<VideoItem> items;

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => items;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  test('LibraryNotifier filters vaulted videos, excludes folders, and persists skip intro',
      () async {
    const sample = [
      VideoItem(
        id: 1,
        contentUri: 'file:///movies/dune.mkv',
        displayName: 'Dune.4K.mkv',
        title: 'Dune 4K',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 7200000,
        sizeBytes: 2000000000,
        width: 3840,
        height: 2160,
        mimeType: 'video/x-matroska',
        dateAddedSec: 100,
      ),
      VideoItem(
        id: 2,
        contentUri: 'file:///series/show_s01e01.mkv',
        displayName: 'Show.S01E01.mkv',
        title: 'Show S01E01',
        folderId: 'series',
        folderName: 'Series',
        durationMs: 2400000,
        sizeBytes: 500000000,
        width: 1920,
        height: 1080,
        mimeType: 'video/x-matroska',
        dateAddedSec: 200,
      ),
    ];

    final store = InMemoryOHStore();
    final container = ProviderContainer(
      overrides: [
        dataStoreProvider.overrideWithValue(store),
        mediaSourceServiceProvider
            .overrideWithValue(_FakeMediaSourceService(sample)),
      ],
    );
    addTearDown(container.dispose);

    // Trigger build & wait for async load
    container.read(libraryProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final initial = container.read(libraryProvider);
    expect(initial.totalCount, 2);
    expect(initial.visibleFolders.length, 2);

    final notifier = container.read(libraryProvider.notifier);

    // Move movie to Vault -> must disappear from Home & Folders
    await notifier.addToVault(sample[0]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final afterVault = container.read(libraryProvider);
    expect(afterVault.totalCount, 1);
    expect(afterVault.vaultCount, 1);

    // Set Skip Intro for Series folder
    final seriesFolder = afterVault.visibleFolders.first;
    notifier.selectFolder(seriesFolder);
    await notifier.updateFolderSkipIntro('series', 'Series', 60);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(libraryProvider).selectedFolderSkipIntroSec, 60);

    // Hide Series folder -> moves to excluded
    await notifier.toggleFolderExcluded(seriesFolder);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(libraryProvider).visibleFolders, isEmpty);
    expect(container.read(libraryProvider).excludedFolders.length, 1);
  });
}
