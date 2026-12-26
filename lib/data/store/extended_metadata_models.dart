import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;

enum FolderTag {
  general('general'),
  series('series'),
  course('course'),
  movies('movies'),
  family('family'),
  clips('clips');

  const FolderTag(this.key);
  final String key;

  static FolderTag fromKey(String? key) {
    return FolderTag.values.firstWhere(
      (e) => e.key == key,
      orElse: () => FolderTag.general,
    );
  }
}

@immutable
class FolderExtraConfig {
  const FolderExtraConfig({
    required this.folderId,
    this.isPinned = false,
    this.tag = FolderTag.general,
    this.isVaultLocked = false,
    this.customDisplayName,
    this.defaultSpeed,
    this.autoSkipSilence,
    this.preferredAudioLang,
    this.preferredSubLang,
    this.customSkipOutroSec,
    this.customCoverUri,
    this.customCoverTimeMs,
  });

  final String folderId;
  final bool isPinned;
  final FolderTag tag;
  final bool isVaultLocked;
  final String? customDisplayName;
  final double? defaultSpeed;
  final bool? autoSkipSilence;
  final String? preferredAudioLang;
  final String? preferredSubLang;
  final int? customSkipOutroSec;
  final String? customCoverUri;
  final int? customCoverTimeMs;

  bool get hasPlaybackPresets =>
      defaultSpeed != null ||
      autoSkipSilence != null ||
      preferredAudioLang != null ||
      preferredSubLang != null ||
      customSkipOutroSec != null;

  FolderExtraConfig copyWith({
    String? folderId,
    bool? isPinned,
    FolderTag? tag,
    bool? isVaultLocked,
    String? customDisplayName,
    bool clearCustomDisplayName = false,
    double? defaultSpeed,
    bool clearDefaultSpeed = false,
    bool? autoSkipSilence,
    bool clearAutoSkipSilence = false,
    String? preferredAudioLang,
    bool clearAudioLang = false,
    String? preferredSubLang,
    bool clearSubLang = false,
    int? customSkipOutroSec,
    bool clearSkipOutro = false,
    String? customCoverUri,
    int? customCoverTimeMs,
    bool clearCustomCover = false,
  }) {
    return FolderExtraConfig(
      folderId: folderId ?? this.folderId,
      isPinned: isPinned ?? this.isPinned,
      tag: tag ?? this.tag,
      isVaultLocked: isVaultLocked ?? this.isVaultLocked,
      customDisplayName: clearCustomDisplayName
          ? null
          : (customDisplayName ?? this.customDisplayName),
      defaultSpeed:
          clearDefaultSpeed ? null : (defaultSpeed ?? this.defaultSpeed),
      autoSkipSilence: clearAutoSkipSilence
          ? null
          : (autoSkipSilence ?? this.autoSkipSilence),
      preferredAudioLang:
          clearAudioLang ? null : (preferredAudioLang ?? this.preferredAudioLang),
      preferredSubLang:
          clearSubLang ? null : (preferredSubLang ?? this.preferredSubLang),
      customSkipOutroSec:
          clearSkipOutro ? null : (customSkipOutroSec ?? this.customSkipOutroSec),
      customCoverUri:
          clearCustomCover ? null : (customCoverUri ?? this.customCoverUri),
      customCoverTimeMs:
          clearCustomCover ? null : (customCoverTimeMs ?? this.customCoverTimeMs),
    );
  }

  Map<String, dynamic> toJson() => {
        'folderId': folderId,
        'isPinned': isPinned,
        'tag': tag.key,
        'isVaultLocked': isVaultLocked,
        if (customDisplayName != null) 'customDisplayName': customDisplayName,
        if (defaultSpeed != null) 'defaultSpeed': defaultSpeed,
        if (autoSkipSilence != null) 'autoSkipSilence': autoSkipSilence,
        if (preferredAudioLang != null) 'preferredAudioLang': preferredAudioLang,
        if (preferredSubLang != null) 'preferredSubLang': preferredSubLang,
        if (customSkipOutroSec != null) 'customSkipOutroSec': customSkipOutroSec,
        if (customCoverUri != null) 'customCoverUri': customCoverUri,
        if (customCoverTimeMs != null) 'customCoverTimeMs': customCoverTimeMs,
      };

  factory FolderExtraConfig.fromJson(Map<String, dynamic> json) {
    return FolderExtraConfig(
      folderId: json['folderId']?.toString() ?? '',
      isPinned: json['isPinned'] == true,
      tag: FolderTag.fromKey(json['tag']?.toString()),
      isVaultLocked: json['isVaultLocked'] == true,
      customDisplayName: json['customDisplayName']?.toString(),
      defaultSpeed: (json['defaultSpeed'] as num?)?.toDouble(),
      autoSkipSilence: json['autoSkipSilence'] as bool?,
      preferredAudioLang: json['preferredAudioLang']?.toString(),
      preferredSubLang: json['preferredSubLang']?.toString(),
      customSkipOutroSec: (json['customSkipOutroSec'] as num?)?.toInt(),
      customCoverUri: json['customCoverUri']?.toString(),
      customCoverTimeMs: (json['customCoverTimeMs'] as num?)?.toInt(),
    );
  }
}

@immutable
class VideoExtraMeta {
  const VideoExtraMeta({
    required this.contentUri,
    this.customTitle,
    this.customThumbnailTimeMs,
    this.hasSubtitles,
    this.audioTrackCount,
  });

  final String contentUri;
  final String? customTitle;
  final int? customThumbnailTimeMs;
  final bool? hasSubtitles;
  final int? audioTrackCount;

  VideoExtraMeta copyWith({
    String? contentUri,
    String? customTitle,
    bool clearCustomTitle = false,
    int? customThumbnailTimeMs,
    bool clearCustomThumbnail = false,
    bool? hasSubtitles,
    int? audioTrackCount,
  }) {
    return VideoExtraMeta(
      contentUri: contentUri ?? this.contentUri,
      customTitle:
          clearCustomTitle ? null : (customTitle ?? this.customTitle),
      customThumbnailTimeMs: clearCustomThumbnail
          ? null
          : (customThumbnailTimeMs ?? this.customThumbnailTimeMs),
      hasSubtitles: hasSubtitles ?? this.hasSubtitles,
      audioTrackCount: audioTrackCount ?? this.audioTrackCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        if (customTitle != null) 'customTitle': customTitle,
        if (customThumbnailTimeMs != null)
          'customThumbnailTimeMs': customThumbnailTimeMs,
        if (hasSubtitles != null) 'hasSubtitles': hasSubtitles,
        if (audioTrackCount != null) 'audioTrackCount': audioTrackCount,
      };

  factory VideoExtraMeta.fromJson(Map<String, dynamic> json) {
    return VideoExtraMeta(
      contentUri: json['contentUri']?.toString() ?? '',
      customTitle: json['customTitle']?.toString(),
      customThumbnailTimeMs: (json['customThumbnailTimeMs'] as num?)?.toInt(),
      hasSubtitles: json['hasSubtitles'] as bool?,
      audioTrackCount: (json['audioTrackCount'] as num?)?.toInt(),
    );
  }
}

@immutable
class TrashEntry {
  const TrashEntry({
    required this.contentUri,
    required this.title,
    required this.displayName,
    required this.folderId,
    required this.folderName,
    required this.durationMs,
    required this.sizeBytes,
    required this.trashedAtMs,
    this.filePath,
  });

  static const int retentionDays = 30;
  static const int retentionMs = retentionDays * 24 * 60 * 60 * 1000;

  final String contentUri;
  final String title;
  final String displayName;
  final String folderId;
  final String folderName;
  final int durationMs;
  final int sizeBytes;
  final int trashedAtMs;
  final String? filePath;

  int remainingDays(int nowMs) {
    final elapsed = nowMs - trashedAtMs;
    final left = retentionMs - elapsed;
    if (left <= 0) return 0;
    return (left / (24 * 60 * 60 * 1000)).ceil();
  }

  bool isExpired(int nowMs) => (nowMs - trashedAtMs) >= retentionMs;

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        'title': title,
        'displayName': displayName,
        'folderId': folderId,
        'folderName': folderName,
        'durationMs': durationMs,
        'sizeBytes': sizeBytes,
        'trashedAtMs': trashedAtMs,
        if (filePath != null) 'filePath': filePath,
      };

  factory TrashEntry.fromJson(Map<String, dynamic> json) {
    return TrashEntry(
      contentUri: json['contentUri']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      folderId: json['folderId']?.toString() ?? '',
      folderName: json['folderName']?.toString() ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      trashedAtMs: (json['trashedAtMs'] as num?)?.toInt() ?? 0,
      filePath: json['filePath']?.toString(),
    );
  }
}

@immutable
class StudyNoteExtra {
  const StudyNoteExtra({
    required this.bookmarkId,
    required this.noteText,
    this.screenshotDataUri,
  });

  final int bookmarkId;
  final String noteText;
  final String? screenshotDataUri;

  Map<String, dynamic> toJson() => {
        'bookmarkId': bookmarkId,
        'noteText': noteText,
        if (screenshotDataUri != null) 'screenshotDataUri': screenshotDataUri,
      };

  factory StudyNoteExtra.fromJson(Map<String, dynamic> json) {
    return StudyNoteExtra(
      bookmarkId: (json['bookmarkId'] as num?)?.toInt() ?? 0,
      noteText: json['noteText']?.toString() ?? '',
      screenshotDataUri: json['screenshotDataUri']?.toString(),
    );
  }
}

@immutable
class SubtitleSearchDoc {
  const SubtitleSearchDoc({
    required this.contentUri,
    required this.title,
    required this.cues,
  });

  final String contentUri;
  final String title;
  final List<({int startMs, String text})> cues;

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        'title': title,
        'cues': cues
            .map((c) => {'startMs': c.startMs, 'text': c.text})
            .toList(growable: false),
      };

  factory SubtitleSearchDoc.fromJson(Map<String, dynamic> json) {
    final rawCues = (json['cues'] as List?) ?? const [];
    return SubtitleSearchDoc(
      contentUri: json['contentUri']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      cues: [
        for (final item in rawCues)
          if (item is Map)
            (
              startMs: (item['startMs'] as num?)?.toInt() ?? 0,
              text: item['text']?.toString() ?? '',
            ),
      ],
    );
  }
}

@immutable
class ExtendedLibraryMetadataSlice {
  const ExtendedLibraryMetadataSlice({
    required this.folders,
    required this.videos,
    required this.trash,
    required this.incognitoMode,
  });

  final Map<String, FolderExtraConfig> folders;
  final Map<String, VideoExtraMeta> videos;
  final Map<String, TrashEntry> trash;
  final bool incognitoMode;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExtendedLibraryMetadataSlice &&
            other.incognitoMode == incognitoMode &&
            identical(other.folders, folders) &&
            identical(other.videos, videos) &&
            identical(other.trash, trash));
  }

  @override
  int get hashCode => Object.hash(
        incognitoMode,
        identityHashCode(folders),
        identityHashCode(videos),
        identityHashCode(trash),
      );
}

@immutable
class WatchStatsMetadataSlice {
  const WatchStatsMetadataSlice({
    required this.totalTimeSavedSec,
    required this.actualWatchedSec,
    required this.folderActualWatchedSec,
  });

  final int totalTimeSavedSec;
  final int actualWatchedSec;
  final Map<String, int> folderActualWatchedSec;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is WatchStatsMetadataSlice &&
            other.totalTimeSavedSec == totalTimeSavedSec &&
            other.actualWatchedSec == actualWatchedSec &&
            mapEquals(other.folderActualWatchedSec, folderActualWatchedSec));
  }

  @override
  int get hashCode => Object.hash(
        totalTimeSavedSec,
        actualWatchedSec,
        Object.hashAllUnordered(
          folderActualWatchedSec.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

@immutable
@immutable
class AudioFavoriteCategory {
  const AudioFavoriteCategory({
    required this.id,
    required this.name,
    this.colorHex = '#3B82F6',
    required this.createdAtMs,
  });

  final String id;
  final String name;
  final String colorHex;
  final int createdAtMs;

  Color get color {
    final clean = colorHex.replaceFirst('#', '');
    final value = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return Color(value ?? 0xFF3B82F6);
  }

  AudioFavoriteCategory copyWith({
    String? id,
    String? name,
    String? colorHex,
    int? createdAtMs,
  }) {
    return AudioFavoriteCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorHex': colorHex,
        'createdAtMs': createdAtMs,
      };

  factory AudioFavoriteCategory.fromJson(Map<String, dynamic> json) {
    return AudioFavoriteCategory(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      colorHex: json['colorHex']?.toString() ?? '#3B82F6',
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class AudioCoverGradientPreset {
  const AudioCoverGradientPreset({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.colors,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final List<Color> colors;

  static const List<AudioCoverGradientPreset> all = [
    AudioCoverGradientPreset(
      id: 'midnight_blue',
      labelAr: 'أزرق ليلي',
      labelEn: 'Midnight Blue',
      colors: [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF38BDF8)],
    ),
    AudioCoverGradientPreset(
      id: 'emerald',
      labelAr: 'زمردي',
      labelEn: 'Emerald',
      colors: [Color(0xFF052E16), Color(0xFF047857), Color(0xFF34D399)],
    ),
    AudioCoverGradientPreset(
      id: 'crimson',
      labelAr: 'قرمزي',
      labelEn: 'Crimson',
      colors: [Color(0xFF450A0A), Color(0xFFB91C1C), Color(0xFFFB7185)],
    ),
    AudioCoverGradientPreset(
      id: 'amber',
      labelAr: 'كهرماني',
      labelEn: 'Amber',
      colors: [Color(0xFF451A03), Color(0xFFB45309), Color(0xFFFBBF24)],
    ),
    AudioCoverGradientPreset(
      id: 'royal_violet',
      labelAr: 'بنفسجي ملكي',
      labelEn: 'Royal Violet',
      colors: [Color(0xFF2E1065), Color(0xFF6D28D9), Color(0xFFA78BFA)],
    ),
    AudioCoverGradientPreset(
      id: 'ocean_teal',
      labelAr: 'أزرق محيطي',
      labelEn: 'Ocean Teal',
      colors: [Color(0xFF042F2E), Color(0xFF0F766E), Color(0xFF2DD4BF)],
    ),
    AudioCoverGradientPreset(
      id: 'rose_gold',
      labelAr: 'وردي ذهبي',
      labelEn: 'Rose Gold',
      colors: [Color(0xFF4C0519), Color(0xFFBE185D), Color(0xFFFDA4AF)],
    ),
    AudioCoverGradientPreset(
      id: 'graphite',
      labelAr: 'جرافيت',
      labelEn: 'Graphite',
      colors: [Color(0xFF09090B), Color(0xFF27272A), Color(0xFF52525B)],
    ),
  ];

  static AudioCoverGradientPreset? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }
}

@immutable
class AudioExtraMeta {
  const AudioExtraMeta({
    required this.contentUri,
    this.customCoverPath,
    this.customGradientId,
    this.isFavorite = false,
    this.favoriteCategoryIds = const [],
  });

  final String contentUri;
  final String? customCoverPath;
  final String? customGradientId;
  final bool isFavorite;
  final List<String> favoriteCategoryIds;

  bool get hasCustomCover =>
      (customCoverPath != null && customCoverPath!.isNotEmpty) ||
      (customGradientId != null && customGradientId!.isNotEmpty);

  AudioExtraMeta copyWith({
    String? contentUri,
    String? customCoverPath,
    bool clearCustomCoverPath = false,
    String? customGradientId,
    bool clearCustomGradientId = false,
    bool? isFavorite,
    List<String>? favoriteCategoryIds,
  }) {
    return AudioExtraMeta(
      contentUri: contentUri ?? this.contentUri,
      customCoverPath: clearCustomCoverPath
          ? null
          : (customCoverPath ?? this.customCoverPath),
      customGradientId: clearCustomGradientId
          ? null
          : (customGradientId ?? this.customGradientId),
      isFavorite: isFavorite ?? this.isFavorite,
      favoriteCategoryIds: favoriteCategoryIds ?? this.favoriteCategoryIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        if (customCoverPath != null) 'customCoverPath': customCoverPath,
        if (customGradientId != null) 'customGradientId': customGradientId,
        if (isFavorite) 'isFavorite': isFavorite,
        if (favoriteCategoryIds.isNotEmpty)
          'favoriteCategoryIds': favoriteCategoryIds,
      };

  factory AudioExtraMeta.fromJson(Map<String, dynamic> json) {
    final rawCats = json['favoriteCategoryIds'];
    final cats = rawCats is List
        ? rawCats.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return AudioExtraMeta(
      contentUri: json['contentUri']?.toString() ?? '',
      customCoverPath: json['customCoverPath']?.toString(),
      customGradientId: json['customGradientId']?.toString(),
      isFavorite: json['isFavorite'] == true,
      favoriteCategoryIds: cats,
    );
  }
}

class ExtendedMetadataState {
  const ExtendedMetadataState({
    this.folders = const {},
    this.videos = const {},
    this.trash = const {},
    this.studyNotes = const {},
    this.subtitleIndex = const {},
    this.audioMeta = const {},
    this.audioFavoriteCategories = const [],
    this.incognitoMode = false,
    this.totalTimeSavedSec = 0,
    this.actualWatchedSec = 0,
    this.folderActualWatchedSec = const {},
  });

  final Map<String, FolderExtraConfig> folders;
  final Map<String, VideoExtraMeta> videos;
  final Map<String, TrashEntry> trash;
  final Map<int, StudyNoteExtra> studyNotes;
  final Map<String, SubtitleSearchDoc> subtitleIndex;
  final Map<String, AudioExtraMeta> audioMeta;
  final List<AudioFavoriteCategory> audioFavoriteCategories;
  final bool incognitoMode;
  final int totalTimeSavedSec;
  final int actualWatchedSec;
  final Map<String, int> folderActualWatchedSec;

  FolderExtraConfig folderFor(String folderId) =>
      folders[folderId] ?? FolderExtraConfig(folderId: folderId);

  VideoExtraMeta? videoFor(String contentUri) => videos[contentUri];

  AudioExtraMeta audioFor(String contentUri) =>
      audioMeta[contentUri] ?? AudioExtraMeta(contentUri: contentUri);

  /// Lightweight slice containing ONLY fields that affect library rendering.
  /// Watch-time ticks do NOT change these references, preventing full library
  /// recomputation cascades during active video playback.
  ExtendedLibraryMetadataSlice get librarySlice => ExtendedLibraryMetadataSlice(
        folders: folders,
        videos: videos,
        trash: trash,
        incognitoMode: incognitoMode,
      );

  /// Focused watch-stats slice for Watch Stats UI & analytics.
  WatchStatsMetadataSlice get watchStatsSlice => WatchStatsMetadataSlice(
        totalTimeSavedSec: totalTimeSavedSec,
        actualWatchedSec: actualWatchedSec,
        folderActualWatchedSec: folderActualWatchedSec,
      );

  ExtendedMetadataState copyWith({
    Map<String, FolderExtraConfig>? folders,
    Map<String, VideoExtraMeta>? videos,
    Map<String, TrashEntry>? trash,
    Map<int, StudyNoteExtra>? studyNotes,
    Map<String, SubtitleSearchDoc>? subtitleIndex,
    Map<String, AudioExtraMeta>? audioMeta,
    List<AudioFavoriteCategory>? audioFavoriteCategories,
    bool? incognitoMode,
    int? totalTimeSavedSec,
    int? actualWatchedSec,
    Map<String, int>? folderActualWatchedSec,
  }) {
    return ExtendedMetadataState(
      folders: folders ?? this.folders,
      videos: videos ?? this.videos,
      trash: trash ?? this.trash,
      studyNotes: studyNotes ?? this.studyNotes,
      subtitleIndex: subtitleIndex ?? this.subtitleIndex,
      audioMeta: audioMeta ?? this.audioMeta,
      audioFavoriteCategories:
          audioFavoriteCategories ?? this.audioFavoriteCategories,
      incognitoMode: incognitoMode ?? this.incognitoMode,
      totalTimeSavedSec: totalTimeSavedSec ?? this.totalTimeSavedSec,
      actualWatchedSec: actualWatchedSec ?? this.actualWatchedSec,
      folderActualWatchedSec:
          folderActualWatchedSec ?? this.folderActualWatchedSec,
    );
  }

  Map<String, dynamic> toBackupJson() => {
        'version': 1,
        'folders': folders.map((k, v) => MapEntry(k, v.toJson())),
        'videos': videos.map((k, v) => MapEntry(k, v.toJson())),
        'trash': trash.map((k, v) => MapEntry(k, v.toJson())),
        'studyNotes': studyNotes.map((k, v) => MapEntry('$k', v.toJson())),
        'subtitleIndex': subtitleIndex.map((k, v) => MapEntry(k, v.toJson())),
        'audioMeta': audioMeta.map((k, v) => MapEntry(k, v.toJson())),
        'audioFavoriteCategories':
            audioFavoriteCategories.map((c) => c.toJson()).toList(),
        'totalTimeSavedSec': totalTimeSavedSec,
        'actualWatchedSec': actualWatchedSec,
        'folderActualWatchedSec': folderActualWatchedSec,
      };

  factory ExtendedMetadataState.fromBackupJson(Map<String, dynamic> json) {
    final folders = <String, FolderExtraConfig>{};
    final rawFolders = json['folders'];
    if (rawFolders is Map) {
      rawFolders.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = FolderExtraConfig.fromJson(v);
          if (parsed.folderId.isNotEmpty) folders[k.toString()] = parsed;
        }
      });
    }

    final videos = <String, VideoExtraMeta>{};
    final rawVideos = json['videos'];
    if (rawVideos is Map) {
      rawVideos.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = VideoExtraMeta.fromJson(v);
          if (parsed.contentUri.isNotEmpty) videos[k.toString()] = parsed;
        }
      });
    }

    final trash = <String, TrashEntry>{};
    final rawTrash = json['trash'];
    if (rawTrash is Map) {
      rawTrash.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = TrashEntry.fromJson(v);
          if (parsed.contentUri.isNotEmpty) trash[k.toString()] = parsed;
        }
      });
    }

    final studyNotes = <int, StudyNoteExtra>{};
    final rawNotes = json['studyNotes'];
    if (rawNotes is Map) {
      rawNotes.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = StudyNoteExtra.fromJson(v);
          final id = int.tryParse(k.toString()) ?? parsed.bookmarkId;
          if (id > 0) studyNotes[id] = parsed;
        }
      });
    }

    final subtitleIndex = <String, SubtitleSearchDoc>{};
    final rawSubs = json['subtitleIndex'];
    if (rawSubs is Map) {
      rawSubs.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = SubtitleSearchDoc.fromJson(v);
          if (parsed.contentUri.isNotEmpty) {
            subtitleIndex[k.toString()] = parsed;
          }
        }
      });
    }

    final folderActualWatchedSec = <String, int>{};
    final rawFolderWatched = json['folderActualWatchedSec'];
    if (rawFolderWatched is Map) {
      rawFolderWatched.forEach((k, v) {
        final sec = (v as num?)?.toInt() ?? 0;
        if (sec > 0 && k.toString().isNotEmpty) {
          folderActualWatchedSec[k.toString()] = sec;
        }
      });
    }

    final audioMeta = <String, AudioExtraMeta>{};
    final rawAudioMeta = json['audioMeta'];
    if (rawAudioMeta is Map) {
      rawAudioMeta.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          final parsed = AudioExtraMeta.fromJson(v);
          if (parsed.contentUri.isNotEmpty) {
            audioMeta[k.toString()] = parsed;
          }
        }
      });
    }

    final audioFavoriteCategories = <AudioFavoriteCategory>[];
    final rawFavCats = json['audioFavoriteCategories'];
    if (rawFavCats is List) {
      for (final item in rawFavCats) {
        if (item is Map<String, dynamic>) {
          final parsed = AudioFavoriteCategory.fromJson(item);
          if (parsed.id.isNotEmpty && parsed.name.isNotEmpty) {
            audioFavoriteCategories.add(parsed);
          }
        }
      }
    }

    return ExtendedMetadataState(
      folders: folders,
      videos: videos,
      trash: trash,
      studyNotes: studyNotes,
      subtitleIndex: subtitleIndex,
      audioMeta: audioMeta,
      audioFavoriteCategories: audioFavoriteCategories,
      totalTimeSavedSec: (json['totalTimeSavedSec'] as num?)?.toInt() ?? 0,
      actualWatchedSec: (json['actualWatchedSec'] as num?)?.toInt() ?? 0,
      folderActualWatchedSec: folderActualWatchedSec,
    );
  }
}
