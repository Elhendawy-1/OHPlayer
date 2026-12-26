import 'package:flutter/foundation.dart';

enum FileConflictPolicy {
  ask('ask'),
  replace('replace'),
  keepBoth('keepBoth'),
  skip('skip'),
  cancel('cancel');

  const FileConflictPolicy(this.key);
  final String key;

  static FileConflictPolicy fromKey(
    String? key, {
    FileConflictPolicy fallback = FileConflictPolicy.ask,
  }) {
    if (key == null || key.isEmpty) return fallback;
    return FileConflictPolicy.values.firstWhere(
      (p) => p.key == key,
      orElse: () => fallback,
    );
  }
}

@immutable
class FileConflictCheckResult {
  const FileConflictCheckResult({
    this.conflictingNames = const [],
    this.nonConflictingNames = const [],
  });

  final List<String> conflictingNames;
  final List<String> nonConflictingNames;

  bool get hasConflicts => conflictingNames.isNotEmpty;
  int get conflictCount => conflictingNames.length;
}

class VideoFileOperationMath {
  const VideoFileOperationMath._();

  static const int recycleBinRetentionDays = 30;
  static const int _msPerDay = 24 * 60 * 60 * 1000;
  static const int retentionMs = recycleBinRetentionDays * _msPerDay;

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

  /// Returns `true` when [candidateName] collides case-insensitively with any
  /// entry in [existingNames].
  static bool hasNameConflict(
    String candidateName,
    Iterable<String> existingNames,
  ) {
    final targetLower = candidateName.trim().toLowerCase();
    if (targetLower.isEmpty) return false;
    for (final name in existingNames) {
      if (name.trim().toLowerCase() == targetLower) return true;
    }
    return false;
  }

  /// Case-insensitive pre-flight conflict check for batch copy/move/restore ops.
  /// Also flags collisions among [candidateNames] themselves (e.g., copying two
  /// files with the same name from different source folders into one target).
  static FileConflictCheckResult detectNameConflicts(
    Iterable<String> candidateNames,
    Iterable<String> existingNames,
  ) {
    final occupiedLower = <String>{
      for (final name in existingNames)
        if (name.trim().isNotEmpty) name.trim().toLowerCase(),
    };
    final conflicts = <String>[];
    final clean = <String>[];
    for (final raw in candidateNames) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final lower = trimmed.toLowerCase();
      if (occupiedLower.contains(lower)) {
        conflicts.add(trimmed);
      } else {
        occupiedLower.add(lower);
        clean.add(trimmed);
      }
    }
    return FileConflictCheckResult(
      conflictingNames: List.unmodifiable(conflicts),
      nonConflictingNames: List.unmodifiable(clean),
    );
  }

  /// Resolves a single item's destination filename under [policy].
  static ({
    String? resolvedName,
    bool shouldOverwrite,
    bool shouldSkip,
    bool shouldCancel,
  }) applyConflictPolicy({
    required String desiredName,
    required Set<String> existingNamesLower,
    required FileConflictPolicy policy,
  }) {
    final trimmed = desiredName.trim();
    if (trimmed.isEmpty) {
      return (
        resolvedName: null,
        shouldOverwrite: false,
        shouldSkip: true,
        shouldCancel: false,
      );
    }
    final hasConflict = existingNamesLower.contains(trimmed.toLowerCase());
    if (!hasConflict) {
      return (
        resolvedName: trimmed,
        shouldOverwrite: false,
        shouldSkip: false,
        shouldCancel: false,
      );
    }
    return switch (policy) {
      FileConflictPolicy.replace => (
          resolvedName: trimmed,
          shouldOverwrite: true,
          shouldSkip: false,
          shouldCancel: false,
        ),
      FileConflictPolicy.keepBoth => (
          resolvedName: resolveUniqueFileName(trimmed, existingNamesLower),
          shouldOverwrite: false,
          shouldSkip: false,
          shouldCancel: false,
        ),
      FileConflictPolicy.skip => (
          resolvedName: null,
          shouldOverwrite: false,
          shouldSkip: true,
          shouldCancel: false,
        ),
      FileConflictPolicy.ask || FileConflictPolicy.cancel => (
          resolvedName: null,
          shouldOverwrite: false,
          shouldSkip: false,
          shouldCancel: true,
        ),
    };
  }

  /// Computes the 30-day Recycle Bin expiry epoch timestamp in milliseconds.
  static int computeExpiresAtMs(
    int deletedAtMs, {
    int retentionDurationMs = retentionMs,
  }) {
    return deletedAtMs + retentionDurationMs;
  }

  /// Returns whole days remaining (rounded up, min `0`) before [expiresAtMs].
  static int remainingDays(int expiresAtMs, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final left = expiresAtMs - now;
    if (left <= 0) return 0;
    return (left + _msPerDay - 1) ~/ _msPerDay;
  }

  /// Returns `true` when [nowMs] has reached or passed [expiresAtMs].
  static bool isExpired(int expiresAtMs, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return now >= expiresAtMs;
  }

  /// Convenience retention helper computed directly from [deletedAtMs].
  static int remainingDaysFromDeletedAt(int deletedAtMs, {int? nowMs}) {
    return remainingDays(computeExpiresAtMs(deletedAtMs), nowMs: nowMs);
  }

  /// Convenience expiry check computed directly from [deletedAtMs].
  static bool isExpiredFromDeletedAt(int deletedAtMs, {int? nowMs}) {
    return isExpired(computeExpiresAtMs(deletedAtMs), nowMs: nowMs);
  }

  /// Extracts the parent directory path from a file path cleanly.
  static String parentDirectoryPath(String filePath) {
    final norm = filePath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
    final lastSlash = norm.lastIndexOf('/');
    if (lastSlash <= 0) return '';
    return norm.substring(0, lastSlash);
  }

  /// Returns `true` when [targetDir] is the same directory as [sourceDir]
  /// or nested inside [sourceDir] (prevents recursive folder move/copy loops).
  static bool isParentOrSameDirectory(String sourceDir, String targetDir) {
    final normSrc =
        sourceDir.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '').toLowerCase();
    final normDst =
        targetDir.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '').toLowerCase();
    if (normSrc.isEmpty || normDst.isEmpty) return false;
    return normDst == normSrc || normDst.startsWith('$normSrc/');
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
    final normDir =
        directoryPath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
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
    this.treeUri,
    this.isExternal = false,
  });

  final String path;
  final String displayName;
  final String relativePath;
  final int videoCount;
  final String? treeUri;
  final bool isExternal;

  factory TargetFolderOption.fromMap(Map<String, dynamic> map) {
    return TargetFolderOption(
      path: map['path'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Folder',
      relativePath: map['relativePath'] as String? ?? '',
      videoCount: (map['videoCount'] as num?)?.toInt() ?? 0,
      treeUri: map['treeUri'] as String?,
      isExternal: map['isExternal'] == true,
    );
  }
}

class FileOperationResult {
  const FileOperationResult({
    this.succeededCount = 0,
    this.failedCount = 0,
    this.skippedCount = 0,
    this.movedUriMap = const {},
    this.deletedUris = const [],
    this.conflictNames = const [],
    this.errorMessage,
  });

  final int succeededCount;
  final int failedCount;
  final int skippedCount;
  final Map<String, String> movedUriMap;
  final List<String> deletedUris;
  final List<String> conflictNames;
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
    final rawConflicts = map['conflictNames'];
    final conflictList = <String>[];
    if (rawConflicts is List) {
      for (final e in rawConflicts) {
        if (e != null) conflictList.add(e.toString());
      }
    }
    return FileOperationResult(
      succeededCount: (map['succeededCount'] as num?)?.toInt() ?? 0,
      failedCount: (map['failedCount'] as num?)?.toInt() ?? 0,
      skippedCount: (map['skippedCount'] as num?)?.toInt() ?? 0,
      movedUriMap: movedMap,
      deletedUris: deletedList,
      conflictNames: conflictList,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}
