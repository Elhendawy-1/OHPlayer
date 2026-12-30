import 'package:oh_player/data/media/video_models.dart';

/// Deterministic sample media catalog strictly for unit and widget tests.
abstract final class TestMediaFixtures {
  TestMediaFixtures._();

  static List<AudioItem> sampleAudio() => const [
        AudioItem(
          id: 1,
          contentUri: 'qa://audio/midnight_jazz.mp3',
          title: 'Midnight Jazz Podcast',
          artist: 'Studio Sessions feat. Miles',
          album: 'Late Night',
          albumArtist: 'Studio Sessions',
          genre: 'Jazz',
          year: 2024,
          trackNumber: 1,
          comment: 'Recorded live in studio session',
          durationMs: 185000,
          sizeBytes: 4200000,
          formatBadge: 'MP3',
          mimeType: 'audio/mpeg',
          folderId: 'podcasts',
          folderName: 'Podcasts',
          filePath: '/storage/emulated/0/Music/Podcasts/midnight_jazz.mp3',
          dateAddedSec: 1735000700,
          dateModifiedSec: 1735000700,
          albumId: 101,
        ),
        AudioItem(
          id: 2,
          contentUri: 'qa://audio/flutter_deep_dive.m4a',
          title: 'Flutter Architecture Deep Dive',
          artist: 'OH Engineering & Design',
          album: 'Tech Talks',
          albumArtist: 'OH Engineering',
          genre: 'Podcast',
          year: 2025,
          trackNumber: 2,
          comment: 'Deep dive into Riverpod and clean module seams',
          durationMs: 420000,
          sizeBytes: 9800000,
          formatBadge: 'M4A',
          mimeType: 'audio/mp4',
          folderId: 'podcasts_tech',
          folderName: 'Tech Talks',
          filePath:
              '/storage/emulated/0/Music/Podcasts/Tech Talks/flutter_deep_dive.m4a',
          dateAddedSec: 1735000600,
          dateModifiedSec: 1735000600,
          albumId: 102,
        ),
        AudioItem(
          id: 3,
          contentUri: 'qa://audio/symphony_9.flac',
          title: 'Beethoven Symphony No. 9',
          artist: 'The Vienna Orchestra',
          album: 'Classical Masterpieces',
          albumArtist: 'The Vienna Orchestra',
          genre: 'Classical',
          year: 2021,
          trackNumber: 9,
          comment: 'Lossless 24-bit concert recording',
          durationMs: 540000,
          sizeBytes: 38400000,
          formatBadge: 'FLAC',
          mimeType: 'audio/flac',
          folderId: 'classical',
          folderName: 'Classical',
          filePath: '/storage/emulated/0/Music/Classical/symphony_9.flac',
          dateAddedSec: 1735000500,
          dateModifiedSec: 1735000500,
          albumId: 103,
        ),
        AudioItem(
          id: 4,
          contentUri: 'qa://audio/surah_al_mulk.mp3',
          title: 'Surah Al-Mulk',
          artist: 'Mishary Rashid, Maher Al-Muaiqly',
          album: 'Selected Recitations',
          albumArtist: 'Mishary Rashid',
          genre: 'Quran',
          year: 2023,
          trackNumber: 67,
          comment: 'Evening recitation in high clarity',
          durationMs: 492000,
          sizeBytes: 11800000,
          formatBadge: 'MP3',
          mimeType: 'audio/mpeg',
          folderId: 'quran_mishary',
          folderName: 'Mishary',
          filePath:
              '/storage/emulated/0/Music/Quran/Mishary/surah_al_mulk.mp3',
          dateAddedSec: 1735000400,
          dateModifiedSec: 1735000400,
          albumId: 104,
        ),
        AudioItem(
          id: 5,
          contentUri: 'qa://audio/surah_al_kahf.mp3',
          title: 'سورة الكهف - تلاوة خاشعة',
          artist: 'الشيخ المنشاوي و الحصري',
          album: 'التلاوات المجودة',
          albumArtist: 'الشيخ المنشاوي',
          genre: 'القرآن الكريم',
          year: 2020,
          trackNumber: 18,
          comment: 'تلاوة مجودة بجودة صوت عالية',
          durationMs: 1620000,
          sizeBytes: 25900000,
          formatBadge: 'MP3',
          mimeType: 'audio/mpeg',
          folderId: 'quran_minshawi',
          folderName: 'Minshawi',
          filePath:
              '/storage/emulated/0/Music/Quran/Minshawi/surah_al_kahf.mp3',
          dateAddedSec: 1735000300,
          dateModifiedSec: 1735000300,
          albumId: 105,
        ),
        AudioItem(
          id: 6,
          contentUri: 'qa://audio/surah_ar_rahman.m4a',
          title: 'Surah Ar-Rahman',
          artist: 'Mishary Rashid',
          album: 'Selected Recitations',
          albumArtist: 'Mishary Rashid',
          genre: 'Quran',
          year: 2023,
          trackNumber: 55,
          comment: 'Studio recitation edition',
          durationMs: 745000,
          sizeBytes: 17200000,
          formatBadge: 'M4A',
          mimeType: 'audio/mp4',
          folderId: 'quran_mishary',
          folderName: 'Mishary',
          filePath:
              '/storage/emulated/0/Music/Quran/Mishary/surah_ar_rahman.m4a',
          dateAddedSec: 1735000200,
          dateModifiedSec: 1735000200,
          albumId: 104,
        ),
        AudioItem(
          id: 7,
          contentUri: 'qa://audio/moonlight_sonata.flac',
          title: 'A Nocturne in C-Sharp Minor',
          artist: 'The Vienna Orchestra; Clara Schumann',
          album: 'Classical Masterpieces',
          albumArtist: 'The Vienna Orchestra',
          genre: 'Classical',
          year: 2022,
          trackNumber: 4,
          comment: 'Evening chamber hall session',
          durationMs: 368000,
          sizeBytes: 26400000,
          formatBadge: 'FLAC',
          mimeType: 'audio/flac',
          folderId: 'classical_chamber',
          folderName: 'Chamber',
          filePath:
              '/storage/emulated/0/Music/Classical/Chamber/moonlight_sonata.flac',
          dateAddedSec: 1735000100,
          dateModifiedSec: 1735000100,
          albumId: 103,
        ),
      ];

  /// Returns realistic synced `.lrc` lyrics for test fixtures.
  static String sampleSyncedLrc(String contentUri) {
    final lower = contentUri.toLowerCase();
    if (lower.contains('surah_al_kahf')) {
      return '''[ti:سورة الكهف - تلاوة خاشعة]
[ar:الشيخ المنشاوي و الحصري]
[al:التلاوات المجودة]
[offset:0]
[00:00.00]بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ
[00:06.50]الْحَمْدُ لِلَّهِ الَّذِي أَنزَلَ عَلَىٰ عَبْدِهِ الْكِتَابَ وَلَمْ يَجْعَل لَّهُ عِوَجَا
[00:16.20]قَيِّمًا لِّيُنذِرَ بَأْسًا شَدِيدًا مِّن لَّدُنْهُ وَيُبَشِّرَ الْمُؤْمِنِينَ
[00:26.80]الَّذِينَ يَعْمَلُونَ الصَّالِحَاتِ أَنَّ لَهُمْ أَجْرًا حَسَنًا
[00:36.40]مَّاكِثِينَ فِيهِ أَبَدًا
[00:43.00]وَيُنذِرَ الَّذِينَ قَالُوا اتَّخَذَ اللَّهُ وَلَدًا''';
    }
    if (lower.contains('surah_al_mulk') || lower.contains('surah_ar_rahman')) {
      return '''[ti:Surah Al-Mulk]
[ar:Mishary Rashid, Maher Al-Muaiqly]
[al:Selected Recitations]
[offset:0]
[00:00.00]بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ
[00:05.80]تَبَارَكَ الَّذِي بِيَدِهِ الْمُلْكُ وَهُوَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ
[00:14.60]الَّذِي خَلَقَ الْمَوْتَ وَالْحَيَاةَ لِيَبْلُوَكُمْ أَيُّكُمْ أَحْسَنُ عَمَلًا
[00:24.10]وَهُوَ الْعَزِيزُ الْغَفُورُ
[00:30.50]الَّذِي خَلَقَ سَبْعَ سَمَاوَاتٍ طِبَاقًا
[00:38.90]مَّا تَرَىٰ فِي خَلْقِ الرَّحْمَٰنِ مِن تَفَاوُتٍ''';
    }
    if (lower.contains('flutter_deep_dive')) {
      return '''[ti:Flutter Architecture Deep Dive]
[ar:OH Engineering & Design]
[al:Tech Talks]
[offset:0]
[00:00.00]Welcome back to OH Engineering Tech Talks.
[00:06.20]Today we explore deep modules and clean seams in Flutter apps.
[00:14.00]Keep your state immutable and your platform bridges strongly typed.
[00:22.40]Isolate business rules from UI widgets so tests run in milliseconds.
[00:31.00]Design for offline-first reliability and zero-copy media playback.
[00:40.50]Thanks for listening — next up, custom audio pipelines.''';
    }
    if (lower.contains('symphony_9') || lower.contains('moonlight_sonata')) {
      return '''[ti:Beethoven Symphony No. 9]
[ar:The Vienna Orchestra]
[al:Classical Masterpieces]
[offset:0]
[00:00.00]Movement I — Allegro ma non troppo, un poco maestoso
[00:12.00]Strings enter softly over a resonant open-fifth horizon.
[00:24.50]Movement II — Molto vivace, crisp timpani accents lead the scherzo.
[00:38.00]Movement III — Adagio molto e cantabile, serene woodwind dialogue.
[00:52.00]Movement IV — Presto, Finale: Ode to Joy theme emerges in cellos.
[01:08.00]Full orchestra and chorus unite in triumphant harmony.''';
    }
    return '''[ti:Midnight Jazz Podcast]
[ar:Studio Sessions feat. Miles]
[al:Late Night]
[offset:0]
[00:00.00]Good evening and welcome to Midnight Jazz Sessions.
[00:06.40]Warm upright bass sets the tempo under soft brushed drums.
[00:13.80]A muted trumpet phrase drifts across the quiet studio room.
[00:21.50]Piano chords answer gently in minor ninths and midnight blue.
[00:30.20]Take a breath, loop your favorite bars, and enjoy the groove.
[00:39.00]Recorded live with analog warmth for late-night listening.''';
  }

  static List<VideoItem> sampleVideos() => const [
        VideoItem(
          id: 1,
          contentUri: 'qa://movies/dual_audio.mkv',
          displayName: 'DualAudio.EmbeddedSubs.Test.mkv',
          title: 'DualAudio EmbeddedSubs Test',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 10000,
          sizeBytes: 299008,
          width: 1280,
          height: 720,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000700,
          filePath: '/storage/emulated/0/Movies/DualAudio.EmbeddedSubs.Test.mkv',
        ),
        VideoItem(
          id: 2,
          contentUri: 'qa://movies/cinema_hevc.mkv',
          title: 'Cinema Test HEVC AC3',
          displayName: 'Cinema.Test.HEVC.AC3.mkv',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 25000,
          sizeBytes: 15309209,
          width: 1280,
          height: 720,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000600,
          filePath: '/storage/emulated/0/Movies/Cinema.Test.HEVC.AC3.mkv',
        ),
        VideoItem(
          id: 3,
          contentUri: 'qa://movies/dune_4k.mkv',
          displayName: 'Dune.Part.Two.2024.4K.mkv',
          title: 'Dune Part Two 2024 4K',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 6000,
          sizeBytes: 416768,
          width: 3840,
          height: 2160,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000500,
          filePath: '/storage/emulated/0/Movies/Dune.Part.Two.2024.4K.mkv',
        ),
        VideoItem(
          id: 4,
          contentUri: 'qa://movies/interstellar.mp4',
          displayName: 'Interstellar.1080p.mp4',
          title: 'Interstellar 1080p',
          folderId: 'movies',
          folderName: 'Movies',
          durationMs: 12000,
          sizeBytes: 141312,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1735000400,
          filePath: '/storage/emulated/0/Movies/Interstellar.1080p.mp4',
        ),
        VideoItem(
          id: 5,
          contentUri: 'qa://series/breaking_bad_s01e01.mkv',
          displayName: 'Breaking.Bad.S01E01.1080p.mkv',
          title: 'Breaking Bad S01E01',
          folderId: 'series',
          folderName: 'Series',
          durationMs: 3480000,
          sizeBytes: 1258291200,
          width: 1920,
          height: 1080,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000300,
          filePath:
              '/storage/emulated/0/Series/Breaking Bad/Breaking.Bad.S01E01.1080p.mkv',
        ),
        VideoItem(
          id: 6,
          contentUri: 'qa://series/arabic_demo_ep01.mp4',
          displayName: 'الحلقة 01 - مسلسل تجريبي.mp4',
          title: 'الحلقة 01 - مسلسل تجريبي',
          folderId: 'series',
          folderName: 'Series',
          durationMs: 1500000,
          sizeBytes: 262144000,
          width: 1280,
          height: 720,
          mimeType: 'video/mp4',
          dateAddedSec: 1735000200,
          filePath:
              '/storage/emulated/0/Series/Arabic Demo/الحلقة 01 - مسلسل تجريبي.mp4',
        ),
        VideoItem(
          id: 7,
          contentUri: 'qa://courses/flutter_lecture_01.mp4',
          displayName: 'Flutter.Architecture.Lecture.01.mp4',
          title: 'Flutter Architecture Lecture 01',
          folderId: 'courses',
          folderName: 'Courses',
          durationMs: 1200000,
          sizeBytes: 132096,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1735000100,
          filePath:
              '/storage/emulated/0/Courses/Flutter/Section 01/Flutter.Architecture.Lecture.01.mp4',
        ),
        VideoItem(
          id: 8,
          contentUri: 'qa://courses/flutter_lecture_02.mp4',
          displayName: 'Flutter.State.Management.Lecture.02.mp4',
          title: 'Flutter State Management Lecture 02',
          folderId: 'courses',
          folderName: 'Courses',
          durationMs: 1800000,
          sizeBytes: 245760000,
          width: 1920,
          height: 1080,
          mimeType: 'video/mp4',
          dateAddedSec: 1735000050,
          filePath:
              '/storage/emulated/0/Courses/Flutter/Section 02/Flutter.State.Management.Lecture.02.mp4',
        ),
        // Intentional duplicate copy for Storage Cleaner tests.
        VideoItem(
          id: 9,
          contentUri: 'qa://downloads/cinema_hevc_copy.mkv',
          displayName: 'Cinema.Test.HEVC.AC3.copy.mkv',
          title: 'Cinema Test HEVC AC3 copy',
          folderId: 'downloads',
          folderName: 'Download',
          durationMs: 25000,
          sizeBytes: 15309209,
          width: 1280,
          height: 720,
          mimeType: 'video/x-matroska',
          dateAddedSec: 1735000010,
          filePath:
              '/storage/emulated/0/Download/Cinema.Test.HEVC.AC3.copy.mkv',
        ),
      ];
}
