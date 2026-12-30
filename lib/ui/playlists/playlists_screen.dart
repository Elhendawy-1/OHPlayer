import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/selection/active_selection_host.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/playlists/smart_playlists_builder.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../folders/folder_settings_sheet.dart';
import '../library/file_operations_sheets.dart';
import '../library/library_notifier.dart';
import '../library/media_action_coordinator.dart';
import '../navigation/oh_main_shell.dart';

enum _CollectionsSectionFilter { all, playlists, folders, smart }

class PlaylistsScreen extends ConsumerStatefulWidget {
  const PlaylistsScreen({
    super.key,
    required this.onBack,
  });

  final VoidCallback onBack;

  static const int favoritesSentinelId = -1;

  @override
  ConsumerState<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends ConsumerState<PlaylistsScreen> {
  final SelectionController _selectionCtrl = SelectionController();
  final TextEditingController _detailSearchCtrl = TextEditingController();

  _CollectionsSectionFilter _sectionFilter = _CollectionsSectionFilter.all;
  String? _selectedFolderId;
  SmartPlaylistKind? _selectedSmartKind;
  String _detailQuery = '';

  static const String _kSelectionOwnerId = 'playlists_screen';
  static const String _kBackHandlerId = 'playlists';

  late final ShellBackRegistryNotifier _backRegistry;
  late final ActiveSelectionHostNotifier _selectionHost;

  @override
  void initState() {
    super.initState();
    _backRegistry = ref.read(shellBackRegistryProvider.notifier);
    _selectionHost = ref.read(activeSelectionHostProvider.notifier);
    _selectionCtrl.addListener(_syncSelectionHost);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _backRegistry.register(_kBackHandlerId, _handleShellBack);
      }
    });
  }

  bool _handleShellBack() {
    if (!mounted) return false;
    if (_selectionCtrl.isSelectionMode) {
      _selectionCtrl.exit();
      return true;
    }
    final state = ref.read(libraryProvider);
    final inDetail = state.selectedPlaylistId != null ||
        _selectedFolderId != null ||
        _selectedSmartKind != null;
    if (inDetail) {
      _exitDetail(ref.read(libraryProvider.notifier));
      return true;
    }
    return false;
  }

  void _syncSelectionHost() {
    if (!mounted) return;
    if (!_selectionCtrl.isSelectionMode) {
      _selectionHost.clearOverlay(_kSelectionOwnerId);
      return;
    }
    _selectionHost.setOverlay(
      ActiveSelectionOverlay(
        ownerId: _kSelectionOwnerId,
        selectedCount: _selectionCtrl.count,
        onCancel: _selectionCtrl.exit,
        barBuilder: (ctx) => const SizedBox.shrink(),
      ),
    );
  }

  @override
  void dispose() {
    _backRegistry.unregister(_kBackHandlerId, _handleShellBack);
    _selectionHost.clearOverlay(_kSelectionOwnerId);
    _selectionCtrl.removeListener(_syncSelectionHost);
    _selectionCtrl.dispose();
    _detailSearchCtrl.dispose();
    super.dispose();
  }

  String _smartPlaylistTitle(SmartPlaylistKind kind, AppLocalizations l10n) =>
      switch (kind) {
        SmartPlaylistKind.recentlyAdded => l10n.smartPlaylistRecentlyAdded,
        SmartPlaylistKind.unwatched => l10n.smartPlaylistUnwatched,
        SmartPlaylistKind.continueWatching =>
          l10n.smartPlaylistContinueWatching,
        SmartPlaylistKind.ultraHd4k => l10n.smartPlaylistUltraHd4k,
        SmartPlaylistKind.longVideos => l10n.smartPlaylistLongVideos,
      };

  IconData _smartPlaylistIcon(SmartPlaylistKind kind) => switch (kind) {
        SmartPlaylistKind.recentlyAdded => Icons.new_releases_outlined,
        SmartPlaylistKind.unwatched => Icons.visibility_off_outlined,
        SmartPlaylistKind.continueWatching => Icons.play_circle_outline_rounded,
        SmartPlaylistKind.ultraHd4k => Icons.four_k_rounded,
        SmartPlaylistKind.longVideos => Icons.timelapse_rounded,
      };

  void _exitDetail(LibraryNotifier notifier) {
    _selectionCtrl.exit();
    _detailSearchCtrl.clear();
    setState(() {
      _selectedFolderId = null;
      _selectedSmartKind = null;
      _detailQuery = '';
    });
    notifier.selectPlaylist(null);
  }

  void _playShuffled(LibraryNotifier notifier, List<VideoItem> items) {
    if (items.isEmpty) return;
    final shuffled = List<VideoItem>.of(items)..shuffle(math.Random());
    notifier.playVideoQueue(shuffled);
  }

  Future<void> _confirmDeletePlaylist(
    BuildContext context,
    PlaylistSummary playlist,
    AppLocalizations l10n,
    LibraryNotifier notifier,
  ) async {
    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.playlistDeleteConfirmTitle,
      message: l10n.playlistDeleteConfirmBody(playlist.name),
      confirmLabel: l10n.playlistDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!mounted || !confirmed) return;
    await notifier.deletePlaylist(playlist.id);
    if (mounted) {
      _selectionCtrl.exit();
    }
  }

  Future<void> _showCreatePlaylistDialog(
    BuildContext context,
    AppLocalizations l10n,
    LibraryNotifier notifier,
  ) async {
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.playlistCreateNew,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      hintText: l10n.playlistNameHint,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await notifier.createPlaylist(name.trim());
  }

  Future<void> _showRenamePlaylistDialog(
    BuildContext context,
    PlaylistSummary playlist,
    AppLocalizations l10n,
    LibraryNotifier notifier,
  ) async {
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.playlistRename,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      initialValue: playlist.name,
      hintText: l10n.playlistNameHint,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await notifier.renamePlaylist(playlist.id, name.trim());
  }

  Future<void> _transferVideos(
    List<VideoItem> videos, {
    required bool isCopy,
    required LibraryNotifier notifier,
  }) async {
    if (videos.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final rawFolders = await bridge.getTargetFolders();
    final volumes = await bridge.getExternalStorageVolumesTyped();
    if (!mounted) return;

    final folderOptions = rawFolders
        .map(
          (m) => TargetFolderOption(
            path: m['path']?.toString() ?? '',
            displayName: m['displayName']?.toString() ?? '',
            relativePath: m['relativePath']?.toString() ?? '',
            videoCount: (m['videoCount'] as num?)?.toInt() ?? 0,
          ),
        )
        .where((f) => f.path.isNotEmpty)
        .toList();

    TargetFolderOption? chosen;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoveToFolderBottomSheet(
        folders: folderOptions,
        isCopyMode: isCopy,
        title: isCopy
            ? l10n.fileOpCopyToFolderTitle
            : l10n.fileOpMoveToFolderTitle,
        storageVolumes: volumes,
        loadChildren: (dirPath, treeUri) async {
          final entries = await bridge.browseDirectoryEnhanced(
            dirPath: dirPath,
            treeUri: treeUri,
          );
          return entries
              .where((e) => e.isDirectory)
              .map(
                (e) => TargetFolderOption(
                  path: e.path.isNotEmpty ? e.path : e.contentUri,
                  displayName: e.name,
                  relativePath: e.name,
                  treeUri: e.treeUri.isNotEmpty ? e.treeUri : treeUri,
                  isExternal: (treeUri ?? '').isNotEmpty,
                ),
              )
              .toList();
        },
        onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
          final created = await bridge.createFolder(
            parentPath: parentPath,
            folderName: name,
            parentTreeUri: parentTreeUri,
          );
          if (!created.success) return null;
          return TargetFolderOption(
            path: created.path.isNotEmpty ? created.path : created.documentUri,
            displayName: created.displayName.isNotEmpty
                ? created.displayName
                : name,
            relativePath: created.relativePath.isNotEmpty
                ? created.relativePath
                : name,
            treeUri: created.treeUri.isNotEmpty
                ? created.treeUri
                : parentTreeUri,
            isExternal: (parentTreeUri ?? '').isNotEmpty,
          );
        },
        onSelectFolder: (t) => chosen = t,
        onConfirm: (t) => chosen = t,
        onCreateFolderAndMove: (parentPath, name) async {
          final created = await bridge.createFolder(
            parentPath: parentPath,
            folderName: name,
          );
          if (created.success) {
            chosen = TargetFolderOption(
              path: created.path,
              displayName: created.displayName,
              relativePath: created.relativePath,
            );
          }
        },
      ),
    );
    if (!mounted || chosen == null) return;
    final target = chosen!;

    var policy = FileConflictPolicy.ask;
    final conflictItems = <Map<String, String>>[
      for (final v in videos)
        {
          'contentUri': v.contentUri,
          'filePath': v.filePath,
          'displayName': v.filePath.isNotEmpty
              ? v.filePath.split('/').last
              : v.title,
        },
    ];
    final conflicts = await notifier.checkConflicts(
      items: conflictItems,
      targetDirPath: target.path,
      targetTreeUri: target.treeUri,
    );
    if (!mounted) return;
    if (conflicts.hasConflicts && conflicts.conflicts.isNotEmpty) {
      final decision = await showFileConflictDialog(
        context,
        conflictingNames:
            conflicts.conflicts.map((c) => c.displayName).toList(),
        allowApplyToAll: conflicts.conflicts.length > 1,
      );
      if (!mounted ||
          decision == null ||
          decision.policy == FileConflictPolicy.cancel) {
        return;
      }
      policy = decision.policy;
    }

    final res = isCopy
        ? await notifier.copyVideosToFolder(
            videos,
            target.path,
            targetTreeUri: target.treeUri,
            conflictPolicy: policy,
          )
        : await notifier.moveVideosToFolder(
            videos,
            target.path,
            targetTreeUri: target.treeUri,
            conflictPolicy: policy,
          );
    if (!mounted) return;
    _selectionCtrl.exit();
    if (res.succeededCount > 0) {
      showOhSnackBar(
        context,
        isCopy
            ? l10n.fileOpCopiedSuccess(res.succeededCount)
            : l10n.fileOpMovedSuccess(res.succeededCount),
      );
    }
  }

  Future<void> _handleVideoAction({
    required VideoItem video,
    required MediaAction action,
    required List<VideoItem> items,
    required int index,
    required LibraryNotifier notifier,
    required bool isFavDetail,
    required PlaylistSummary? activePlaylist,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    switch (action) {
      case MediaAction.play:
        notifier.playVideoQueue(items, startIndex: index);
      case MediaAction.playNext:
        final ordered = <VideoItem>[
          video,
          for (var i = 0; i < items.length; i++)
            if (i != index) items[i],
        ];
        notifier.playVideoQueue(ordered, startIndex: 0);
      case MediaAction.playAsAudio:
        await ref.read(audioPlaybackProvider.notifier).playVideoAsAudio(video);
        if (mounted) showOhSnackBar(context, l10n.audioPlayingVideoNotice);
      case MediaAction.extractAudio:
        await MediaActionCoordinator.extractAudio(context, ref, video);
      case MediaAction.favorite:
        await notifier.toggleFavorite(video.contentUri);
      case MediaAction.addToPlaylist:
        await MediaActionCoordinator.openAddToPlaylistSheet(
          context,
          [video.contentUri],
          headerSubtitle: video.title,
        );
      case MediaAction.share:
        await notifier.shareVideos([video]);
      case MediaAction.move:
        await _transferVideos([video], isCopy: false, notifier: notifier);
      case MediaAction.copy:
        await _transferVideos([video], isCopy: true, notifier: notifier);
      case MediaAction.moveToVault:
        MediaActionCoordinator.moveToVaultGuarded(context, ref, video);
      case MediaAction.rename:
        final nextName = await OhTextInputDialog.show(
          context,
          title: l10n.videoRename,
          confirmLabel: l10n.applyBtn,
          cancelLabel: l10n.cancelBtn,
          initialValue: video.title,
          hintText: l10n.videoRenameTitle,
        );
        if (!mounted || nextName == null || nextName.trim().isEmpty) return;
        await notifier.renameVideo(video, nextName.trim());
      case MediaAction.delete:
        final ok = await OhConfirmDialog.show(
          context,
          title: l10n.fileOpDeleteConfirmTitle,
          message: l10n.recycleBinDeletePrompt(1),
          confirmLabel: l10n.fileOpDelete,
          cancelLabel: l10n.cancelBtn,
          isDanger: true,
        );
        if (!mounted || !ok) return;
        await notifier.deleteVideos([video]);
        if (mounted) {
          showOhSnackBar(context, l10n.recycleBinMovedNotice(1));
        }
      case MediaAction.openContainingFolder:
        setState(() {
          _selectedFolderId = video.folderId;
          _selectedSmartKind = null;
          _detailQuery = '';
          _detailSearchCtrl.clear();
        });
        notifier.selectPlaylist(null);
      case MediaAction.fileInfo:
        await _showVideoInfoSheet(video, l10n);
      default:
        break;
    }
  }

  Future<void> _showVideoInfoSheet(
    VideoItem video,
    AppLocalizations l10n,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.ohColors;
        return OhBottomSheetContainer(
          title: l10n.mediaInfoTitle,
          subtitle: video.title,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.borderHairline),
              ),
              child: Column(
                children: [
                  _DetailInfoRow(
                    label: l10n.mediaInfoFolder,
                    value: video.folderName,
                  ),
                  Divider(height: 16, color: c.borderHairline),
                  _DetailInfoRow(
                    label: l10n.mediaInfoResolution,
                    value: Formatters.ltrIsolate(
                      '${video.width}×${video.height}',
                    ),
                  ),
                  Divider(height: 16, color: c.borderHairline),
                  _DetailInfoRow(
                    label: l10n.mediaInfoDuration,
                    value: Formatters.ltrIsolate(
                      Formatters.formatDurationMs(video.durationMs),
                    ),
                  ),
                  Divider(height: 16, color: c.borderHairline),
                  _DetailInfoRow(
                    label: l10n.mediaInfoFileSize,
                    value: Formatters.ltrIsolate(
                      Formatters.formatFileSize(video.sizeBytes),
                    ),
                  ),
                  if (video.filePath.isNotEmpty) ...[
                    Divider(height: 16, color: c.borderHairline),
                    _DetailInfoRow(
                      label: l10n.mediaInfoPath,
                      value: Formatters.ltrIsolate(video.filePath),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _transferFolder(
    FolderSummary folder,
    LibraryNotifier notifier, {
    required bool isCopy,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final sourceDirPath = await notifier.resolveFolderDirectoryPath(
      folder.folderId,
      folder.folderName,
    );
    final targetFolders = await notifier.loadTargetFolders();
    final volumes =
        await ref.read(platformBridgeProvider).getExternalStorageVolumesTyped();
    if (!mounted) return;
    String? parentDir;
    if (!isCopy && sourceDirPath != null && sourceDirPath.isNotEmpty) {
      final norm =
          sourceDirPath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
      final idx = norm.lastIndexOf('/');
      if (idx > 0) parentDir = norm.substring(0, idx);
    }
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoveToFolderBottomSheet(
        title: isCopy ? l10n.fileOpCopyToFolderTitle : l10n.folderMoveToTitle,
        subtitle: folder.folderName,
        folders: targetFolders,
        isCopyMode: isCopy,
        storageVolumes: volumes,
        excludeSubtreePath: sourceDirPath,
        excludeExactParentPath: parentDir,
        loadChildren: (dirPath, treeUri) =>
            MediaActionCoordinator.loadSubfoldersForPicker(
          bridge: ref.read(platformBridgeProvider),
          fallbackFolders: targetFolders,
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
        onConfirm: (dest) {
          if (isCopy) {
            notifier.copyFolder(folder, dest.path, targetTreeUri: dest.treeUri);
          } else {
            notifier.moveFolder(folder, dest.path);
          }
        },
        onSelectFolder: (dest) {
          if (isCopy) {
            notifier.copyFolder(folder, dest.path, targetTreeUri: dest.treeUri);
          } else {
            notifier.moveFolder(folder, dest.path);
          }
        },
        onCreateFolderAndMove: (parent, name) async {
          if (isCopy) {
            final created = await notifier.createFolderInParent(parent, name);
            if (created != null) {
              await notifier.copyFolder(
                folder,
                created.dirPath.isNotEmpty ? created.dirPath : created.folderId,
              );
            }
          } else {
            await notifier.moveFolder(
              folder,
              parent,
              createSubfolderName: name,
            );
          }
        },
      ),
    );
  }

  Future<void> _showFolderActions(
    FolderSummary folder,
    LibraryNotifier notifier,
    AppLocalizations l10n,
  ) async {
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final extra = ref.read(extendedMetadataProvider).folderFor(folder.folderId);
    final actions = actionsForContext(
      MediaActionContext.folder,
      isPinned: extra.isPinned,
      isHidden: folder.isExcluded,
      allowVault: false,
    ).where((a) => a != MediaAction.pinShortcut).toList();

    await showMediaActionsSheet(
      context,
      title: folder.folderName,
      subtitle: l10n.videosCountPlural(folder.videoCount),
      actionContext: MediaActionContext.folder,
      actions: actions,
      isPinned: extra.isPinned,
      isHidden: folder.isExcluded,
      allowVault: false,
      onAction: (action) async {
        final folderVideos = ref
            .read(libraryProvider)
            .allUnvaultedVideos
            .where((v) => v.folderId == folder.folderId)
            .toList();
        switch (action) {
          case MediaAction.play:
            if (folderVideos.isNotEmpty) {
              notifier.playVideoQueue(folderVideos);
            }
          case MediaAction.addToPlaylist:
            if (folderVideos.isEmpty) return;
            await MediaActionCoordinator.openAddToPlaylistSheet(
              context,
              folderVideos.map((v) => v.contentUri).toList(),
              suggestedNewName: folder.folderName,
              headerSubtitle: folder.folderName,
            );
          case MediaAction.share:
            final choice = await showFolderShareChoiceSheet(
              context,
              folderName: folder.folderName,
              mediaCount: folder.videoCount + folder.audioCount,
            );
            if (choice != null) {
              await notifier.shareFolder(
                folder,
                asZip: choice == FolderShareChoice.zipArchive,
              );
            }
          case MediaAction.move:
            await _transferFolder(folder, notifier, isCopy: false);
          case MediaAction.copy:
            await _transferFolder(folder, notifier, isCopy: true);
          case MediaAction.pinFolder:
            extNotifier.setFolderPinned(folder.folderId, !extra.isPinned);
          case MediaAction.hideFolder:
            await notifier.toggleFolderExcluded(folder);
          case MediaAction.folderSettings:
            if (!mounted) return;
            await FolderSettingsSheet.show(
              context,
              folder: folder,
              onToggleExcluded: () => notifier.toggleFolderExcluded(folder),
              onSkipIntroChanged: (sec) => notifier.updateFolderSkipIntro(
                folder.folderId,
                folder.folderName,
                sec ?? 0,
              ),
              onRenameFolder: (newName) async {
                final res = await notifier.renameFolder(folder, newName);
                if (mounted && res.ok) {
                  showOhSnackBar(
                    context,
                    res.usedAlias
                        ? l10n.folderRenamedAlias
                        : l10n.folderRenamedSuccess,
                  );
                }
              },
              onDeleteFolder: (deleteDir) => notifier.deleteFolderWithData(
                folder,
                deleteDirectory: deleteDir,
              ),
            );
          case MediaAction.fileInfo:
            await MediaActionCoordinator.showFolderInfo(context, ref, folder);
          case MediaAction.rename:
            final name = await OhTextInputDialog.show(
              context,
              title: l10n.folderRename,
              confirmLabel: l10n.applyBtn,
              cancelLabel: l10n.cancelBtn,
              initialValue: folder.folderName,
              hintText: l10n.fileOpFolderNameHint,
            );
            if (!mounted || name == null || name.trim().isEmpty) return;
            await notifier.renameFolder(folder, name.trim());
          case MediaAction.delete:
            if (folder.videoCount == 0) {
              final ok = await OhConfirmDialog.show(
                context,
                title: l10n.folderDeleteTitle,
                message: l10n.folderDeleteEmptyConfirmMsg(folder.folderName),
                confirmLabel: l10n.folderDelete,
                cancelLabel: l10n.cancelBtn,
                isDanger: true,
              );
              if (!mounted || !ok) return;
              await notifier.deleteFolderWithData(
                folder,
                deleteDirectory: true,
              );
              return;
            }
            final sizeLabel = Formatters.ltrIsolate(
              Formatters.formatFileSize(folder.totalSizeBytes),
            );
            final choice = await OhDangerDoubleConfirmDialog.show(
              context,
              title: l10n.folderDeleteTitle,
              summary: l10n.folderDeleteSummary(folder.videoCount, sizeLabel),
              emptyOnlyLabel: l10n.folderDeleteEmptyOnly,
              deleteAllLabel: l10n.folderDeleteAll,
              cancelLabel: l10n.cancelBtn,
              acknowledgeLabel: l10n.folderDeleteAck,
              requireAcknowledge: folder.videoCount >= 3,
            );
            if (!mounted || choice == FolderDeleteChoice.cancel) return;
            await notifier.deleteFolderWithData(
              folder,
              deleteDirectory: choice == FolderDeleteChoice.deleteAll,
            );
          default:
            break;
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final state = ref.watch(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);

    final favVideos = state.favoriteVideos;
    final favDurationMs =
        favVideos.fold<int>(0, (sum, v) => sum + v.durationMs);
    final smartPlaylists = state.smartPlaylists.isNotEmpty
        ? state.smartPlaylists
        : SmartPlaylistsBuilder.buildUnified(state.videos);

    // Check if inside any Detail view (Playlist / Favorites / Smart Playlist / Folder)
    final selectedPlaylistId = state.selectedPlaylistId;
    final isInDetail = selectedPlaylistId != null ||
        _selectedFolderId != null ||
        _selectedSmartKind != null;

    if (isInDetail) {
      return _buildDetailView(
        context: context,
        l10n: l10n,
        accent: accent,
        state: state,
        notifier: notifier,
        favVideos: favVideos,
        smartPlaylists: smartPlaylists,
      );
    }

    const chevronIcon = Icons.chevron_right_rounded;
    final onAccent = OHTheme.contrastSafeOnColor(accent);

    // Unified Video Collections Hub View
    final c = context.ohColors;
    return ColoredBox(
      color: c.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
          children: [
            // Top Header
            Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: widget.onBack,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: c.textPrimary,
                  ),
                ),
                Expanded(
                  child: Text(
                    l10n.playlistsTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: c.surfaceCard,
                    side: BorderSide(color: c.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () =>
                      _showCreatePlaylistDialog(context, l10n, notifier),
                  icon: Icon(Icons.add_rounded, color: accent, size: 17),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Unified Collections Filter Pills (All / Playlists / Folders / Smart)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChipPill(
                    label: l10n.catAll,
                    selected: _sectionFilter == _CollectionsSectionFilter.all,
                    accent: accent,
                    onTap: () => setState(
                      () => _sectionFilter = _CollectionsSectionFilter.all,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipPill(
                    label: l10n.collectionsTabPlaylists,
                    selected:
                        _sectionFilter == _CollectionsSectionFilter.playlists,
                    accent: accent,
                    onTap: () => setState(
                      () =>
                          _sectionFilter = _CollectionsSectionFilter.playlists,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipPill(
                    label: l10n.collectionsTabFolders,
                    selected:
                        _sectionFilter == _CollectionsSectionFilter.folders,
                    accent: accent,
                    onTap: () => setState(
                      () => _sectionFilter = _CollectionsSectionFilter.folders,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipPill(
                    label: l10n.collectionsTabSmart,
                    selected: _sectionFilter == _CollectionsSectionFilter.smart,
                    accent: accent,
                    onTap: () => setState(
                      () => _sectionFilter = _CollectionsSectionFilter.smart,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Signature Favorites Showcase Banner
            if (_sectionFilter == _CollectionsSectionFilter.all ||
                _sectionFilter == _CollectionsSectionFilter.playlists) ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () =>
                      notifier.selectPlaylist(PlaylistsScreen.favoritesSentinelId),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: c.surfaceCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.32),
                            ),
                          ),
                          child: Icon(
                            Icons.star_rounded,
                            color: accent,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.playlistFavoritesTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                favVideos.isEmpty
                                    ? l10n.videosCountPlural(0)
                                    : '${l10n.videosCountPlural(favVideos.length)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(favDurationMs))}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (favVideos.isNotEmpty)
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: onAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(50),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 38),
                            ),
                            onPressed: () => notifier.playVideoQueue(favVideos),
                            child: Text(
                              l10n.playlistPlayAll,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.surfaceElevated,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.borderHairline),
                            ),
                            child: Icon(
                              chevronIcon,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Section 1: User-Created Video Playlists (Logical Collections)
            if (_sectionFilter == _CollectionsSectionFilter.all ||
                _sectionFilter == _CollectionsSectionFilter.playlists) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          l10n.playlistsYourSection,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(width: 8),
                        _StatPill(
                          text: Formatters.ltrIsolate('${state.playlists.length}'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.playlistsLogicalHint,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (state.playlists.isEmpty)
                _EmptyStateCard(
                  icon: Icons.queue_music_rounded,
                  title: l10n.playlistEmptyTitle,
                  subtitle: l10n.playlistEmptySubtitle,
                  accent: accent,
                  actionLabel: l10n.playlistCreateNew,
                  onAction: () =>
                      _showCreatePlaylistDialog(context, l10n, notifier),
                )
              else
                for (final pl in state.playlists)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: c.surfaceCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: c.borderHairline),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => notifier.selectPlaylist(pl.id),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: SizedBox(
                                      width: 92,
                                      height: 58,
                                      child: pl.coverUri == null
                                          ? DecoratedBox(
                                              decoration: BoxDecoration(
                                                color: c.surfaceElevated,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: c.borderHairline,
                                                ),
                                              ),
                                              child: Icon(
                                                Icons.queue_music_rounded,
                                                color: c.textMuted,
                                                size: 24,
                                              ),
                                            )
                                          : VideoThumbnailBox(
                                              contentUri: pl.coverUri,
                                              iconSize: 22,
                                            ),
                                    ),
                                  ),
                                  PositionedDirectional(
                                    bottom: 4,
                                    end: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.78),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate('${pl.videoCount}'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      pl.videoCount == 0
                                          ? l10n.videosCountPlural(0)
                                          : '${l10n.videosCountPlural(pl.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(pl.totalDurationMs))}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (pl.videos.isNotEmpty)
                                IconButton(
                                  tooltip: l10n.playlistPlayAll,
                                  onPressed: () =>
                                      notifier.playVideoQueue(pl.videos),
                                  icon: Icon(
                                    Icons.play_arrow_rounded,
                                    color: accent,
                                  ),
                                ),
                              PopupMenuButton<String>(
                                tooltip: l10n.actionMore,
                                color: c.surfaceElevated,
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  color: c.textSecondary,
                                  size: 20,
                                ),
                                onSelected: (action) {
                                  if (action == 'rename') {
                                    _showRenamePlaylistDialog(
                                      context,
                                      pl,
                                      l10n,
                                      notifier,
                                    );
                                  } else if (action == 'delete') {
                                    _confirmDeletePlaylist(
                                      context,
                                      pl,
                                      l10n,
                                      notifier,
                                    );
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'rename',
                                    child: Text(
                                      l10n.playlistRename,
                                      style: TextStyle(color: c.textPrimary),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      l10n.playlistDelete,
                                      style: TextStyle(color: c.danger),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 18),
            ],

            // Section 2: Smart Playlists (Auto-Computed Dynamic Collections)
            if (_sectionFilter == _CollectionsSectionFilter.all ||
                _sectionFilter == _CollectionsSectionFilter.smart) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Text(
                      l10n.collectionsTabSmart,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(width: 8),
                    _StatPill(
                      text: Formatters.ltrIsolate('${smartPlaylists.length}'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              for (final sp in smartPlaylists)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: c.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: c.borderHairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() {
                        _selectedSmartKind = sp.kind;
                        _selectedFolderId = null;
                      }),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _smartPlaylistIcon(sp.kind),
                                color: accent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _smartPlaylistTitle(sp.kind, l10n),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${l10n.videosCountPlural(sp.videos.length)} · ${Formatters.ltrIsolate(Formatters.formatFileSize(sp.totalSizeBytes))}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (sp.videos.isNotEmpty)
                              IconButton(
                                tooltip: l10n.playlistPlayAll,
                                onPressed: () =>
                                    notifier.playVideoQueue(sp.videos),
                                icon: Icon(
                                  Icons.play_arrow_rounded,
                                  color: accent,
                                ),
                              ),
                            Icon(chevronIcon, color: c.textMuted),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
            ],

            // Section 3: Automatically Detected Video Folders (Physical Storage)
            if (_sectionFilter == _CollectionsSectionFilter.all ||
                _sectionFilter == _CollectionsSectionFilter.folders) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Text(
                      l10n.collectionsTabFolders,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(width: 8),
                    _StatPill(
                      text: Formatters.ltrIsolate(
                        '${state.visibleFolders.length}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (state.visibleFolders.isEmpty)
                _EmptyStateCard(
                  icon: Icons.folder_outlined,
                  title: l10n.folderEmptyTitle,
                  subtitle: l10n.folderEmptySubtitle,
                  accent: accent,
                )
              else
                for (final folder in state.visibleFolders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: c.surfaceCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: c.borderHairline),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() {
                          _selectedFolderId = folder.folderId;
                          _selectedSmartKind = null;
                        }),
                        onLongPress: () =>
                            _showFolderActions(folder, notifier, l10n),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.borderHairline),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  color: accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      folder.folderName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${l10n.videosCountPlural(folder.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatFileSize(folder.totalSizeBytes))}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.actionMore,
                                onPressed: () =>
                                    _showFolderActions(folder, notifier, l10n),
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  color: c.textSecondary,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailView({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required LibraryState state,
    required LibraryNotifier notifier,
    required List<VideoItem> favVideos,
    required List<SmartPlaylist> smartPlaylists,
  }) {
    final selectedId = state.selectedPlaylistId;
    final isFavDetail = selectedId == PlaylistsScreen.favoritesSentinelId;
    PlaylistSummary? activePlaylist;
    if (selectedId != null && !isFavDetail) {
      for (final p in state.playlists) {
        if (p.id == selectedId) {
          activePlaylist = p;
          break;
        }
      }
    }
    FolderSummary? activeFolder;
    if (_selectedFolderId != null) {
      for (final f in state.visibleFolders) {
        if (f.folderId == _selectedFolderId) {
          activeFolder = f;
          break;
        }
      }
    }
    SmartPlaylist? activeSmart;
    if (_selectedSmartKind != null) {
      for (final sp in smartPlaylists) {
        if (sp.kind == _selectedSmartKind) {
          activeSmart = sp;
          break;
        }
      }
    }

    final title = activeFolder != null
        ? activeFolder.folderName
        : (activeSmart != null
            ? _smartPlaylistTitle(activeSmart.kind, l10n)
            : (isFavDetail
                ? l10n.playlistFavoritesTitle
                : (activePlaylist?.name ?? l10n.playlistsTitle)));

    final allItems = activeFolder != null
        ? state.allUnvaultedVideos
            .where((v) => v.folderId == activeFolder!.folderId)
            .toList()
        : (activeSmart != null
            ? activeSmart.videos
            : (isFavDetail ? favVideos : (activePlaylist?.videos ?? const [])));

    final items = _detailQuery.trim().isEmpty
        ? allItems
        : allItems
            .where(
              (v) =>
                  v.title.toLowerCase().contains(_detailQuery.toLowerCase()) ||
                  v.folderName
                      .toLowerCase()
                      .contains(_detailQuery.toLowerCase()),
            )
            .toList();

    final totalDurationMs =
        items.fold<int>(0, (sum, v) => sum + v.durationMs);

    final colors = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return ListenableBuilder(
      listenable: _selectionCtrl,
      builder: (context, _) {
        final inSelection = _selectionCtrl.isSelectionMode;
        final canReorder = activePlaylist != null &&
            _detailQuery.trim().isEmpty &&
            !inSelection;
        final selectedVideos = [
          for (final v in items)
            if (_selectionCtrl.isSelected(v.contentUri)) v,
        ];

        return ColoredBox(
            color: colors.background,
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Column(
                    children: [
                      if (inSelection)
                        SelectionTopBar(
                          selectedCount: _selectionCtrl.count,
                          controller: _selectionCtrl,
                          totalVisibleCount: items.length,
                          onClose: _selectionCtrl.exit,
                          onSelectAll: () => _selectionCtrl.selectAll(
                            items.map((v) => v.contentUri),
                          ),
                          onDeselectAll: _selectionCtrl.deselectAll,
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: MaterialLocalizations.of(context)
                                    .backButtonTooltip,
                                onPressed: () => _exitDetail(notifier),
                                icon: Icon(
                                  Icons.arrow_back_rounded,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              if (activePlaylist != null)
                                PopupMenuButton<String>(
                                  tooltip: l10n.actionMore,
                                  color: colors.surfaceElevated,
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    color: colors.textSecondary,
                                  ),
                                  onSelected: (action) {
                                    if (action == 'rename') {
                                      _showRenamePlaylistDialog(
                                        context,
                                        activePlaylist!,
                                        l10n,
                                        notifier,
                                      );
                                    } else if (action == 'delete') {
                                      _confirmDeletePlaylist(
                                        context,
                                        activePlaylist!,
                                        l10n,
                                        notifier,
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text(
                                        l10n.playlistRename,
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        l10n.playlistDelete,
                                        style: TextStyle(
                                          color: colors.danger,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),

                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            // Hero Header + Search
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                              sliver: SliverToBoxAdapter(
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceCard,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isFavDetail
                                              ? accent.withValues(alpha: 0.35)
                                              : colors.borderHairline,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 54,
                                                height: 54,
                                                decoration: BoxDecoration(
                                                  color: accent.withValues(
                                                    alpha: 0.14,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(15),
                                                  border: Border.all(
                                                    color: accent.withValues(
                                                      alpha: 0.30,
                                                    ),
                                                  ),
                                                ),
                                                child: (isFavDetail ||
                                                        activeFolder != null ||
                                                        activeSmart != null ||
                                                        activePlaylist
                                                                ?.coverUri ==
                                                            null)
                                                    ? Icon(
                                                        activeFolder != null
                                                            ? Icons
                                                                .folder_rounded
                                                            : (activeSmart !=
                                                                    null
                                                                ? _smartPlaylistIcon(
                                                                    activeSmart
                                                                        .kind,
                                                                  )
                                                                : (isFavDetail
                                                                    ? Icons
                                                                        .star_rounded
                                                                    : Icons
                                                                        .queue_music_rounded)),
                                                        color: accent,
                                                        size: 28,
                                                      )
                                                    : ClipRRect(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(14),
                                                        child: VideoThumbnailBox(
                                                          contentUri:
                                                              activePlaylist
                                                                  ?.coverUri,
                                                          iconSize: 22,
                                                        ),
                                                      ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      title,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleLarge
                                                          ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Wrap(
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      children: [
                                                        _StatPill(
                                                          text: l10n
                                                              .videosCountPlural(
                                                            items.length,
                                                          ),
                                                        ),
                                                        if (items.isNotEmpty &&
                                                            totalDurationMs > 0)
                                                          _StatPill(
                                                            text: Formatters
                                                                .ltrIsolate(
                                                              Formatters
                                                                  .formatDurationMs(
                                                                totalDurationMs,
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (items.isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: ElevatedButton.icon(
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor: accent,
                                                      foregroundColor: onAccent,
                                                      minimumSize:
                                                          const Size(0, 48),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(14),
                                                      ),
                                                    ),
                                                    onPressed: () =>
                                                        notifier.playVideoQueue(
                                                      items,
                                                    ),
                                                    icon: const Icon(
                                                      Icons.play_arrow_rounded,
                                                      size: 20,
                                                    ),
                                                    label: Text(
                                                      l10n.playlistPlayAll,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 13.5,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: OutlinedButton.icon(
                                                    style: OutlinedButton
                                                        .styleFrom(
                                                      foregroundColor:
                                                          colors.textPrimary,
                                                      side: BorderSide(
                                                        color: colors
                                                            .borderHairline,
                                                      ),
                                                      minimumSize:
                                                          const Size(0, 48),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(14),
                                                      ),
                                                    ),
                                                    onPressed: () =>
                                                        _playShuffled(
                                                      notifier,
                                                      items,
                                                    ),
                                                    icon: Icon(
                                                      Icons.shuffle_rounded,
                                                      color: accent,
                                                      size: 18,
                                                    ),
                                                    label: Text(
                                                      l10n.playlistShuffleAll,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (allItems.length > 3) ...[
                                      const SizedBox(height: 12),
                                      TextField(
                                        controller: _detailSearchCtrl,
                                        onChanged: (v) =>
                                            setState(() => _detailQuery = v),
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: l10n.searchHint,
                                          hintStyle: TextStyle(
                                            color: colors.textMuted,
                                          ),
                                          prefixIcon: Icon(
                                            Icons.search_rounded,
                                            color: colors.textSecondary,
                                          ),
                                          filled: true,
                                          fillColor: colors.surfaceCard,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            borderSide: BorderSide(
                                              color: colors.borderHairline,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            borderSide: BorderSide(
                                              color: colors.borderHairline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),

                            if (items.isEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  110,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: _EmptyStateCard(
                                    icon: isFavDetail
                                        ? Icons.star_outline_rounded
                                        : Icons.queue_music_rounded,
                                    title: l10n.playlistItemsEmpty,
                                    subtitle: isFavDetail
                                        ? l10n.favoritesEmptyHint
                                        : l10n.playlistEmptyAddHint,
                                    accent: accent,
                                  ),
                                ),
                              )
                            else if (canReorder)
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  110,
                                ),
                                sliver: SliverReorderableList(
                                  itemCount: items.length,
                                  proxyDecorator: (child, index, animation) {
                                    return AnimatedBuilder(
                                      animation: animation,
                                      builder: (context, child) {
                                        final t = Curves.easeInOut
                                            .transform(animation.value);
                                        final scale = 1.0 + (0.02 * t);
                                        return Transform.scale(
                                          scale: scale,
                                          child: Material(
                                            color: Colors.transparent,
                                            elevation: 0,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: accent.withValues(
                                                      alpha: 0.18 * t,
                                                    ),
                                                    blurRadius: 12 * t,
                                                    spreadRadius: 1 * t,
                                                  ),
                                                ],
                                              ),
                                              child: child,
                                            ),
                                          ),
                                        );
                                      },
                                      child: child,
                                    );
                                  },
                                  onReorderItem: (oldIndex, newIndex) {
                                    notifier.reorderPlaylistItem(
                                      activePlaylist!.id,
                                      oldIndex,
                                      newIndex,
                                    );
                                  },
                                  itemBuilder: (ctx, idx) {
                                    final video = items[idx];
                                    return Padding(
                                      key: ValueKey(video.contentUri),
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: _QueueVideoRow(
                                        index: idx + 1,
                                        dragIndex: idx,
                                        video: video,
                                        accent: accent,
                                        canReorder: true,
                                        inSelection: false,
                                        isSelected: false,
                                        canRemove: true,
                                        onTap: () => notifier.playVideoQueue(
                                          items,
                                          startIndex: idx,
                                        ),
                                        onLongPress: () {
                                          HapticFeedback.mediumImpact();
                                          _selectionCtrl
                                              .enterWith(video.contentUri);
                                        },
                                        onMore: () => showMediaActionsSheet(
                                          ctx,
                                          title: video.title,
                                          subtitle: video.folderName,
                                          actionContext: MediaActionContext
                                              .playlistVideo,
                                          allowOpenWith: false,
                                          isFavorite: state.favoriteUris
                                              .contains(video.contentUri),
                                          onAction: (act) => _handleVideoAction(
                                            video: video,
                                            action: act,
                                            items: items,
                                            index: idx,
                                            notifier: notifier,
                                            isFavDetail: false,
                                            activePlaylist: activePlaylist,
                                          ),
                                        ),
                                        onRemove: () async {
                                          await notifier
                                              .removeVideoFromPlaylist(
                                            activePlaylist!.id,
                                            video.contentUri,
                                          );
                                          if (!ctx.mounted) return;
                                          showOhSnackBar(
                                            ctx,
                                            l10n.playlistItemRemovedNotice,
                                            actionLabel: l10n.actionUndo,
                                            onAction: () =>
                                                notifier.addVideosToPlaylist(
                                              activePlaylist!.id,
                                              [video.contentUri],
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                              )
                            else
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  110,
                                ),
                                sliver: SliverList.separated(
                                  itemCount: items.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (ctx, idx) {
                                    final video = items[idx];
                                    final isSelected = _selectionCtrl
                                        .isSelected(video.contentUri);
                                    return _QueueVideoRow(
                                      index: idx + 1,
                                      video: video,
                                      accent: accent,
                                      canReorder: false,
                                      inSelection: inSelection,
                                      isSelected: isSelected,
                                      canRemove:
                                          isFavDetail || activePlaylist != null,
                                      onTap: () {
                                        if (inSelection) {
                                          _selectionCtrl
                                              .toggle(video.contentUri);
                                          return;
                                        }
                                        notifier.playVideoQueue(
                                          items,
                                          startIndex: idx,
                                        );
                                      },
                                      onLongPress: () {
                                        HapticFeedback.mediumImpact();
                                        if (!inSelection) {
                                          _selectionCtrl
                                              .enterWith(video.contentUri);
                                        } else {
                                          _selectionCtrl
                                              .toggle(video.contentUri);
                                        }
                                      },
                                      onMore: () => showMediaActionsSheet(
                                        ctx,
                                        title: video.title,
                                        subtitle: video.folderName,
                                        actionContext: activeFolder != null
                                            ? MediaActionContext.video
                                            : MediaActionContext.playlistVideo,
                                        allowOpenWith: false,
                                        isFavorite: state.favoriteUris
                                            .contains(video.contentUri),
                                        onAction: (act) => _handleVideoAction(
                                          video: video,
                                          action: act,
                                          items: items,
                                          index: idx,
                                          notifier: notifier,
                                          isFavDetail: isFavDetail,
                                          activePlaylist: activePlaylist,
                                        ),
                                      ),
                                      onRemove: () async {
                                        if (isFavDetail) {
                                          await notifier.toggleFavorite(
                                            video.contentUri,
                                          );
                                          if (!ctx.mounted) return;
                                          showOhSnackBar(
                                            ctx,
                                            l10n.playlistItemRemovedNotice,
                                            actionLabel: l10n.actionUndo,
                                            onAction: () => notifier
                                                .toggleFavorite(
                                              video.contentUri,
                                            ),
                                          );
                                        } else if (activePlaylist != null) {
                                          final plId = activePlaylist.id;
                                          await notifier
                                              .removeVideoFromPlaylist(
                                            plId,
                                            video.contentUri,
                                          );
                                          if (!ctx.mounted) return;
                                          showOhSnackBar(
                                            ctx,
                                            l10n.playlistItemRemovedNotice,
                                            actionLabel: l10n.actionUndo,
                                            onAction: () =>
                                                notifier.addVideosToPlaylist(
                                              plId,
                                              [video.contentUri],
                                            ),
                                          );
                                        }
                                      },
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (inSelection)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16 + MediaQuery.paddingOf(context).bottom,
                      child: SelectionBottomActionBar(
                        controller: _selectionCtrl,
                        selectedCount: _selectionCtrl.count,
                        showVault: false,
                        onShare: () async {
                          await notifier.shareVideos(selectedVideos);
                          _selectionCtrl.exit();
                        },
                        onCopy: () => _transferVideos(
                          selectedVideos,
                          isCopy: true,
                          notifier: notifier,
                        ),
                        onMove: () => _transferVideos(
                          selectedVideos,
                          isCopy: false,
                          notifier: notifier,
                        ),
                        onAddToPlaylist: () async {
                          await MediaActionCoordinator.openAddToPlaylistSheet(
                            context,
                            selectedVideos.map((v) => v.contentUri).toList(),
                          );
                          _selectionCtrl.exit();
                        },
                        onVault: () {},
                        onDelete: () async {
                          if (selectedVideos.isEmpty) return;
                          final ok = await OhConfirmDialog.show(
                            context,
                            title: l10n.fileOpDeleteConfirmTitle,
                            message:
                                l10n.recycleBinDeletePrompt(selectedVideos.length),
                            confirmLabel: l10n.fileOpDelete,
                            cancelLabel: l10n.cancelBtn,
                            isDanger: true,
                          );
                          if (!context.mounted || !ok) return;
                          await notifier.deleteVideos(selectedVideos);
                          _selectionCtrl.exit();
                          if (context.mounted) {
                            showOhSnackBar(
                              context,
                              l10n.recycleBinMovedNotice(selectedVideos.length),
                            );
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
        );
      },
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return Material(
      color: selected ? accent : c.surfaceCard,
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: selected ? accent : c.borderHairline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? onAccent : c.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: c.borderHairline),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: c.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.borderHairline),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.borderHairline),
            ),
            child: Icon(icon, size: 26, color: accent),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
              ),
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                actionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QueueVideoRow extends StatelessWidget {
  const _QueueVideoRow({
    required this.index,
    required this.video,
    required this.accent,
    required this.canReorder,
    required this.inSelection,
    required this.isSelected,
    required this.canRemove,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    required this.onRemove,
    this.dragIndex,
  });

  final int index;
  final int? dragIndex;
  final VideoItem video;
  final Color accent;
  final bool canReorder;
  final bool inSelection;
  final bool isSelected;
  final bool canRemove;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = context.ohColors;
    final idxLabel = Formatters.ltrIsolate(index.toString().padLeft(2, '0'));
    return Material(
      color: isSelected ? accent.withValues(alpha: 0.18) : c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color:
              isSelected ? accent.withValues(alpha: 0.65) : c.borderHairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              if (inSelection)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? accent : c.textMuted,
                    size: 22,
                  ),
                )
              else
                SizedBox(
                  width: 24,
                  child: Text(
                    idxLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 92,
                      height: 56,
                      child: VideoThumbnailBox(contentUri: video.contentUri),
                    ),
                  ),
                  if (video.durationMs > 0)
                    PositionedDirectional(
                      bottom: 4,
                      end: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(
                            Formatters.formatDurationMs(video.durationMs),
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      video.folderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (!inSelection) ...[
                if (canRemove)
                  IconButton(
                    tooltip: l10n.playlistRemoveItem,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 44),
                    padding: EdgeInsets.zero,
                    onPressed: onRemove,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                IconButton(
                  tooltip: l10n.actionMore,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 44),
                  padding: EdgeInsets.zero,
                  onPressed: onMore,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: c.textSecondary,
                  ),
                ),
                if (canReorder && dragIndex != null)
                  ReorderableDragStartListener(
                    index: dragIndex!,
                    child: SizedBox(
                      width: 36,
                      height: 44,
                      child: Icon(
                        Icons.drag_handle_rounded,
                        size: 20,
                        color: c.textMuted,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AddToPlaylistBottomSheet extends ConsumerStatefulWidget {
  const AddToPlaylistBottomSheet({
    super.key,
    required this.contentUris,
    this.suggestedNewName,
    this.headerSubtitle,
  });

  final List<String> contentUris;
  final String? suggestedNewName;
  final String? headerSubtitle;

  @override
  ConsumerState<AddToPlaylistBottomSheet> createState() =>
      _AddToPlaylistBottomSheetState();
}

class _AddToPlaylistBottomSheetState
    extends ConsumerState<AddToPlaylistBottomSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final suggested = widget.suggestedNewName?.trim();
    if (suggested != null && suggested.isNotEmpty) {
      _nameCtrl.text = suggested;
      if (ref.read(libraryProvider).playlists.isEmpty) {
        _creating = true;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final playlists = ref.watch(libraryProvider).playlists;
    final notifier = ref.read(libraryProvider.notifier);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: c.borderHairline,
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.playlistAddBtn,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (widget.headerSubtitle != null &&
                          widget.headerSubtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.headerSubtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: c.surfaceElevated,
                    side: BorderSide(color: c.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: const Size(0, 38),
                  ),
                  onPressed: () => setState(() => _creating = !_creating),
                  icon: Icon(Icons.add_rounded, color: accent, size: 16),
                  label: Text(
                    l10n.playlistCreateNew,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
            if (_creating) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      autofocus: true,
                      style: TextStyle(color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.playlistNameHint,
                        hintStyle: TextStyle(color: c.textMuted),
                        filled: true,
                        fillColor: c.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: c.borderHairline),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final name = _nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final id = await notifier.createPlaylist(name);
                      await notifier.addVideosToPlaylist(id, widget.contentUris);
                      if (context.mounted) {
                        Navigator.pop(context);
                        showOhSnackBar(
                          context,
                          l10n.playlistAddedNotice,
                          icon: Icons.playlist_add_check_rounded,
                        );
                      }
                    },
                    child: Text(
                      l10n.applyBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text(
                    l10n.playlistEmptyTitle,
                    style: TextStyle(color: c.textMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final pl = playlists[idx];
                    return Material(
                      color: c.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: c.borderHairline),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await notifier.addVideosToPlaylist(
                            pl.id,
                            widget.contentUris,
                          );
                          if (context.mounted) {
                            Navigator.pop(context);
                            showOhSnackBar(
                              context,
                              l10n.playlistAddedNotice,
                              icon: Icons.playlist_add_check_rounded,
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.queue_music_rounded,
                                  color: accent,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  pl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              _StatPill(
                                text: Formatters.ltrIsolate('${pl.videoCount}'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
