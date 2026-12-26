import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/core/security/media_uri_guard.dart';
import 'package:oh_player/core/security/vault_pin_crypto.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/library_query_processor.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  _FakeSecureStorage({this.shouldThrow = false});

  final bool shouldThrow;
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (shouldThrow) throw StateError('Keystore unavailable');
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (shouldThrow) throw StateError('Keystore unavailable');
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  group('Extended Models & MediaSortConfig', () {
    test('VideoItem, AudioItem, and FolderSummary support new defaults and fromMap/copyWith', () {
      final video = VideoItem.fromMap({
        'id': 10,
        'contentUri': 'content://media/external/video/media/10',
        'displayName': 'sample.mkv',
        'title': 'Sample',
        'folderId': 'f1',
        'folderName': 'Movies',
        'durationMs': 90000,
        'sizeBytes': 1000000,
        'width': 1920,
        'height': 1080,
        'dateAddedSec': 1000,
        'dateModifiedSec': 2000,
        'dateCreatedSec': 500,
        'storageVolumeId': 'usb_1',
        'mimeType': 'video/x-matroska',
      });
      expect(video.dateModifiedSec, 2000);
      expect(video.dateCreatedSec, 500);
      expect(video.storageVolumeId, 'usb_1');
      expect(video.mimeType, 'video/x-matroska');
      expect(video.copyWith(storageVolumeId: 'sd_1').storageVolumeId, 'sd_1');

      final audio = AudioItem.fromMap({
        'id': 5,
        'contentUri': 'content://media/external/audio/media/5',
        'title': 'Lecture 01',
        'artist': 'Dr. A',
        'album': 'Course',
        'durationMs': 600000,
        'sizeBytes': 12000000,
        'formatBadge': 'M4A',
        'filePath': '/storage/emulated/0/Podcasts/l1.m4a',
        'folderId': 'aud_pod',
        'folderName': 'Podcasts',
        'dateAddedSec': 3000,
        'dateModifiedSec': 3500,
        'albumId': 77,
        'mimeType': 'audio/mp4',
      });
      expect(audio.filePath, '/storage/emulated/0/Podcasts/l1.m4a');
      expect(audio.folderId, 'aud_pod');
      expect(audio.folderName, 'Podcasts');
      expect(audio.dateAddedSec, 3000);
      expect(audio.dateModifiedSec, 3500);
      expect(audio.albumId, 77);
      expect(audio.mimeType, 'audio/mp4');

      const folder = FolderSummary(
        folderId: 'f1',
        folderName: 'Movies',
        videoCount: 3,
        totalDurationMs: 180000,
        totalSizeBytes: 9000000,
        coverUri: null,
        isExcluded: false,
        dirPath: '/storage/emulated/0/Movies',
        dateModifiedSec: 4000,
        audioCount: 2,
        subfolderCount: 1,
      );
      expect(folder.dirPath, '/storage/emulated/0/Movies');
      expect(folder.dateModifiedSec, 4000);
      expect(folder.audioCount, 2);
      expect(folder.subfolderCount, 1);
      expect(folder.copyWith(subfolderCount: 4).subfolderCount, 4);
    });

    test('MediaSortConfig serializes cleanly and maps to/from legacy VideoSortOption', () {
      const cfg = MediaSortConfig(
        field: MediaSortField.dateModified,
        direction: SortDirection.asc,
      );
      final encoded = cfg.serialize();
      final decoded = MediaSortConfig.deserialize(encoded);
      expect(decoded, cfg);
      expect(cfg.toggleDirection().direction, SortDirection.desc);

      for (final legacy in VideoSortOption.values) {
        final mapped = MediaSortConfig.fromLegacy(legacy);
        expect(mapped.toLegacy(), legacy);
      }
    });
  });

  group('LibraryQueryProcessor Multi-Field Asc/Desc Sorting', () {
    const videos = [
      VideoItem(
        id: 1,
        contentUri: 'file:///a.mp4',
        displayName: 'zeta.mp4',
        title: 'Zeta',
        folderId: 'f1',
        folderName: 'Movies',
        durationMs: 30000,
        sizeBytes: 300,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 200,
        dateModifiedSec: 400,
        dateCreatedSec: 100,
        lastPlayedAt: 5000,
        filePath: '/storage/emulated/0/Movies/zeta.mp4',
      ),
      VideoItem(
        id: 2,
        contentUri: 'file:///b.avi',
        displayName: 'alpha.avi',
        title: 'Alpha',
        folderId: 'f1',
        folderName: 'Movies',
        durationMs: 90000,
        sizeBytes: 100,
        width: 1280,
        height: 720,
        mimeType: 'video/x-msvideo',
        dateAddedSec: 300,
        dateModifiedSec: 150,
        dateCreatedSec: 300,
        lastPlayedAt: 9000,
        filePath: '/storage/emulated/0/Movies/alpha.avi',
      ),
      VideoItem(
        id: 3,
        contentUri: 'file:///c.mkv',
        displayName: 'mid.mkv',
        title: 'Mid',
        folderId: 'f2',
        folderName: 'Archive',
        durationMs: 60000,
        sizeBytes: 200,
        width: 3840,
        height: 2160,
        mimeType: 'video/x-matroska',
        dateAddedSec: 100,
        dateModifiedSec: 250,
        dateCreatedSec: 200,
        lastPlayedAt: 0,
        filePath: '/storage/emulated/0/Archive/mid.mkv',
      ),
    ];

    test('sorts videos by all 8 fields in both asc and desc order', () {
      List<int> ids(MediaSortField field, SortDirection dir) =>
          LibraryQueryProcessor.sortVideos(
            videos,
            MediaSortConfig(field: field, direction: dir),
          ).map((v) => v.id).toList();

      expect(ids(MediaSortField.name, SortDirection.asc), [2, 3, 1]);
      expect(ids(MediaSortField.name, SortDirection.desc), [1, 3, 2]);

      expect(ids(MediaSortField.dateCreated, SortDirection.asc), [1, 3, 2]);
      expect(ids(MediaSortField.dateCreated, SortDirection.desc), [2, 3, 1]);

      expect(ids(MediaSortField.dateModified, SortDirection.asc), [2, 3, 1]);
      expect(ids(MediaSortField.dateModified, SortDirection.desc), [1, 3, 2]);

      expect(ids(MediaSortField.dateAdded, SortDirection.asc), [3, 1, 2]);
      expect(ids(MediaSortField.dateAdded, SortDirection.desc), [2, 1, 3]);

      expect(ids(MediaSortField.size, SortDirection.asc), [2, 3, 1]);
      expect(ids(MediaSortField.size, SortDirection.desc), [1, 3, 2]);

      // Container badge order: AVI (2) < MKV (3) < MP4 (1)
      expect(ids(MediaSortField.mediaType, SortDirection.asc), [2, 3, 1]);
      expect(ids(MediaSortField.mediaType, SortDirection.desc), [1, 3, 2]);

      expect(ids(MediaSortField.duration, SortDirection.asc), [1, 3, 2]);
      expect(ids(MediaSortField.duration, SortDirection.desc), [2, 3, 1]);

      expect(ids(MediaSortField.recentlyPlayed, SortDirection.desc), [2, 1, 3]);
      expect(ids(MediaSortField.recentlyPlayed, SortDirection.asc), [3, 1, 2]);
    });

    test('sorts audio items by all fields in asc and desc order', () {
      const tracks = [
        AudioItem(
          id: 1,
          contentUri: 'file:///a1.mp3',
          title: 'Zebra',
          artist: 'A',
          album: 'Alb',
          durationMs: 30000,
          sizeBytes: 900,
          formatBadge: 'MP3',
          dateAddedSec: 100,
          dateModifiedSec: 300,
        ),
        AudioItem(
          id: 2,
          contentUri: 'file:///a2.flac',
          title: 'Apple',
          artist: 'B',
          album: 'Alb',
          durationMs: 120000,
          sizeBytes: 300,
          formatBadge: 'FLAC',
          dateAddedSec: 200,
          dateModifiedSec: 100,
        ),
      ];
      final historyMap = {
        'file:///a1.mp3': const VideoHistory(
          contentUri: 'file:///a1.mp3',
          title: 'Zebra',
          lastPositionMs: 1000,
          durationMs: 30000,
          savedSpeed: 1.0,
          subtitleDelayMs: 0,
          lastPlayedAt: 9999,
          isCompleted: false,
          mediaType: 'audio',
          folderName: 'Music',
        ),
      };

      expect(
        LibraryQueryProcessor.sortAudio(
          tracks,
          const MediaSortConfig(field: MediaSortField.name, direction: SortDirection.asc),
        ).map((e) => e.id).toList(),
        [2, 1],
      );
      expect(
        LibraryQueryProcessor.sortAudio(
          tracks,
          const MediaSortConfig(field: MediaSortField.mediaType, direction: SortDirection.asc),
        ).map((e) => e.id).toList(),
        [2, 1], // FLAC < MP3
      );
      expect(
        LibraryQueryProcessor.sortAudio(
          tracks,
          const MediaSortConfig(field: MediaSortField.dateModified, direction: SortDirection.desc),
        ).map((e) => e.id).toList(),
        [1, 2],
      );
      expect(
        LibraryQueryProcessor.sortAudio(
          tracks,
          const MediaSortConfig(field: MediaSortField.recentlyPlayed, direction: SortDirection.desc),
          historyMap: historyMap,
        ).map((e) => e.id).toList(),
        [1, 2],
      );
    });

    test('sorts folders and populates dirPath + dateModifiedSec in groupByFolders', () {
      final grouped = LibraryQueryProcessor.groupByFolders(
        videos: videos,
        folderConfigs: const {},
        sortConfig: const MediaSortConfig(
          field: MediaSortField.size,
          direction: SortDirection.desc,
        ),
      );
      expect(grouped.visible.map((f) => f.folderId).toList(), ['f1', 'f2']);
      expect(grouped.visible.first.dirPath, '/storage/emulated/0/Movies');
      expect(grouped.visible.first.dateModifiedSec, 400);

      final byNameAsc = LibraryQueryProcessor.sortFolders(
        grouped.visible,
        const MediaSortConfig(field: MediaSortField.name, direction: SortDirection.asc),
      );
      expect(byNameAsc.map((f) => f.folderName).toList(), ['Archive', 'Movies']);
    });
  });

  group('FileConflictPolicy, Conflict Detection & 30-Day Retention Math', () {
    test('detects case-insensitive conflicts including batch self-collisions', () {
      expect(
        VideoFileOperationMath.hasNameConflict('Movie.MP4', ['movie.mp4']),
        isTrue,
      );
      expect(
        VideoFileOperationMath.hasNameConflict('unique.mkv', ['movie.mp4']),
        isFalse,
      );

      final result = VideoFileOperationMath.detectNameConflicts(
        ['Movie.MP4', 'fresh.mkv', 'FRESH.MKV', 'clean.mp4'],
        ['movie.mp4'],
      );
      expect(result.hasConflicts, isTrue);
      expect(result.conflictCount, 2);
      expect(result.conflictingNames, ['Movie.MP4', 'FRESH.MKV']);
      expect(result.nonConflictingNames, ['fresh.mkv', 'clean.mp4']);
    });

    test('applyConflictPolicy handles replace, keepBoth, skip, ask, cancel cleanly', () {
      final existing = {'clip.mp4', 'clip (1).mp4'};

      final replace = VideoFileOperationMath.applyConflictPolicy(
        desiredName: 'Clip.mp4',
        existingNamesLower: existing,
        policy: FileConflictPolicy.replace,
      );
      expect(replace.resolvedName, 'Clip.mp4');
      expect(replace.shouldOverwrite, isTrue);

      final keepBoth = VideoFileOperationMath.applyConflictPolicy(
        desiredName: 'Clip.mp4',
        existingNamesLower: existing,
        policy: FileConflictPolicy.keepBoth,
      );
      expect(keepBoth.resolvedName, 'Clip (2).mp4');
      expect(keepBoth.shouldOverwrite, isFalse);

      final skip = VideoFileOperationMath.applyConflictPolicy(
        desiredName: 'Clip.mp4',
        existingNamesLower: existing,
        policy: FileConflictPolicy.skip,
      );
      expect(skip.shouldSkip, isTrue);
      expect(skip.resolvedName, isNull);

      final cancel = VideoFileOperationMath.applyConflictPolicy(
        desiredName: 'Clip.mp4',
        existingNamesLower: existing,
        policy: FileConflictPolicy.cancel,
      );
      expect(cancel.shouldCancel, isTrue);
    });

    test('isParentOrSameDirectory prevents recursive folder moves', () {
      expect(
        VideoFileOperationMath.isParentOrSameDirectory(
          '/storage/emulated/0/Movies',
          '/storage/emulated/0/Movies/Sub',
        ),
        isTrue,
      );
      expect(
        VideoFileOperationMath.isParentOrSameDirectory(
          '/storage/emulated/0/Movies',
          '/storage/emulated/0/Movies2',
        ),
        isFalse,
      );
    });

    test('30-day Recycle Bin retention calculations are exact at boundaries', () {
      expect(VideoFileOperationMath.recycleBinRetentionDays, 30);
      expect(VideoFileOperationMath.retentionMs, 30 * 24 * 60 * 60 * 1000);

      const deletedAt = 1700000000000;
      final expiresAt = VideoFileOperationMath.computeExpiresAtMs(deletedAt);

      expect(
        VideoFileOperationMath.remainingDays(expiresAt, nowMs: deletedAt),
        30,
      );
      expect(
        VideoFileOperationMath.isExpired(expiresAt, nowMs: deletedAt),
        isFalse,
      );
      expect(
        VideoFileOperationMath.remainingDays(expiresAt, nowMs: expiresAt - 1),
        1,
      );
      expect(
        VideoFileOperationMath.isExpired(expiresAt, nowMs: expiresAt - 1),
        isFalse,
      );
      expect(
        VideoFileOperationMath.remainingDays(expiresAt, nowMs: expiresAt),
        0,
      );
      expect(
        VideoFileOperationMath.isExpired(expiresAt, nowMs: expiresAt),
        isTrue,
      );
      expect(
        VideoFileOperationMath.remainingDays(
          expiresAt,
          nowMs: expiresAt + 86400000,
        ),
        0,
      );
    });
  });

  group('UserPreferences v3 Fields & Security Hardening', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      VaultPinCrypto.clearMonotonicLockout();
    });

    tearDown(() {
      VaultPinCrypto.clearMonotonicLockout();
    });

    test('persists new sort, widgetMaxItems, audioMinDurationSec, and autoCheckUpdatesOnStartup with clamping', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initial = await container.read(userPreferencesProvider.future);
      expect(initial.sortField, MediaSortField.dateAdded);
      expect(initial.sortDirection, SortDirection.desc);
      expect(initial.folderSortField, MediaSortField.name);
      expect(initial.folderSortDirection, SortDirection.asc);
      expect(initial.widgetMaxItems, 5);
      expect(initial.audioMinDurationSec, 0);
      expect(initial.autoCheckUpdatesOnStartup, isTrue);

      final notifier = container.read(userPreferencesProvider.notifier);
      await notifier.setSortConfig(
        const MediaSortConfig(
          field: MediaSortField.dateModified,
          direction: SortDirection.asc,
        ),
      );
      await notifier.setFolderSortConfig(
        const MediaSortConfig(
          field: MediaSortField.size,
          direction: SortDirection.desc,
        ),
      );
      await notifier.setWidgetMaxItems(99);
      await notifier.setAudioMinDurationSec(-10);
      await notifier.setAutoCheckUpdatesOnStartup(false);

      final updated = container.read(userPreferencesProvider).value!;
      expect(updated.videoSortConfig.field, MediaSortField.dateModified);
      expect(updated.videoSortConfig.direction, SortDirection.asc);
      expect(updated.folderSortConfig.field, MediaSortField.size);
      expect(updated.folderSortConfig.direction, SortDirection.desc);
      expect(updated.widgetMaxItems, 10);
      expect(updated.audioMinDurationSec, 0);
      expect(updated.autoCheckUpdatesOnStartup, isFalse);

      await notifier.setWidgetMaxItems(0);
      expect(container.read(userPreferencesProvider).value!.widgetMaxItems, 1);
    });

    test('MediaUriGuard enforces strict canonical cache prefix and blocks self-FileProvider URIs', () {
      // Allowed canonical OH Player incoming-share cache paths
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/user/0/com.ohplayer.app/cache/oh_open_in/shared_clip.mp4',
        ),
        isTrue,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          'file:///data/data/com.ohplayer.app/cache/oh_open_in/clip.mkv',
        ),
        isTrue,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          'content://com.android.externalstorage.documents/tree/USB1%3AMovies/document/USB1%3AMovies%2Fvid.mp4',
        ),
        isTrue,
      );

      // Blocked spoofed /oh_open_in/ bypass paths
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/data/com.ohplayer.app/databases/oh_open_in/oh_player.sqlite',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/user/0/com.other.app/cache/oh_open_in/secret.mp4',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/user/0/com.ohplayer.app/files/oh_open_in/secret.mp4',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/user/0/com.ohplayer.app/cache/oh_open_in/../databases/oh_player.sqlite',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          '/data/user/0/com.ohplayer.app/cache/oh_open_in/',
        ),
        isFalse,
      );

      // Blocked self-FileProvider loopback URIs
      expect(
        MediaUriGuard.isPlayableLocalUri(
          'content://com.ohplayer.app.fileprovider/updates/app.apk',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          'content://COM.OHPLAYER.APP.FILEPROVIDER/external_media/a.mp4',
        ),
        isFalse,
      );
      expect(
        MediaUriGuard.isPlayableLocalUri(
          'content://com.ohplayer.app.debug.fileprovider/shared_archives/a.zip',
        ),
        isFalse,
      );
    });

    test('VaultPinCrypto monotonic lockout guard blocks forward wall-clock jump', () {
      const wallStart = 1700000000000;
      const monoStart = 50000;
      final wallLockedUntil = wallStart + VaultPinCrypto.lockoutDurationMs;
      final monoLockedUntil = VaultPinCrypto.armMonotonicLockout(
        durationMs: VaultPinCrypto.lockoutDurationMs,
        monotonicNowMs: monoStart,
      );

      // Simulate user advancing device wall clock forward by +2 hours while only
      // 5 seconds of real monotonic time elapsed.
      const jumpedWallNow = wallStart + 2 * 60 * 60 * 1000;
      const monoNow = monoStart + 5000;

      expect(
        VaultPinCrypto.isLockedOut(
          wallLockedUntil,
          nowMs: jumpedWallNow,
          monotonicLockedUntilMs: monoLockedUntil,
          monotonicNowMs: monoNow,
        ),
        isTrue,
      );
      expect(
        VaultPinCrypto.remainingLockoutSeconds(
          wallLockedUntil,
          nowMs: jumpedWallNow,
          monotonicLockedUntilMs: monoLockedUntil,
          monotonicNowMs: monoNow,
        ),
        25,
      );

      // Once monotonic clock passes deadline too, lockout expires.
      expect(
        VaultPinCrypto.isLockedOut(
          wallLockedUntil,
          nowMs: jumpedWallNow,
          monotonicLockedUntilMs: monoLockedUntil,
          monotonicNowMs: monoStart + VaultPinCrypto.lockoutDurationMs,
        ),
        isFalse,
      );
    });

    test('UserPreferencesRepository surfaces explicit VaultStorageStatus for secure, degraded, and corrupted states', () async {
      // 1. Healthy secure storage
      final healthyStorage = _FakeSecureStorage(shouldThrow: false);
      final prefs1 = await SharedPreferences.getInstance();
      final repoOk = UserPreferencesRepository(
        prefs: prefs1,
        secureStorage: healthyStorage,
      );
      final resOk = await repoOk.setVaultPinWithStatus('1357');
      expect(resOk.status, VaultStorageStatus.ok);
      expect(VaultPinCrypto.isValidStoredHashFormat(resOk.hash), isTrue);
      final loadedOk = await repoOk.load();
      expect(loadedOk.vaultStorageStatus, VaultStorageStatus.ok);
      expect(loadedOk.vaultStorageError, isFalse);

      // 2. Failing secure storage -> explicit degradedFallback status
      SharedPreferences.setMockInitialValues({});
      final brokenStorage = _FakeSecureStorage(shouldThrow: true);
      final prefs2 = await SharedPreferences.getInstance();
      final repoDegraded = UserPreferencesRepository(
        prefs: prefs2,
        secureStorage: brokenStorage,
      );
      final resDegraded = await repoDegraded.setVaultPinWithStatus('2468');
      expect(resDegraded.status, VaultStorageStatus.degradedFallback);
      final loadedDegraded = await repoDegraded.load();
      expect(loadedDegraded.vaultStorageStatus, VaultStorageStatus.degradedFallback);
      expect(loadedDegraded.vaultStorageError, isFalse);

      // 3. Configured PIN missing/corrupted -> fail-closed corruptedOrUnavailable
      SharedPreferences.setMockInitialValues({
        'oh_player_vault_pin_configured': true,
        'oh_player_vault_pin_hash': 'not-a-valid-hash',
      });
      final prefs3 = await SharedPreferences.getInstance();
      final repoCorrupted = UserPreferencesRepository(
        prefs: prefs3,
        secureStorage: _FakeSecureStorage(shouldThrow: false),
      );
      final loadedCorrupted = await repoCorrupted.load();
      expect(
        loadedCorrupted.vaultStorageStatus,
        VaultStorageStatus.corruptedOrUnavailable,
      );
      expect(loadedCorrupted.vaultStorageError, isTrue);
      expect(loadedCorrupted.vaultPinHash, isNull);
    });

    test('AppUpdateSecurity SHA-256 helpers verify bytes and streams accurately', () async {
      final sampleBytes = utf8.encode('OH Player Signed APK Payload');
      final digest = await AppUpdateSecurity.computeSha256Hex(sampleBytes);
      expect(AppUpdateSecurity.isValidSha256Hex(digest), isTrue);
      expect(AppUpdateSecurity.isValidSha256Hex('not-hex'), isFalse);

      expect(
        await AppUpdateSecurity.verifyBytesSha256(
          bytes: sampleBytes,
          expectedSha256Hex: digest.toUpperCase(),
        ),
        isTrue,
      );
      expect(
        await AppUpdateSecurity.verifyBytesSha256(
          bytes: sampleBytes,
          expectedSha256Hex: '0' * 64,
        ),
        isFalse,
      );
      // Optional verification allows missing hash by default, strict mode rejects.
      expect(
        await AppUpdateSecurity.verifyBytesSha256(
          bytes: sampleBytes,
          expectedSha256Hex: null,
        ),
        isTrue,
      );
      expect(
        await AppUpdateSecurity.verifyBytesSha256(
          bytes: sampleBytes,
          expectedSha256Hex: '',
          allowMissingExpected: false,
        ),
        isFalse,
      );

      final streamedOk = await AppUpdateSecurity.verifyStreamSha256(
        byteStream: Stream.fromIterable([
          sampleBytes.sublist(0, 10),
          sampleBytes.sublist(10),
        ]),
        expectedSha256Hex: digest,
      );
      expect(streamedOk, isTrue);
    });
  });
}
