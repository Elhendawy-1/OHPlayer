import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capability/device_capabilities.dart';

export '../capability/device_capabilities.dart';

// ---------------------------------------------------------------------------
// Strongly-Typed Platform Bridge Models
// ---------------------------------------------------------------------------

Map<String, dynamic> _toStringKeyMap(Map<dynamic, dynamic> raw) {
  return raw.map((k, v) => MapEntry(k.toString(), v));
}

Map<String, String> _toStringStringMap(dynamic raw) {
  if (raw is! Map) return const {};
  return {
    for (final entry in raw.entries)
      entry.key.toString(): entry.value?.toString() ?? '',
  };
}

List<String> _toStringList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((e) => e?.toString() ?? '')
      .where((e) => e.isNotEmpty)
      .toList();
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

bool _toBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
  return fallback;
}

@immutable
class IncomingMediaItem {
  const IncomingMediaItem({
    required this.uri,
    required this.displayName,
    this.mimeType = '',
    this.mediaType = 'video',
    this.sizeBytes = 0,
    this.positionMs = 0,
  });

  final String uri;
  final String displayName;
  final String mimeType;
  final String mediaType;
  final int sizeBytes;
  final int positionMs;

  bool get isAudio => mediaType.toLowerCase() == 'audio';

  factory IncomingMediaItem.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return IncomingMediaItem(
      uri: map['uri']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      mimeType: map['mimeType']?.toString() ?? '',
      mediaType: map['mediaType']?.toString() ?? 'video',
      sizeBytes: _toInt(map['sizeBytes']),
      positionMs: _toInt(map['positionMs']),
    );
  }
}

@immutable
class IncomingMediaPayload {
  const IncomingMediaPayload({
    required this.source,
    required this.action,
    required this.isQueue,
    required this.items,
    required this.uris,
    this.mediaType = 'video',
    this.positionMs = 0,
    this.title = '',
    this.rejectedCount = 0,
  });

  final String source;
  final String action;
  final bool isQueue;
  final List<IncomingMediaItem> items;
  final List<String> uris;
  final String mediaType;
  final int positionMs;
  final String title;
  final int rejectedCount;

  bool get isWidgetLaunch => source == 'widget';
  bool get isEmpty => uris.isEmpty && items.isEmpty;

  factory IncomingMediaPayload.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final rawItems = map['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map<dynamic, dynamic>>()
            .map(IncomingMediaItem.fromMap)
            .where((item) => item.uri.isNotEmpty)
            .toList()
        : const <IncomingMediaItem>[];
    final uris = _toStringList(map['uris']);
    final fallbackUri = map['uri']?.toString().trim() ?? '';
    final effectiveUris = uris.isNotEmpty
        ? uris
        : (fallbackUri.isNotEmpty ? <String>[fallbackUri] : <String>[]);
    return IncomingMediaPayload(
      source: map['source']?.toString() ?? 'intent',
      action: map['action']?.toString() ?? '',
      isQueue: _toBool(map['isQueue']) || effectiveUris.length > 1,
      items: items,
      uris: effectiveUris,
      mediaType: map['mediaType']?.toString() ??
          (items.isNotEmpty ? items.first.mediaType : 'video'),
      positionMs: _toInt(map['positionMs']),
      title: map['title']?.toString() ??
          (items.isNotEmpty ? items.first.displayName : ''),
      rejectedCount: _toInt(map['rejectedCount']),
    );
  }
}

@immutable
class ContinueWatchingWidgetItem {
  const ContinueWatchingWidgetItem({
    required this.uri,
    required this.title,
    required this.positionMs,
    required this.durationMs,
    this.folderName = '',
    this.mediaType = 'video',
  });

  final String uri;
  final String title;
  final int positionMs;
  final int durationMs;
  final String folderName;
  final String mediaType;

  bool get isAudio => mediaType.toLowerCase() == 'audio';

  ContinueWatchingWidgetItem copyWith({
    String? uri,
    String? title,
    int? positionMs,
    int? durationMs,
    String? folderName,
    String? mediaType,
  }) {
    return ContinueWatchingWidgetItem(
      uri: uri ?? this.uri,
      title: title ?? this.title,
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      folderName: folderName ?? this.folderName,
      mediaType: mediaType ?? this.mediaType,
    );
  }

  /// Keys match `ContinueWatchingWidgetProvider.kt#parseItemsArray` verbatim.
  Map<String, dynamic> toJson() => {
        'uri': uri,
        'title': title,
        'positionMs': positionMs < 0 ? 0 : positionMs,
        'durationMs': durationMs < 0 ? 0 : durationMs,
        'folderName': folderName,
        'mediaType': isAudio ? 'audio' : 'video',
      };

  factory ContinueWatchingWidgetItem.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return ContinueWatchingWidgetItem(
      uri: map['uri']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      positionMs: _toInt(map['positionMs']),
      durationMs: _toInt(map['durationMs']),
      folderName: map['folderName']?.toString() ?? '',
      mediaType: map['mediaType']?.toString().toLowerCase() == 'audio'
          ? 'audio'
          : 'video',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ContinueWatchingWidgetItem &&
            other.uri == uri &&
            other.title == title &&
            other.positionMs == positionMs &&
            other.durationMs == durationMs &&
            other.folderName == folderName &&
            other.mediaType == mediaType);
  }

  @override
  int get hashCode =>
      Object.hash(uri, title, positionMs, durationMs, folderName, mediaType);
}

@immutable
class StorageVolumeInfo {
  const StorageVolumeInfo({
    required this.name,
    this.path = '',
    this.uuid = '',
    this.state = '',
    this.isMounted = true,
    this.isReadOnly = false,
    this.isRemovable = false,
    this.isPrimary = false,
    this.storageType = 'internal',
    this.totalBytes = 0,
    this.availableBytes = 0,
    this.treeUri = '',
    this.hasSafAccess = false,
    this.requiresSafGrant = false,
    this.isMtp = false,
  });

  final String name;
  final String path;
  final String uuid;
  final String state;
  final bool isMounted;
  final bool isReadOnly;
  final bool isRemovable;
  final bool isPrimary;
  final String storageType;
  final int totalBytes;
  final int availableBytes;
  final String treeUri;
  final bool hasSafAccess;
  final bool requiresSafGrant;
  final bool isMtp;

  int get usedBytes =>
      totalBytes > availableBytes ? (totalBytes - availableBytes) : 0;

  factory StorageVolumeInfo.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return StorageVolumeInfo(
      name: map['name']?.toString() ?? 'Storage',
      path: map['path']?.toString() ?? '',
      uuid: map['uuid']?.toString() ?? '',
      state: map['state']?.toString() ?? '',
      isMounted: _toBool(map['isMounted'], true),
      isReadOnly: _toBool(map['isReadOnly']),
      isRemovable: _toBool(map['isRemovable']),
      isPrimary: _toBool(map['isPrimary']),
      storageType: map['storageType']?.toString() ??
          (_toBool(map['isPrimary']) ? 'internal' : 'usb_flash'),
      totalBytes: _toInt(map['totalBytes']),
      availableBytes: _toInt(map['availableBytes']),
      treeUri: map['treeUri']?.toString() ?? '',
      hasSafAccess: _toBool(map['hasSafAccess']),
      requiresSafGrant: _toBool(map['requiresSafGrant']),
      isMtp: _toBool(map['isMtp']),
    );
  }
}

@immutable
class SafTreeGrantInfo {
  const SafTreeGrantInfo({
    required this.treeUri,
    this.uuid = '',
    required this.displayName,
    this.canRead = true,
    this.canWrite = false,
    this.isAccessible = true,
    this.storageType = 'usb_flash',
    this.totalBytes = 0,
    this.availableBytes = 0,
  });

  final String treeUri;
  final String uuid;
  final String displayName;
  final bool canRead;
  final bool canWrite;
  final bool isAccessible;
  final String storageType;
  final int totalBytes;
  final int availableBytes;

  factory SafTreeGrantInfo.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return SafTreeGrantInfo(
      treeUri: map['treeUri']?.toString() ?? '',
      uuid: map['uuid']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? 'External Storage',
      canRead: _toBool(map['canRead'], true),
      canWrite: _toBool(map['canWrite']),
      isAccessible: _toBool(map['isAccessible'], true),
      storageType: map['storageType']?.toString() ?? 'usb_flash',
      totalBytes: _toInt(map['totalBytes']),
      availableBytes: _toInt(map['availableBytes']),
    );
  }
}

@immutable
class DirectoryEntryInfo {
  const DirectoryEntryInfo({
    required this.name,
    this.path = '',
    this.contentUri = '',
    this.documentId = '',
    this.treeUri = '',
    this.isDirectory = false,
    this.mediaType = 'other',
    this.mimeType = '',
    this.sizeBytes = 0,
    this.modifiedAtSec = 0,
    this.createdAtSec = 0,
    this.canWrite = false,
  });

  final String name;
  final String path;
  final String contentUri;
  final String documentId;
  final String treeUri;
  final bool isDirectory;
  final String mediaType;
  final String mimeType;
  final int sizeBytes;
  final int modifiedAtSec;
  final int createdAtSec;
  final bool canWrite;

  bool get isVideo => mediaType == 'video';
  bool get isAudio => mediaType == 'audio';

  factory DirectoryEntryInfo.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return DirectoryEntryInfo(
      name: map['name']?.toString() ?? '',
      path: map['path']?.toString() ?? '',
      contentUri: map['contentUri']?.toString() ?? '',
      documentId: map['documentId']?.toString() ?? '',
      treeUri: map['treeUri']?.toString() ?? '',
      isDirectory: _toBool(map['isDirectory']),
      mediaType: map['mediaType']?.toString() ??
          (_toBool(map['isDirectory']) ? 'folder' : 'other'),
      mimeType: map['mimeType']?.toString() ?? '',
      sizeBytes: _toInt(map['sizeBytes']),
      modifiedAtSec: _toInt(map['modifiedAtSec']),
      createdAtSec: _toInt(map['createdAtSec']),
      canWrite: _toBool(map['canWrite']),
    );
  }
}

@immutable
class StreamableUriInfo {
  const StreamableUriInfo({
    required this.uri,
    required this.displayName,
    this.mimeType = '',
    this.mediaType = 'video',
    this.sizeBytes = 0,
    this.readable = true,
    this.zeroCopyStreamable = true,
  });

  final String uri;
  final String displayName;
  final String mimeType;
  final String mediaType;
  final int sizeBytes;
  final bool readable;
  final bool zeroCopyStreamable;

  bool get isVideo => mediaType == 'video';
  bool get isAudio => mediaType == 'audio';

  factory StreamableUriInfo.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return StreamableUriInfo(
      uri: map['uri']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? 'media',
      mimeType: map['mimeType']?.toString() ?? '',
      mediaType: map['mediaType']?.toString() ?? 'video',
      sizeBytes: _toInt(map['sizeBytes']),
      readable: _toBool(map['readable'], true),
      zeroCopyStreamable: _toBool(map['zeroCopyStreamable'], true),
    );
  }
}

@immutable
class FileConflictItem {
  const FileConflictItem({
    required this.sourceUri,
    required this.sourcePath,
    required this.displayName,
    this.isDirectory = false,
    this.existingPath = '',
  });

  final String sourceUri;
  final String sourcePath;
  final String displayName;
  final bool isDirectory;
  final String existingPath;

  factory FileConflictItem.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return FileConflictItem(
      sourceUri: map['sourceUri']?.toString() ?? '',
      sourcePath: map['sourcePath']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      isDirectory: _toBool(map['isDirectory']),
      existingPath: map['existingPath']?.toString() ?? '',
    );
  }
}

@immutable
class FileConflictCheckResult {
  const FileConflictCheckResult({
    required this.hasConflicts,
    this.conflicts = const [],
    this.errorCode,
    this.errorMessage,
  });

  final bool hasConflicts;
  final List<FileConflictItem> conflicts;
  final String? errorCode;
  final String? errorMessage;

  bool get hasError => errorCode != null || errorMessage != null;

  factory FileConflictCheckResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final rawList = map['conflicts'];
    final conflicts = rawList is List
        ? rawList
            .whereType<Map<dynamic, dynamic>>()
            .map(FileConflictItem.fromMap)
            .toList()
        : const <FileConflictItem>[];
    return FileConflictCheckResult(
      hasConflicts: _toBool(map['hasConflicts'], conflicts.isNotEmpty),
      conflicts: conflicts,
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeFolderCreateResult {
  const NativeFolderCreateResult({
    required this.success,
    this.path = '',
    this.treeUri = '',
    this.documentId = '',
    this.documentUri = '',
    this.displayName = '',
    this.relativePath = '',
    this.videoCount = 0,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String path;
  final String treeUri;
  final String documentId;
  final String documentUri;
  final String displayName;
  final String relativePath;
  final int videoCount;
  final String? errorCode;
  final String? errorMessage;

  factory NativeFolderCreateResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeFolderCreateResult(
      success: _toBool(map['success']),
      path: map['path']?.toString() ?? '',
      treeUri: map['treeUri']?.toString() ?? '',
      documentId: map['documentId']?.toString() ?? '',
      documentUri: map['documentUri']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      relativePath: map['relativePath']?.toString() ?? '',
      videoCount: _toInt(map['videoCount']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeRenameResult {
  const NativeRenameResult({
    required this.success,
    this.newUri,
    this.newPath,
    this.newDisplayName,
    this.migratedUriMap = const {},
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String? newUri;
  final String? newPath;
  final String? newDisplayName;
  final Map<String, String> migratedUriMap;
  final String? errorCode;
  final String? errorMessage;

  factory NativeRenameResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final migrated = _toStringStringMap(
      map['migratedUris'] ?? map['migratedUriMap'],
    );
    return NativeRenameResult(
      success: _toBool(map['success']),
      newUri: map['newUri']?.toString(),
      newPath: (map['newPath'] ?? map['newFolderPath'])?.toString(),
      newDisplayName:
          (map['newDisplayName'] ?? map['newFolderName'])?.toString(),
      migratedUriMap: migrated,
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeFileBatchResult {
  const NativeFileBatchResult({
    required this.success,
    this.succeededCount = 0,
    this.failedCount = 0,
    this.skippedCount = 0,
    this.cancelled = false,
    this.migratedUriMap = const {},
    this.migratedPathMap = const {},
    this.conflicts = const [],
    this.newFolderPath,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final int succeededCount;
  final int failedCount;
  final int skippedCount;
  final bool cancelled;
  final Map<String, String> migratedUriMap;
  final Map<String, String> migratedPathMap;
  final List<FileConflictItem> conflicts;
  final String? newFolderPath;
  final String? errorCode;
  final String? errorMessage;

  factory NativeFileBatchResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final rawConflicts = map['conflicts'];
    final conflicts = rawConflicts is List
        ? rawConflicts
            .whereType<Map<dynamic, dynamic>>()
            .map(FileConflictItem.fromMap)
            .toList()
        : const <FileConflictItem>[];
    return NativeFileBatchResult(
      success: _toBool(map['success']),
      succeededCount: _toInt(map['succeededCount']),
      failedCount: _toInt(map['failedCount']),
      skippedCount: _toInt(map['skippedCount']),
      cancelled: _toBool(map['cancelled']),
      migratedUriMap: _toStringStringMap(
        map['migratedUriMap'] ?? map['movedUriMap'],
      ),
      migratedPathMap: _toStringStringMap(map['migratedPathMap']),
      conflicts: conflicts,
      newFolderPath: map['newFolderPath']?.toString(),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class FolderStatsInfo {
  const FolderStatsInfo({
    this.videoCount = 0,
    this.audioCount = 0,
    this.subfolderCount = 0,
    this.totalSizeBytes = 0,
    this.modifiedAtSec = 0,
    this.errorMessage,
  });

  final int videoCount;
  final int audioCount;
  final int subfolderCount;
  final int totalSizeBytes;
  final int modifiedAtSec;
  final String? errorMessage;

  int get totalMediaCount => videoCount + audioCount;

  factory FolderStatsInfo.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return FolderStatsInfo(
      videoCount: _toInt(map['videoCount']),
      audioCount: _toInt(map['audioCount']),
      subfolderCount: _toInt(map['subfolderCount']),
      totalSizeBytes: _toInt(map['totalSizeBytes']),
      modifiedAtSec: _toInt(map['modifiedAtSec']),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeRecycleStagedEntry {
  const NativeRecycleStagedEntry({
    required this.id,
    required this.originalUri,
    required this.originalPath,
    required this.originalParentPath,
    required this.originalFolderName,
    required this.displayName,
    required this.itemType,
    this.mimeType = '',
    this.sizeBytes = 0,
    this.durationMs = 0,
    this.storageVolumeId = '',
    this.storageTreeUri,
    required this.stagedPath,
    this.childManifestJson = '[]',
    this.metadataSnapshotJson = '{}',
    required this.deletedAt,
    required this.expiresAt,
  });

  final String id;
  final String originalUri;
  final String originalPath;
  final String originalParentPath;
  final String originalFolderName;
  final String displayName;
  final String itemType;
  final String mimeType;
  final int sizeBytes;
  final int durationMs;
  final String storageVolumeId;
  final String? storageTreeUri;
  final String stagedPath;
  final String childManifestJson;
  final String metadataSnapshotJson;
  final int deletedAt;
  final int expiresAt;

  factory NativeRecycleStagedEntry.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final tree = map['storageTreeUri']?.toString();
    return NativeRecycleStagedEntry(
      id: map['id']?.toString() ?? '',
      originalUri: map['originalUri']?.toString() ?? '',
      originalPath: map['originalPath']?.toString() ?? '',
      originalParentPath: map['originalParentPath']?.toString() ?? '',
      originalFolderName: map['originalFolderName']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      itemType: map['itemType']?.toString() ?? 'video',
      mimeType: map['mimeType']?.toString() ?? '',
      sizeBytes: _toInt(map['sizeBytes']),
      durationMs: _toInt(map['durationMs']),
      storageVolumeId: map['storageVolumeId']?.toString() ?? '',
      storageTreeUri: (tree == null || tree.isEmpty) ? null : tree,
      stagedPath: map['stagedPath']?.toString() ?? '',
      childManifestJson: map['childManifestJson']?.toString() ?? '[]',
      metadataSnapshotJson: map['metadataSnapshotJson']?.toString() ?? '{}',
      deletedAt: _toInt(map['deletedAt']),
      expiresAt: _toInt(map['expiresAt']),
    );
  }
}

@immutable
class NativeRecycleMoveResult {
  const NativeRecycleMoveResult({
    required this.success,
    this.stagedEntries = const [],
    this.succeededCount = 0,
    this.failedCount = 0,
    this.cancelled = false,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final List<NativeRecycleStagedEntry> stagedEntries;
  final int succeededCount;
  final int failedCount;
  final bool cancelled;
  final String? errorCode;
  final String? errorMessage;

  factory NativeRecycleMoveResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final rawEntries = map['stagedEntries'];
    final entries = rawEntries is List
        ? rawEntries
            .whereType<Map<dynamic, dynamic>>()
            .map(NativeRecycleStagedEntry.fromMap)
            .toList()
        : const <NativeRecycleStagedEntry>[];
    return NativeRecycleMoveResult(
      success: _toBool(map['success']),
      stagedEntries: entries,
      succeededCount: _toInt(map['succeededCount'], entries.length),
      failedCount: _toInt(map['failedCount']),
      cancelled: _toBool(map['cancelled']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeRecycleRestoreEntry {
  const NativeRecycleRestoreEntry({
    required this.id,
    required this.oldUri,
    required this.newUri,
    required this.newPath,
    required this.displayName,
    this.childRestoredMap = const {},
  });

  final String id;
  final String oldUri;
  final String newUri;
  final String newPath;
  final String displayName;
  final Map<String, String> childRestoredMap;

  factory NativeRecycleRestoreEntry.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeRecycleRestoreEntry(
      id: map['id']?.toString() ?? '',
      oldUri: map['oldUri']?.toString() ?? '',
      newUri: map['newUri']?.toString() ?? '',
      newPath: map['newPath']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      childRestoredMap: _toStringStringMap(map['childRestoredMap']),
    );
  }
}

@immutable
class NativeRecycleRestoreConflict {
  const NativeRecycleRestoreConflict({
    required this.id,
    required this.displayName,
    required this.existingPath,
    this.isDirectory = false,
  });

  final String id;
  final String displayName;
  final String existingPath;
  final bool isDirectory;

  factory NativeRecycleRestoreConflict.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeRecycleRestoreConflict(
      id: map['id']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      existingPath: map['existingPath']?.toString() ?? '',
      isDirectory: _toBool(map['isDirectory']),
    );
  }
}

@immutable
class NativeRecycleRestoreFailure {
  const NativeRecycleRestoreFailure({
    required this.id,
    required this.displayName,
    required this.errorCode,
  });

  final String id;
  final String displayName;
  final String errorCode;

  factory NativeRecycleRestoreFailure.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeRecycleRestoreFailure(
      id: map['id']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      errorCode: map['errorCode']?.toString() ?? 'restore_failed',
    );
  }
}

@immutable
class NativeRecycleRestoreResult {
  const NativeRecycleRestoreResult({
    required this.success,
    this.restoredEntries = const [],
    this.conflicts = const [],
    this.succeededCount = 0,
    this.skippedCount = 0,
    this.failedCount = 0,
    this.failedEntries = const [],
    this.cancelled = false,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final List<NativeRecycleRestoreEntry> restoredEntries;
  final List<NativeRecycleRestoreConflict> conflicts;
  final int succeededCount;
  final int skippedCount;
  final int failedCount;
  final List<NativeRecycleRestoreFailure> failedEntries;
  final bool cancelled;
  final String? errorCode;
  final String? errorMessage;

  factory NativeRecycleRestoreResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final restored = map['restoredEntries'] is List
        ? (map['restoredEntries'] as List)
            .whereType<Map<dynamic, dynamic>>()
            .map(NativeRecycleRestoreEntry.fromMap)
            .toList()
        : const <NativeRecycleRestoreEntry>[];
    final conflicts = map['conflicts'] is List
        ? (map['conflicts'] as List)
            .whereType<Map<dynamic, dynamic>>()
            .map(NativeRecycleRestoreConflict.fromMap)
            .toList()
        : const <NativeRecycleRestoreConflict>[];
    final failures = map['failedEntries'] is List
        ? (map['failedEntries'] as List)
            .whereType<Map<dynamic, dynamic>>()
            .map(NativeRecycleRestoreFailure.fromMap)
            .toList()
        : const <NativeRecycleRestoreFailure>[];
    return NativeRecycleRestoreResult(
      success: _toBool(map['success']),
      restoredEntries: restored,
      conflicts: conflicts,
      succeededCount: _toInt(map['succeededCount'], restored.length),
      skippedCount: _toInt(map['skippedCount']),
      failedCount: _toInt(map['failedCount'], failures.length),
      failedEntries: failures,
      cancelled: _toBool(map['cancelled']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeRecycleDeleteResult {
  const NativeRecycleDeleteResult({
    required this.success,
    this.deletedCount = 0,
    this.failedCount = 0,
    this.freedBytes = 0,
    this.deletedPaths = const [],
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final int deletedCount;
  final int failedCount;
  final int freedBytes;
  final List<String> deletedPaths;
  final String? errorCode;
  final String? errorMessage;

  factory NativeRecycleDeleteResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final failed = _toInt(map['failedCount']);
    final deleted = _toInt(map['deletedCount']);
    return NativeRecycleDeleteResult(
      success: _toBool(map['success'], failed == 0),
      deletedCount: deleted,
      failedCount: failed,
      freedBytes: _toInt(map['freedBytes']),
      deletedPaths: _toStringList(map['deletedPaths']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeRecyclePurgeResult {
  const NativeRecyclePurgeResult({
    required this.success,
    this.expiredDeletedCount = 0,
    this.expiredFailedCount = 0,
    this.orphanDeletedCount = 0,
    this.freedBytes = 0,
    this.deletedPaths = const [],
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final int expiredDeletedCount;
  final int expiredFailedCount;
  final int orphanDeletedCount;
  final int freedBytes;
  final List<String> deletedPaths;
  final String? errorCode;
  final String? errorMessage;

  factory NativeRecyclePurgeResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    final failed = _toInt(map['expiredFailedCount']);
    return NativeRecyclePurgeResult(
      success: _toBool(map['success'], failed == 0),
      expiredDeletedCount: _toInt(map['expiredDeletedCount']),
      expiredFailedCount: failed,
      orphanDeletedCount: _toInt(map['orphanDeletedCount']),
      freedBytes: _toInt(map['freedBytes']),
      deletedPaths: _toStringList(map['deletedPaths']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeShareResult {
  const NativeShareResult({
    required this.success,
    this.sharedCount = 0,
    this.skippedCount = 0,
    this.mimeType,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final int sharedCount;
  final int skippedCount;
  final String? mimeType;
  final String? errorCode;
  final String? errorMessage;

  factory NativeShareResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeShareResult(
      success: _toBool(map['success']),
      sharedCount: _toInt(map['sharedCount']),
      skippedCount: _toInt(map['skippedCount']),
      mimeType: map['mimeType']?.toString(),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeShareZipResult {
  const NativeShareZipResult({
    required this.success,
    this.archivePath,
    this.fileCount = 0,
    this.sizeBytes = 0,
    this.cancelled = false,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final String? archivePath;
  final int fileCount;
  final int sizeBytes;
  final bool cancelled;
  final String? errorCode;
  final String? errorMessage;

  factory NativeShareZipResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeShareZipResult(
      success: _toBool(map['success']),
      archivePath: map['archivePath']?.toString(),
      fileCount: _toInt(map['fileCount']),
      sizeBytes: _toInt(map['sizeBytes']),
      cancelled: _toBool(map['cancelled']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

@immutable
class NativeClipExportResult {
  const NativeClipExportResult({
    required this.success,
    this.cancelled = false,
    this.exportId = '',
    this.outputPath,
    this.outputUri,
    this.workDir,
    this.framePaths = const [],
    this.frameCount = 0,
    this.fps = 0,
    this.width = 0,
    this.height = 0,
    this.modeUsed,
    this.sizeBytes = 0,
    this.durationMs = 0,
    this.errorCode,
    this.errorMessage,
  });

  final bool success;
  final bool cancelled;
  final String exportId;
  final String? outputPath;
  final String? outputUri;
  final String? workDir;
  final List<String> framePaths;
  final int frameCount;
  final int fps;
  final int width;
  final int height;
  final String? modeUsed;
  final int sizeBytes;
  final int durationMs;
  final String? errorCode;
  final String? errorMessage;

  factory NativeClipExportResult.fromMap(Map<dynamic, dynamic> raw) {
    final map = _toStringKeyMap(raw);
    return NativeClipExportResult(
      success: _toBool(map['success']),
      cancelled: _toBool(map['cancelled']),
      exportId: map['exportId']?.toString() ?? '',
      outputPath: map['outputPath']?.toString(),
      outputUri: map['outputUri']?.toString(),
      workDir: map['workDir']?.toString(),
      framePaths: _toStringList(map['framePaths']),
      frameCount: _toInt(map['frameCount']),
      fps: _toInt(map['fps']),
      width: _toInt(map['width']),
      height: _toInt(map['height']),
      modeUsed: map['modeUsed']?.toString(),
      sizeBytes: _toInt(map['sizeBytes']),
      durationMs: _toInt(map['durationMs']),
      errorCode: map['errorCode']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

// ---------------------------------------------------------------------------
// Strongly-Typed EventChannel Payloads
// ---------------------------------------------------------------------------

@immutable
class StorageVolumeEvent {
  const StorageVolumeEvent({
    required this.event,
    this.action = '',
    this.path = '',
    this.uuid = '',
    this.name = '',
    this.isMtp = false,
    this.volumes = const [],
  });

  final String event;
  final String action;
  final String path;
  final String uuid;
  final String name;
  final bool isMtp;
  final List<StorageVolumeInfo> volumes;

  bool get isMounted => event == 'storageMounted';
  bool get isDisconnected => event == 'storageDisconnected';

  factory StorageVolumeEvent.fromMap(Map<String, dynamic> map) {
    final rawVols = map['volumes'];
    final volumes = rawVols is List
        ? rawVols
            .whereType<Map<dynamic, dynamic>>()
            .map(StorageVolumeInfo.fromMap)
            .toList()
        : const <StorageVolumeInfo>[];
    return StorageVolumeEvent(
      event: map['event']?.toString() ?? 'storageChanged',
      action: map['action']?.toString() ?? '',
      path: map['path']?.toString() ?? '',
      uuid: map['uuid']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      isMtp: _toBool(map['isMtp']),
      volumes: volumes,
    );
  }
}

@immutable
class MediaCommandEvent {
  const MediaCommandEvent({
    required this.command,
    this.positionMs,
    this.speed,
    this.reason,
    this.focusEvent,
    this.ducking,
    this.raw = const {},
  });

  final String command;
  final int? positionMs;
  final double? speed;
  final String? reason;
  final String? focusEvent;
  final bool? ducking;
  final Map<String, dynamic> raw;

  factory MediaCommandEvent.fromMap(Map<String, dynamic> map) {
    return MediaCommandEvent(
      command: map['command']?.toString() ?? '',
      positionMs:
          map.containsKey('positionMs') ? _toInt(map['positionMs']) : null,
      speed: map.containsKey('speed') ? _toDouble(map['speed']) : null,
      reason: map['reason']?.toString(),
      focusEvent: map['focusEvent']?.toString(),
      ducking: map.containsKey('ducking') ? _toBool(map['ducking']) : null,
      raw: Map<String, dynamic>.unmodifiable(map),
    );
  }
}

@immutable
class ClipExportProgressEvent {
  const ClipExportProgressEvent({
    required this.exportId,
    this.format = 'mp4',
    this.percent = 0,
    this.status = '',
    this.etaMs = -1,
    this.cancelled = false,
  });

  final String exportId;
  final String format;
  final int percent;
  final String status;
  final int etaMs;
  final bool cancelled;

  factory ClipExportProgressEvent.fromMap(Map<String, dynamic> map) {
    final isCancelEvt = map['type']?.toString() == 'clipExportCancelled';
    return ClipExportProgressEvent(
      exportId: map['exportId']?.toString() ?? '',
      format: map['format']?.toString() ?? 'mp4',
      percent: _toInt(map['percent']),
      status: map['status']?.toString() ?? (isCancelEvt ? 'cancelled' : ''),
      etaMs: _toInt(map['etaMs'], -1),
      cancelled: isCancelEvt || _toBool(map['cancelled']),
    );
  }
}

@immutable
class FileOpProgressEvent {
  const FileOpProgressEvent({
    required this.opId,
    required this.operation,
    this.completed = 0,
    this.total = 0,
    this.bytesCopied = 0,
    this.totalBytes = 0,
    this.currentName = '',
  });

  final String opId;
  final String operation;
  final int completed;
  final int total;
  final int bytesCopied;
  final int totalBytes;
  final String currentName;

  double get fraction {
    if (totalBytes > 0) {
      return (bytesCopied / totalBytes).clamp(0.0, 1.0);
    }
    if (total > 0) {
      return (completed / total).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  factory FileOpProgressEvent.fromMap(Map<String, dynamic> map) {
    return FileOpProgressEvent(
      opId: map['opId']?.toString() ?? '',
      operation: map['operation']?.toString() ?? '',
      completed: _toInt(map['completed']),
      total: _toInt(map['total']),
      bytesCopied: _toInt(map['bytesCopied']),
      totalBytes: _toInt(map['totalBytes']),
      currentName: map['currentName']?.toString() ?? '',
    );
  }
}

// ---------------------------------------------------------------------------
// OHPlatformBridge
// ---------------------------------------------------------------------------

class OHPlatformBridge {
  static const MethodChannel _channel =
      MethodChannel('com.ohplayer.app/platform');
  static const EventChannel _events = EventChannel('com.ohplayer.app/events');

  StreamController<Map<String, dynamic>>? _eventController;
  StreamSubscription<dynamic>? _nativeEventSub;
  final Set<String> _secureScreenTokens = <String>{};
  bool _disposed = false;

  @visibleForTesting
  int get activeSecureScreenTokenCount => _secureScreenTokens.length;

  Stream<Map<String, dynamic>> get events {
    if (kIsWeb || _disposed) {
      return const Stream<Map<String, dynamic>>.empty();
    }
    if (_eventController == null) {
      _eventController = StreamController<Map<String, dynamic>>.broadcast();
      _nativeEventSub = _events.receiveBroadcastStream().listen(
        (event) {
          if (event is Map) {
            _eventController?.add(
              event.map((k, v) => MapEntry(k.toString(), v)),
            );
          }
        },
        onError: (_) {},
      );
    }
    return _eventController!.stream;
  }

  Stream<StorageVolumeEvent> get storageVolumeEvents => events
      .where((e) => e['type'] == 'storageVolumeChanged')
      .map(StorageVolumeEvent.fromMap);

  Stream<MediaCommandEvent> get mediaCommandEvents => events
      .where((e) => e['type'] == 'media_command')
      .map(MediaCommandEvent.fromMap);

  Stream<ClipExportProgressEvent> get clipExportProgressEvents => events
      .where(
        (e) =>
            e['type'] == 'clipExportProgress' ||
            e['type'] == 'clipExportCancelled',
      )
      .map(ClipExportProgressEvent.fromMap);

  Stream<FileOpProgressEvent> get fileOpProgressEvents => events
      .where((e) => e['type'] == 'fileOpProgress')
      .map(FileOpProgressEvent.fromMap);

  Stream<void> get audioLibraryChangedEvents =>
      events.where((e) => e['type'] == 'audioLibraryChanged').map((_) {});

  Stream<IncomingMediaPayload> get incomingMediaEvents => events
      .where(
        (e) => e['type'] == 'externalUri' || e['type'] == 'externalUriQueue',
      )
      .map(IncomingMediaPayload.fromMap)
      .where((p) => !p.isEmpty);

  void dispose() {
    _disposed = true;
    unawaited(_nativeEventSub?.cancel());
    _nativeEventSub = null;
    unawaited(_eventController?.close());
    _eventController = null;
  }

  Future<bool> isAndroidEmulator() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('isAndroidEmulator') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<DeviceCapabilities> getDeviceCapabilities() async {
    if (kIsWeb) return DeviceCapabilities.fallback();
    try {
      final res = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getDeviceCapabilities');
      if (res != null) {
        return DeviceCapabilities.fromMap(res);
      }
    } catch (_) {}
    return DeviceCapabilities.fallback();
  }

  Future<void> setSecureScreen(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel
          .invokeMethod<void>('setSecureScreen', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> acquireSecureScreen(String token) async {
    if (token.isEmpty) return;
    final wasEmpty = _secureScreenTokens.isEmpty;
    _secureScreenTokens.add(token);
    if (wasEmpty) {
      await setSecureScreen(true);
    }
  }

  Future<void> releaseSecureScreen(String token) async {
    if (token.isEmpty) return;
    final removed = _secureScreenTokens.remove(token);
    if (removed && _secureScreenTokens.isEmpty) {
      await setSecureScreen(false);
    }
  }

  Future<String?> resolveUriDisplayName(String uri) async {
    if (kIsWeb || uri.trim().isEmpty) return null;
    try {
      final name = await _channel.invokeMethod<String>(
        'resolveUriDisplayName',
        {'uri': uri},
      );
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } catch (_) {}
    return null;
  }

  Future<List<String>> getDeviceAbis() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const ['arm64-v8a'];
    }
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('getDeviceAbis');
      if (list != null) {
        return list.whereType<String>().toList();
      }
    } catch (_) {}
    return const ['arm64-v8a'];
  }

  Future<bool> canInstallPackages() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openInstallUnknownAppsSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel
              .invokeMethod<bool>('openInstallUnknownAppsSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> installDownloadedApk(String filePath) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        filePath.trim().isEmpty) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'installDownloadedApk',
            {'filePath': filePath},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setKidsLock(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setKidsLock', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setHdrMode({required bool forceSdr}) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setHdrMode', {'forceSdr': forceSdr});
    } catch (_) {}
  }

  Future<Map<String, dynamic>> enterPip({
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {
    if (kIsWeb) {
      return {'supported': false, 'fallback': 'in_app_mini_player'};
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'enterPip',
        {'aspectWidth': aspectWidth, 'aspectHeight': aspectHeight},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {'supported': false, 'fallback': 'in_app_mini_player'};
  }

  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setAutoPip', {
        'enabled': enabled,
        'aspectWidth': aspectWidth,
        'aspectHeight': aspectHeight,
      });
    } catch (_) {}
  }

  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updatePipState', {
        'isPlaying': isPlaying,
        'aspectWidth': aspectWidth,
        'aspectHeight': aspectHeight,
        'playbackSpeed': playbackSpeed,
        'skipBackwardSeconds': skipBackwardSeconds,
        'skipForwardSeconds': skipForwardSeconds,
        'title': title,
      });
    } catch (_) {}
  }

  Future<void> startBackgroundAudio({
    required String title,
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    bool moveToBack = false,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('startBackgroundAudio', {
        'title': title,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'moveToBack': moveToBack,
      });
    } catch (_) {}
  }

  /// Rich MediaSession background playback starter carrying full track metadata.
  Future<void> startBackgroundPlayback({
    required String title,
    String artist = '',
    String album = '',
    String mediaType = 'video',
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    double speed = 1.0,
    String artworkUri = '',
    bool hasPrev = false,
    bool hasNext = false,
    bool moveToBack = false,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('startBackgroundAudio', {
        'title': title,
        'artist': artist,
        'album': album,
        'mediaType': mediaType,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'speed': speed,
        'artworkUri': artworkUri,
        'hasPrev': hasPrev,
        'hasNext': hasNext,
        'moveToBack': moveToBack,
      });
    } catch (_) {}
  }

  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updateNowPlaying', {
        'title': title,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
      });
    } catch (_) {}
  }

  /// Rich MediaSession updater carrying full track metadata, speed, artwork & queue state.
  Future<void> updateBackgroundNowPlaying({
    required String title,
    String artist = '',
    String album = '',
    String mediaType = 'video',
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
    double speed = 1.0,
    String artworkUri = '',
    bool hasPrev = false,
    bool hasNext = false,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updateNowPlaying', {
        'title': title,
        'artist': artist,
        'album': album,
        'mediaType': mediaType,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'speed': speed,
        'artworkUri': artworkUri,
        'hasPrev': hasPrev,
        'hasNext': hasNext,
      });
    } catch (_) {}
  }

  Future<void> stopBackgroundAudio() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('stopBackgroundAudio');
    } catch (_) {}
  }

  Future<void> startSilenceAnalysis({
    required String analysisId,
    required String uri,
    int startFromMs = 0,
    int audioTrackIndex = 1,
    Map<String, Object>? config,
  }) async {
    if (kIsWeb || analysisId.isEmpty || uri.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('startSilenceAnalysis', {
        'analysisId': analysisId,
        'uri': uri,
        'startFromMs': startFromMs,
        'audioTrackIndex': audioTrackIndex,
        'config': ?config,
      });
    } catch (_) {}
  }

  Future<void> cancelSilenceAnalysis(String analysisId) async {
    if (kIsWeb || analysisId.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('cancelSilenceAnalysis', {
        'analysisId': analysisId,
      });
    } catch (_) {}
  }

  Future<String?> trimVideoClip({
    required String uri,
    required int startMs,
    required int endMs,
    required String outputPath,
  }) async {
    if (kIsWeb || uri.isEmpty || outputPath.isEmpty) return null;
    try {
      return await _channel.invokeMethod<String>('trimVideoClip', {
        'uri': uri,
        'startMs': startMs,
        'endMs': endMs,
        'outputPath': outputPath,
      });
    } catch (_) {
      return null;
    }
  }

  Future<String?> extractAudioTrack({
    required String uri,
    required String outputFileName,
  }) async {
    if (uri.isEmpty || outputFileName.isEmpty) return null;
    if (kIsWeb) return 'qa://audio/$outputFileName';
    try {
      return await _channel.invokeMethod<String>('extractAudioTrack', {
        'uri': uri,
        'outputFileName': outputFileName,
      });
    } catch (_) {
      return null;
    }
  }

  Future<List<Uint8List>> extractClipFrames({
    required String uri,
    required int startMs,
    required int endMs,
    int fps = 8,
    int maxWidth = 360,
  }) async {
    if (kIsWeb || uri.isEmpty) return const [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'extractClipFrames',
        {
          'uri': uri,
          'startMs': startMs,
          'endMs': endMs,
          'fps': fps,
          'maxWidth': maxWidth,
        },
      );
      if (res == null) return const [];
      return res.whereType<Uint8List>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<NativeClipExportResult> exportMp4Clip({
    required String uri,
    required int startMs,
    required int endMs,
    required String outputPath,
    String mode = 'fast_remux',
    int maxHeight = 0,
    double videoBitrateMbps = 0.0,
    int fps = 0,
    String? exportId,
  }) async {
    if (kIsWeb || uri.trim().isEmpty || outputPath.trim().isEmpty) {
      return const NativeClipExportResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Clip export requires Android native storage',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'exportMp4Clip',
        {
          'uri': uri,
          'startMs': startMs,
          'endMs': endMs,
          'outputPath': outputPath,
          'mode': mode,
          'maxHeight': maxHeight,
          'videoBitrateMbps': videoBitrateMbps,
          'fps': fps,
          'exportId': ?exportId,
        },
      );
      if (res != null) return NativeClipExportResult.fromMap(res);
      return const NativeClipExportResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native clip exporter',
      );
    } on PlatformException catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeClipExportResult> exportGifToFile({
    required String uri,
    required int startMs,
    required int endMs,
    required String outputPath,
    int fps = 10,
    int maxWidth = 480,
    String quality = 'medium',
    String? exportId,
  }) async {
    if (kIsWeb || uri.trim().isEmpty || outputPath.trim().isEmpty) {
      return const NativeClipExportResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'GIF export requires Android native storage',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'exportGifToFile',
        {
          'uri': uri,
          'startMs': startMs,
          'endMs': endMs,
          'outputPath': outputPath,
          'fps': fps,
          'maxWidth': maxWidth,
          'quality': quality,
          'exportId': ?exportId,
        },
      );
      if (res != null) return NativeClipExportResult.fromMap(res);
      return const NativeClipExportResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native GIF exporter',
      );
    } on PlatformException catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeClipExportResult> exportGifFramesToDisk({
    required String uri,
    required int startMs,
    required int endMs,
    int fps = 10,
    int maxWidth = 480,
    String quality = 'medium',
    String? exportId,
  }) async {
    if (kIsWeb || uri.trim().isEmpty) {
      return const NativeClipExportResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'GIF frame extraction requires Android native storage',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'exportGifFramesToDisk',
        {
          'uri': uri,
          'startMs': startMs,
          'endMs': endMs,
          'fps': fps,
          'maxWidth': maxWidth,
          'quality': quality,
          'exportId': ?exportId,
        },
      );
      if (res != null) return NativeClipExportResult.fromMap(res);
      return const NativeClipExportResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native frame extractor',
      );
    } on PlatformException catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeClipExportResult> extractAudioTrackV2({
    required String uri,
    required String outputFileName,
    String? exportId,
  }) async {
    if (uri.trim().isEmpty || outputFileName.trim().isEmpty) {
      return const NativeClipExportResult(
        success: false,
        errorCode: 'invalid_args',
        errorMessage: 'Source URI and output filename are required',
      );
    }
    if (kIsWeb) {
      return NativeClipExportResult(
        success: true,
        exportId: exportId ?? 'qa_audio',
        outputUri: 'qa://audio/$outputFileName',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'extractAudioTrackV2',
        {
          'uri': uri,
          'outputFileName': outputFileName,
          'exportId': ?exportId,
        },
      );
      if (res != null) return NativeClipExportResult.fromMap(res);
      return const NativeClipExportResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native audio extractor',
      );
    } on PlatformException catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeClipExportResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> cancelClipExport({String? exportId}) async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'cancelClipExport',
            {'exportId': ?exportId},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String> getAudioOutputName() async {
    if (kIsWeb) return 'Speaker';
    try {
      final name = await _channel.invokeMethod<String>('getAudioOutputName');
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } catch (_) {}
    return 'Speaker';
  }

  Future<String?> getInitialExternalUri() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialExternalUri');
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> getInitialExternalUriQueue() async {
    if (kIsWeb) return const [];
    try {
      final res = await _channel
          .invokeMethod<List<dynamic>>('getInitialExternalUriQueue');
      if (res == null) return const [];
      return res.whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<IncomingMediaPayload?> getInitialExternalPayload() async {
    if (kIsWeb) return null;
    try {
      final res = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getInitialExternalPayload');
      if (res == null) return null;
      final parsed = IncomingMediaPayload.fromMap(res);
      return parsed.isEmpty ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  Future<String?> getInitialQuickAction() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialQuickAction');
    } catch (_) {
      return null;
    }
  }

  Future<void> updateContinueWatchingWidget({
    required String uri,
    required String title,
    required int positionMs,
    required int durationMs,
    String folderName = '',
  }) async {
    if (kIsWeb || uri.trim().isEmpty) return;
    try {
      await _channel.invokeMethod<void>('updateContinueWatchingWidget', {
        'uri': uri,
        'title': title,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'folderName': folderName,
      });
    } catch (_) {}
  }

  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async {
    if (kIsWeb) return false;
    final safeMax = maxItems.clamp(1, 10);
    final payload = items.take(safeMax).map((e) => e.toJson()).toList();
    try {
      await _channel.invokeMethod<void>('updateContinueWatchingWidgetItems', {
        'itemsJson': jsonEncode(payload),
        'maxItems': safeMax,
        'accentColorInt': ?accentColorInt,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearContinueWatchingWidget() async {
    if (kIsWeb) return false;
    try {
      await _channel.invokeMethod<void>('clearContinueWatchingWidget');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setWidgetMaxItems(int maxItems) async {
    if (kIsWeb) return false;
    try {
      await _channel.invokeMethod<void>('setWidgetMaxItems', {
        'maxItems': maxItems.clamp(1, 10),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setWidgetAccentColor(int colorInt) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setWidgetAccentColor', {
        'colorInt': colorInt,
      });
    } catch (_) {}
  }

  Future<bool> pinContinueWatchingWidget() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('pinContinueWatchingWidget') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getExternalStorageVolumes() async {
    if (kIsWeb) {
      return const [
        {
          'name': 'USB Flash Drive (OTG)',
          'path': '/storage/USB-OTG',
          'isRemovable': true,
          'isPrimary': false,
        },
      ];
    }
    try {
      final res = await _channel
          .invokeMethod<List<dynamic>>('getExternalStorageVolumes');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<StorageVolumeInfo>> getExternalStorageVolumesTyped() async {
    final raw = await getExternalStorageVolumes();
    return raw.map(StorageVolumeInfo.fromMap).toList();
  }

  Future<SafTreeGrantInfo?> requestSafTreeAccess({String? volumeUuid}) async {
    if (kIsWeb) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'requestSafTreeAccess',
        {'volumeUuid': ?volumeUuid},
      );
      if (res == null) return null;
      final info = SafTreeGrantInfo.fromMap(res);
      return info.treeUri.isEmpty ? null : info;
    } catch (_) {
      return null;
    }
  }

  Future<bool> releaseSafTreeAccess(String treeUri) async {
    if (kIsWeb || treeUri.trim().isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'releaseSafTreeAccess',
            {'treeUri': treeUri},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<List<SafTreeGrantInfo>> listPersistedSafTrees() async {
    if (kIsWeb) return const [];
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('listPersistedSafTrees');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map(SafTreeGrantInfo.fromMap)
          .where((g) => g.treeUri.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<StreamableUriInfo>> pickDocumentZeroCopy({
    bool allowMultiple = false,
    List<String>? mimeTypes,
  }) async {
    if (kIsWeb) return const [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'pickDocumentZeroCopy',
        {
          'allowMultiple': allowMultiple,
          'mimeTypes': ?mimeTypes,
        },
      );
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map(StreamableUriInfo.fromMap)
          .where((u) => u.uri.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> browseDirectory(String path) async {
    if (path.trim().isEmpty) return const [];
    if (kIsWeb) {
      if (path == '/storage/USB-OTG') {
        return const [
          {
            'name': 'Trips 4K',
            'path': '/storage/USB-OTG/Trips 4K',
            'contentUri': 'file:///storage/USB-OTG/Trips%204K',
            'isDirectory': true,
            'sizeBytes': 0,
            'modifiedAtSec': 1700000000,
          },
          {
            'name': 'Direct_USB_Sample.mkv',
            'path': '/storage/USB-OTG/Direct_USB_Sample.mkv',
            'contentUri': 'qa://video/usb_direct.mkv',
            'isDirectory': false,
            'sizeBytes': 420000000,
            'modifiedAtSec': 1700001000,
          },
        ];
      }
      return const [
        {
          'name': 'Sunset_Clip_4K.mp4',
          'path': '/storage/USB-OTG/Trips 4K/Sunset_Clip_4K.mp4',
          'contentUri': 'qa://video/sunset_4k.mp4',
          'isDirectory': false,
          'sizeBytes': 185000000,
          'modifiedAtSec': 1700002000,
        },
      ];
    }
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'browseDirectory',
        {'path': path},
      );
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<DirectoryEntryInfo>> browseDirectoryEnhanced({
    required String dirPath,
    String? treeUri,
    String? parentDocumentId,
    bool includeNonMedia = false,
  }) async {
    if (dirPath.trim().isEmpty && (treeUri == null || treeUri.trim().isEmpty)) {
      return const [];
    }
    if (kIsWeb) {
      final raw = await browseDirectory(dirPath);
      return raw.map(DirectoryEntryInfo.fromMap).toList();
    }
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'browseDirectory',
        {
          'path': dirPath,
          'dirPath': dirPath,
          'treeUri': ?treeUri,
          'parentDocumentId': ?parentDocumentId,
          'includeNonMedia': includeNonMedia,
        },
      );
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map(DirectoryEntryInfo.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<StreamableUriInfo?> inspectStreamableUri(String uri) async {
    if (kIsWeb || uri.trim().isEmpty) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'inspectStreamableUri',
        {'uri': uri},
      );
      if (res == null) return null;
      return StreamableUriInfo.fromMap(res);
    } catch (_) {
      return null;
    }
  }

  Future<String?> getIosDocumentsDirectory() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('getIosDocumentsDirectory');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, int>> getIosPhotosSizes(List<String> assetIds) async {
    if (kIsWeb || assetIds.isEmpty) return const {};
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getIosPhotosSizes',
        {'ids': assetIds},
      );
      if (res == null) return const {};
      return {
        for (final entry in res.entries)
          if (entry.value is num)
            entry.key.toString(): (entry.value as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<List<Map<String, dynamic>>> scanLocalVideos() async {
    if (kIsWeb) return const [];
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('scanLocalVideos');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> scanLocalAudio() async {
    if (kIsWeb) return const [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>('scanLocalAudio');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> findSidecarSubtitle(String title) async {
    if (kIsWeb) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'findSidecarSubtitle',
        {'title': title},
      );
      return res?.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> findSidecarSubtitleEnhanced({
    required String title,
    String? filePath,
    String? parentTreeUri,
  }) async {
    if (kIsWeb) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'findSidecarSubtitle',
        {
          'title': title,
          'filePath': ?filePath,
          'parentTreeUri': ?parentTreeUri,
        },
      );
      return res?.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> getVideoThumbnail({
    required String uri,
    int timeMs = 1000,
    int width = 480,
    int height = 270,
  }) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<Uint8List>(
        'getVideoThumbnail',
        {
          'uri': uri,
          'timeMs': timeMs,
          'width': width,
          'height': height,
        },
      );
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readUriBytes(String uri) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<Uint8List>(
        'readUriBytes',
        {'uri': uri},
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getTargetFolders() async {
    if (kIsWeb) {
      return const [
        {
          'path': '/storage/emulated/0/Movies',
          'displayName': 'Movies',
          'relativePath': 'Movies',
          'videoCount': 0,
        },
        {
          'path': '/storage/emulated/0/Download',
          'displayName': 'Download',
          'relativePath': 'Download',
          'videoCount': 0,
        },
        {
          'path': '/storage/emulated/0/DCIM',
          'displayName': 'DCIM',
          'relativePath': 'DCIM',
          'videoCount': 0,
        },
      ];
    }
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('getTargetFolders');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async {
    if (kIsWeb) {
      final base = parentPath.trim().isEmpty
          ? '/storage/emulated/0/Movies'
          : parentPath.trim().replaceAll(RegExp(r'/+$'), '');
      final clean = folderName.trim();
      if (clean.isEmpty) return null;
      return {
        'path': '$base/$clean',
        'displayName': clean,
        'relativePath': clean,
        'videoCount': 0,
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'createVideoFolder',
        {'parentPath': parentPath, 'folderName': folderName},
      );
      return res?.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  Future<NativeFolderCreateResult> createFolder({
    required String parentPath,
    required String folderName,
    String? parentTreeUri,
    String? parentDocumentId,
  }) async {
    if (kIsWeb) {
      final clean = folderName.trim();
      if (clean.isEmpty) {
        return const NativeFolderCreateResult(
          success: false,
          errorCode: 'invalid_name',
          errorMessage: 'Folder name cannot be empty',
        );
      }
      final base = parentPath.trim().isEmpty
          ? '/storage/emulated/0/Movies'
          : parentPath.trim().replaceAll(RegExp(r'/+$'), '');
      return NativeFolderCreateResult(
        success: true,
        path: '$base/$clean',
        treeUri: parentTreeUri ?? '',
        displayName: clean,
        relativePath: clean,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'createFolder',
        {
          'parentPath': parentPath,
          'folderName': folderName,
          'parentTreeUri': ?parentTreeUri,
          'parentDocumentId': ?parentDocumentId,
        },
      );
      if (res != null) return NativeFolderCreateResult.fromMap(res);
      return const NativeFolderCreateResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native folder creation',
      );
    } on PlatformException catch (e) {
      return NativeFolderCreateResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeFolderCreateResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<FileConflictCheckResult> checkFileConflicts({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
  }) async {
    if (kIsWeb || items.isEmpty) {
      return const FileConflictCheckResult(hasConflicts: false);
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'checkFileConflicts',
        {
          'items': items,
          'targetDirPath': targetDirPath,
          'targetTreeUri': ?targetTreeUri,
          'targetDocumentId': ?targetDocumentId,
        },
      );
      if (res != null) return FileConflictCheckResult.fromMap(res);
      return const FileConflictCheckResult(
        hasConflicts: false,
        errorCode: 'null_response',
        errorMessage: 'No response from conflict check',
      );
    } on PlatformException catch (e) {
      return FileConflictCheckResult(
        hasConflicts: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return FileConflictCheckResult(
        hasConflicts: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeFileBatchResult> copyFiles({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    if (kIsWeb) {
      return NativeFileBatchResult(
        success: true,
        succeededCount: items.length,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'copyFiles',
        {
          'items': items,
          'targetDirPath': targetDirPath,
          'targetTreeUri': ?targetTreeUri,
          'targetDocumentId': ?targetDocumentId,
          'conflictPolicy': conflictPolicy,
          'includeSidecars': includeSidecars,
          'opId': ?opId,
        },
      );
      if (res != null) return NativeFileBatchResult.fromMap(res);
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native copy',
      );
    } on PlatformException catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeFileBatchResult> moveItems({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String conflictPolicy = 'keepBoth',
    bool includeSidecars = true,
    String? opId,
  }) async {
    if (kIsWeb) {
      return NativeFileBatchResult(
        success: true,
        succeededCount: items.length,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveVideos',
        {
          'items': items,
          'targetDirPath': targetDirPath,
          'targetTreeUri': ?targetTreeUri,
          'targetDocumentId': ?targetDocumentId,
          'conflictPolicy': conflictPolicy,
          'includeSidecars': includeSidecars,
          'opId': ?opId,
        },
      );
      if (res != null) return NativeFileBatchResult.fromMap(res);
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native move',
      );
    } on PlatformException catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: items.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeFileBatchResult> moveFolderV2({
    required String sourceFolderPath,
    required String folderName,
    required String targetParentPath,
    String? targetTreeUri,
    String? targetDocumentId,
    String? sourceTreeUri,
    String? sourceDocumentId,
    String conflictPolicy = 'keepBoth',
  }) async {
    if (kIsWeb) {
      final base = targetParentPath.trim().replaceAll(RegExp(r'/+$'), '');
      final newPath = base.isEmpty
          ? '/storage/emulated/0/Movies/$folderName'
          : '$base/$folderName';
      return NativeFileBatchResult(
        success: true,
        succeededCount: 1,
        newFolderPath: newPath,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveFolder',
        {
          'sourceFolderPath': sourceFolderPath,
          'folderName': folderName,
          'targetParentPath': targetParentPath,
          'targetTreeUri': ?targetTreeUri,
          'targetDocumentId': ?targetDocumentId,
          'sourceTreeUri': ?sourceTreeUri,
          'sourceDocumentId': ?sourceDocumentId,
          'conflictPolicy': conflictPolicy,
        },
      );
      if (res != null) return NativeFileBatchResult.fromMap(res);
      return const NativeFileBatchResult(
        success: false,
        failedCount: 1,
        errorCode: 'null_response',
        errorMessage: 'No response from native folder move',
      );
    } on PlatformException catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: 1,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeFileBatchResult(
        success: false,
        failedCount: 1,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<FolderStatsInfo> getFolderStats({
    required String folderPath,
    String? treeUri,
    String? documentId,
  }) async {
    if (kIsWeb) return const FolderStatsInfo();
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getFolderStats',
        {
          'folderPath': folderPath,
          'treeUri': ?treeUri,
          'documentId': ?documentId,
        },
      );
      if (res != null) return FolderStatsInfo.fromMap(res);
      return const FolderStatsInfo(errorMessage: 'No stats returned');
    } on PlatformException catch (e) {
      return FolderStatsInfo(errorMessage: e.message ?? e.toString());
    } catch (e) {
      return FolderStatsInfo(errorMessage: e.toString());
    }
  }

  Future<bool> cancelFileOperation({String? opId}) async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'cancelFileOperation',
            {'opId': ?opId},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> moveFolder({
    required String sourceFolderPath,
    required String folderName,
    required String targetParentPath,
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      final base = targetParentPath.trim().replaceAll(RegExp(r'/+$'), '');
      final newPath = base.isEmpty
          ? '/storage/emulated/0/Movies/$folderName'
          : '$base/$folderName';
      return {
        'success': true,
        'succeededCount': items.length,
        'failedCount': 0,
        'newFolderPath': newPath,
        'movedUriMap': <String, String>{},
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveFolder',
        {
          'sourceFolderPath': sourceFolderPath,
          'folderName': folderName,
          'targetParentPath': targetParentPath,
          'items': items,
        },
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {
      'success': false,
      'succeededCount': 0,
      'failedCount': items.length,
      'movedUriMap': <String, String>{},
    };
  }

  Future<Map<String, dynamic>> moveVideos({
    required List<Map<String, String>> items,
    required String targetDirPath,
  }) async {
    if (kIsWeb) {
      return {
        'succeededCount': items.length,
        'failedCount': 0,
        'movedUriMap': <String, String>{},
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveVideos',
        {'items': items, 'targetDirPath': targetDirPath},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {
      'succeededCount': 0,
      'failedCount': items.length,
      'movedUriMap': <String, String>{},
    };
  }

  Future<Map<String, dynamic>> deleteVideos({
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      return {
        'succeededCount': items.length,
        'failedCount': 0,
        'deletedUris': items.map((e) => e['contentUri'] ?? '').toList(),
      };
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteVideos',
        {'items': items},
      );
      if (res != null) {
        return res.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {
      'succeededCount': 0,
      'failedCount': items.length,
      'deletedUris': const <String>[],
    };
  }

  Future<({bool success, String? newUri, String? newPath, String? errorMessage})>
      renameVideo({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
  }) async {
    if (kIsWeb) {
      return (
        success: false,
        newUri: null,
        newPath: null,
        errorMessage: 'alias_only',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameVideo',
        {
          'contentUri': contentUri,
          'newDisplayName': newDisplayName,
          'filePath': ?filePath,
        },
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          newUri: res['newUri']?.toString(),
          newPath: res['newPath']?.toString(),
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (
        success: false,
        newUri: null,
        newPath: null,
        errorMessage: e.toString(),
      );
    }
    return (
      success: false,
      newUri: null,
      newPath: null,
      errorMessage: 'unsupported',
    );
  }

  Future<NativeRenameResult> renameFile({
    required String contentUri,
    required String newDisplayName,
    String? filePath,
    String? treeUri,
  }) async {
    if (kIsWeb) {
      return const NativeRenameResult(
        success: false,
        errorCode: 'alias_only',
        errorMessage: 'Native rename unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameVideo',
        {
          'contentUri': contentUri,
          'newDisplayName': newDisplayName,
          'filePath': ?filePath,
          'treeUri': ?treeUri,
        },
      );
      if (res != null) return NativeRenameResult.fromMap(res);
      return const NativeRenameResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native rename',
      );
    } on PlatformException catch (e) {
      return NativeRenameResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRenameResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<({bool success, String? newPath, String? errorMessage})> renameFolder({
    required String folderPath,
    required String newFolderName,
  }) async {
    if (kIsWeb) {
      return (success: false, newPath: null, errorMessage: 'alias_only');
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameFolder',
        {'folderPath': folderPath, 'newFolderName': newFolderName},
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          newPath: (res['newPath'] ?? res['newFolderPath'])?.toString(),
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (success: false, newPath: null, errorMessage: e.toString());
    }
    return (success: false, newPath: null, errorMessage: 'unsupported');
  }

  Future<NativeRenameResult> renameFolderV2({
    required String folderPath,
    required String newFolderName,
    List<Map<String, String>> items = const [],
    String? treeUri,
    String? folderDocumentUri,
  }) async {
    if (kIsWeb) {
      return const NativeRenameResult(
        success: false,
        errorCode: 'alias_only',
        errorMessage: 'Native folder rename unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'renameFolder',
        {
          'folderPath': folderPath,
          'newFolderName': newFolderName,
          if (items.isNotEmpty) 'items': items,
          'treeUri': ?treeUri,
          'folderDocumentUri': ?folderDocumentUri,
        },
      );
      if (res != null) return NativeRenameResult.fromMap(res);
      return const NativeRenameResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native folder rename',
      );
    } on PlatformException catch (e) {
      return NativeRenameResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRenameResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<({bool success, int deletedCount, int failedCount, String? errorMessage})>
      deleteFolder({
    required String folderPath,
    required bool deleteDirectory,
    required List<Map<String, String>> items,
  }) async {
    if (kIsWeb) {
      return (
        success: true,
        deletedCount: items.length,
        failedCount: 0,
        errorMessage: null,
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteFolder',
        {
          'folderPath': folderPath,
          'deleteDirectory': deleteDirectory,
          'items': items,
        },
      );
      if (res != null) {
        return (
          success: res['success'] == true,
          deletedCount: (res['deletedCount'] as num?)?.toInt() ?? 0,
          failedCount: (res['failedCount'] as num?)?.toInt() ?? 0,
          errorMessage: res['errorMessage']?.toString(),
        );
      }
    } catch (e) {
      return (
        success: false,
        deletedCount: 0,
        failedCount: items.sizeOrZero,
        errorMessage: e.toString(),
      );
    }
    return (
      success: false,
      deletedCount: 0,
      failedCount: items.length,
      errorMessage: 'unsupported',
    );
  }

  // --- 30-Day Recycle Bin ---

  Future<NativeRecycleMoveResult> moveToRecycleBin({
    required List<Map<String, dynamic>> items,
    String? opId,
  }) async {
    if (kIsWeb) {
      return const NativeRecycleMoveResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native Recycle Bin staging unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'moveToRecycleBin',
        {
          'items': items,
          'opId': ?opId,
        },
      );
      if (res != null) return NativeRecycleMoveResult.fromMap(res);
      return NativeRecycleMoveResult(
        success: false,
        failedCount: items.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native Recycle Bin',
      );
    } on PlatformException catch (e) {
      return NativeRecycleMoveResult(
        success: false,
        failedCount: items.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRecycleMoveResult(
        success: false,
        failedCount: items.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeRecycleRestoreResult> restoreFromRecycleBin({
    required List<Map<String, dynamic>> entries,
    String conflictPolicy = 'ask',
    String? fallbackDir,
    String? opId,
  }) async {
    if (kIsWeb) {
      return const NativeRecycleRestoreResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native Recycle Bin restore unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'restoreFromRecycleBin',
        {
          'entries': entries,
          'conflictPolicy': conflictPolicy,
          'fallbackDir': ?fallbackDir,
          'opId': ?opId,
        },
      );
      if (res != null) return NativeRecycleRestoreResult.fromMap(res);
      return NativeRecycleRestoreResult(
        success: false,
        failedCount: entries.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native Recycle Bin restore',
      );
    } on PlatformException catch (e) {
      return NativeRecycleRestoreResult(
        success: false,
        failedCount: entries.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRecycleRestoreResult(
        success: false,
        failedCount: entries.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeRecycleDeleteResult> permanentlyDeleteStaged(
    List<String> stagedPaths,
  ) async {
    if (kIsWeb) {
      return const NativeRecycleDeleteResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native Recycle Bin delete unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'permanentlyDeleteStaged',
        {'stagedPaths': stagedPaths},
      );
      if (res != null) return NativeRecycleDeleteResult.fromMap(res);
      return NativeRecycleDeleteResult(
        success: false,
        failedCount: stagedPaths.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native permanent delete',
      );
    } on PlatformException catch (e) {
      return NativeRecycleDeleteResult(
        success: false,
        failedCount: stagedPaths.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRecycleDeleteResult(
        success: false,
        failedCount: stagedPaths.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeRecyclePurgeResult> purgeExpiredRecycleBin({
    required List<String> expiredStagedPaths,
    List<String> activeStagedPaths = const [],
    bool sweepOrphans = false,
  }) async {
    if (kIsWeb) {
      return const NativeRecyclePurgeResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native Recycle Bin purge unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'purgeExpiredRecycleBin',
        {
          'expiredStagedPaths': expiredStagedPaths,
          'activeStagedPaths': activeStagedPaths,
          'sweepOrphans': sweepOrphans,
        },
      );
      if (res != null) return NativeRecyclePurgeResult.fromMap(res);
      return NativeRecyclePurgeResult(
        success: false,
        expiredFailedCount: expiredStagedPaths.length,
        errorCode: 'null_response',
        errorMessage: 'No response from native Recycle Bin purge',
      );
    } on PlatformException catch (e) {
      return NativeRecyclePurgeResult(
        success: false,
        expiredFailedCount: expiredStagedPaths.length,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeRecyclePurgeResult(
        success: false,
        expiredFailedCount: expiredStagedPaths.length,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  // --- Native Android Sharesheet ---

  Future<NativeShareResult> shareMedia({
    required List<Map<String, String>> items,
    String chooserTitle = 'Share',
  }) async {
    if (kIsWeb) {
      return const NativeShareResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native Sharesheet unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'shareMedia',
        {
          'items': items,
          'chooserTitle': chooserTitle,
        },
      );
      if (res != null) return NativeShareResult.fromMap(res);
      return const NativeShareResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native Sharesheet',
      );
    } on PlatformException catch (e) {
      return NativeShareResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeShareResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  Future<NativeShareZipResult> shareFolderAsZip({
    String folderPath = '',
    List<Map<String, String>> items = const [],
    String archiveName = 'OHPlayer_Folder',
    String chooserTitle = 'Share Archive',
    String? opId,
  }) async {
    if (kIsWeb) {
      return const NativeShareZipResult(
        success: false,
        errorCode: 'unsupported',
        errorMessage: 'Native ZIP sharing unavailable on web',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'shareFolderAsZip',
        {
          'folderPath': folderPath,
          'items': items,
          'archiveName': archiveName,
          'chooserTitle': chooserTitle,
          'opId': ?opId,
        },
      );
      if (res != null) return NativeShareZipResult.fromMap(res);
      return const NativeShareZipResult(
        success: false,
        errorCode: 'null_response',
        errorMessage: 'No response from native ZIP archiver',
      );
    } on PlatformException catch (e) {
      return NativeShareZipResult(
        success: false,
        errorCode: e.code,
        errorMessage: e.message ?? e.toString(),
      );
    } catch (e) {
      return NativeShareZipResult(
        success: false,
        errorCode: 'platform_error',
        errorMessage: e.toString(),
      );
    }
  }

  // --- Audio Artwork & Dynamic System Accent ---

  Future<Uint8List?> getAudioArtwork(String uri, {int albumId = 0}) async {
    if (kIsWeb || uri.isEmpty) return null;
    try {
      return await _channel.invokeMethod<Uint8List>(
        'getAudioArtwork',
        {'uri': uri, 'albumId': albumId},
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<int?> getSystemDynamicAccentColor() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<int>('getSystemDynamicAccentColor');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  // --- Native MediaStore Trash (API 30+) ---

  Future<bool> isMediaStoreTrashSupported(String uri) async {
    if (kIsWeb || uri.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'isMediaStoreTrashSupported',
            {'uri': uri},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<Map<String, String>> queryNativeTrashState(List<String> uris) async {
    if (kIsWeb || uris.isEmpty) return const {};
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'queryNativeTrashState',
        {'uris': uris},
      );
      return _toStringStringMap(res);
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }

  Future<bool> requestNativeTrash({
    required List<String> uris,
    bool trashed = true,
  }) async {
    if (kIsWeb || uris.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'requestNativeTrash',
            {'uris': uris, 'trashed': trashed},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestNativeDelete(List<String> uris) async {
    if (kIsWeb || uris.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'requestNativeDelete',
            {'uris': uris},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  // --- Background Update Download Service ---

  Future<bool> startUpdateDownload({
    required String url,
    required String version,
    required String fileName,
    String sha256 = '',
  }) async {
    if (kIsWeb || url.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'startUpdateDownload',
            {
              'url': url,
              'version': version,
              'fileName': fileName,
              'sha256': sha256,
            },
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> pauseUpdateDownload() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('pauseUpdateDownload') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> resumeUpdateDownload() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('resumeUpdateDownload') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> cancelUpdateDownload() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('cancelUpdateDownload') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  // --- Offline Speech-to-Text (Whisper) ---

  Future<bool> isTranscriptionEngineAvailable() async {
    if (kIsWeb) return false;
    try {
      return await _channel
              .invokeMethod<bool>('isTranscriptionEngineAvailable') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<String>> listWhisperModels() async {
    if (kIsWeb) return const [];
    try {
      final res =
          await _channel.invokeMethod<List<dynamic>>('listWhisperModels');
      return _toStringList(res);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<bool> deleteWhisperModel(String modelId) async {
    if (kIsWeb || modelId.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'deleteWhisperModel',
            {'modelId': modelId},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> downloadWhisperModel({
    required String modelId,
    required String url,
    int expectedBytes = 0,
  }) async {
    if (kIsWeb || modelId.isEmpty || url.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'downloadWhisperModel',
            {
              'modelId': modelId,
              'url': url,
              'expectedBytes': expectedBytes,
            },
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<Map<String, dynamic>?> startTranscription({
    required String jobId,
    required String contentUri,
    required String title,
    required String modelId,
    String language = 'en',
    String initialPrompt = '',
  }) async {
    if (kIsWeb) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'startTranscription',
        {
          'jobId': jobId,
          'contentUri': contentUri,
          'title': title,
          'modelId': modelId,
          'language': language,
          'initialPrompt': initialPrompt,
        },
      );
      return res == null ? null : _toStringKeyMap(res);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> cancelTranscription(String jobId) async {
    if (kIsWeb || jobId.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'cancelTranscription',
            {'jobId': jobId},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

extension on List<Map<String, String>> {
  int get sizeOrZero => length;
}

final platformBridgeProvider = Provider<OHPlatformBridge>((ref) {
  final bridge = OHPlatformBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
});

final deviceCapabilitiesProvider = FutureProvider<DeviceCapabilities>((ref) {
  return ref.read(platformBridgeProvider).getDeviceCapabilities();
});
