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

  List<FolderTreeNode> get children {
    final list = _childrenMap.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  int get totalVideoCount {
    var count = directVideos.length;
    for (final child in _childrenMap.values) {
      count += child.totalVideoCount;
    }
    return count;
  }

  int get totalSizeBytes {
    var bytes = directVideos.fold<int>(0, (sum, v) => sum + v.sizeBytes);
    for (final child in _childrenMap.values) {
      bytes += child.totalSizeBytes;
    }
    return bytes;
  }

  List<VideoItem> get allVideosRecursive {
    final result = <VideoItem>[...directVideos];
    for (final child in children) {
      result.addAll(child.allVideosRecursive);
    }
    return result;
  }

  FolderTreeNode _getOrCreateChild(String segment, String childPath) {
    final key = segment.toLowerCase();
    return _childrenMap.putIfAbsent(
      key,
      () => FolderTreeNode(
        name: segment,
        fullPath: childPath,
        segments: [...segments, segment],
      ),
    );
  }
}

/// Builds a navigable nested folder tree from video file paths, stripping
/// standard Android/iOS storage root prefixes.
abstract final class FolderTreeBuilder {
  FolderTreeBuilder._();

  static final List<RegExp> _rootPrefixes = [
    RegExp(r'^/storage/emulated/\d+/', caseSensitive: false),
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

  static String _normalizePath(String rawPath) {
    var normalized = rawPath.replaceAll('\\', '/').trim();
    for (final prefix in _rootPrefixes) {
      if (prefix.hasMatch(normalized)) {
        normalized = normalized.replaceFirst(prefix, '');
        break;
      }
    }
    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }
    return normalized;
  }

  static FolderTreeNode build(
    List<VideoItem> videos, {
    List<FolderSummary> folders = const [],
  }) {
    final root = FolderTreeNode(
      name: 'All',
      fullPath: '',
      segments: const [],
    );

    final folderById = {for (final f in folders) f.folderId: f};

    for (final video in videos) {
      final path = video.filePath.trim();
      List<String> dirSegments;
      if (path.isNotEmpty) {
        final normalized = _normalizePath(path);
        final parts =
            normalized.split('/').where((s) => s.isNotEmpty).toList();
        dirSegments = parts.length > 1
            ? parts.sublist(0, parts.length - 1)
            : [video.folderName];
      } else {
        dirSegments = [
          video.folderName.trim().isNotEmpty
              ? video.folderName.trim()
              : 'Other',
        ];
      }

      var current = root;
      final acc = <String>[];
      for (final seg in dirSegments) {
        acc.add(seg);
        current = current._getOrCreateChild(seg, acc.join('/'));
      }
      current.directVideos.add(video);
      current.folderSummary ??= folderById[video.folderId];
    }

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
