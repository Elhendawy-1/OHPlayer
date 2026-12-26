import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../db/oh_data_store.dart';
import '../db/oh_database.dart';
import '../prefs/user_preferences.dart';
import '../store/extended_metadata_store.dart';

/// Optional library context for a media URI so the widget sync service can
/// resolve human-readable folder names and enforce folder-level privacy/exclusion
/// rules even for legacy history rows missing `folderName`.
@immutable
class WidgetMediaContext {
  const WidgetMediaContext({
    this.folderId = '',
    this.folderName = '',
    this.filePath = '',
  });

  final String folderId;
  final String folderName;
  final String filePath;
}

/// Centralized, privacy-first coordinator for the Android Continue Watching
/// home-screen widget.
///
/// Aggregates recent **Video + Audio** playback history sorted by `lastPlayedAt`,
/// excludes completed (`>= 95%` or `isCompleted`), vaulted, vault-locked-folder,
/// trashed (SQLite Recycle Bin + legacy trash), and excluded/hidden folder items,
/// sanitizes folder labels so numeric MediaStore bucket IDs never leak, caps to
/// `widgetMaxItems` (`1..10`), debounces rapid playback updates (5s), and clears
/// the widget cleanly when no eligible items remain.
class ContinueWatchingWidgetSyncService {
  ContinueWatchingWidgetSyncService({
    required OHDataStore store,
    required OHPlatformBridge bridge,
    int Function()? readMaxItems,
    int? Function()? readAccentColorInt,
    Set<String> Function()? readLockedFolderIds,
    Set<String> Function()? readLegacyTrashedUris,
    FutureOr<Map<String, WidgetMediaContext>> Function()? readMediaContext,
    this.debounceDuration = defaultDebounceDuration,
    DateTime Function()? now,
  })  : _store = store,
        _bridge = bridge,
        _readMaxItems = readMaxItems ?? _defaultMaxItems,
        _readAccentColorInt = readAccentColorInt,
        _readLockedFolderIds = readLockedFolderIds,
        _readLegacyTrashedUris = readLegacyTrashedUris,
        _readMediaContext = readMediaContext,
        _now = now ?? DateTime.now;

  static const Duration defaultDebounceDuration = Duration(seconds: 5);
  static const double completionThreshold = 0.95;
  static const int _historyFetchLimit = 60;
  static final RegExp _numericBucketPattern = RegExp(r'^-?\d+$');

  static int _defaultMaxItems() => 5;

  final OHDataStore _store;
  final OHPlatformBridge _bridge;
  final int Function() _readMaxItems;
  final int? Function()? _readAccentColorInt;
  final Set<String> Function()? _readLockedFolderIds;
  final Set<String> Function()? _readLegacyTrashedUris;
  final FutureOr<Map<String, WidgetMediaContext>> Function()? _readMediaContext;
  final Duration debounceDuration;
  final DateTime Function() _now;

  Timer? _debounceTimer;
  DateTime? _lastSyncAt;
  String? _lastPushedSignature;
  bool _disposed = false;
  Future<void> _serialChain = Future<void>.value();

  /// Rejects empty strings and raw numeric MediaStore bucket IDs (e.g. `-1739773001`).
  static String sanitizeFolderName(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    if (_numericBucketPattern.hasMatch(trimmed)) return '';
    return trimmed;
  }

  /// Computes the privacy-filtered, human-readable Continue Watching widget
  /// queue from combined Video + Audio history.
  Future<List<ContinueWatchingWidgetItem>> buildWidgetItems({
    int? maxItemsOverride,
    Map<String, WidgetMediaContext>? mediaContextOverride,
  }) async {
    final maxItems = (maxItemsOverride ?? _readMaxItems()).clamp(1, 10);

    final results = await Future.wait<Object?>([
      _store.getRecentMediaHistory(limit: _historyFetchLimit),
      _store.getAllVaultEntries(),
      _store.getAllRecycleBinItems(),
      _store.watchFolderConfigs().first,
      _store.getAllAudioFolderConfigs(),
    ]);

    final history = results[0]! as List<VideoHistory>;
    final vaultEntries = results[1]! as List<VaultEntry>;
    final recycleItems = results[2]! as List<RecycleBinItem>;
    final folderConfigs = results[3]! as List<FolderConfig>;
    final audioFolderConfigs = results[4]! as List<AudioFolderConfig>;

    final mediaContext = mediaContextOverride ??
        await (_readMediaContext?.call() ??
            const <String, WidgetMediaContext>{});

    // 1. Vaulted single URIs
    final vaultUris = <String>{
      for (final entry in vaultEntries) entry.contentUri,
    };

    // 2. Recycled / Trashed URIs & folder paths (SQLite + legacy ExtendedMetadata)
    final trashedUris = <String>{
      ...?_readLegacyTrashedUris?.call(),
    };
    final trashedFolderPathsLower = <String>{};
    for (final item in recycleItems) {
      if (item.originalUri.isNotEmpty) {
        trashedUris.add(item.originalUri);
      }
      if (item.itemType.toLowerCase() == 'folder' &&
          item.originalPath.isNotEmpty) {
        trashedFolderPathsLower.add(_normalizePathLower(item.originalPath));
      }
      _collectChildManifestUris(item.childManifestJson, trashedUris);
    }

    // 3. Video folder configs (excluded folders + folderId -> displayName lookup)
    final excludedVideoFolderIds = <String>{};
    final excludedVideoFolderNamesLower = <String>{};
    final folderNameById = <String, String>{};
    for (final cfg in folderConfigs) {
      final cleanName = sanitizeFolderName(cfg.folderName);
      if (cleanName.isNotEmpty) {
        folderNameById[cfg.folderId] = cleanName;
      }
      if (cfg.isExcluded) {
        excludedVideoFolderIds.add(cfg.folderId);
        if (cleanName.isNotEmpty) {
          excludedVideoFolderNamesLower.add(cleanName.toLowerCase());
        }
      }
    }

    // 4. Audio folder configs (excluded or not-included folders + lookup)
    final excludedAudioFolderIds = <String>{};
    final excludedAudioFolderNamesLower = <String>{};
    final excludedAudioFolderPathsLower = <String>{};
    for (final cfg in audioFolderConfigs) {
      final cleanName = sanitizeFolderName(cfg.folderName);
      if (cleanName.isNotEmpty && !folderNameById.containsKey(cfg.folderId)) {
        folderNameById[cfg.folderId] = cleanName;
      }
      if (cfg.isExcluded || !cfg.isIncluded) {
        excludedAudioFolderIds.add(cfg.folderId);
        if (cleanName.isNotEmpty) {
          excludedAudioFolderNamesLower.add(cleanName.toLowerCase());
        }
        if (cfg.folderPath.trim().isNotEmpty) {
          excludedAudioFolderPathsLower.add(
            _normalizePathLower(cfg.folderPath),
          );
        }
      }
    }

    // 5. Vault-locked folder IDs & names
    final lockedFolderIds = _readLockedFolderIds?.call() ?? const <String>{};
    final lockedFolderNamesLower = <String>{};
    for (final lockedId in lockedFolderIds) {
      final resolved = folderNameById[lockedId];
      if (resolved != null && resolved.isNotEmpty) {
        lockedFolderNamesLower.add(resolved.toLowerCase());
      }
      final cleanId = sanitizeFolderName(lockedId);
      if (cleanId.isNotEmpty) {
        lockedFolderNamesLower.add(cleanId.toLowerCase());
      }
    }

    final sortedHistory = List<VideoHistory>.of(history)
      ..sort((a, b) {
        final cmp = b.lastPlayedAt.compareTo(a.lastPlayedAt);
        if (cmp != 0) return cmp;
        final titleCmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (titleCmp != 0) return titleCmp;
        return a.contentUri.compareTo(b.contentUri);
      });

    final output = <ContinueWatchingWidgetItem>[];
    final seenUris = <String>{};

    for (final h in sortedHistory) {
      if (output.length >= maxItems) break;

      final uri = h.contentUri.trim();
      final title = h.title.trim();
      if (uri.isEmpty || title.isEmpty || !seenUris.add(uri)) continue;

      // Exclude completed or unstarted items
      if (h.isCompleted) continue;
      if (h.lastPositionMs <= 0) continue;
      if (h.durationMs > 0 &&
          (h.lastPositionMs / h.durationMs) >= completionThreshold) {
        continue;
      }

      // Privacy exclusion: Vault & Recycle Bin
      if (vaultUris.contains(uri)) continue;
      if (trashedUris.contains(uri)) continue;

      final ctx = mediaContext[uri];
      final ctxFolderId = ctx?.folderId.trim() ?? '';
      final ctxPathLower =
          ctx != null && ctx.filePath.trim().isNotEmpty
              ? _normalizePathLower(ctx.filePath)
              : '';

      if (ctxPathLower.isNotEmpty &&
          _isInsideAnyFolder(ctxPathLower, trashedFolderPathsLower)) {
        continue;
      }

      final mediaType =
          h.mediaType.trim().toLowerCase() == 'audio' ? 'audio' : 'video';

      // Resolve human-readable folder name (never a numeric bucket ID)
      final rawHistoryFolder = h.folderName.trim();
      String folderName = sanitizeFolderName(ctx?.folderName);
      if (folderName.isEmpty) {
        folderName = sanitizeFolderName(rawHistoryFolder);
      }
      if (folderName.isEmpty && ctxFolderId.isNotEmpty) {
        folderName = sanitizeFolderName(folderNameById[ctxFolderId]);
      }
      if (folderName.isEmpty && rawHistoryFolder.isNotEmpty) {
        folderName = sanitizeFolderName(folderNameById[rawHistoryFolder]);
      }
      if (folderName.isEmpty && ctx != null && ctx.filePath.trim().isNotEmpty) {
        final parentBase = p.basename(p.dirname(ctx.filePath.trim()));
        folderName = sanitizeFolderName(parentBase);
      }

      final folderNameLower = folderName.toLowerCase();

      // Privacy exclusion: Vault-locked folder
      if (_matchesFolderSet(
        ctxFolderId: ctxFolderId,
        rawHistoryFolder: rawHistoryFolder,
        folderNameLower: folderNameLower,
        folderIds: lockedFolderIds,
        folderNamesLower: lockedFolderNamesLower,
      )) {
        continue;
      }

      // Exclusion: Hidden / excluded video or audio folder
      if (mediaType == 'audio') {
        if (_matchesFolderSet(
              ctxFolderId: ctxFolderId,
              rawHistoryFolder: rawHistoryFolder,
              folderNameLower: folderNameLower,
              folderIds: excludedAudioFolderIds,
              folderNamesLower: excludedAudioFolderNamesLower,
            ) ||
            (ctxPathLower.isNotEmpty &&
                _isInsideAnyFolder(
                  ctxPathLower,
                  excludedAudioFolderPathsLower,
                ))) {
          continue;
        }
      } else {
        if (_matchesFolderSet(
          ctxFolderId: ctxFolderId,
          rawHistoryFolder: rawHistoryFolder,
          folderNameLower: folderNameLower,
          folderIds: excludedVideoFolderIds,
          folderNamesLower: excludedVideoFolderNamesLower,
        )) {
          continue;
        }
      }

      output.add(
        ContinueWatchingWidgetItem(
          uri: uri,
          title: title,
          positionMs: h.lastPositionMs,
          durationMs: h.durationMs < 0 ? 0 : h.durationMs,
          folderName: folderName,
          mediaType: mediaType,
        ),
      );
    }

    return output;
  }

  /// Syncs the native home-screen widget with the latest filtered media queue.
  ///
  /// - When `force == false` (active playback ticks), throttles/debounces so
  ///   native widget refreshes run at most once per [debounceDuration] (5s),
  ///   and skips identical payloads.
  /// - When `force == true` (pause, completion, rename, move, delete, trash,
  ///   vault, hide folder, clear history, max-items change), cancels any pending
  ///   debounce timer and flushes immediately.
  Future<void> syncNow({
    bool force = false,
    Map<String, WidgetMediaContext>? mediaContextOverride,
  }) {
    if (_disposed) return Future<void>.value();

    if (force) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      return _enqueueExecution(
        forcePush: true,
        mediaContextOverride: mediaContextOverride,
      );
    }

    final now = _now();
    final last = _lastSyncAt;
    if (last != null) {
      final elapsed = now.difference(last);
      if (elapsed < debounceDuration) {
        final remaining = debounceDuration - elapsed;
        _debounceTimer?.cancel();
        _debounceTimer = Timer(remaining, () {
          _debounceTimer = null;
          if (!_disposed) {
            unawaited(
              _enqueueExecution(
                forcePush: false,
                mediaContextOverride: mediaContextOverride,
              ),
            );
          }
        });
        return Future<void>.value();
      }
    }

    _debounceTimer?.cancel();
    _debounceTimer = null;
    return _enqueueExecution(
      forcePush: false,
      mediaContextOverride: mediaContextOverride,
    );
  }

  /// Immediately executes any pending debounced sync (if scheduled) and waits
  /// for in-flight native writes to finish.
  Future<void> flushPending() {
    if (_disposed) return _serialChain;
    if (_debounceTimer != null) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      return _enqueueExecution(forcePush: true);
    }
    return _serialChain;
  }

  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  Future<void> _enqueueExecution({
    required bool forcePush,
    Map<String, WidgetMediaContext>? mediaContextOverride,
  }) {
    _serialChain = _serialChain.then((_) async {
      if (_disposed) return;
      final maxItems = _readMaxItems().clamp(1, 10);
      final accentColorInt = _readAccentColorInt?.call();
      final items = await buildWidgetItems(
        maxItemsOverride: maxItems,
        mediaContextOverride: mediaContextOverride,
      );
      if (_disposed) return;

      final signature = jsonEncode({
        'max': maxItems,
        'accent': accentColorInt,
        'items': items.map((e) => e.toJson()).toList(),
      });
      if (!forcePush && signature == _lastPushedSignature) {
        _lastSyncAt = _now();
        return;
      }

      _lastSyncAt = _now();
      _lastPushedSignature = signature;

      if (items.isEmpty) {
        await _bridge.clearContinueWatchingWidget();
      } else {
        await _bridge.updateContinueWatchingWidgetItems(
          items,
          maxItems: maxItems,
          accentColorInt: accentColorInt,
        );
      }
    }).catchError((_) {});
    return _serialChain;
  }

  static bool _matchesFolderSet({
    required String ctxFolderId,
    required String rawHistoryFolder,
    required String folderNameLower,
    required Set<String> folderIds,
    required Set<String> folderNamesLower,
  }) {
    if (ctxFolderId.isNotEmpty && folderIds.contains(ctxFolderId)) return true;
    if (rawHistoryFolder.isNotEmpty && folderIds.contains(rawHistoryFolder)) {
      return true;
    }
    if (folderNameLower.isNotEmpty &&
        folderNamesLower.contains(folderNameLower)) {
      return true;
    }
    return false;
  }

  static void _collectChildManifestUris(
    String manifestJson,
    Set<String> target,
  ) {
    final trimmed = manifestJson.trim();
    if (trimmed.isEmpty || trimmed == '[]') return;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        for (final entry in decoded) {
          if (entry is Map) {
            final uri = entry['originalUri']?.toString().trim() ??
                entry['contentUri']?.toString().trim() ??
                '';
            if (uri.isNotEmpty) target.add(uri);
          } else if (entry is String && entry.trim().isNotEmpty) {
            target.add(entry.trim());
          }
        }
      }
    } catch (_) {}
  }

  static String _normalizePathLower(String path) {
    final norm = path.replaceAll('\\', '/').trim().toLowerCase();
    return norm.endsWith('/') && norm.length > 1
        ? norm.substring(0, norm.length - 1)
        : norm;
  }

  static bool _isInsideAnyFolder(
    String filePathLower,
    Set<String> folderPathsLower,
  ) {
    for (final folder in folderPathsLower) {
      if (folder.isEmpty) continue;
      if (filePathLower == folder || filePathLower.startsWith('$folder/')) {
        return true;
      }
    }
    return false;
  }
}

final continueWatchingWidgetSyncProvider =
    Provider<ContinueWatchingWidgetSyncService>((ref) {
  final service = ContinueWatchingWidgetSyncService(
    store: ref.read(dataStoreProvider),
    bridge: ref.read(platformBridgeProvider),
    readMaxItems: () =>
        ref.read(userPreferencesProvider).asData?.value.widgetMaxItems ?? 5,
    readAccentColorInt: () =>
        ref.read(userPreferencesProvider).asData?.value.accentPreset.color
            .toARGB32(),
    readLockedFolderIds: () {
      final folders = ref.read(extendedMetadataProvider).folders;
      return {
        for (final entry in folders.entries)
          if (entry.value.isVaultLocked) entry.key,
      };
    },
    readLegacyTrashedUris: () =>
        ref.read(extendedMetadataProvider).trash.keys.toSet(),
  );
  ref.onDispose(service.dispose);
  return service;
});
