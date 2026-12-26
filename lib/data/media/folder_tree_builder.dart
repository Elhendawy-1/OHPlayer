import 'video_models.dart';

class FolderTreeNode {
  FolderTreeNode({
    required this.name,
    required this.fullPath,
    required this.segments,
    this.folderSummary,
  });

  final String name;
  final String fullPath;
  final List<String> segments;
  FolderSummary? folderSummary;

  final Map<String, FolderTreeNode> _childrenMap = {};
  final List<VideoItem> directVideos = [];
  final List<AudioItem> directAudios = [];
  final Set<String> _seenVideoKeys = {};
  final Set<String> _seenAudioKeys = {};

  List<FolderTreeNode>? _cachedChildren;
  int? _cachedTotalVideoCount;
  int? _cachedTotalAudioCount;
  int? _cachedTotalSizeBytes;
  int? _cachedTotalDurationMs;

  List<FolderTreeNode> get children {
    final cached = _cachedChildren;
    if (cached != null && cached.length == _childrenMap.length) {
      return cached;
    }
    final list = _childrenMap.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _cachedChildren = List<FolderTreeNode>.unmodifiable(list);
    return _cachedChildren!;
  }

  int get audioCount => directAudios.length;

  int get totalVideoCount {
    final cached = _cachedTotalVideoCount;
    if (cached != null) return cached;
    var count = directVideos.length;
    for (final child in _childrenMap.values) {
      count += child.totalVideoCount;
    }
    return count;
  }

  int get totalAudioCount {
    final cached = _cachedTotalAudioCount;
    if (cached != null) return cached;
    var count = directAudios.length;
    for (final child in _childrenMap.values) {
      count += child.totalAudioCount;
    }
    return count;
  }

  int get totalSizeBytes {
    final cached = _cachedTotalSizeBytes;
    if (cached != null) return cached;
    var bytes = directVideos.fold<int>(0, (sum, v) => sum + v.sizeBytes) +
        directAudios.fold<int>(0, (sum, a) => sum + a.sizeBytes);
    for (final child in _childrenMap.values) {
      bytes += child.totalSizeBytes;
    }
    return bytes;
  }

  int get totalDurationMs {
    final cached = _cachedTotalDurationMs;
    if (cached != null) return cached;
    var dur = directVideos.fold<int>(0, (sum, v) => sum + v.durationMs) +
        directAudios.fold<int>(0, (sum, a) => sum + a.durationMs);
    for (final child in _childrenMap.values) {
      dur += child.totalDurationMs;
    }
    return dur;
  }

  List<VideoItem> get allVideosRecursive {
    final result = <VideoItem>[...directVideos];
    for (final child in children) {
      result.addAll(child.allVideosRecursive);
    }
    return result;
  }

  List<AudioItem> get allAudiosRecursive {
    final result = <AudioItem>[...directAudios];
    for (final child in children) {
      result.addAll(child.allAudiosRecursive);
    }
    return result;
  }

  void _addVideoUnique(VideoItem video) {
    final key = video.contentUri.isNotEmpty
        ? video.contentUri.toLowerCase()
        : 'id:${video.id}:${video.displayName.toLowerCase()}';
    if (_seenVideoKeys.add(key)) {
      directVideos.add(video);
    }
  }

  void _addAudioUnique(AudioItem audio) {
    final key = audio.contentUri.isNotEmpty
        ? audio.contentUri.toLowerCase()
        : 'id:${audio.id}:${audio.title.toLowerCase()}';
    if (_seenAudioKeys.add(key)) {
      directAudios.add(audio);
    }
  }

  FolderTreeNode _getOrCreateChild(String segment, String childPath) {
    final key = segment.toLowerCase();
    final existing = _childrenMap[key];
    if (existing != null) return existing;
    _cachedChildren = null;
    final created = FolderTreeNode(
      name: segment,
      fullPath: childPath,
      segments: List<String>.unmodifiable([...segments, segment]),
    );
    _childrenMap[key] = created;
    return created;
  }

  /// Single bottom-up O(N) pass that caches recursive counts, sizes, durations,
  /// and sorted children for O(1) reads during widget builds.
  void _finalizeStats() {
    var vCount = directVideos.length;
    var aCount = directAudios.length;
    var bytes = directVideos.fold<int>(
          0,
          (sum, v) => sum + (v.sizeBytes > 0 ? v.sizeBytes : 0),
        ) +
        directAudios.fold<int>(
          0,
          (sum, a) => sum + (a.sizeBytes > 0 ? a.sizeBytes : 0),
        );
    var dur = directVideos.fold<int>(
          0,
          (sum, v) => sum + (v.durationMs > 0 ? v.durationMs : 0),
        ) +
        directAudios.fold<int>(
          0,
          (sum, a) => sum + (a.durationMs > 0 ? a.durationMs : 0),
        );

    final sortedChildren = _childrenMap.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    for (final child in sortedChildren) {
      child._finalizeStats();
      vCount += child._cachedTotalVideoCount!;
      aCount += child._cachedTotalAudioCount!;
      bytes += child._cachedTotalSizeBytes!;
      dur += child._cachedTotalDurationMs!;
    }

    _cachedChildren = List<FolderTreeNode>.unmodifiable(sortedChildren);
    _cachedTotalVideoCount = vCount;
    _cachedTotalAudioCount = aCount;
    _cachedTotalSizeBytes = bytes;
    _cachedTotalDurationMs = dur;
  }
}

/// Builds a navigable nested folder tree from video/audio file paths and
/// configured folders, stripping Android/iOS internal & external volume
/// prefixes while guarding against recursive path loops and duplicates.
abstract final class FolderTreeBuilder {
  FolderTreeBuilder._();

  static const int maxTreeDepth = 24;

  static final List<RegExp> _rootPrefixes = [
    RegExp(r'^file://', caseSensitive: false),
    RegExp(r'^/storage/emulated/\d+/', caseSensitive: false),
    RegExp(r'^/storage/self/primary/', caseSensitive: false),
    // External SD cards / USB OTG volumes mounted as /storage/<UUID>/
    RegExp(
      r'^/storage/(?!emulated(?:/|$)|self(?:/|$))[^/]+/',
      caseSensitive: false,
    ),
    RegExp(r'^/sdcard/', caseSensitive: false),
    RegExp(
      r'^/var/mobile/Containers/Data/Application/[^/]+/Documents/',
      caseSensitive: false,
    ),
    RegExp(
      r'^/private/var/mobile/Containers/Data/Application/[^/]+/Documents/',
      caseSensitive: false,
    ),
  ];

  static final RegExp _controlChars = RegExp(r'[\x00-\x1F\x7F]');

  static String _normalizePath(String rawPath) {
    var normalized =
        rawPath.replaceAll(_controlChars, '').replaceAll('\\', '/').trim();
    if (normalized.toLowerCase().startsWith('file://')) {
      normalized = normalized.substring('file://'.length);
    }
    for (final prefix in _rootPrefixes.skip(1)) {
      if (prefix.hasMatch(normalized)) {
        normalized = normalized.replaceFirst(prefix, '');
        break;
      }
    }
    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Extracts safe, loop-free directory segments (stripping `.` / `..` /
  /// repeated self-loop runs and clamping depth to [maxTreeDepth]).
  static List<String> _safeSegments(
    List<String> rawParts, {
    required String fallbackName,
  }) {
    final cleaned = <String>[];
    var consecutiveRepeat = 0;
    for (final part in rawParts) {
      final seg = part.trim();
      if (seg.isEmpty || seg == '.' || seg == '..') continue;
      if (cleaned.isNotEmpty &&
          cleaned.last.toLowerCase() == seg.toLowerCase()) {
        consecutiveRepeat++;
        // Guard against symlink/mount path loops (e.g. a/a/a/a/...).
        if (consecutiveRepeat >= 3) break;
      } else {
        consecutiveRepeat = 0;
      }
      cleaned.add(seg);
      if (cleaned.length >= maxTreeDepth) break;
    }
    if (cleaned.isEmpty) {
      final fb = fallbackName.trim();
      return [fb.isNotEmpty ? fb : 'Other'];
    }
    return cleaned;
  }

  static FolderTreeNode _insertSegments(
    FolderTreeNode root,
    List<String> dirSegments,
  ) {
    var current = root;
    final acc = <String>[];
    for (final seg in dirSegments) {
      acc.add(seg);
      current = current._getOrCreateChild(seg, acc.join('/'));
    }
    return current;
  }

  static FolderTreeNode build(
    List<VideoItem> videos, {
    List<FolderSummary> folders = const [],
    List<AudioItem> audioTracks = const [],
  }) {
    final root = FolderTreeNode(
      name: 'All',
      fullPath: '',
      segments: const [],
    );

    final folderById = <String, FolderSummary>{};
    for (final f in folders) {
      folderById.putIfAbsent(f.folderId, () => f);
    }
    final attachedFolderIds = <String>{};

    for (final video in videos) {
      final path = video.filePath.trim();
      List<String> dirSegments;
      if (path.isNotEmpty) {
        final normalized = _normalizePath(path);
        final parts =
            normalized.split('/').where((s) => s.isNotEmpty).toList();
        dirSegments = parts.length > 1
            ? _safeSegments(
                parts.sublist(0, parts.length - 1),
                fallbackName: video.folderName,
              )
            : _safeSegments([video.folderName], fallbackName: 'Other');
      } else {
        dirSegments = _safeSegments([video.folderName], fallbackName: 'Other');
      }

      final node = _insertSegments(root, dirSegments);
      node._addVideoUnique(video);
      final summary = folderById[video.folderId];
      if (summary != null) {
        node.folderSummary ??= summary;
        attachedFolderIds.add(video.folderId);
      }
    }

    for (final audio in audioTracks) {
      final path = audio.filePath.trim();
      List<String> dirSegments;
      if (path.isNotEmpty) {
        final normalized = _normalizePath(path);
        final parts =
            normalized.split('/').where((s) => s.isNotEmpty).toList();
        dirSegments = parts.length > 1
            ? _safeSegments(
                parts.sublist(0, parts.length - 1),
                fallbackName: audio.folderName,
              )
            : _safeSegments([audio.folderName], fallbackName: 'Audio');
      } else {
        dirSegments = _safeSegments([audio.folderName], fallbackName: 'Audio');
      }

      final node = _insertSegments(root, dirSegments);
      node._addAudioUnique(audio);
      if (audio.folderId.isNotEmpty) {
        final summary = folderById[audio.folderId];
        if (summary != null) {
          node.folderSummary ??= summary;
          attachedFolderIds.add(audio.folderId);
        }
      }
    }

    // Preserve visible empty configured folders without duplicating existing nodes.
    for (final folder in folders) {
      if (folder.isExcluded || attachedFolderIds.contains(folder.folderId)) {
        continue;
      }
      final rawDir = folder.dirPath.trim();
      final List<String> dirSegments;
      if (rawDir.isNotEmpty) {
        final normalized = _normalizePath(rawDir);
        final parts =
            normalized.split('/').where((s) => s.isNotEmpty).toList();
        dirSegments = _safeSegments(parts, fallbackName: folder.folderName);
      } else {
        dirSegments = _safeSegments([folder.folderName], fallbackName: 'Folder');
      }
      final node = _insertSegments(root, dirSegments);
      node.folderSummary ??= folder;
      attachedFolderIds.add(folder.folderId);
    }

    root._finalizeStats();
    return root;
  }

  static FolderTreeNode findNodeByPath(
    FolderTreeNode root,
    List<String> segments,
  ) {
    var current = root;
    for (final seg in segments) {
      final next = current._childrenMap[seg.toLowerCase()];
      if (next == null) break;
      current = next;
    }
    return current;
  }
}
