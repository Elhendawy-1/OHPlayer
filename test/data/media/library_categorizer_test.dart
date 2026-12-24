import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/library_categorizer.dart';
import 'package:oh_player/data/media/video_models.dart';

void main() {
  test('classifies Movies, Series, and Courses accurately', () {
    const movie = VideoItem(
      id: 1,
      contentUri: 'u1',
      displayName: 'Dune.2024.4K.mkv',
      title: 'Dune 2024 4K',
      folderId: 'movies',
      folderName: 'Movies',
      durationMs: 7200000,
      sizeBytes: 1000000,
      width: 3840,
      height: 2160,
      mimeType: 'video/x-matroska',
      dateAddedSec: 1,
    );
    const ep1 = VideoItem(
      id: 2,
      contentUri: 'u2',
      displayName: 'Breaking.Bad.S01E01.mkv',
      title: 'Breaking Bad S01E01',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 2800000,
      sizeBytes: 500000,
      width: 1920,
      height: 1080,
      mimeType: 'video/x-matroska',
      dateAddedSec: 2,
    );
    const ep2 = VideoItem(
      id: 3,
      contentUri: 'u3',
      displayName: 'Breaking.Bad.S01E02.mkv',
      title: 'Breaking Bad S01E02',
      folderId: 'series',
      folderName: 'Series',
      durationMs: 2800000,
      sizeBytes: 500000,
      width: 1920,
      height: 1080,
      mimeType: 'video/x-matroska',
      dateAddedSec: 3,
    );
    const course = VideoItem(
      id: 4,
      contentUri: 'u4',
      displayName: 'Flutter.Compose.mp4',
      title: 'Flutter Compose',
      folderId: 'courses',
      folderName: 'Courses',
      durationMs: 1200000,
      sizeBytes: 200000,
      width: 1920,
      height: 1080,
      mimeType: 'video/mp4',
      dateAddedSec: 4,
    );

    expect(LibraryCategorizer.classify(movie), MediaCategory.movies);
    expect(LibraryCategorizer.classify(ep1), MediaCategory.series);
    expect(LibraryCategorizer.classify(course), MediaCategory.other);

    final groups =
        LibraryCategorizer.buildSeriesGroups([movie, ep2, ep1, course]);
    expect(groups.length, 1);
    expect(groups.first.episodes.length, 2);
    expect(groups.first.nextEpisode.id, ep1.id);
  });
}
