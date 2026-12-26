import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/library_query_processor.dart';
import 'package:oh_player/data/media/video_models.dart';

void main() {
  const sampleVideos = [
    VideoItem(
      id: 1,
      contentUri: 'content://media/external/video/media/1',
      displayName: 'Dune.Part.Two.4K.mkv',
      title: 'Dune Part Two 4K',
      folderId: 'movies',
      folderName: 'Movies',
      durationMs: 90 * 60 * 1000,
      sizeBytes: 4000000000,
      width: 3840,
      height: 2160,
      mimeType: 'video/x-matroska',
      dateAddedSec: 1000,
    ),
    VideoItem(
      id: 2,
      contentUri: 'content://media/external/video/media/2',
      displayName: 'Breaking.Bad.S01E01.1080p.mkv',
      title: 'Breaking Bad S01E01 1080p',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 58 * 60 * 1000,
      sizeBytes: 1200000000,
      width: 1920,
      height: 1080,
      mimeType: 'video/x-matroska',
      dateAddedSec: 2000,
    ),
    VideoItem(
      id: 3,
      contentUri: 'content://media/external/video/media/3',
      displayName: 'الحلقة 01 - مسلسل تجريبي.mp4',
      title: 'الحلقة 01 - مسلسل تجريبي',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 10 * 60 * 1000,
      sizeBytes: 250000000,
      width: 1280,
      height: 720,
      mimeType: 'video/mp4',
      dateAddedSec: 3000,
    ),
    VideoItem(
      id: 4,
      contentUri: 'content://media/external/video/media/4',
      displayName: 'status_clip.mp4',
      title: 'status clip',
      folderId: 'whatsapp',
      folderName: 'WhatsApp Video',
      durationMs: 2000,
      sizeBytes: 500000,
      width: 640,
      height: 360,
      mimeType: 'video/mp4',
      dateAddedSec: 4000,
    ),
  ];

  test('merges history and extracts continue watching ordered by recency', () {
    final history = {
      sampleVideos[0].contentUri: VideoHistory(
        contentUri: sampleVideos[0].contentUri,
        title: sampleVideos[0].title,
        lastPositionMs: 1500000,
        durationMs: sampleVideos[0].durationMs,
        savedSpeed: 1.0,
        subtitleDelayMs: 0,
        lastPlayedAt: 5000,
        isCompleted: false,
        mediaType: 'video',
        folderName: 'Movies',
      ),
      sampleVideos[1].contentUri: VideoHistory(
        contentUri: sampleVideos[1].contentUri,
        title: sampleVideos[1].title,
        lastPositionMs: 800000,
        durationMs: sampleVideos[1].durationMs,
        savedSpeed: 1.0,
        subtitleDelayMs: 0,
        lastPlayedAt: 9000,
        isCompleted: false,
        mediaType: 'video',
        folderName: 'Series',
      ),
      sampleVideos[2].contentUri: VideoHistory(
        contentUri: sampleVideos[2].contentUri,
        title: sampleVideos[2].title,
        lastPositionMs: sampleVideos[2].durationMs,
        durationMs: sampleVideos[2].durationMs,
        savedSpeed: 1.0,
        subtitleDelayMs: 0,
        lastPlayedAt: 12000,
        isCompleted: true,
        mediaType: 'video',
        folderName: 'Series',
      ),
    };

    final merged = LibraryQueryProcessor.mergeHistory(sampleVideos, history);
    final cw = LibraryQueryProcessor.extractContinueWatching(merged, const {});

    expect(cw.length, 2);
    expect(cw[0].contentUri, sampleVideos[1].contentUri);
    expect(cw[1].contentUri, sampleVideos[0].contentUri);
  });

  test('filters short clips, Arabic search, HD_4K, and sorts accurately', () {
    final defaultList = LibraryQueryProcessor.filterAndSort(
      videos: sampleVideos,
      query: '',
      filter: VideoFilterChip.all,
      sort: VideoSortOption.dateDesc,
      excludedFolderIds: const {},
    );
    expect(defaultList.length, 3);

    final arabicSearch = LibraryQueryProcessor.filterAndSort(
      videos: sampleVideos,
      query: 'الحلقة',
      filter: VideoFilterChip.all,
      sort: VideoSortOption.dateDesc,
      excludedFolderIds: const {},
    );
    expect(arabicSearch.length, 1);
    expect(arabicSearch.first.id, 3);

    final hd4k = LibraryQueryProcessor.filterAndSort(
      videos: sampleVideos,
      query: '',
      filter: VideoFilterChip.hd4k,
      sort: VideoSortOption.sizeDesc,
      excludedFolderIds: const {},
    );
    expect(hd4k.map((v) => v.id).toList(), [1, 2]);
    expect(hd4k[0].resolutionBadge, '4K');
    expect(hd4k[1].resolutionBadge, '1080p');
  });

  test('groups folders and separates excluded folders', () {
    const configs = {
      'movies': FolderConfig(
        folderId: 'movies',
        folderName: 'Movies',
        isExcluded: true,
      ),
    };
    final result = LibraryQueryProcessor.groupByFolders(
      videos: sampleVideos,
      folderConfigs: configs,
    );

    expect(result.visible.length, 1);
    expect(result.visible[0].folderName, 'Series');
    expect(result.visible[0].videoCount, 2);

    expect(result.excluded.length, 1);
    expect(result.excluded[0].folderName, 'Movies');
    expect(result.excluded[0].isExcluded, isTrue);
  });
}
