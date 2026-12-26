import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/security/app_update_security.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/search/universal_search_engine.dart';
import 'package:oh_player/data/store/extended_metadata_models.dart';
import 'package:oh_player/data/update/app_update_models.dart';

void main() {
  const videos = [
    VideoItem(
      id: 1,
      contentUri: 'file:///movies/inception.mkv',
      displayName: 'Inception.mkv',
      title: 'Inception',
      folderId: 'movies',
      folderName: 'Movies',
      durationMs: 8880000,
      sizeBytes: 4000000000,
      width: 1920,
      height: 1080,
      dateAddedSec: 1000,
    ),
    VideoItem(
      id: 2,
      contentUri: 'file:///hidden/secret_inception.mkv',
      displayName: 'secret_inception.mkv',
      title: 'Secret Inception Behind The Scenes',
      folderId: 'hidden_folder',
      folderName: 'Hidden Folder',
      durationMs: 600000,
      sizeBytes: 200000000,
      width: 1280,
      height: 720,
      dateAddedSec: 900,
    ),
  ];

  const audioTracks = [
    AudioItem(
      id: 10,
      contentUri: 'file:///music/hans_zimmer_time.flac',
      title: 'Time (Inception Soundtrack)',
      artist: 'Hans Zimmer',
      album: 'Inception OST',
      durationMs: 275000,
      sizeBytes: 32000000,
      formatBadge: 'FLAC',
      folderId: 'music',
      folderName: 'Soundtracks',
    ),
    AudioItem(
      id: 11,
      contentUri: 'file:///hidden_audio/draft_time.mp3',
      title: 'Hidden Time Draft',
      artist: 'Private',
      album: 'Drafts',
      durationMs: 60000,
      sizeBytes: 1000000,
      formatBadge: 'MP3',
      folderId: 'hidden_folder',
      folderName: 'Hidden Folder',
    ),
  ];

  const folders = [
    FolderSummary(
      folderId: 'movies',
      folderName: 'Movies Collection',
      videoCount: 4,
      audioCount: 1,
      totalDurationMs: 10000000,
      totalSizeBytes: 8000000000,
      coverUri: null,
      isExcluded: false,
    ),
    FolderSummary(
      folderId: 'hidden_folder',
      folderName: 'Hidden Movies',
      videoCount: 2,
      totalDurationMs: 600000,
      totalSizeBytes: 200000000,
      coverUri: null,
      isExcluded: true,
    ),
  ];

  final playlists = [
    PlaylistSummary(
      id: 1,
      name: 'Inception Marathon',
      videos: [videos[0]],
      coverUri: null,
      totalDurationMs: 8880000,
      updatedAt: 2000,
    ),
  ];

  const bookmarks = [
    VideoBookmark(
      id: 1,
      contentUri: 'file:///movies/inception.mkv',
      positionMs: 360000,
      label: 'Inception hallway fight',
      createdAt: 100,
    ),
    VideoBookmark(
      id: 2,
      contentUri: 'file:///hidden/secret_inception.mkv',
      positionMs: 120000,
      label: 'Inception hidden clip',
      createdAt: 101,
    ),
  ];

  const subtitleIndex = {
    'file:///movies/inception.mkv': SubtitleSearchDoc(
      contentUri: 'file:///movies/inception.mkv',
      title: 'Inception',
      cues: [(startMs: 540000, text: 'We need to go deeper into inception.')],
    ),
    'file:///hidden/secret_inception.mkv': SubtitleSearchDoc(
      contentUri: 'file:///hidden/secret_inception.mkv',
      title: 'Secret',
      cues: [(startMs: 10000, text: 'Secret inception dialogue.')],
    ),
  };

  group('UniversalSearchEngine Audio, Excluded Folders & Metadata', () {
    test('searches audio tracks by title, artist, album & folder and returns SearchHitKind.audio', () {
      final hits = UniversalSearchEngine.search(
        query: 'zimmer',
        videos: videos,
        folders: folders,
        playlists: playlists,
        audioTracks: audioTracks,
      );

      expect(hits.length, 1);
      expect(hits.single.kind, SearchHitKind.audio);
      expect(hits.single.audio?.id, 10);
      expect(hits.single.title, 'Time (Inception Soundtrack)');
      expect(hits.single.subtitle, 'Hans Zimmer');
      expect(hits.single.contentUri, 'file:///music/hans_zimmer_time.flac');
    });

    test('excludes hidden folders consistently across videos, audio, folders, bookmarks & subtitles', () {
      final hits = UniversalSearchEngine.search(
        query: 'inception',
        videos: videos,
        folders: folders,
        playlists: playlists,
        audioTracks: audioTracks,
        bookmarks: bookmarks,
        subtitleIndex: subtitleIndex,
        excludedFolderIds: const {'hidden_folder'},
      );

      // Hidden video, hidden bookmark, and hidden subtitle cue must all be excluded.
      expect(
        hits.any((h) => h.contentUri == 'file:///hidden/secret_inception.mkv'),
        isFalse,
      );
      expect(
        hits.any((h) => h.contentUri == 'file:///hidden_audio/draft_time.mp3'),
        isFalse,
      );

      // Visible matches across every kind remain intact with structured metadata.
      expect(hits.where((h) => h.kind == SearchHitKind.video).length, 1);
      expect(hits.where((h) => h.kind == SearchHitKind.audio).length, 1);

      final playlistHit =
          hits.singleWhere((h) => h.kind == SearchHitKind.playlist);
      expect(playlistHit.itemCount, 1);
      expect(playlistHit.subtitle, '1 videos');

      final bookmarkHit =
          hits.singleWhere((h) => h.kind == SearchHitKind.bookmark);
      expect(bookmarkHit.timestampMs, 360000);

      final subtitleHit =
          hits.singleWhere((h) => h.kind == SearchHitKind.subtitleCue);
      expect(subtitleHit.timestampMs, 540000);
    });

    test('folder search excludes hidden folders and exposes structured itemCount (videos + audio)', () {
      final hits = UniversalSearchEngine.search(
        query: 'movies',
        videos: videos,
        folders: folders,
        playlists: playlists,
        excludedFolderIds: const {'hidden_folder'},
      );

      final folderHits =
          hits.where((h) => h.kind == SearchHitKind.folder).toList();
      expect(folderHits.length, 1);
      expect(folderHits.single.folder?.folderId, 'movies');
      expect(folderHits.single.itemCount, 5); // 4 videos + 1 audio
      expect(folderHits.single.subtitle, '4 videos');
    });

    test('filters vaulted URIs from videos, bookmarks, subtitles and excludedAudioFolderIds from audio', () {
      final hits = UniversalSearchEngine.search(
        query: 'inception',
        videos: videos,
        folders: folders,
        playlists: playlists,
        audioTracks: audioTracks,
        bookmarks: bookmarks,
        subtitleIndex: subtitleIndex,
        excludedUris: const {'file:///movies/inception.mkv'},
        excludedAudioFolderIds: const {'music'},
      );

      // Vaulted video, its bookmark, and its indexed subtitle cues MUST NOT leak.
      expect(
        hits.any((h) => h.contentUri == 'file:///movies/inception.mkv'),
        isFalse,
      );
      expect(
        hits.any((h) => h.kind == SearchHitKind.subtitleCue &&
            h.contentUri == 'file:///movies/inception.mkv'),
        isFalse,
      );
      // Excluded audio folder tracks MUST NOT leak.
      expect(
        hits.any((h) => h.contentUri == 'file:///music/hans_zimmer_time.flac'),
        isFalse,
      );
    });
  });

  group('AppUpdateInfo optional SHA-256 parsing & stream verification', () {
    test('parses optional variant SHA-256 and verifies downloaded APK bytes', () async {
      final payloadBytes = 'fake-apk-binary-payload'.codeUnits;
      final expectedHex = await AppUpdateSecurity.computeSha256Hex(payloadBytes);

      final info = AppUpdateInfo.tryParseManifestJson({
        'version': '2.6.0',
        'priority': 'routine',
        'arm64Url':
            'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.6.0/OH-Player-arm64.apk',
        'universalUrl':
            'https://github.com/Elhendawy-1/OHPlayer/releases/download/v2.6.0/OH-Player-universal.apk',
        'arm64Sha256': expectedHex,
        'universalSha256': '0' * 64,
      });

      expect(info, isNotNull);
      expect(info!.pickApkSha256(const ['arm64-v8a']), expectedHex);
      expect(info.pickApkSha256(const ['armeabi-v7a']), '0' * 64);

      expect(
        await AppUpdateSecurity.verifyStreamSha256(
          byteStream: Stream.value(payloadBytes),
          expectedSha256Hex: info.pickApkSha256(const ['arm64-v8a']),
          allowMissingExpected: false,
        ),
        isTrue,
      );
      expect(
        await AppUpdateSecurity.verifyStreamSha256(
          byteStream: Stream.value(payloadBytes),
          expectedSha256Hex: info.pickApkSha256(const ['armeabi-v7a']),
          allowMissingExpected: false,
        ),
        isFalse,
      );
    });
  });
}
