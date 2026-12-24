class VideoFileOperationMath {
  const VideoFileOperationMath._();

  static final RegExp _controlChars = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _illegalChars = RegExp(r'[\\/:*?"<>|]');
  static final RegExp _multiSpaces = RegExp(r'\s+');

  /// Sanitizes user-supplied folder names across Android & iOS filesystems.
  static String sanitizeFolderName(String raw) {
    var cleaned = raw.replaceAll(_controlChars, '').trim();
    cleaned = cleaned.replaceAll(_illegalChars, '_');
    cleaned = cleaned.replaceAll(_multiSpaces, ' ').trim();
    while (cleaned.startsWith('.')) {
      cleaned = cleaned.substring(1).trim();
    }
    while (cleaned.endsWith('.')) {
      cleaned = cleaned.substring(0, cleaned.length - 1).trim();
    }
    if (cleaned.length > 64) {
      cleaned = cleaned.substring(0, 64).trim();
    }
    while (cleaned.endsWith('.')) {
      cleaned = cleaned.substring(0, cleaned.length - 1).trim();
    }
    return cleaned;
  }

  /// Resolves filename collisions using "name (1).ext", "name (2).ext", ...
  static String resolveUniqueFileName(
    String desiredName,
    Set<String> existingNamesLower,
  ) {
    final trimmed = desiredName.trim().isEmpty ? 'video.mp4' : desiredName.trim();
    if (!existingNamesLower.contains(trimmed.toLowerCase())) {
      return trimmed;
    }

    final dot = trimmed.lastIndexOf('.');
    final hasExt = dot > 0 && dot < trimmed.length - 1;
    final base = hasExt ? trimmed.substring(0, dot) : trimmed;
    final ext = hasExt ? trimmed.substring(dot) : '';

    var index = 1;
    while (index < 10000) {
      final candidate = '$base ($index)$ext';
      if (!existingNamesLower.contains(candidate.toLowerCase())) {
        return candidate;
      }
      index++;
    }
    return '${base}_${DateTime.now().millisecondsSinceEpoch}$ext';
  }

  /// Formats an absolute device path for compact human-readable display.
  static String formatRelativeDisplayPath(
    String absolutePath, {
    String rootPrefix = '/storage/emulated/0/',
  }) {
    final normPath = absolutePath.replaceAll('\\', '/');
    final normRoot = rootPrefix.replaceAll('\\', '/');
    if (normPath.startsWith(normRoot)) {
      final rel = normPath.substring(normRoot.length);
      return rel.isEmpty ? 'Internal Storage' : rel;
    }
    final parts = normPath.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[parts.length - 2]}/${parts.last}';
    }
    return parts.isNotEmpty ? parts.last : normPath;
  }

  /// Returns true when [filePath] is directly inside [directoryPath].
  static bool isSameDirectory(String filePath, String directoryPath) {
    final normFile = filePath.replaceAll('\\', '/');
    final normDir = directoryPath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
    final lastSlash = normFile.lastIndexOf('/');
    if (lastSlash <= 0) return false;
    final parent = normFile.substring(0, lastSlash);
    return parent.toLowerCase() == normDir.toLowerCase();
  }
}

class TargetFolderOption {
  const TargetFolderOption({
    required this.path,
    required this.displayName,
    required this.relativePath,
    this.videoCount = 0,
  });

  final String path;
  final String displayName;
  final String relativePath;
  final int videoCount;

  factory TargetFolderOption.fromMap(Map<String, dynamic> map) {
    return TargetFolderOption(
      path: map['path'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Folder',
      relativePath: map['relativePath'] as String? ?? '',
      videoCount: (map['videoCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class FileOperationResult {
  const FileOperationResult({
    this.succeededCount = 0,
    this.failedCount = 0,
    this.movedUriMap = const {},
    this.deletedUris = const [],
    this.errorMessage,
  });

  final int succeededCount;
  final int failedCount;
  final Map<String, String> movedUriMap;
  final List<String> deletedUris;
  final String? errorMessage;

  factory FileOperationResult.fromMap(Map<String, dynamic> map) {
    final rawMoved = map['movedUriMap'];
    final movedMap = <String, String>{};
    if (rawMoved is Map) {
      for (final e in rawMoved.entries) {
        movedMap[e.key.toString()] = e.value.toString();
      }
    }
    final rawDeleted = map['deletedUris'];
    final deletedList = <String>[];
    if (rawDeleted is List) {
      for (final e in rawDeleted) {
        if (e != null) deletedList.add(e.toString());
      }
    }
    return FileOperationResult(
      succeededCount: (map['succeededCount'] as num?)?.toInt() ?? 0,
      failedCount: (map['failedCount'] as num?)?.toInt() ?? 0,
      movedUriMap: movedMap,
      deletedUris: deletedList,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}
