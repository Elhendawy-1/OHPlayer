import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/media/audio_tag_indexer.dart';
import 'package:oh_player/data/media/video_models.dart';

AudioItem _track({
  required int id,
  required String title,
  String artist = 'Artist',
  String album = 'Album',
  String albumArtist = '',
  String genre = 'Pop',
  int year = 2024,
  int trackNumber = 0,
  int durationMs = 180000,
  int sizeBytes = 4000000,
  int albumId = 0,
}) {
  return AudioItem(
    id: id,
    contentUri: 'content://audio/$id',
    title: title,
    artist: artist,
    album: album,
    albumArtist: albumArtist,
    genre: genre,
    year: year,
    trackNumber: trackNumber,
    durationMs: durationMs,
    sizeBytes: sizeBytes,
    formatBadge: 'MP3',
    albumId: albumId,
  );
}

void main() {
  group('AudioTagIndexer.splitArtists', () {
    const defaultCfg = AudioTagSplitConfig();

    test('splits comma, ampersand, Arabic comma, semicolon, and slash', () {
      expect(
        AudioTagIndexer.splitArtists(
          'Mishary Rashid, Maher Al-Muaiqly & Saad Al-Ghamdi',
          defaultCfg,
        ),
        ['Mishary Rashid', 'Maher Al-Muaiqly', 'Saad Al-Ghamdi'],
      );
      expect(
        AudioTagIndexer.splitArtists('أحمد، خالد / علي; سامي', defaultCfg),
        ['أحمد', 'خالد', 'علي', 'سامي'],
      );
    });

    test('splits feat., ft., featuring, Arabic مع and spaced و cleanly', () {
      expect(
        AudioTagIndexer.splitArtists('Studio Sessions feat. Miles', defaultCfg),
        ['Studio Sessions', 'Miles'],
      );
      expect(
        AudioTagIndexer.splitArtists(
          'Studio Sessions (feat. Miles & Nora)',
          defaultCfg,
        ),
        ['Studio Sessions', 'Miles', 'Nora'],
      );
      expect(
        AudioTagIndexer.splitArtists('Daft Punk ft. Pharrell', defaultCfg),
        ['Daft Punk', 'Pharrell'],
      );
      expect(
        AudioTagIndexer.splitArtists('Miles Featuring Coltrane', defaultCfg),
        ['Miles', 'Coltrane'],
      );
      expect(
        AudioTagIndexer.splitArtists('الشيخ المنشاوي و الحصري', defaultCfg),
        ['الشيخ المنشاوي', 'الحصري'],
      );
      expect(
        AudioTagIndexer.splitArtists('عبد الباسط مع مصطفى إسماعيل', defaultCfg),
        ['عبد الباسط', 'مصطفى إسماعيل'],
      );
    });

    test('does not split inside words containing و or مع or balanced parens', () {
      expect(
        AudioTagIndexer.splitArtists('وليد محمود', defaultCfg),
        ['وليد محمود'],
      );
      expect(
        AudioTagIndexer.splitArtists('معلم الموسيقى', defaultCfg),
        ['معلم الموسيقى'],
      );
      expect(
        AudioTagIndexer.splitArtists('Vienna Ensemble (Live) & Guest', defaultCfg),
        ['Vienna Ensemble (Live)', 'Guest'],
      );
    });

    test('deduplicates case-insensitively while preserving first casing', () {
      expect(
        AudioTagIndexer.splitArtists('Miles Davis, miles davis & MILES DAVIS', defaultCfg),
        ['Miles Davis'],
      );
    });

    test('falls back cleanly for blank or unknown artists', () {
      expect(
        AudioTagIndexer.splitArtists('', defaultCfg),
        [AudioTagIndexer.unknownArtistFallback],
      );
      expect(
        AudioTagIndexer.splitArtists('   ', defaultCfg),
        [AudioTagIndexer.unknownArtistFallback],
      );
      expect(
        AudioTagIndexer.splitArtists('<unknown>', defaultCfg),
        [AudioTagIndexer.unknownArtistFallback],
      );
    });

    test('respects splitMultiArtists: false and custom delimiters', () {
      const noSplit = AudioTagSplitConfig(splitMultiArtists: false);
      expect(
        AudioTagIndexer.splitArtists('Artist A, Artist B & Artist C', noSplit),
        ['Artist A, Artist B & Artist C'],
      );

      const custom = AudioTagSplitConfig(delimiters: ['+', '|']);
      expect(
        AudioTagIndexer.splitArtists('Alpha + Beta | Gamma, Delta', custom),
        ['Alpha', 'Beta', 'Gamma, Delta'],
      );
    });
  });

  group('AudioTagIndexer.sortKey', () {
    test('strips English and Arabic leading articles when enabled', () {
      expect(AudioTagIndexer.sortKey('The Vienna Orchestra'), 'vienna orchestra');
      expect(AudioTagIndexer.sortKey('A Quiet Morning'), 'quiet morning');
      expect(AudioTagIndexer.sortKey('An Evening Walk'), 'evening walk');
      expect(AudioTagIndexer.sortKey('الشيخ المنشاوي'), 'شيخ المنشاوي');
      expect(AudioTagIndexer.sortKey('الحصري'), 'حصري');
    });

    test('does not strip non-article prefixes or single-word ال', () {
      expect(AudioTagIndexer.sortKey('Theme Park'), 'theme park');
      expect(AudioTagIndexer.sortKey('Alpha Wave'), 'alpha wave');
      expect(AudioTagIndexer.sortKey('ال'), 'ال');
    });

    test('preserves articles when ignoreArticles is false', () {
      expect(
        AudioTagIndexer.sortKey('The Vienna Orchestra', ignoreArticles: false),
        'the vienna orchestra',
      );
      expect(
        AudioTagIndexer.sortKey('الشيخ المنشاوي', ignoreArticles: false),
        'الشيخ المنشاوي',
      );
    });
  });

  group('AudioTagIndexer.index', () {
    test('indexes artists, albums, and genres with multi-artist splitting and accurate aggregates', () {
      final tracks = [
        _track(
          id: 1,
          title: 'Surah Al-Fatihah',
          artist: 'Mishary Rashid, Maher Al-Muaiqly',
          album: 'Quran Recitations',
          genre: 'Quran',
          trackNumber: 2,
          durationMs: 120000,
          sizeBytes: 3000000,
          albumId: 11,
        ),
        _track(
          id: 2,
          title: 'Surah Al-Ikhlas',
          artist: 'Mishary Rashid',
          album: 'Short Surahs',
          genre: 'Quran',
          trackNumber: 1,
          durationMs: 60000,
          sizeBytes: 1500000,
          albumId: 12,
        ),
        _track(
          id: 3,
          title: 'Opening Overture',
          artist: 'The Vienna Orchestra',
          album: 'Quran Recitations',
          genre: 'Classical',
          trackNumber: 1,
          durationMs: 240000,
          sizeBytes: 8000000,
        ),
      ];

      final idx = AudioTagIndexer.index(tracks);

      // Multi-artist split gives 3 distinct artists: Maher, Mishary, The Vienna Orchestra
      expect(
        idx.artists.map((a) => a.name).toList(),
        ['Maher Al-Muaiqly', 'Mishary Rashid', 'The Vienna Orchestra'],
      );
      final mishary = idx.artists.firstWhere((a) => a.name == 'Mishary Rashid');
      expect(mishary.trackCount, 2);
      expect(mishary.albumCount, 2);
      expect(mishary.totalDurationMs, 180000);
      expect(mishary.totalSizeBytes, 4500000);
      expect(mishary.coverTrack?.id, 1);

      // Album tracks sorted by trackNumber asc
      final quranAlbum =
          idx.albums.firstWhere((a) => a.name == 'Quran Recitations');
      expect(quranAlbum.trackCount, 2);
      expect(quranAlbum.albumCount, 1);
      expect(quranAlbum.tracks.map((t) => t.id).toList(), [3, 1]);

      // Genres grouped and sorted
      expect(idx.genres.map((g) => g.name).toList(), ['Classical', 'Quran']);
      final quranGenre = idx.genres.firstWhere((g) => g.name == 'Quran');
      expect(quranGenre.trackCount, 2);
      expect(quranGenre.albumCount, 2);
    });

    test('applies ignoreLeadingArticles to English and Arabic sort order', () {
      final tracks = [
        _track(id: 1, title: 'T1', artist: 'Coldplay', album: 'The X&Y', genre: 'Rock'),
        _track(id: 2, title: 'T2', artist: 'The Beatles', album: 'Abbey Road', genre: 'The Classics'),
        _track(id: 3, title: 'T3', artist: 'الشيخ المنشاوي', album: 'تلاوات', genre: 'القرآن'),
        _track(id: 4, title: 'T4', artist: 'الحصري', album: 'المصحف', genre: 'أناشيد'),
      ];

      final ignored = AudioTagIndexer.index(
        tracks,
        config: const AudioTagSplitConfig(ignoreLeadingArticles: true),
      );
      final artistsIgnored = ignored.artists.map((a) => a.name).toList();
      expect(
        artistsIgnored.indexOf('The Beatles'),
        lessThan(artistsIgnored.indexOf('Coldplay')),
      );
      expect(
        artistsIgnored.indexOf('الحصري'),
        lessThan(artistsIgnored.indexOf('الشيخ المنشاوي')),
      );

      final preserved = AudioTagIndexer.index(
        tracks,
        config: const AudioTagSplitConfig(ignoreLeadingArticles: false),
      );
      final artistsPreserved = preserved.artists.map((a) => a.name).toList();
      expect(
        artistsPreserved.indexOf('Coldplay'),
        lessThan(artistsPreserved.indexOf('The Beatles')),
      );
    });

    test('filters groups accurately by query without leaking sibling split artists', () {
      final tracks = [
        _track(
          id: 1,
          title: 'Night Duet',
          artist: 'Alpha, Beta',
          album: 'Collab LP',
          genre: 'Jazz',
        ),
        _track(
          id: 2,
          title: 'Solo Piece',
          artist: 'Gamma',
          album: 'Solo LP',
          genre: 'Ambient',
        ),
      ];

      final betaResult = AudioTagIndexer.index(tracks, query: 'beta');
      expect(betaResult.artists.map((a) => a.name).toList(), ['Beta']);
      expect(betaResult.albums.map((a) => a.name).toList(), ['Collab LP']);
      expect(betaResult.genres.map((g) => g.name).toList(), ['Jazz']);

      final emptyResult = AudioTagIndexer.index(const []);
      expect(emptyResult.isEmpty, isTrue);
    });

    test('falls back to albumArtist when artist is unknown', () {
      final tracks = [
        _track(
          id: 1,
          title: 'Track 1',
          artist: '<unknown>',
          albumArtist: 'Berlin Philharmonic',
          album: 'Symphonies',
          genre: '',
        ),
      ];

      final idx = AudioTagIndexer.index(tracks);
      expect(idx.artists.single.name, 'Berlin Philharmonic');
      expect(idx.genres.single.name, AudioTagIndexer.unknownGenreFallback);
    });

    test('prioritizes tracks with custom covers over albumId when picking group coverTrack', () {
      final tracks = [
        _track(
          id: 1,
          title: 'Track 1',
          artist: 'Same Artist',
          album: 'Shared Album',
          genre: 'Jazz',
          albumId: 42,
        ),
        _track(
          id: 2,
          title: 'Track 2',
          artist: 'Same Artist',
          album: 'Shared Album',
          genre: 'Jazz',
          albumId: 0,
        ),
      ];

      // Without customCoversByUri, albumId > 0 wins.
      final defaultIdx = AudioTagIndexer.index(tracks);
      expect(defaultIdx.artists.single.coverTrack?.id, 1);
      expect(defaultIdx.albums.single.coverTrack?.id, 1);
      expect(defaultIdx.genres.single.coverTrack?.id, 1);

      // With customCoversByUri on track 2, track 2 is prioritized as coverTrack.
      final customIdx = AudioTagIndexer.index(
        tracks,
        customCoversByUri: const {'content://audio/2': '/covers/custom.jpg'},
      );
      expect(customIdx.artists.single.coverTrack?.id, 2);
      expect(customIdx.albums.single.coverTrack?.id, 2);
      expect(customIdx.genres.single.coverTrack?.id, 2);
    });
  });
}
