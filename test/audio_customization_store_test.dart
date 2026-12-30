import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/store/audio_customization_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AudioCustomizationNotifier', () {
    test('exposes expected defaults and enforces at least one visible tab', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initial = container.read(audioCustomizationProvider);
      expect(initial.tabOrder, AudioCustomizationState.defaultTabOrder);
      expect(initial.visibleTabs, AudioCustomizationState.defaultTabOrder);
      expect(initial.splitMultiArtists, isTrue);
      expect(initial.ignoreLeadingArticles, isTrue);
      expect(initial.notificationShowFavorite, isTrue);
      expect(initial.notificationShowShuffle, isTrue);
      expect(initial.notificationShowRepeat, isFalse);
      expect(initial.audioFoldersHierarchical, isFalse);

      final notifier = container.read(audioCustomizationProvider.notifier);

      // Hide 6 of the 7 tabs — all succeed
      for (final tab in AudioSectionTabId.values.skip(1)) {
        expect(notifier.toggleTabVisibility(tab), isTrue);
      }
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        [AudioSectionTabId.tracks],
      );

      // Attempting to hide the last visible tab returns false and leaves it visible
      expect(notifier.toggleTabVisibility(AudioSectionTabId.tracks), isFalse);
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        [AudioSectionTabId.tracks],
      );

      // Unhiding a tab succeeds
      expect(notifier.toggleTabVisibility(AudioSectionTabId.artists), isTrue);
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        [AudioSectionTabId.tracks, AudioSectionTabId.artists],
      );

      // Reset restores all 7 tabs in default order
      notifier.resetTabs();
      expect(
        container.read(audioCustomizationProvider).visibleTabs,
        AudioCustomizationState.defaultTabOrder,
      );
    });

    test('reorders tabs cleanly using ReorderableListView.onReorderItem index semantics', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(audioCustomizationProvider.notifier);

      // Move index 0 (tracks) to destination index 2 (after folders, artists)
      notifier.reorderTab(0, 2);
      expect(
        container.read(audioCustomizationProvider).tabOrder.take(4).toList(),
        [
          AudioSectionTabId.folders,
          AudioSectionTabId.artists,
          AudioSectionTabId.tracks,
          AudioSectionTabId.albums,
        ],
      );

      // Move last tab (favorites, index 6) to index 0
      notifier.reorderTab(6, 0);
      expect(
        container.read(audioCustomizationProvider).tabOrder.first,
        AudioSectionTabId.favorites,
      );
    });

    test('persists full customization state round-trip via SharedPreferences', () async {
      final container1 = ProviderContainer();
      final notifier1 = container1.read(audioCustomizationProvider.notifier);

      notifier1.reorderTab(2, 0); // artists first
      notifier1.toggleTabVisibility(AudioSectionTabId.genres);
      notifier1.setSplitMultiArtists(false);
      notifier1.setArtistDelimiters([',', ' و ', 'feat.']);
      notifier1.setIgnoreLeadingArticles(false);
      notifier1.setNotificationActions(
        showFavorite: false,
        showShuffle: true,
        showRepeat: true,
      );
      notifier1.setAudioFoldersHierarchical(true);
      notifier1.setFolderDisplayNameOverride('/Music/Quran/', 'Quran Recitations');
      notifier1.saveSingleTagOverride(
        const AudioTagOverride(
          contentUri: 'content://audio/1',
          title: 'Custom Title',
          artist: 'Custom Artist',
          album: 'Custom Album',
          albumArtist: 'Album Master',
          genre: 'Spiritual',
          year: 2025,
          trackNumber: 3,
          comment: 'Remastered',
          customCoverPath: '/tmp/cover.jpg',
        ),
      );
      await notifier1.flushNow();
      final savedState = container1.read(audioCustomizationProvider);
      container1.dispose();

      // Reload into a brand-new ProviderContainer
      final container2 = ProviderContainer();
      addTearDown(container2.dispose);
      await container2.read(audioCustomizationProvider.notifier).loadNow();
      final restored = container2.read(audioCustomizationProvider);

      expect(restored, savedState);
      expect(restored.tabOrder.first, AudioSectionTabId.artists);
      expect(restored.hiddenTabs, {AudioSectionTabId.genres});
      expect(restored.artistDelimiters, [',', ' و ', 'feat.']);
      expect(restored.notificationShowFavorite, isFalse);
      expect(restored.notificationShowRepeat, isTrue);
      expect(restored.audioFoldersHierarchical, isTrue);
      expect(restored.folderDisplayNameFor('music\\quran'), 'Quran Recitations');
      expect(restored.tagOverrideFor('content://audio/1')?.year, 2025);
    });

    test('applies single and batch tag overrides without clobbering untouched fields', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(audioCustomizationProvider.notifier);

      const t1 = AudioItem(
        id: 1,
        contentUri: 'content://audio/1',
        title: 'Original 1',
        artist: 'Old Artist 1',
        album: 'Old Album',
        genre: 'Pop',
        year: 2020,
        trackNumber: 1,
        durationMs: 120000,
        sizeBytes: 3000000,
        formatBadge: 'MP3',
      );
      const t2 = AudioItem(
        id: 2,
        contentUri: 'content://audio/2',
        title: 'Original 2',
        artist: 'Old Artist 2',
        album: 'Old Album',
        genre: 'Rock',
        year: 2021,
        trackNumber: 2,
        durationMs: 150000,
        sizeBytes: 3500000,
        formatBadge: 'MP3',
      );

      // Give t1 a single override with custom cover first
      notifier.saveSingleTagOverride(
        const AudioTagOverride(
          contentUri: 'content://audio/1',
          title: 'Edited 1',
          customCoverPath: '/covers/c1.jpg',
        ),
      );

      // Apply batch patch changing ONLY album & genre across both tracks
      notifier.saveBatchTagOverrides(
        [t1.contentUri, t2.contentUri],
        const AudioTagBatchPatch(
          album: 'Unified Anthology',
          genre: 'Classical',
        ),
      );

      final patched = notifier.applyTagOverrides([t1, t2]);
      expect(patched[0].title, 'Edited 1'); // preserved!
      expect(patched[0].artist, 'Old Artist 1'); // untouched!
      expect(patched[0].album, 'Unified Anthology');
      expect(patched[0].genre, 'Classical');
      expect(
        container
            .read(audioCustomizationProvider)
            .tagOverrideFor(t1.contentUri)
            ?.customCoverPath,
        '/covers/c1.jpg', // preserved!
      );

      expect(patched[1].title, 'Original 2'); // untouched!
      expect(patched[1].album, 'Unified Anthology');
      expect(patched[1].genre, 'Classical');
      expect(patched[1].year, 2021); // untouched!

      // Batch patch with clearCover: true removes customCoverPath
      notifier.saveBatchTagOverrides(
        [t1.contentUri],
        const AudioTagBatchPatch(clearCover: true),
      );
      expect(
        container
            .read(audioCustomizationProvider)
            .tagOverrideFor(t1.contentUri)
            ?.customCoverPath,
        isNull,
      );
    });

    test('fromJson gracefully recovers from corrupt/partial tab state', () {
      final restored = AudioCustomizationState.fromJson(
        jsonDecode(
          jsonEncode({
            'tabOrder': ['artists', 'unknown_tab'],
            'hiddenTabs': AudioSectionTabId.values.map((e) => e.key).toList(),
            'artistDelimiters': ['   ', ''],
          }),
        ) as Map<String, dynamic>,
      );

      expect(restored.tabOrder.length, AudioSectionTabId.values.length);
      expect(restored.tabOrder.first, AudioSectionTabId.artists);
      expect(restored.visibleTabs, isNotEmpty);
      expect(restored.visibleTabs, [AudioSectionTabId.artists]);
      expect(
        restored.artistDelimiters,
        AudioCustomizationState.defaultArtistDelimiters,
      );
    });

    test('migrateTrackUri moves tag overrides and exportJson/importJson round-trips cleanly', () async {
      final container1 = ProviderContainer();
      addTearDown(container1.dispose);
      final notifier1 = container1.read(audioCustomizationProvider.notifier);

      notifier1.setSplitMultiArtists(false);
      notifier1.setNotificationActions(showRepeat: true);
      notifier1.saveSingleTagOverride(
        const AudioTagOverride(
          contentUri: 'content://audio/old',
          title: 'Renamed Track',
          customCoverPath: '/covers/c.jpg',
        ),
      );
      await notifier1.migrateTrackUri('content://audio/old', 'content://audio/new');

      final migratedState = container1.read(audioCustomizationProvider);
      expect(migratedState.tagOverrideFor('content://audio/old'), isNull);
      expect(
        migratedState.tagOverrideFor('content://audio/new')?.title,
        'Renamed Track',
      );
      expect(
        migratedState.tagOverrideFor('content://audio/new')?.customCoverPath,
        '/covers/c.jpg',
      );

      final exported = notifier1.exportJson();

      // Import into fresh container after clearing SharedPreferences
      SharedPreferences.setMockInitialValues({});
      final container2 = ProviderContainer();
      addTearDown(container2.dispose);
      await container2.read(audioCustomizationProvider.notifier).importJson(exported);

      expect(container2.read(audioCustomizationProvider), migratedState);
    });

    test('showCoverLiveLyrics defaults true and persists across JSON round-trip', () async {
      final container1 = ProviderContainer();
      addTearDown(container1.dispose);
      expect(
        container1.read(audioCustomizationProvider).showCoverLiveLyrics,
        isTrue,
      );

      final notifier1 = container1.read(audioCustomizationProvider.notifier);
      notifier1.setShowCoverLiveLyrics(false);
      await notifier1.flushNow();

      expect(
        container1.read(audioCustomizationProvider).showCoverLiveLyrics,
        isFalse,
      );

      final jsonRoundTrip = AudioCustomizationState.fromJson(
        container1.read(audioCustomizationProvider).toJson(),
      );
      expect(jsonRoundTrip.showCoverLiveLyrics, isFalse);

      // Backward compatibility when older JSON omits showCoverLiveLyrics
      final legacy = AudioCustomizationState.fromJson(const {});
      expect(legacy.showCoverLiveLyrics, isTrue);

      // Reload from SharedPreferences into a fresh container
      final container2 = ProviderContainer();
      addTearDown(container2.dispose);
      await container2.read(audioCustomizationProvider.notifier).loadNow();
      expect(
        container2.read(audioCustomizationProvider).showCoverLiveLyrics,
        isFalse,
      );
    });
  });
}
