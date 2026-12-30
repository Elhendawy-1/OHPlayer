import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'file_operations_sheets.dart';
import 'library_notifier.dart';
import 'media_action_coordinator.dart';

enum RecycleBinItemType { video, audio, folder }

enum RecycleBinRestoreStatus {
  restored,
  conflict,
  parentRecreated,
  externalDisconnected,
  permissionExpired,
  failed,
}

@immutable
class RecycleBinRestoreOutcome {
  const RecycleBinRestoreOutcome({
    required this.status,
    this.restoredCount = 0,
    this.conflictingNames = const [],
    this.errorMessage,
  });

  final RecycleBinRestoreStatus status;
  final int restoredCount;
  final List<String> conflictingNames;
  final String? errorMessage;
}

@immutable
class RecycleBinEntryView {
  const RecycleBinEntryView({
    required this.id,
    required this.displayName,
    required this.itemType,
    required this.originalLocation,
    required this.sizeBytes,
    required this.deletedAtMs,
    required this.expiresAtMs,
    this.isExternalStorage = false,
    this.storageLabel,
    this.dbItem,
    this.isLegacy = false,
    this.trashMode = 'app_staged',
  });

  final String id;
  final String displayName;
  final RecycleBinItemType itemType;
  final String originalLocation;
  final int sizeBytes;
  final int deletedAtMs;
  final int expiresAtMs;
  final bool isExternalStorage;
  final String? storageLabel;
  final RecycleBinItem? dbItem;
  final bool isLegacy;
  final String trashMode;

  bool get isNativeMediaStore => trashMode == 'native_mediastore';

  int remainingDays(int nowMs) =>
      VideoFileOperationMath.remainingDays(expiresAtMs, nowMs: nowMs);

  factory RecycleBinEntryView.fromDbItem(RecycleBinItem item) {
    final type = switch (item.itemType.toLowerCase()) {
      'audio' => RecycleBinItemType.audio,
      'folder' => RecycleBinItemType.folder,
      _ => RecycleBinItemType.video,
    };
    final isExt = (item.storageTreeUri != null &&
            item.storageTreeUri!.trim().isNotEmpty) ||
        (item.storageVolumeId.isNotEmpty &&
            item.storageVolumeId.toLowerCase() != 'primary' &&
            item.storageVolumeId.toLowerCase() != 'external_primary');
    final location = item.originalParentPath.isNotEmpty
        ? VideoFileOperationMath.formatRelativeDisplayPath(
            item.originalParentPath,
          )
        : (item.originalFolderName.isNotEmpty
            ? item.originalFolderName
            : item.originalPath);
    return RecycleBinEntryView(
      id: item.id,
      displayName: item.displayName,
      itemType: type,
      originalLocation: location,
      sizeBytes: item.sizeBytes,
      deletedAtMs: item.deletedAt,
      expiresAtMs: item.expiresAt,
      isExternalStorage: isExt,
      storageLabel: isExt ? item.storageVolumeId : null,
      dbItem: item,
      isLegacy: false,
      trashMode: item.trashMode,
    );
  }

  factory RecycleBinEntryView.fromLegacyTrash(TrashEntry entry) {
    final expiresAt =
        VideoFileOperationMath.computeExpiresAtMs(entry.trashedAtMs);
    return RecycleBinEntryView(
      id: entry.contentUri,
      displayName: entry.title.isNotEmpty ? entry.title : entry.displayName,
      itemType: RecycleBinItemType.video,
      originalLocation: entry.folderName,
      sizeBytes: entry.sizeBytes,
      deletedAtMs: entry.trashedAtMs,
      expiresAtMs: expiresAt,
      isLegacy: true,
    );
  }
}

typedef RecycleBinRestoreCallback = Future<RecycleBinRestoreOutcome> Function(
  List<RecycleBinEntryView> entries, {
  FileConflictPolicy conflictPolicy,
  bool restoreToFallback,
});

typedef RecycleBinDeleteCallback = Future<int> Function(
  List<RecycleBinEntryView> entries,
);

typedef RecycleBinEmptyCallback = Future<int> Function();

/// 30-day Recycle Bin screen driven by `dataStoreProvider.watchRecycleBinItems()`
/// (with merged fallback for any legacy `ExtendedMetadataState.trash` entries)
/// OR optional injected [items] + callbacks for pure widget testing.
class RecycleBinScreen extends ConsumerStatefulWidget {
  const RecycleBinScreen({
    super.key,
    this.items,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.onRestore,
    this.onDeleteForever,
    this.onEmptyBin,
    this.selectionController,
    this.nowMs,
  });

  final List<RecycleBinEntryView>? items;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final RecycleBinRestoreCallback? onRestore;
  final RecycleBinDeleteCallback? onDeleteForever;
  final RecycleBinEmptyCallback? onEmptyBin;
  final SelectionController? selectionController;
  final int? nowMs;

  @override
  ConsumerState<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _RecycleBinScreenState extends ConsumerState<RecycleBinScreen> {
  SelectionController? _ownedSelection;
  bool _isBusy = false;

  SelectionController get _selection =>
      widget.selectionController ?? (_ownedSelection ??= SelectionController());

  @override
  void dispose() {
    _ownedSelection?.dispose();
    super.dispose();
  }

  List<RecycleBinEntryView> _mergeItems(
    List<RecycleBinItem> dbItems,
    Map<String, TrashEntry> legacyTrash,
  ) {
    final merged = <String, RecycleBinEntryView>{};
    for (final item in dbItems) {
      merged[item.id] = RecycleBinEntryView.fromDbItem(item);
    }
    final dbUris = dbItems.map((e) => e.originalUri).toSet();
    for (final entry in legacyTrash.values) {
      if (!dbUris.contains(entry.contentUri) &&
          !merged.containsKey(entry.contentUri)) {
        merged[entry.contentUri] = RecycleBinEntryView.fromLegacyTrash(entry);
      }
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.deletedAtMs.compareTo(a.deletedAtMs));
    return list;
  }

  Future<RecycleBinRestoreOutcome> _defaultRestore(
    List<RecycleBinEntryView> targets, {
    FileConflictPolicy conflictPolicy = FileConflictPolicy.ask,
    bool restoreToFallback = false,
  }) async {
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final dbItems = <RecycleBinItem>[];
    var legacyRestored = 0;
    for (final item in targets) {
      if (item.isLegacy) {
        extNotifier.restoreFromTrash(item.id);
        legacyRestored++;
      } else if (item.dbItem != null) {
        dbItems.add(item.dbItem!);
      }
    }

    if (dbItems.isEmpty) {
      return RecycleBinRestoreOutcome(
        status: RecycleBinRestoreStatus.restored,
        restoredCount: legacyRestored,
      );
    }

    String? fallbackDir;
    if (restoreToFallback && mounted) {
      fallbackDir = await _pickFallbackRestoreFolder();
      if (fallbackDir == null || fallbackDir.isEmpty) {
        return const RecycleBinRestoreOutcome(
          status: RecycleBinRestoreStatus.failed,
        );
      }
    }

    final res = await ref.read(libraryProvider.notifier).restoreRecycleBinItems(
          dbItems,
          conflictPolicy: conflictPolicy,
          fallbackDir: fallbackDir,
        );
    return _mapRestoreResult(res, legacyRestored: legacyRestored);
  }

  Future<String?> _pickFallbackRestoreFolder() async {
    final l10n = AppLocalizations.of(context)!;
    final libState = ref.read(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);
    final volumes =
        await ref.read(platformBridgeProvider).getExternalStorageVolumesTyped();
    if (!mounted) return null;
    final options = <TargetFolderOption>[
      for (final f in libState.visibleFolders)
        if (f.dirPath.isNotEmpty)
          TargetFolderOption(
            path: f.dirPath,
            displayName: f.folderName,
            relativePath:
                VideoFileOperationMath.formatRelativeDisplayPath(f.dirPath),
            videoCount: f.videoCount,
          ),
      const TargetFolderOption(
        path: '/storage/emulated/0/Movies/OHPlayer_Restored',
        displayName: 'OHPlayer_Restored',
        relativePath: 'Movies/OHPlayer_Restored',
      ),
    ];

    TargetFolderOption? picked;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoveToFolderBottomSheet(
        folders: options,
        title: l10n.recycleBinRestoreToFallback,
        storageVolumes: volumes,
        loadChildren: (dirPath, treeUri) =>
            MediaActionCoordinator.loadSubfoldersForPicker(
          bridge: ref.read(platformBridgeProvider),
          fallbackFolders: options,
          dirPath: dirPath,
          treeUri: treeUri,
        ),
        onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
          final res = await ref.read(platformBridgeProvider).createFolder(
                parentPath: parentPath,
                folderName: name,
                parentTreeUri: parentTreeUri,
              );
          final createdPath = res.path.isNotEmpty ? res.path : res.documentUri;
          if (!res.success || createdPath.isEmpty) return null;
          return TargetFolderOption(
            path: createdPath,
            displayName: res.displayName.isNotEmpty ? res.displayName : name,
            relativePath: res.relativePath.isNotEmpty
                ? res.relativePath
                : VideoFileOperationMath.formatRelativeDisplayPath(createdPath),
            treeUri: res.treeUri.isNotEmpty ? res.treeUri : parentTreeUri,
            isExternal: parentTreeUri != null && parentTreeUri.isNotEmpty,
          );
        },
        onSelectFolder: (target) => picked = target,
        onConfirm: (target) => picked = target,
        onCreateFolderAndMove: (parentPath, folderName) async {
          final created =
              await notifier.createFolderInParent(parentPath, folderName);
          if (created != null) {
            final path =
                created.dirPath.isNotEmpty ? created.dirPath : created.folderId;
            picked = TargetFolderOption(
              path: path,
              displayName: created.folderName,
              relativePath:
                  VideoFileOperationMath.formatRelativeDisplayPath(path),
            );
          }
        },
      ),
    );
    return picked?.path;
  }

  RecycleBinRestoreOutcome _mapRestoreResult(
    NativeRecycleRestoreResult res, {
    int legacyRestored = 0,
  }) {
    if (res.conflicts.isNotEmpty) {
      return RecycleBinRestoreOutcome(
        status: RecycleBinRestoreStatus.conflict,
        restoredCount: res.succeededCount + legacyRestored,
        conflictingNames: res.conflicts.map((c) => c.displayName).toList(),
      );
    }

    final hasDisconnected = res.errorCode == 'external_storage_disconnected' ||
        res.errorCode == 'storage_disconnected' ||
        res.failedEntries.any(
          (f) =>
              f.errorCode == 'external_storage_disconnected' ||
              f.errorCode == 'storage_disconnected',
        );
    if (hasDisconnected) {
      return RecycleBinRestoreOutcome(
        status: RecycleBinRestoreStatus.externalDisconnected,
        restoredCount: res.succeededCount + legacyRestored,
        errorMessage: res.errorMessage,
      );
    }

    final hasPermExpired = res.errorCode == 'permission_expired' ||
        res.errorCode == 'saf_permission_revoked' ||
        res.failedEntries.any(
          (f) =>
              f.errorCode == 'permission_expired' ||
              f.errorCode == 'saf_permission_revoked',
        );
    if (hasPermExpired) {
      return RecycleBinRestoreOutcome(
        status: RecycleBinRestoreStatus.permissionExpired,
        restoredCount: res.succeededCount + legacyRestored,
        errorMessage: res.errorMessage,
      );
    }

    final totalRestored = res.succeededCount + legacyRestored;
    if (totalRestored > 0) {
      return RecycleBinRestoreOutcome(
        status: res.errorCode == 'parent_recreated'
            ? RecycleBinRestoreStatus.parentRecreated
            : RecycleBinRestoreStatus.restored,
        restoredCount: totalRestored,
      );
    }

    return RecycleBinRestoreOutcome(
      status: RecycleBinRestoreStatus.failed,
      errorMessage: res.errorMessage,
    );
  }

  Future<int> _defaultDeleteForever(List<RecycleBinEntryView> targets) async {
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final dbItems = <RecycleBinItem>[];
    var legacyDeleted = 0;
    for (final item in targets) {
      if (item.isLegacy) {
        extNotifier.removeFromTrash(item.id);
        legacyDeleted++;
      } else if (item.dbItem != null) {
        dbItems.add(item.dbItem!);
      }
    }
    if (dbItems.isEmpty) return legacyDeleted;
    final res = await ref
        .read(libraryProvider.notifier)
        .permanentlyDeleteRecycleBinItems(dbItems);
    return res.deletedCount + legacyDeleted;
  }

  Future<int> _defaultEmptyBin() async {
    final res = await ref.read(libraryProvider.notifier).emptyRecycleBin();
    return res.deletedCount;
  }

  Future<void> _handleRestore(
    List<RecycleBinEntryView> targets, {
    FileConflictPolicy policy = FileConflictPolicy.ask,
    bool restoreToFallback = false,
  }) async {
    if (targets.isEmpty || _isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final restoreFn = widget.onRestore ?? _defaultRestore;

    setState(() => _isBusy = true);
    try {
      var outcome = await restoreFn(
        targets,
        conflictPolicy: policy,
        restoreToFallback: restoreToFallback,
      );
      if (!mounted) return;

      if (outcome.status == RecycleBinRestoreStatus.conflict) {
        final decision = await showFileConflictDialog(
          context,
          conflictingNames: outcome.conflictingNames.isNotEmpty
              ? outcome.conflictingNames
              : targets.map((e) => e.displayName).toList(),
          allowApplyToAll: targets.length > 1,
        );
        if (!mounted ||
            decision == null ||
            decision.policy == FileConflictPolicy.cancel) {
          return;
        }
        outcome = await restoreFn(
          targets,
          conflictPolicy: decision.policy,
          restoreToFallback: restoreToFallback,
        );
        if (!mounted) return;
      }

      if (outcome.status == RecycleBinRestoreStatus.externalDisconnected ||
          outcome.status == RecycleBinRestoreStatus.permissionExpired) {
        final message =
            outcome.status == RecycleBinRestoreStatus.externalDisconnected
                ? l10n.recycleBinExternalDisconnected
                : l10n.recycleBinPermissionExpired;
        final fallback = await OhConfirmDialog.show(
          context,
          title: l10n.recycleBinRestore,
          message: message,
          confirmLabel: l10n.recycleBinRestoreToFallback,
          cancelLabel: l10n.cancelBtn,
        );
        if (fallback && mounted) {
          outcome = await restoreFn(
            targets,
            conflictPolicy: policy,
            restoreToFallback: true,
          );
          if (!mounted) return;
        } else {
          if (mounted) {
            showOhSnackBar(
              context,
              message,
              icon: outcome.status == RecycleBinRestoreStatus.externalDisconnected
                  ? Icons.usb_off_rounded
                  : Icons.lock_clock_rounded,
            );
          }
          return;
        }
      }

      _showRestoreOutcomeToast(l10n, outcome, targets.length);
      if (outcome.status == RecycleBinRestoreStatus.restored ||
          outcome.status == RecycleBinRestoreStatus.parentRecreated) {
        _selection.exit();
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showRestoreOutcomeToast(
    AppLocalizations l10n,
    RecycleBinRestoreOutcome outcome,
    int requestedCount,
  ) {
    final count =
        outcome.restoredCount > 0 ? outcome.restoredCount : requestedCount;
    switch (outcome.status) {
      case RecycleBinRestoreStatus.restored:
        showOhSnackBar(context, l10n.recycleBinRestoredNotice(count));
      case RecycleBinRestoreStatus.parentRecreated:
        showOhSnackBar(
          context,
          '${l10n.recycleBinRestoredNotice(count)} · ${l10n.recycleBinParentRecreated}',
        );
      case RecycleBinRestoreStatus.externalDisconnected:
        showOhSnackBar(
          context,
          l10n.recycleBinExternalDisconnected,
          icon: Icons.usb_off_rounded,
        );
      case RecycleBinRestoreStatus.permissionExpired:
        showOhSnackBar(
          context,
          l10n.recycleBinPermissionExpired,
          icon: Icons.lock_clock_rounded,
        );
      case RecycleBinRestoreStatus.conflict:
        showOhSnackBar(
          context,
          l10n.conflictDialogTitle,
          icon: Icons.warning_amber_rounded,
        );
      case RecycleBinRestoreStatus.failed:
        showOhSnackBar(
          context,
          outcome.errorMessage ?? l10n.fileOpFailed,
          icon: Icons.error_outline_rounded,
        );
    }
  }

  Future<void> _handleDeleteForever(
    List<RecycleBinEntryView> targets, {
    required bool requireConfirm,
  }) async {
    if (targets.isEmpty || _isBusy) return;
    final l10n = AppLocalizations.of(context)!;

    if (requireConfirm) {
      final ok = await OhConfirmDialog.show(
        context,
        title: l10n.recycleBinDeleteConfirmTitle,
        message: l10n.recycleBinDeleteConfirmBody(targets.length),
        confirmLabel: l10n.recycleBinDeleteForever,
        cancelLabel: l10n.cancelBtn,
        isDanger: true,
      );
      if (!ok || !mounted) return;
    }

    final deleteFn = widget.onDeleteForever ?? _defaultDeleteForever;
    setState(() => _isBusy = true);
    try {
      final deleted = await deleteFn(targets);
      if (!mounted) return;
      _selection.exit();
      showOhSnackBar(
        context,
        l10n.recycleBinDeletedNotice(deleted > 0 ? deleted : targets.length),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleEmptyBin(List<RecycleBinEntryView> allEntries) async {
    if (allEntries.isEmpty || _isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final totalBytes = allEntries.fold<int>(
      0,
      (sum, e) => sum + (e.sizeBytes > 0 ? e.sizeBytes : 0),
    );

    final ok = await OhConfirmDialog.show(
      context,
      title: l10n.recycleBinEmptyConfirmTitle,
      message: l10n.recycleBinEmptyConfirmBody(
        allEntries.length,
        Formatters.formatFileSize(totalBytes),
      ),
      confirmLabel: l10n.recycleBinEmptyAction,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!ok || !mounted) return;

    final emptyFn = widget.onEmptyBin ?? _defaultEmptyBin;
    setState(() => _isBusy = true);
    try {
      final deleted = await emptyFn();
      if (!mounted) return;
      _selection.exit();
      showOhSnackBar(
        context,
        l10n.recycleBinDeletedNotice(deleted > 0 ? deleted : allEntries.length),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  IconData _iconForType(RecycleBinItemType type) => switch (type) {
        RecycleBinItemType.video => Icons.movie_outlined,
        RecycleBinItemType.audio => Icons.audiotrack_rounded,
        RecycleBinItemType.folder => Icons.folder_rounded,
      };

  String _typeLabel(RecycleBinItemType type, AppLocalizations l10n) =>
      switch (type) {
        RecycleBinItemType.video => l10n.recycleBinTypeVideo,
        RecycleBinItemType.audio => l10n.recycleBinTypeAudio,
        RecycleBinItemType.folder => l10n.recycleBinTypeFolder,
      };

  String _formatDeletedDate(BuildContext context, int epochMs) {
    if (epochMs <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return DateFormat.yMMMd(locale).format(dt);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items != null) {
      final sorted = List<RecycleBinEntryView>.of(widget.items!)
        ..sort((a, b) => b.deletedAtMs.compareTo(a.deletedAtMs));
      return _buildScaffold(
        context,
        entries: sorted,
        isLoading: widget.isLoading,
        errorMessage: widget.errorMessage,
      );
    }

    final store = ref.watch(dataStoreProvider);
    final legacyTrash = ref.watch(
      extendedMetadataProvider.select((s) => s.trash),
    );

    return StreamBuilder<List<RecycleBinItem>>(
      stream: store.watchRecycleBinItems(),
      builder: (context, snapshot) {
        final dbItems = snapshot.data ?? const <RecycleBinItem>[];
        final merged = _mergeItems(dbItems, legacyTrash);
        final loading = widget.isLoading ||
            (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData &&
                legacyTrash.isEmpty);
        final err = widget.errorMessage ??
            (snapshot.hasError ? snapshot.error.toString() : null);

        return _buildScaffold(
          context,
          entries: merged,
          isLoading: loading,
          errorMessage: err,
        );
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required List<RecycleBinEntryView> entries,
    required bool isLoading,
    required String? errorMessage,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final nowMs = widget.nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final allIds = entries.map((e) => e.id).toSet();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selection.isSelectionMode) {
        _selection.pruneMissing(allIds);
      }
    });

    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) {
        final isSel = _selection.isSelectionMode;
        final selectedItems =
            entries.where((e) => _selection.isSelected(e.id)).toList();
        final onAccent = OHTheme.contrastSafeOnColor(accent);

        return PopScope(
          canPop: !isSel,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _selection.isSelectionMode) {
              _selection.exit();
            }
          },
          child: Scaffold(
          backgroundColor: colors.background,
          appBar: isSel
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 8),
                  child: SafeArea(
                    bottom: false,
                    child: SelectionTopBar(
                      selectedCount: _selection.count,
                      controller: _selection,
                      totalVisibleCount: entries.length,
                      onClose: _selection.exit,
                      onSelectAll: () =>
                          _selection.selectAll(entries.map((e) => e.id)),
                      onDeselectAll: _selection.deselectAll,
                    ),
                  ),
                )
              : AppBar(
                  backgroundColor: colors.background,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.recycleBinTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        l10n.recycleBinItemsCount(entries.length),
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (entries.isNotEmpty) ...[
                      IconButton(
                        tooltip: l10n.recycleBinRestoreAll,
                        onPressed:
                            _isBusy ? null : () => _handleRestore(entries),
                        icon: Icon(Icons.restore_rounded, color: accent),
                      ),
                      TextButton(
                        onPressed:
                            _isBusy ? null : () => _handleEmptyBin(entries),
                        child: Text(
                          l10n.recycleBinEmptyAction,
                          style: TextStyle(
                            color: colors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
          body: _buildBody(
            context,
            l10n,
            accent,
            nowMs,
            entries,
            isSel,
            isLoading: isLoading,
            errorMessage: errorMessage,
          ),
          bottomNavigationBar: isSel
              ? SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.glassFill,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: colors.glassStroke),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: onAccent,
                                disabledBackgroundColor: colors.surfaceElevated,
                                disabledForegroundColor: colors.textMuted,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (_isBusy || selectedItems.isEmpty)
                                  ? null
                                  : () => _handleRestore(selectedItems),
                              icon: const Icon(Icons.restore_rounded, size: 19),
                              label: Text(
                                l10n.recycleBinRestoreSelected,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.danger,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: colors.surfaceElevated,
                                disabledForegroundColor: colors.textMuted,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (_isBusy || selectedItems.isEmpty)
                                  ? null
                                  : () => _handleDeleteForever(
                                        selectedItems,
                                        requireConfirm: true,
                                      ),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                size: 19,
                              ),
                              label: Text(
                                l10n.recycleBinDeleteForever,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : null,
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    int nowMs,
    List<RecycleBinEntryView> entries,
    bool isSelectionMode, {
    required bool isLoading,
    required String? errorMessage,
  }) {
    final colors = context.ohColors;
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage != null && errorMessage.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: colors.danger,
              ),
              const SizedBox(height: 12),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: widget.onRetry,
                  child: Text(l10n.retryBtn),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.delete_outline_rounded,
                size: 48,
                color: colors.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                l10n.recycleBinEmptyTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.recycleBinEmptySubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.borderHairline),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.recycleBinSubtitle,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final selected = _selection.isSelected(entry.id);
              final daysLeft = entry.remainingDays(nowMs);
              final deletedDate = _formatDeletedDate(context, entry.deletedAtMs);

              return Material(
                color: selected
                    ? accent.withValues(alpha: 0.14)
                    : colors.surfaceCard,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: selected ? accent : colors.borderHairline,
                  ),
                ),
                child: InkWell(
                  onTap: isSelectionMode
                      ? () {
                          HapticFeedback.selectionClick();
                          _selection.toggle(entry.id);
                        }
                      : null,
                  onLongPress: () {
                    HapticFeedback.mediumImpact();
                    if (isSelectionMode) {
                      _selection.toggle(entry.id);
                    } else {
                      _selection.enterWith(entry.id);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      12,
                      10,
                      6,
                      10,
                    ),
                    child: Row(
                      children: [
                        if (isSelectionMode) ...[
                          Checkbox(
                            value: selected,
                            activeColor: accent,
                            onChanged: (_) => _selection.toggle(entry.id),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _iconForType(entry.itemType),
                            color: accent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.displayName,
                                      textDirection: TextDirection.ltr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (entry.isExternalStorage) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.usb_rounded,
                                            size: 11,
                                            color: accent,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            entry.storageLabel?.isNotEmpty ==
                                                    true
                                                ? entry.storageLabel!
                                                : l10n
                                                    .extStorageTypeExternalDrive,
                                            style: TextStyle(
                                              color: accent,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: entry.isNativeMediaStore
                                          ? accent.withValues(alpha: 0.14)
                                          : colors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: entry.isNativeMediaStore
                                            ? accent.withValues(alpha: 0.35)
                                            : colors.borderHairline,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          entry.isNativeMediaStore
                                              ? Icons.photo_library_outlined
                                              : Icons.inventory_2_outlined,
                                          size: 11,
                                          color: entry.isNativeMediaStore
                                              ? accent
                                              : colors.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            entry.isNativeMediaStore
                                                ? l10n.deviceGalleryTrash
                                                : l10n.ohPlayerTrash,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: entry.isNativeMediaStore
                                                  ? accent
                                                  : colors.textSecondary,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${_typeLabel(entry.itemType, l10n)} · ${Formatters.ltrIsolate(Formatters.formatFileSize(entry.sizeBytes))} · ${l10n.recycleBinRetentionDaysLeft(daysLeft)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              if (entry.originalLocation.isNotEmpty ||
                                  deletedDate.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (entry.originalLocation.isNotEmpty)
                                      l10n.recycleBinOriginalLocation(
                                        Formatters.ltrIsolate(
                                          entry.originalLocation,
                                        ),
                                      ),
                                    if (deletedDate.isNotEmpty) deletedDate,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!isSelectionMode) ...[
                          IconButton(
                            tooltip: l10n.recycleBinRestore,
                            icon: Icon(Icons.restore_rounded, color: accent),
                            onPressed: _isBusy
                                ? null
                                : () => _handleRestore([entry]),
                          ),
                          IconButton(
                            tooltip: l10n.deleteForeverAction,
                            icon: Icon(
                              Icons.delete_forever_rounded,
                              color: colors.danger,
                            ),
                            onPressed: _isBusy
                                ? null
                                : () => _handleDeleteForever(
                                      [entry],
                                      requireConfirm: true,
                                    ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
