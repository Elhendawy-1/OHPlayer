import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/episode_grouper.dart';
import 'package:oh_player/data/media/video_models.dart';

VideoItem _fakeVideo({required int id, required String title}) => VideoItem(
      id: id,
      contentUri: 'content://media/external/video/media/$id',
      title: title,
      displayName: title,
      folderId: 'series',
      folderName: 'Series',
      durationMs: 2400000,
      sizeBytes: 500000000,
      dateAddedSec: 1700000000,
      width: 1920,
      height: 1080,
      mimeType: 'video/x-matroska',
    );

void main() {
  test('parse English season/episode and cross formats', () {
    final se = EpisodeGrouper.parse('Breaking.Bad.S01E05.1080p.mkv');
    expect(se, isNotNull);
    expect(se!.season, 1);
    expect(se.episode, 5);
    expect(se.badge, 'S01E05');
    expect(se.seriesKey, 'breaking bad');

    final cross = EpisodeGrouper.parse('Dark 2x07.mp4');
    expect(cross, isNotNull);
    expect(cross!.season, 2);
    expect(cross.episode, 7);
    expect(cross.badge, 'S02E07');
  });

  test('parse Arabic episode formats', () {
    final ar1 = EpisodeGrouper.parse('الحلقة 05 - مسلسل تجريبي.mp4');
    expect(ar1, isNotNull);
    expect(ar1!.episode, 5);
    expect(ar1.badge, 'E05');

    final ar2 = EpisodeGrouper.parse('مسلسل ح 3.mkv');
    expect(ar2, isNotNull);
    expect(ar2!.episode, 3);
    expect(ar2.badge, 'E03');
  });

  test('findNextEpisode sorts and matches series', () {
    final ep2 = _fakeVideo(id: 2, title: 'Show.S01E02.mkv');
    final ep1 = _fakeVideo(id: 1, title: 'Show.S01E01.mkv');
    final other = _fakeVideo(id: 3, title: 'Other.S01E03.mkv');

    final next = EpisodeGrouper.findNextEpisode(ep1, [ep2, ep1, other]);
    expect(next?.id, ep2.id);

    final none = EpisodeGrouper.findNextEpisode(ep2, [ep2, ep1, other]);
    expect(none, isNull);
  });
}
