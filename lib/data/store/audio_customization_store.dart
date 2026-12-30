import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../media/audio_tag_indexer.dart';
import '../media/video_models.dart';

enum AudioSectionTabId {
  tracks('tracks'),
  folders('folders'),
  artists('artists'),
  albums('albums'),
  genres('genres'),
  playlists('playlists'),
  favorites('favorites');

  const AudioSectionTabId(this.key);
  final String key;

  static AudioSectionTabId? tryFromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final value in AudioSectionTabId.values) {
      if (value.key == key) return value;
    }
    return null;
  }

  static AudioSectionTabId fromKey(
    String? key, {
    AudioSectionTabId fallback = AudioSectionTabId.tracks,
  }) {
    return tryFromKey(key) ?? fallback;
  }
}

@immutable
class AudioTagOverride {
  const AudioTagOverride({
    required this.contentUri,
    this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.genre,
    this.year,
    this.trackNumber,
    this.comment,
    this.customCoverPath,
  });

  final String contentUri;
  final String? title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final String? comment;
  final String? customCoverPath;

  bool get isEmpty =>
      title == null &&
      artist == null &&
      album == null &&
      albumArtist == null &&
      genre == null &&
      year == null &&
      trackNumber == null &&
      comment == null &&
      customCoverPath == null;

  AudioTagOverride copyWith({
    String? contentUri,
    String? title,
    bool clearTitle = false,
    String? artist,
    bool clearArtist = false,
    String? album,
    bool clearAlbum = false,
    String? albumArtist,
    bool clearAlbumArtist = false,
    String? genre,
    bool clearGenre = false,
    int? year,
    bool clearYear = false,
    int? trackNumber,
    bool clearTrackNumber = false,
    String? comment,
    bool clearComment = false,
    String? customCoverPath,
    bool clearCustomCoverPath = false,
  }) {
    return AudioTagOverride(
      contentUri: contentUri ?? this.contentUri,
      title: clearTitle ? null : (title ?? this.title),
      artist: clearArtist ? null : (artist ?? this.artist),
      album: clearAlbum ? null : (album ?? this.album),
      albumArtist: clearAlbumArtist ? null : (albumArtist ?? this.albumArtist),
      genre: clearGenre ? null : (genre ?? this.genre),
      year: clearYear ? null : (year ?? this.year),
      trackNumber: clearTrackNumber ? null : (trackNumber ?? this.trackNumber),
      comment: clearComment ? null : (comment ?? this.comment),
      customCoverPath: clearCustomCoverPath
          ? null
          : (customCoverPath ?? this.customCoverPath),
    );
  }

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (albumArtist != null) 'albumArtist': albumArtist,
        if (genre != null) 'genre': genre,
        if (year != null) 'year': year,
        if (trackNumber != null) 'trackNumber': trackNumber,
        if (comment != null) 'comment': comment,
        if (customCoverPath != null) 'customCoverPath': customCoverPath,
      };

  factory AudioTagOverride.fromJson(Map<String, dynamic> json) {
    return AudioTagOverride(
      contentUri: json['contentUri']?.toString() ?? '',
      title: json['title']?.toString(),
      artist: json['artist']?.toString(),
      album: json['album']?.toString(),
      albumArtist: json['albumArtist']?.toString(),
      genre: json['genre']?.toString(),
      year: (json['year'] as num?)?.toInt(),
      trackNumber: (json['trackNumber'] as num?)?.toInt(),
      comment: json['comment']?.toString(),
      customCoverPath: json['customCoverPath']?.toString(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioTagOverride &&
            other.contentUri == contentUri &&
            other.title == title &&
            other.artist == artist &&
            other.album == album &&
            other.albumArtist == albumArtist &&
            other.genre == genre &&
            other.year == year &&
            other.trackNumber == trackNumber &&
            other.comment == comment &&
            other.customCoverPath == customCoverPath);
  }

  @override
  int get hashCode => Object.hash(
        contentUri,
        title,
        artist,
        album,
        albumArtist,
        genre,
        year,
        trackNumber,
        comment,
        customCoverPath,
      );
}

/// Partial update patch for batch tag editing. Only non-null fields overwrite
/// existing values (and [clearCover] removes any custom cover override).
@immutable
class AudioTagBatchPatch {
  const AudioTagBatchPatch({
    this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.genre,
    this.year,
    this.trackNumber,
    this.comment,
    this.customCoverPath,
    this.clearCover = false,
  });

  final String? title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final String? comment;
  final String? customCoverPath;
  final bool clearCover;

  bool get hasChanges =>
      title != null ||
      artist != null ||
      album != null ||
      albumArtist != null ||
      genre != null ||
      year != null ||
      trackNumber != null ||
      comment != null ||
      customCoverPath != null ||
      clearCover;

  AudioTagOverride applyTo(AudioTagOverride? existing, String contentUri) {
    final base = existing ?? AudioTagOverride(contentUri: contentUri);
    return base.copyWith(
      contentUri: contentUri,
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      genre: genre,
      year: year,
      trackNumber: trackNumber,
      comment: comment,
      customCoverPath: clearCover ? null : customCoverPath,
      clearCustomCoverPath: clearCover,
    );
  }
}

@immutable
class AudioCustomizationState {
  const AudioCustomizationState({
    this.tabOrder = defaultTabOrder,
    this.hiddenTabs = const {},
    this.splitMultiArtists = true,
    this.artistDelimiters = defaultArtistDelimiters,
    this.ignoreLeadingArticles = true,
    this.notificationShowFavorite = true,
    this.notificationShowShuffle = true,
    this.notificationShowRepeat = false,
    this.audioFoldersHierarchical = false,
    this.showCoverLiveLyrics = true,
    this.folderDisplayNameOverrides = const {},
    this.tagOverrides = const {},
  });

  static const List<AudioSectionTabId> defaultTabOrder = [
    AudioSectionTabId.tracks,
    AudioSectionTabId.folders,
    AudioSectionTabId.artists,
    AudioSectionTabId.albums,
    AudioSectionTabId.genres,
    AudioSectionTabId.playlists,
    AudioSectionTabId.favorites,
  ];

  static const List<String> defaultArtistDelimiters =
      AudioTagSplitConfig.defaultDelimiters;

  final List<AudioSectionTabId> tabOrder;
  final Set<AudioSectionTabId> hiddenTabs;
  final bool splitMultiArtists;
  final List<String> artistDelimiters;
  final bool ignoreLeadingArticles;
  final bool notificationShowFavorite;
  final bool notificationShowShuffle;
  final bool notificationShowRepeat;
  final bool audioFoldersHierarchical;
  final bool showCoverLiveLyrics;
  final Map<String, String> folderDisplayNameOverrides;
  final Map<String, AudioTagOverride> tagOverrides;

  /// Canonical ordered list containing every [AudioSectionTabId] exactly once.
  List<AudioSectionTabId> get normalizedTabOrder =>
      _normalizeTabOrder(tabOrder);

  /// Ordered visible tabs, strictly guaranteed to contain at least one tab.
  List<AudioSectionTabId> get visibleTabs {
    final ordered = normalizedTabOrder;
    final visible = [
      for (final tab in ordered)
        if (!hiddenTabs.contains(tab)) tab,
    ];
    if (visible.isEmpty) {
      return [ordered.first];
    }
    return List<AudioSectionTabId>.unmodifiable(visible);
  }

  AudioTagSplitConfig get tagSplitConfig => AudioTagSplitConfig(
        splitMultiArtists: splitMultiArtists,
        delimiters: artistDelimiters,
        ignoreLeadingArticles: ignoreLeadingArticles,
      );

  String? folderDisplayNameFor(String key) {
    final normalized = AudioCustomizationNotifier.normalizeFolderKey(key);
    if (normalized.isEmpty) return null;
    return folderDisplayNameOverrides[normalized];
  }

  AudioTagOverride? tagOverrideFor(String contentUri) =>
      tagOverrides[contentUri];

  static List<AudioSectionTabId> _normalizeTabOrder(
    Iterable<AudioSectionTabId> raw,
  ) {
    final out = <AudioSectionTabId>[];
    final seen = <AudioSectionTabId>{};
    for (final tab in raw) {
      if (seen.add(tab)) out.add(tab);
    }
    for (final tab in defaultTabOrder) {
      if (seen.add(tab)) out.add(tab);
    }
    return List<AudioSectionTabId>.unmodifiable(out);
  }

  static Set<AudioSectionTabId> _sanitizeHiddenTabs(
    Iterable<AudioSectionTabId> rawHidden,
    List<AudioSectionTabId> orderedTabs,
  ) {
    final hidden = Set<AudioSectionTabId>.of(rawHidden);
    if (hidden.length >= orderedTabs.length && orderedTabs.isNotEmpty) {
      hidden.remove(orderedTabs.first);
    }
    return Set<AudioSectionTabId>.unmodifiable(hidden);
  }

  AudioCustomizationState copyWith({
    List<AudioSectionTabId>? tabOrder,
    Set<AudioSectionTabId>? hiddenTabs,
    bool? splitMultiArtists,
    List<String>? artistDelimiters,
    bool? ignoreLeadingArticles,
    bool? notificationShowFavorite,
    bool? notificationShowShuffle,
    bool? notificationShowRepeat,
    bool? audioFoldersHierarchical,
    bool? showCoverLiveLyrics,
    Map<String, String>? folderDisplayNameOverrides,
    Map<String, AudioTagOverride>? tagOverrides,
  }) {
    final nextOrder = _normalizeTabOrder(tabOrder ?? this.tabOrder);
    final nextHidden = _sanitizeHiddenTabs(
      hiddenTabs ?? this.hiddenTabs,
      nextOrder,
    );
    return AudioCustomizationState(
      tabOrder: nextOrder,
      hiddenTabs: nextHidden,
      splitMultiArtists: splitMultiArtists ?? this.splitMultiArtists,
      artistDelimiters: artistDelimiters ?? this.artistDelimiters,
      ignoreLeadingArticles:
          ignoreLeadingArticles ?? this.ignoreLeadingArticles,
      notificationShowFavorite:
          notificationShowFavorite ?? this.notificationShowFavorite,
      notificationShowShuffle:
          notificationShowShuffle ?? this.notificationShowShuffle,
      notificationShowRepeat:
          notificationShowRepeat ?? this.notificationShowRepeat,
      audioFoldersHierarchical:
          audioFoldersHierarchical ?? this.audioFoldersHierarchical,
      showCoverLiveLyrics: showCoverLiveLyrics ?? this.showCoverLiveLyrics,
      folderDisplayNameOverrides:
          folderDisplayNameOverrides ?? this.folderDisplayNameOverrides,
      tagOverrides: tagOverrides ?? this.tagOverrides,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'tabOrder': normalizedTabOrder.map((t) => t.key).toList(),
        'hiddenTabs': hiddenTabs.map((t) => t.key).toList(),
        'splitMultiArtists': splitMultiArtists,
        'artistDelimiters': artistDelimiters,
        'ignoreLeadingArticles': ignoreLeadingArticles,
        'notificationShowFavorite': notificationShowFavorite,
        'notificationShowShuffle': notificationShowShuffle,
        'notificationShowRepeat': notificationShowRepeat,
        'audioFoldersHierarchical': audioFoldersHierarchical,
        'showCoverLiveLyrics': showCoverLiveLyrics,
        'folderDisplayNameOverrides': folderDisplayNameOverrides,
        'tagOverrides': tagOverrides.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory AudioCustomizationState.fromJson(Map<String, dynamic> json) {
    final rawOrder = json['tabOrder'];
    final parsedOrder = <AudioSectionTabId>[];
    if (rawOrder is List) {
      for (final item in rawOrder) {
        final tab = AudioSectionTabId.tryFromKey(item?.toString());
        if (tab != null) parsedOrder.add(tab);
      }
    }
    final normalizedOrder = _normalizeTabOrder(parsedOrder);

    final rawHidden = json['hiddenTabs'];
    final parsedHidden = <AudioSectionTabId>{};
    if (rawHidden is List) {
      for (final item in rawHidden) {
        final tab = AudioSectionTabId.tryFromKey(item?.toString());
        if (tab != null) parsedHidden.add(tab);
      }
    }
    final sanitizedHidden = _sanitizeHiddenTabs(parsedHidden, normalizedOrder);

    final rawDelimiters = json['artistDelimiters'];
    final parsedDelimiters = <String>[];
    if (rawDelimiters is List) {
      for (final item in rawDelimiters) {
        final s = item?.toString() ?? '';
        if (s.trim().isNotEmpty) parsedDelimiters.add(s);
      }
    }

    final folderOverrides = <String, String>{};
    final rawFolders = json['folderDisplayNameOverrides'];
    if (rawFolders is Map) {
      rawFolders.forEach((k, v) {
        final normKey = AudioCustomizationNotifier.normalizeFolderKey(
          k.toString(),
        );
        final val = v?.toString().trim() ?? '';
        if (normKey.isNotEmpty && val.isNotEmpty) {
          folderOverrides[normKey] = val;
        }
      });
    }

    final tagOverrides = <String, AudioTagOverride>{};
    final rawTags = json['tagOverrides'];
    if (rawTags is Map) {
      rawTags.forEach((k, v) {
        if (v is Map) {
          final parsed = AudioTagOverride.fromJson(
            v.map((mk, mv) => MapEntry(mk.toString(), mv)),
          );
          final uri =
              parsed.contentUri.isNotEmpty ? parsed.contentUri : k.toString();
          if (uri.isNotEmpty && !parsed.isEmpty) {
            tagOverrides[uri] = parsed.contentUri.isEmpty
                ? parsed.copyWith(contentUri: uri)
                : parsed;
          }
        }
      });
    }

    return AudioCustomizationState(
      tabOrder: normalizedOrder,
      hiddenTabs: sanitizedHidden,
      splitMultiArtists: json['splitMultiArtists'] as bool? ?? true,
      artistDelimiters: parsedDelimiters.isNotEmpty
          ? List<String>.unmodifiable(parsedDelimiters)
          : defaultArtistDelimiters,
      ignoreLeadingArticles: json['ignoreLeadingArticles'] as bool? ?? true,
      notificationShowFavorite:
          json['notificationShowFavorite'] as bool? ?? true,
      notificationShowShuffle:
          json['notificationShowShuffle'] as bool? ?? true,
      notificationShowRepeat:
          json['notificationShowRepeat'] as bool? ?? false,
      audioFoldersHierarchical:
          json['audioFoldersHierarchical'] as bool? ?? false,
      showCoverLiveLyrics: json['showCoverLiveLyrics'] as bool? ?? true,
      folderDisplayNameOverrides:
          Map<String, String>.unmodifiable(folderOverrides),
      tagOverrides: Map<String, AudioTagOverride>.unmodifiable(tagOverrides),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioCustomizationState &&
            listEquals(other.tabOrder, tabOrder) &&
            setEquals(other.hiddenTabs, hiddenTabs) &&
            other.splitMultiArtists == splitMultiArtists &&
            listEquals(other.artistDelimiters, artistDelimiters) &&
            other.ignoreLeadingArticles == ignoreLeadingArticles &&
            other.notificationShowFavorite == notificationShowFavorite &&
            other.notificationShowShuffle == notificationShowShuffle &&
            other.notificationShowRepeat == notificationShowRepeat &&
            other.audioFoldersHierarchical == audioFoldersHierarchical &&
            other.showCoverLiveLyrics == showCoverLiveLyrics &&
            mapEquals(
              other.folderDisplayNameOverrides,
              folderDisplayNameOverrides,
            ) &&
            mapEquals(other.tagOverrides, tagOverrides));
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(tabOrder),
        Object.hashAllUnordered(hiddenTabs),
        splitMultiArtists,
        Object.hashAll(artistDelimiters),
        ignoreLeadingArticles,
        notificationShowFavorite,
        notificationShowShuffle,
        notificationShowRepeat,
        audioFoldersHierarchical,
        showCoverLiveLyrics,
        Object.hashAllUnordered(
          folderDisplayNameOverrides.entries
              .map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          tagOverrides.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

class AudioCustomizationNotifier extends Notifier<AudioCustomizationState> {
  static const String storageKey = 'oh_audio_customization_v1';

  Future<void> _persistQueue = Future<void>.value();
  bool _hasLocalMutation = false;

  static String normalizeFolderKey(String rawKey) {
    var normalized = rawKey.replaceAll('\\', '/').trim();
    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized.toLowerCase();
  }

  @override
  AudioCustomizationState build() {
    _hasLocalMutation = false;
    Future.microtask(_load);
    return const AudioCustomizationState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && ref.mounted && !_hasLocalMutation) {
        state = AudioCustomizationState.fromJson(decoded);
      }
    } catch (_) {}
  }

  /// Explicitly reloads persisted state from [SharedPreferences].
  Future<void> loadNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && ref.mounted) {
        state = AudioCustomizationState.fromJson(decoded);
      }
    } catch (_) {}
  }

  /// Awaits completion of all pending persistence writes.
  Future<void> flushNow() => _persistQueue;

  void _commit(AudioCustomizationState next) {
    _hasLocalMutation = true;
    state = next;
    _persistQueue = _persistQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(storageKey, jsonEncode(next.toJson()));
      } catch (_) {}
    });
  }

  /// Moves the tab at [oldIndex] to destination [newIndex] (matching Flutter's
  /// `ReorderableListView.onReorderItem` adjusted index semantics).
  void reorderTab(int oldIndex, int newIndex) {
    final current = List<AudioSectionTabId>.of(state.normalizedTabOrder);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    final targetIndex = newIndex.clamp(0, current.length - 1);
    if (oldIndex == targetIndex) return;
    final moved = current.removeAt(oldIndex);
    current.insert(targetIndex, moved);
    _commit(state.copyWith(tabOrder: current));
  }

  /// Toggles visibility of [id]. Returns `false` and refuses the change if
  /// hiding [id] would leave zero visible tabs.
  bool toggleTabVisibility(AudioSectionTabId id) {
    final nextHidden = Set<AudioSectionTabId>.of(state.hiddenTabs);
    if (nextHidden.contains(id)) {
      nextHidden.remove(id);
      _commit(state.copyWith(hiddenTabs: nextHidden));
      return true;
    }
    if (state.visibleTabs.length <= 1) {
      return false;
    }
    nextHidden.add(id);
    _commit(state.copyWith(hiddenTabs: nextHidden));
    return true;
  }

  void resetTabs() {
    _commit(
      state.copyWith(
        tabOrder: AudioCustomizationState.defaultTabOrder,
        hiddenTabs: const {},
      ),
    );
  }

  void setSplitMultiArtists(bool enabled) {
    if (state.splitMultiArtists == enabled) return;
    _commit(state.copyWith(splitMultiArtists: enabled));
  }

  void setArtistDelimiters(List<String> delimiters) {
    final sanitized = <String>[];
    final seen = <String>{};
    for (final raw in delimiters) {
      if (raw.trim().isEmpty) continue;
      if (seen.add(raw.toLowerCase())) {
        sanitized.add(raw);
      }
    }
    final next = sanitized.isEmpty
        ? AudioCustomizationState.defaultArtistDelimiters
        : List<String>.unmodifiable(sanitized);
    if (listEquals(state.artistDelimiters, next)) return;
    _commit(state.copyWith(artistDelimiters: next));
  }

  void setIgnoreLeadingArticles(bool enabled) {
    if (state.ignoreLeadingArticles == enabled) return;
    _commit(state.copyWith(ignoreLeadingArticles: enabled));
  }

  void setNotificationActions({
    bool? showFavorite,
    bool? showShuffle,
    bool? showRepeat,
  }) {
    final nextFav = showFavorite ?? state.notificationShowFavorite;
    final nextShuf = showShuffle ?? state.notificationShowShuffle;
    final nextRep = showRepeat ?? state.notificationShowRepeat;
    if (nextFav == state.notificationShowFavorite &&
        nextShuf == state.notificationShowShuffle &&
        nextRep == state.notificationShowRepeat) {
      return;
    }
    _commit(
      state.copyWith(
        notificationShowFavorite: nextFav,
        notificationShowShuffle: nextShuf,
        notificationShowRepeat: nextRep,
      ),
    );
  }

  void setAudioFoldersHierarchical(bool hierarchical) {
    if (state.audioFoldersHierarchical == hierarchical) return;
    _commit(state.copyWith(audioFoldersHierarchical: hierarchical));
  }

  void setShowCoverLiveLyrics(bool show) {
    if (state.showCoverLiveLyrics == show) return;
    _commit(state.copyWith(showCoverLiveLyrics: show));
  }

  void setFolderDisplayNameOverride(String key, String name) {
    final normKey = normalizeFolderKey(key);
    if (normKey.isEmpty) return;
    final cleanName = name.trim();
    final nextMap = Map<String, String>.of(state.folderDisplayNameOverrides);
    if (cleanName.isEmpty) {
      if (!nextMap.containsKey(normKey)) return;
      nextMap.remove(normKey);
    } else {
      nextMap[normKey] = cleanName;
    }
    _commit(
      state.copyWith(
        folderDisplayNameOverrides: Map<String, String>.unmodifiable(nextMap),
      ),
    );
  }

  void saveSingleTagOverride(AudioTagOverride override) {
    final uri = override.contentUri.trim();
    if (uri.isEmpty) return;
    final nextMap = Map<String, AudioTagOverride>.of(state.tagOverrides);
    if (override.isEmpty) {
      if (!nextMap.containsKey(uri)) return;
      nextMap.remove(uri);
    } else {
      nextMap[uri] = override.contentUri == uri
          ? override
          : override.copyWith(contentUri: uri);
    }
    _commit(
      state.copyWith(
        tagOverrides: Map<String, AudioTagOverride>.unmodifiable(nextMap),
      ),
    );
  }

  void saveBatchTagOverrides(
    Iterable<String> contentUris,
    AudioTagBatchPatch patch,
  ) {
    if (!patch.hasChanges) return;
    final nextMap = Map<String, AudioTagOverride>.of(state.tagOverrides);
    var changed = false;
    for (final rawUri in contentUris) {
      final uri = rawUri.trim();
      if (uri.isEmpty) continue;
      final merged = patch.applyTo(nextMap[uri], uri);
      if (merged.isEmpty) {
        if (nextMap.remove(uri) != null) changed = true;
      } else {
        nextMap[uri] = merged;
        changed = true;
      }
    }
    if (!changed) return;
    _commit(
      state.copyWith(
        tagOverrides: Map<String, AudioTagOverride>.unmodifiable(nextMap),
      ),
    );
  }

  void clearTagOverride(String contentUri) {
    final uri = contentUri.trim();
    if (uri.isEmpty || !state.tagOverrides.containsKey(uri)) return;
    final nextMap = Map<String, AudioTagOverride>.of(state.tagOverrides)
      ..remove(uri);
    _commit(
      state.copyWith(
        tagOverrides: Map<String, AudioTagOverride>.unmodifiable(nextMap),
      ),
    );
  }

  Future<void> migrateTrackUri(String oldUri, String newUri) async {
    if (oldUri.isEmpty || newUri.isEmpty || oldUri == newUri) return;
    final existing = state.tagOverrides[oldUri];
    if (existing == null) return;
    final nextMap = Map<String, AudioTagOverride>.of(state.tagOverrides)
      ..remove(oldUri);
    nextMap[newUri] = existing.copyWith(contentUri: newUri);
    _commit(
      state.copyWith(
        tagOverrides: Map<String, AudioTagOverride>.unmodifiable(nextMap),
      ),
    );
    await flushNow();
  }

  /// Serializes the full customization state for `.ohbackup` v2 export.
  String exportJson() => jsonEncode(state.toJson());

  /// Restores customization state from a `.ohbackup` v2 JSON string and
  /// persists it cleanly to [SharedPreferences].
  Future<void> importJson(String rawJson) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) return;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        final next = AudioCustomizationState.fromJson(decoded);
        if (!ref.mounted) return;
        _commit(next);
        await flushNow();
      }
    } catch (_) {}
  }

  AudioItem applyToTrack(AudioItem track) {
    final override = state.tagOverrides[track.contentUri];
    if (override == null || override.isEmpty) return track;
    return track.copyWith(
      title: override.title ?? track.title,
      artist: override.artist ?? track.artist,
      album: override.album ?? track.album,
      albumArtist: override.albumArtist ?? track.albumArtist,
      genre: override.genre ?? track.genre,
      year: override.year ?? track.year,
      trackNumber: override.trackNumber ?? track.trackNumber,
      comment: override.comment ?? track.comment,
    );
  }

  List<AudioItem> applyTagOverrides(List<AudioItem> tracks) {
    if (state.tagOverrides.isEmpty || tracks.isEmpty) return tracks;
    return tracks.map(applyToTrack).toList(growable: false);
  }
}

final audioCustomizationProvider =
    NotifierProvider<AudioCustomizationNotifier, AudioCustomizationState>(
  AudioCustomizationNotifier.new,
);
