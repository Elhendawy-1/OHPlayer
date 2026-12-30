import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../data/media/audio_extractor_service.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_section_screen.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_dialogs.dart';
import '../playlists/playlists_screen.dart';
import 'file_operations_sheets.dart';
import 'library_notifier.dart';
import 'media_info_sheet.dart';

/// Single deduplicated orchestrator for video & folder actions across
/// Home, Folders, FolderTreeView, and OHMainShell.
///
/// Centralizes:
/// - Single & batch Move / Copy via navigable [MoveToFolderBottomSheet] with
///   inline Create-New-Folder, storage root switching, and pre-flight
///   duplicate conflict checking ([showFileConflictDialog]).
/// - Delete → 30-day Recycle Bin (never direct hard delete).
/// - Real native Rename, Share (single/multi/folder media/ZIP), Play as Audio,
///   Extract Audio, Add to Playlist, Move to Vault (PIN-guarded), Media Info,
///   and non-blocking Folder Info.
abstract final class MediaActionCoordinator {
  MediaActionCoordinator._();

  static Future<void> playVideoAsAudio(
    BuildContext context,
    WidgetRef ref,
    VideoItem video,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final prefs = ref.read(userPreferencesProvider).value;
    if (prefs != null && !prefs.audioSectionEnabled) {
      await ref
          .read(userPreferencesProvider.notifier)
          .setAudioSectionEnabled(true);
    }
    await ref.read(audioPlaybackProvider.notifier).playVideoAsAudio(video);
    ref.read(openAudioTabSignalProvider.notifier).trigger();
    if (context.mounted) {
      showOhSnackBar(context, l10n.audioPlayingVideoNotice);
    }
  }

  static Future<void> extractAudio(
    BuildContext context,
    WidgetRef ref,
    VideoItem video,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    showOhSnackBar(context, l10n.audioExtractingNotice);
    final out = await AudioExtractorService.extractFromVideo(
      video: video,
      bridge: ref.read(platformBridgeProvider),
      mediaService: ref.read(mediaSourceServiceProvider),
    );
    if (out != null) {
      ref.read(audioLibraryRefreshSignalProvider.notifier).trigger();
      if (context.mounted) {
        showOhSnackBar(context, l10n.audioExtractedSuccess);
      }
    } else if (context.mounted) {
      showOhSnackBar(context, l10n.audioExtractFailed);
    }
  }

  static Future<void> renameVideo(
    BuildContext context,
    WidgetRef ref,
    VideoItem video,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final nextName = await OhTextInputDialog.show(
      context,
      title: l10n.videoRenameTitle,
      initialValue: video.title,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
    );
    if (nextName == null || nextName.trim().isEmpty) return;
    final res =
        await ref.read(libraryProvider.notifier).renameVideo(video, nextName);
    if (context.mounted && res.ok) {
      showOhSnackBar(
        context,
        res.usedAlias ? l10n.videoRenamedAlias : l10n.videoRenamedSuccess,
      );
    }
  }

  static Future<void> shareVideos(
    BuildContext context,
    WidgetRef ref,
    List<VideoItem> videos,
  ) async {
    if (videos.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final res = await ref
        .read(libraryProvider.notifier)
        .shareVideos(videos, chooserTitle: l10n.actionShare);
    if (context.mounted && !res.success) {
      showOhSnackBar(context, l10n.shareFailedNotice);
    }
  }

  static Future<void> shareFolder(
    BuildContext context,
    WidgetRef ref,
    FolderSummary folder, {
    required FolderShareChoice choice,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final asZip = choice == FolderShareChoice.zipArchive;
    if (asZip) {
      showOhSnackBar(context, l10n.shareCreatingZip);
    }
    final res = await ref.read(libraryProvider.notifier).shareFolder(
          folder,
          asZip: asZip,
          chooserTitle: l10n.actionShare,
        );
    if (context.mounted && !res.success) {
      showOhSnackBar(
        context,
        asZip
            ? l10n.shareZipFailed
            : (res.errorMessage == 'folder_no_media_files'
                ? l10n.folderNoMediaFiles
                : (folder.videoCount == 0
                    ? l10n.shareEmptyFolderNotice
                    : l10n.shareFailedNotice)),
      );
    }
  }

  static void moveToVaultGuarded(
    BuildContext context,
    WidgetRef ref,
    VideoItem video, {
    VoidCallback? onOpenVault,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final pinHash = ref.read(userPreferencesProvider).value?.vaultPinHash;
    if (pinHash == null || pinHash.isEmpty) {
      showOhSnackBar(
        context,
        l10n.folderVaultPinRequired,
        actionLabel: onOpenVault != null ? l10n.vaultSetupBtn : null,
        onAction: onOpenVault,
      );
      return;
    }
    ref.read(libraryProvider.notifier).addToVault(video);
  }

  static void moveSelectedToVaultGuarded(
    BuildContext context,
    WidgetRef ref,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final pinHash = ref.read(userPreferencesProvider).value?.vaultPinHash;
    if (pinHash == null || pinHash.isEmpty) {
      showOhSnackBar(context, l10n.folderVaultPinRequired);
      return;
    }
    ref.read(libraryProvider.notifier).moveSelectedToVault();
  }

  static Future<void> openAddToPlaylistSheet(
    BuildContext context,
    List<String> contentUris, {
    String? suggestedNewName,
    String? headerSubtitle,
  }) async {
    if (contentUris.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.ohColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AddToPlaylistBottomSheet(
        contentUris: contentUris,
        suggestedNewName: suggestedNewName,
        headerSubtitle: headerSubtitle,
      ),
    );
  }

  static void showMediaInfo(BuildContext context, VideoItem video) {
    MediaInfoSheet.show(context, video: video);
  }

  static Future<void> showFolderInfo(
    BuildContext context,
    WidgetRef ref,
    FolderSummary folder,
  ) async {
    final notifier = ref.read(libraryProvider.notifier);
    final bridge = ref.read(platformBridgeProvider);
    final path = await notifier.resolveFolderDirectoryPath(
          folder.folderId,
          folder.folderName,
        ) ??
        folder.dirPath;
    if (!context.mounted) return;
    final statsFuture = path.isNotEmpty
        ? bridge.getFolderStats(folderPath: path)
        : Future.value(
            FolderStatsInfo(
              videoCount: folder.videoCount,
              audioCount: folder.audioCount,
              subfolderCount: folder.subfolderCount,
              totalSizeBytes: folder.totalSizeBytes,
              modifiedAtSec: folder.dateModifiedSec,
            ),
          );
    await showFolderInfoSheet(
      context,
      folderName: folder.folderName,
      path: path.isNotEmpty ? path : folder.folderName,
      statsFuture: statsFuture,
    );
  }

  /// Opens the navigable [MoveToFolderBottomSheet] for single or multi video
  /// Move/Copy with inline Create-New-Folder and pre-flight conflict resolution.
  static Future<void> openTransferVideosSheet(
    BuildContext context,
    WidgetRef ref,
    List<VideoItem> videos, {
    required bool isCopyMode,
  }) async {
    if (videos.isEmpty) return;
    final notifier = ref.read(libraryProvider.notifier);
    final bridge = ref.read(platformBridgeProvider);
    final l10n = AppLocalizations.of(context)!;

    final folders = await notifier.loadTargetFolders();
    final volumes = await bridge.getExternalStorageVolumesTyped();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoveToFolderBottomSheet(
        title: isCopyMode
            ? l10n.fileOpCopyToFolderTitle
            : l10n.fileOpMoveToFolderTitle,
        subtitle: videos.length == 1
            ? videos.first.title
            : l10n.fileOpSelectedCount(videos.length),
        folders: folders,
        isCopyMode: isCopyMode,
        storageVolumes: volumes,
        loadChildren: (dirPath, treeUri) => loadSubfoldersForPicker(
          bridge: bridge,
          fallbackFolders: folders,
          dirPath: dirPath,
          treeUri: treeUri,
        ),
        onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
          final created = await notifier.createFolderInParent(
            parentPath,
            name,
            parentTreeUri: parentTreeUri,
          );
          if (created == null) return null;
          return TargetFolderOption(
            path: created.dirPath.isNotEmpty
                ? created.dirPath
                : created.folderId,
            displayName: created.folderName,
            relativePath: created.folderName,
            videoCount: 0,
            treeUri: parentTreeUri,
            isExternal: parentTreeUri != null && parentTreeUri.isNotEmpty,
          );
        },
        onConfirm: (target) {
          unawaited(
            executeVideoTransferWithConflictCheck(
              context,
              ref,
              videos: videos,
              target: target,
              isCopyMode: isCopyMode,
            ),
          );
        },
        onSelectFolder: (target) {
          unawaited(
            executeVideoTransferWithConflictCheck(
              context,
              ref,
              videos: videos,
              target: target,
              isCopyMode: isCopyMode,
            ),
          );
        },
        onCreateFolderAndMove: (parent, name) {
          unawaited(
            notifier.createFolderAndMove(
              videos,
              parent,
              name,
              isCopyMode: isCopyMode,
            ),
          );
        },
      ),
    );
  }

  static Future<List<TargetFolderOption>> loadSubfoldersForPicker({
    required OHPlatformBridge bridge,
    required List<TargetFolderOption> fallbackFolders,
    required String dirPath,
    String? treeUri,
  }) async {
    final entries = await bridge.browseDirectoryEnhanced(
      dirPath: dirPath,
      treeUri: treeUri,
    );
    final dirs = entries
        .where((e) => e.isDirectory)
        .map(
          (e) => TargetFolderOption(
            path: e.path.isNotEmpty ? e.path : e.documentId,
            displayName: e.name,
            relativePath: e.name,
            treeUri: e.treeUri.isNotEmpty ? e.treeUri : treeUri,
            isExternal: (treeUri != null && treeUri.isNotEmpty) ||
                e.treeUri.isNotEmpty,
          ),
        )
        .toList();
    if (dirs.isNotEmpty) return dirs;
    // Fallback to known target folders at root when direct browse returns empty
    if (treeUri == null || treeUri.isEmpty) {
      final normDir =
          dirPath.replaceAll('\\', '/').trim().replaceAll(RegExp(r'/+$'), '');
      if (normDir.isEmpty || normDir == '/storage/emulated/0') {
        return fallbackFolders;
      }
      final prefix = '${normDir.toLowerCase()}/';
      return fallbackFolders
          .where((f) => f.path.replaceAll('\\', '/').toLowerCase().startsWith(prefix))
          .toList();
    }
    return const [];
  }

  static Future<void> executeVideoTransferWithConflictCheck(
    BuildContext context,
    WidgetRef ref, {
    required List<VideoItem> videos,
    required TargetFolderOption target,
    required bool isCopyMode,
  }) async {
    if (videos.isEmpty) return;
    final notifier = ref.read(libraryProvider.notifier);
    final payload = videos
        .map(
          (v) => <String, String>{
            'contentUri': v.contentUri,
            'filePath': v.filePath,
            'displayName': v.displayName,
          },
        )
        .toList();

    var policy = FileConflictPolicy.keepBoth;
    final conflictCheck = await notifier.checkConflicts(
      items: payload,
      targetDirPath: target.path,
      targetTreeUri: target.treeUri,
    );
    if (!context.mounted) return;
    if (conflictCheck.hasConflicts) {
      final names = conflictCheck.conflicts.map((c) => c.displayName).toList();
      final decision = await showFileConflictDialog(
        context,
        conflictingNames: names,
        allowApplyToAll: names.length > 1,
      );
      if (decision == null || decision.policy == FileConflictPolicy.cancel) {
        return;
      }
      policy = decision.policy;
    }

    if (isCopyMode) {
      await notifier.copyVideosToFolder(
        videos,
        target.path,
        targetTreeUri: target.treeUri,
        conflictPolicy: policy,
      );
    } else {
      await notifier.moveVideosToFolder(
        videos,
        target.path,
        targetTreeUri: target.treeUri,
        conflictPolicy: policy,
      );
    }
  }

  /// Opens confirmation dialog clearly stating items will be moved to the
  /// 30-day Recycle Bin, then invokes `LibraryNotifier.deleteVideos`.
  static Future<void> confirmDeleteVideosToRecycleBin(
    BuildContext context,
    WidgetRef ref,
    List<VideoItem> videos,
  ) async {
    if (videos.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.fileOpDeleteConfirmTitle,
      message: l10n.recycleBinDeletePrompt(videos.length),
      confirmLabel: l10n.fileOpDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(libraryProvider.notifier).deleteVideos(videos);
  }

  /// Formats any [FileOpFeedback] (including [ExtendedFileOpKind]) into a
  /// localized snackbar message.
  static String formatFileOpFeedback(
    AppLocalizations l10n,
    FileOpFeedback feedback,
  ) {
    if (feedback.succeeded == 0 && feedback.failed > 0) {
      return feedback.type == FileOpFeedbackType.createFolderFailed
          ? l10n.fileOpCreateFolderFailed
          : l10n.fileOpFailed;
    }
    if (feedback.failed > 0) {
      return l10n.fileOpPartialFailure(feedback.failed);
    }
    return switch (feedback.extendedKind) {
      ExtendedFileOpKind.folderCreated => l10n.folderCreatedSuccess,
      ExtendedFileOpKind.createFolderFailed => l10n.fileOpCreateFolderFailed,
      ExtendedFileOpKind.moved => l10n.fileOpMovedSuccess(feedback.succeeded),
      ExtendedFileOpKind.copied => l10n.fileOpCopiedSuccess(feedback.succeeded),
      ExtendedFileOpKind.trashed =>
        l10n.recycleBinMovedNotice(feedback.succeeded),
      ExtendedFileOpKind.deleted =>
        l10n.fileOpDeletedSuccess(feedback.succeeded),
      ExtendedFileOpKind.restored =>
        l10n.recycleBinRestoredNotice(feedback.succeeded),
      ExtendedFileOpKind.permanentlyDeleted =>
        l10n.recycleBinDeletedNotice(feedback.succeeded),
      ExtendedFileOpKind.shared => l10n.actionShare,
      ExtendedFileOpKind.folderMoved => l10n.folderMovedSuccess,
      ExtendedFileOpKind.folderDeleted => l10n.folderDeletedSuccess,
    };
  }
}
