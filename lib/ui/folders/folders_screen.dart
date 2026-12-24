import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/audio_extractor_service.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/smart_library_hints.dart';
import '../../data/media/storage_cleaner_analyzer.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_section_screen.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../components/smart_library_hint_banner.dart';
import '../library/file_operations_sheets.dart';
import '../library/home_library_screen.dart';
import '../library/library_notifier.dart';
import '../library/media_info_sheet.dart';
import '../library/recycle_bin_screen.dart';
import '../playlists/playlists_screen.dart';
import '../study/course_progress_card.dart';
import 'external_storage_browser_screen.dart';
import 'folder_actions_sheet.dart';
import 'folder_settings_sheet.dart';
import 'folder_tree_view.dart';
import 'storage_cleaner_screen.dart';

class FoldersScreen extends ConsumerStatefulWidget {
  const FoldersScreen({
    super.key,
    required this.onOpenVault,
    required this.onOpenPlaylists,
  });

  final VoidCallback onOpenVault;
  final VoidCallback onOpenPlaylists;

  @override
  ConsumerState<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends ConsumerState<FoldersScreen> {
  bool _showHidden = false;
  bool _isTreeView = false;
  final Set<String> _dismissedHintIds = {};

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider);
    final notifier = ref.read(libraryProvider.notifier);
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    if (state.selectedFolderId != null) {
      return ColoredBox(
        color: OHPalette.trueBlack,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (state.isSelectionMode)
                SelectionTopBar(
                  selectedCount: state.selectedUris.length,
                  onClose: notifier.clearSelection,
                  onSelectAll: notifier.selectAllVisible,
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                  children: [
                    IconButton(
                      onPressed: () => notifier.selectFolder(null),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: OHPalette.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.selectedFolderName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            l10n.videosCountPlural(state.folderVideos.length),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: OHPalette.surfaceCard,
                          side: const BorderSide(
                            color: OHPalette.borderHairline,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(50),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: () => _openAddVideosSheet(
                          context,
                          notifier,
                          state.selectedFolderId!,
                          state.selectedFolderName ?? '',
                        ),
                        icon: Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: accent,
                        ),
                        label: Text(
                          l10n.folderAddVideos,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.folderSettingsTitle,
                      onPressed: () {
                        final fid = state.selectedFolderId!;
                        final activeFolder = state.visibleFolders
                                .where((f) => f.folderId == fid)
                                .firstOrNull ??
                            state.excludedFolders
                                .where((f) => f.folderId == fid)
                                .firstOrNull ??
                            FolderSummary(
                              folderId: fid,
                              folderName: state.selectedFolderName ?? '',
                              videoCount: state.folderVideos.length,
                              totalDurationMs: state.folderVideos
                                  .fold<int>(0, (s, v) => s + v.durationMs),
                              totalSizeBytes: state.folderVideos
                                  .fold<int>(0, (s, v) => s + v.sizeBytes),
                              coverUri: state.folderVideos.firstOrNull?.contentUri,
                              isExcluded: false,
                              customSkipIntroSec:
                                  state.selectedFolderSkipIntroSec,
                            );
                        FolderSettingsSheet.show(
                          context,
                          folder: activeFolder,
                          onToggleExcluded: () =>
                              notifier.toggleFolderExcluded(activeFolder),
                          onSkipIntroChanged: (sec) =>
                              notifier.updateFolderSkipIntro(
                            activeFolder.folderId,
                            activeFolder.folderName,
                            sec ?? 0,
                          ),
                          onRenameFolder: (newName) async {
                            final res = await notifier.renameFolder(
                              activeFolder,
                              newName,
                            );
                            if (context.mounted && res.ok) {
                              showOhSnackBar(
                                context,
                                res.usedAlias
                                    ? l10n.folderRenamedAlias
                                    : l10n.folderRenamedSuccess,
                              );
                            }
                          },
                          onDeleteFolder: (deleteDir) async {
                            await notifier.deleteFolderWithData(
                              activeFolder,
                              deleteDirectory: deleteDir,
                            );
                          },
                        );
                      },
                      icon: const Icon(
                        Icons.tune_rounded,
                        color: OHPalette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              // Persistent Skip Intro quick presets
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.skipIntroPresetTitle,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    for (final sec in const [0, 30, 60, 85])
                      GestureDetector(
                        onTap: () => notifier.updateFolderSkipIntro(
                          state.selectedFolderId!,
                          state.selectedFolderName ?? '',
                          sec,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: state.selectedFolderSkipIntroSec == sec
                                ? OHPalette.pureWhite
                                : OHPalette.surfaceCard,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: state.selectedFolderSkipIntroSec == sec
                                  ? OHPalette.pureWhite
                                  : OHPalette.borderHairline,
                            ),
                          ),
                          child: Text(
                            sec == 0
                                ? l10n.skipIntroOff
                                : Formatters.ltrIsolate('${sec}s'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  state.selectedFolderSkipIntroSec == sec
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                              color: state.selectedFolderSkipIntroSec == sec
                                  ? Colors.black
                                  : OHPalette.textPrimary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (state.folderVideos.length >= 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: CourseProgressCard(
                    videos: state.folderVideos,
                    speed: ref
                            .watch(extendedMetadataProvider)
                            .folderFor(state.selectedFolderId!)
                            .defaultSpeed ??
                        1.5,
                  ),
                ),
              Expanded(
                child: state.folderVideos.isEmpty
                    ? Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: OHPalette.surfaceCard,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: OHPalette.borderHairline),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: OHPalette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.folder_open_rounded,
                                  size: 26,
                                  color: OHPalette.textMuted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                l10n.folderEmptyTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.folderEmptyAddHint,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: OHPalette.pureWhite,
                                  foregroundColor: Colors.black,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 11,
                                  ),
                                ),
                                onPressed: () => _openAddVideosSheet(
                                  context,
                                  notifier,
                                  state.selectedFolderId!,
                                  state.selectedFolderName ?? '',
                                ),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: Text(
                                  l10n.folderAddVideos,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 108),
                  itemCount: state.folderVideos.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) {
                    final video = state.folderVideos[idx];
                    final epBadge = EpisodeGrouper.parseVideo(video)?.badge;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (epBadge != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              Formatters.ltrIsolate(epBadge),
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        VideoListRowCard(
                          video: video,
                          isSelectionMode: state.isSelectionMode,
                          isSelected:
                              state.selectedUris.contains(video.contentUri),
                          isFavorite:
                              state.favoriteUris.contains(video.contentUri),
                          onTap: () => state.isSelectionMode
                              ? notifier.toggleSelectVideo(video.contentUri)
                              : notifier.openVideoPreview(video),
                          onLongPress: () => notifier.enterSelectionWith(video),
                          onToggleFavorite: () =>
                              notifier.toggleFavorite(video.contentUri),
                          onAddToPlaylist: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: OHPalette.surfaceCard,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(22),
                              ),
                            ),
                            builder: (_) => AddToPlaylistBottomSheet(
                              contentUris: [video.contentUri],
                            ),
                          ),
                          onStartOver: () => notifier.recordProgress(video, 0),
                          onMarkWatched: () => notifier.recordProgress(
                            video,
                            video.durationMs,
                            isCompleted: true,
                          ),
                          onShowMediaInfo: () =>
                              MediaInfoSheet.show(context, video: video),
                          onRename: () async {
                            final nextName = await OhTextInputDialog.show(
                              context,
                              title: l10n.videoRenameTitle,
                              initialValue: video.title,
                              confirmLabel: l10n.applyBtn,
                              cancelLabel: l10n.cancelBtn,
                            );
                            if (nextName == null || nextName.trim().isEmpty) {
                              return;
                            }
                            final res =
                                await notifier.renameVideo(video, nextName);
                            if (context.mounted && res.ok) {
                              showOhSnackBar(
                                context,
                                res.usedAlias
                                    ? l10n.videoRenamedAlias
                                    : l10n.videoRenamedSuccess,
                              );
                            }
                          },
                          onPlayAsAudio: () async {
                            final prefs =
                                ref.read(userPreferencesProvider).value;
                            if (prefs != null && !prefs.audioSectionEnabled) {
                              await ref
                                  .read(userPreferencesProvider.notifier)
                                  .setAudioSectionEnabled(true);
                            }
                            await ref
                                .read(audioPlaybackProvider.notifier)
                                .playVideoAsAudio(video);
                            ref
                                .read(openAudioTabSignalProvider.notifier)
                                .trigger();
                            if (context.mounted) {
                              showOhSnackBar(
                                context,
                                l10n.audioPlayingVideoNotice,
                              );
                            }
                          },
                          onExtractAudio: () async {
                            showOhSnackBar(
                              context,
                              l10n.audioExtractingNotice,
                            );
                            final out =
                                await AudioExtractorService.extractFromVideo(
                              video: video,
                              bridge: ref.read(platformBridgeProvider),
                              mediaService:
                                  ref.read(mediaSourceServiceProvider),
                            );
                            if (out != null) {
                              ref
                                  .read(
                                    audioLibraryRefreshSignalProvider.notifier,
                                  )
                                  .trigger();
                              if (context.mounted) {
                                showOhSnackBar(
                                  context,
                                  l10n.audioExtractedSuccess,
                                );
                              }
                            } else if (context.mounted) {
                              showOhSnackBar(
                                context,
                                l10n.audioExtractFailed,
                              );
                            }
                          },
                          onMoveToVault: () {
                            final pinHash = ref
                                .read(userPreferencesProvider)
                                .value
                                ?.vaultPinHash;
                            if (pinHash == null || pinHash.isEmpty) {
                              showOhSnackBar(
                                context,
                                l10n.folderVaultPinRequired,
                              );
                              return;
                            }
                            notifier.addToVault(video);
                          },
                          onMoveToFolder: video.contentUri.startsWith('ph://')
                              ? null
                              : () => _openSingleMoveSheet(
                                    context,
                                    video,
                                    notifier,
                                  ),
                          onDelete: () =>
                              _openSingleDeleteDialog(context, video, notifier),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 108),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.foldersTitle,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
                if (isIos)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: accent.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(50),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onPressed: notifier.importIosFiles,
                    icon: Icon(
                      Icons.upload_file_rounded,
                      size: 16,
                      color: accent,
                    ),
                    label: Text(
                      l10n.iosImportFiles,
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            // Device Folders Section Header + New Folder pill
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.foldersDeviceSection,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: OHPalette.surfaceCard,
                    side: const BorderSide(color: OHPalette.borderHairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  onPressed: () => _showCreateFolderDialog(context, notifier),
                  icon: Icon(
                    Icons.create_new_folder_outlined,
                    size: 16,
                    color: accent,
                  ),
                  label: Text(
                    l10n.folderCreateNew,
                    style: const TextStyle(
                      color: OHPalette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (state.visibleFolders.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: OHPalette.surfaceCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.folder_rounded,
                      size: 34,
                      color: OHPalette.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.folderEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isIos ? l10n.iosFilesHint : l10n.folderEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (isIos) ...[
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OHPalette.pureWhite,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: notifier.importIosFiles,
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          l10n.iosImportFiles,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(l10n.folderViewFlat),
                      selected: !_isTreeView,
                      onSelected: (_) => setState(() => _isTreeView = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.folderViewTree),
                      selected: _isTreeView,
                      onSelected: (_) => setState(() => _isTreeView = true),
                    ),
                  ],
                ),
              ),
              if (_isTreeView)
                FolderTreeView(
                  videos: state.allUnvaultedVideos,
                  folders: state.visibleFolders,
                  onPlayVideo: (v) => notifier.openVideoPreview(v),
                  onFolderLongPress: (node) {
                    final vids = node.allVideosRecursive;
                    final summary = node.folderSummary ??
                        FolderSummary(
                          folderId: vids.firstOrNull?.folderId ?? node.fullPath,
                          folderName: node.name,
                          videoCount: node.totalVideoCount,
                          totalDurationMs: vids.fold<int>(
                            0,
                            (sum, v) => sum + v.durationMs,
                          ),
                          totalSizeBytes: node.totalSizeBytes,
                          coverUri: vids.firstOrNull?.contentUri,
                          isExcluded: false,
                          customSkipIntroSec: 0,
                        );
                    _openFolderActionsSheet(
                      context,
                      notifier,
                      summary,
                      overrideVideos: vids,
                    );
                  },
                )
              else
                ...state.visibleFolders.map(
                  (folder) {
                    final extra =
                        ref.watch(extendedMetadataProvider).folderFor(folder.folderId);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FolderRowCard(
                        folder: folder,
                        isPinned: extra.isPinned,
                        tag: extra.tag,
                        onOpen: () => notifier.selectFolder(folder),
                        onLongPress: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                        onOpenMenu: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                      ),
                    );
                  },
                ),
            ],
            if (state.excludedFolders.isNotEmpty) ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _showHidden = !_showHidden),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.hiddenFoldersTitle(state.excludedFolders.length),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: OHPalette.textSecondary,
                            ),
                      ),
                      Icon(
                        _showHidden
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: OHPalette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showHidden)
                ...state.excludedFolders.map(
                  (folder) {
                    final extra =
                        ref.watch(extendedMetadataProvider).folderFor(folder.folderId);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FolderRowCard(
                        folder: folder,
                        isPinned: extra.isPinned,
                        tag: extra.tag,
                        onOpen: () => notifier.selectFolder(folder),
                        onLongPress: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                        onOpenMenu: () => _openFolderActionsSheet(
                          context,
                          notifier,
                          folder,
                        ),
                      ),
                    );
                  },
                ),
            ],
            const SizedBox(height: 16),
            const Divider(height: 1, color: OHPalette.borderHairline),
            const SizedBox(height: 18),
            // Collections & Privacy Section — Full-Width Stacked Cards at Bottom
            Text(
              l10n.foldersQuickSpaces,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final hint = SmartLibraryHintsEngine.pickTopHint(
                  videos: state.allUnvaultedVideos,
                  folders: state.visibleFolders,
                  extMeta: ref.watch(extendedMetadataProvider),
                  dismissedIds: _dismissedHintIds,
                );
                if (hint == null) return const SizedBox.shrink();
                return SmartLibraryHintBanner(
                  hint: hint,
                  onDismiss: () => setState(() => _dismissedHintIds.add(hint.id)),
                  onAction: () {
                    if (hint.type == SmartLibraryHintType.folderPreset &&
                        hint.folder != null) {
                      _openFolderSettingsSheet(context, notifier, hint.folder!);
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StorageCleanerScreen(),
                        ),
                      );
                    }
                  },
                );
              },
            ),
            _CollectionListCard(
              icon: Icons.queue_music_rounded,
              iconColor: accent,
              iconBg: accent.withValues(alpha: 0.14),
              iconBorder: accent.withValues(alpha: 0.30),
              title: l10n.playlistsTitle,
              badges: [
                l10n.playlistsCountBadge(state.playlists.length),
                l10n.favoritesCountBadge(state.favoriteVideos.length),
              ],
              accent: accent,
              onTap: widget.onOpenPlaylists,
            ),
            const SizedBox(height: 10),
            _CollectionListCard(
              icon: Icons.cleaning_services_rounded,
              iconColor: OHPalette.emeraldMint,
              iconBg: OHPalette.emeraldMint.withValues(alpha: 0.14),
              iconBorder: OHPalette.emeraldMint.withValues(alpha: 0.30),
              title: l10n.storageCleanerTitle,
              badges: [
                Formatters.formatFileSize(
                  StorageCleanerAnalyzer.analyze(state.allUnvaultedVideos)
                      .totalReclaimableBytes,
                ),
              ],
              accent: accent,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const StorageCleanerScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _CollectionListCard(
              icon: Icons.delete_outline_rounded,
              iconColor: OHPalette.warmGold,
              iconBg: OHPalette.warmGold.withValues(alpha: 0.14),
              iconBorder: OHPalette.warmGold.withValues(alpha: 0.30),
              title: Localizations.localeOf(context).languageCode == 'ar'
                  ? 'سلة المحذوفات'
                  : 'Recycle Bin',
              badges: ['${state.trashCount}'],
              accent: accent,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RecycleBinScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _CollectionListCard(
              icon: Icons.lock_outline_rounded,
              iconColor: OHPalette.textPrimary,
              iconBg: OHPalette.surfaceElevated,
              iconBorder: OHPalette.borderHairline,
              title: l10n.vaultTitle,
              subtitle: l10n.vaultSubtitleCount(state.vaultCount),
              accent: accent,
              onTap: widget.onOpenVault,
            ),
            const SizedBox(height: 10),
            _CollectionListCard(
              icon: Icons.usb_rounded,
              iconColor: OHPalette.electricCyan,
              iconBg: OHPalette.electricCyan.withValues(alpha: 0.14),
              iconBorder: OHPalette.electricCyan.withValues(alpha: 0.30),
              title: l10n.externalStorageTitle,
              subtitle: l10n.externalStorageSubtitle,
              accent: accent,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExternalStorageBrowserScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateFolderDialog(
    BuildContext context,
    LibraryNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          l10n.folderCreateNew,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: OHPalette.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.fileOpFolderNameHint,
            hintStyle: const TextStyle(color: OHPalette.textMuted),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: OHPalette.borderHairline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(ctx).colorScheme.primary,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancelBtn,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: OHPalette.pureWhite,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(
              l10n.folderCreateNew,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final created = await notifier.createEmptyFolder(name);
    if (created != null && context.mounted) {
      notifier.selectFolder(created);
    }
  }

  Future<void> _openAddVideosSheet(
    BuildContext context,
    LibraryNotifier notifier,
    String folderId,
    String folderName,
  ) async {
    final targetDirPath = await notifier.resolveFolderDirectoryPath(
      folderId,
      folderName,
    );
    if (!context.mounted) return;
    final candidates = notifier.getMovableVideosForFolder(
      folderId,
      targetDirPath,
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: OHPalette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AddVideosToFolderSheet(
        folderName: folderName,
        candidates: candidates,
        onAddSelected: targetDirPath == null
            ? null
            : (chosen) => notifier.moveVideosToFolder(chosen, targetDirPath),
      ),
    );
  }

  Future<void> _openSingleMoveSheet(
    BuildContext context,
    VideoItem video,
    LibraryNotifier notifier,
  ) async {
    final folders = await notifier.loadTargetFolders();
    if (!context.mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: OHPalette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => MoveToFolderBottomSheet(
        folders: folders,
        onSelectFolder: (f) => notifier.moveVideosToFolder([video], f.path),
        onCreateFolderAndMove: (parent, name) =>
            notifier.createFolderAndMove([video], parent, name),
      ),
    );
  }

  void _openFolderSettingsSheet(
    BuildContext context,
    LibraryNotifier notifier,
    FolderSummary folder,
  ) {
    final l10n = AppLocalizations.of(context)!;
    FolderSettingsSheet.show(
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
        if (context.mounted && res.ok) {
          showOhSnackBar(
            context,
            res.usedAlias ? l10n.folderRenamedAlias : l10n.folderRenamedSuccess,
          );
        }
      },
      onDeleteFolder: (deleteDir) async {
        await notifier.deleteFolderWithData(
          folder,
          deleteDirectory: deleteDir,
        );
      },
    );
  }

  void _openFolderActionsSheet(
    BuildContext context,
    LibraryNotifier notifier,
    FolderSummary folder, {
    List<VideoItem>? overrideVideos,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final extra = ref.read(extendedMetadataProvider).folderFor(folder.folderId);
    FolderActionsBottomSheet.show(
      context,
      folder: folder,
      isPinned: extra.isPinned,
      tag: extra.tag,
      onAddToPlaylist: () {
        final videos =
            overrideVideos ?? notifier.folderPlaylistFor(folder.folderId);
        final uris = videos.map((v) => v.contentUri).toList();
        if (uris.isEmpty) return;
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: OHPalette.surfaceCard,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          builder: (_) => AddToPlaylistBottomSheet(
            contentUris: uris,
            suggestedNewName: folder.folderName,
            headerSubtitle:
                '${folder.folderName} · ${l10n.videosCountPlural(uris.length)}',
          ),
        );
      },
      onMoveFolder: () async {
        final sourceDirPath = await notifier.resolveFolderDirectoryPath(
          folder.folderId,
          folder.folderName,
        );
        final targetFolders = await notifier.loadTargetFolders();
        if (!context.mounted) return;
        String? parentDir;
        if (sourceDirPath != null && sourceDirPath.isNotEmpty) {
          final norm = sourceDirPath
              .replaceAll('\\', '/')
              .replaceAll(RegExp(r'/+$'), '');
          final idx = norm.lastIndexOf('/');
          if (idx > 0) {
            parentDir = norm.substring(0, idx);
          }
        }
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: OHPalette.surfaceCard,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          builder: (_) => MoveToFolderBottomSheet(
            title: l10n.folderMoveToTitle,
            subtitle: folder.folderName,
            folders: targetFolders,
            excludeSubtreePath: sourceDirPath,
            excludeExactParentPath: parentDir,
            onSelectFolder: (dest) => notifier.moveFolder(
              folder,
              dest.path,
              overrideVideos: overrideVideos,
            ),
            onCreateFolderAndMove: (parent, name) => notifier.moveFolder(
              folder,
              parent,
              createSubfolderName: name,
              overrideVideos: overrideVideos,
            ),
          ),
        );
      },
      onMoveToVault: () {
        final pinHash = ref.read(userPreferencesProvider).value?.vaultPinHash;
        if (pinHash == null || pinHash.isEmpty) {
          showOhSnackBar(
            context,
            l10n.folderVaultPinRequired,
            actionLabel: l10n.vaultSetupBtn,
            onAction: widget.onOpenVault,
          );
          return;
        }
        if (overrideVideos != null && overrideVideos.isNotEmpty) {
          final ids = overrideVideos.map((v) => v.folderId).toSet();
          for (final id in ids) {
            extNotifier.setFolderVaultLocked(id, true);
          }
        } else {
          extNotifier.setFolderVaultLocked(folder.folderId, true);
        }
        if (ref.read(libraryProvider).selectedFolderId == folder.folderId) {
          notifier.selectFolder(null);
        }
        showOhSnackBar(
          context,
          l10n.folderVaultLockedNotice,
          actionLabel: l10n.vaultTitle,
          onAction: widget.onOpenVault,
        );
      },
      onTogglePin: () =>
          extNotifier.setFolderPinned(folder.folderId, !extra.isPinned),
      onToggleHide: () => notifier.toggleFolderExcluded(folder),
      onRename: () async {
        final nextName = await OhTextInputDialog.show(
          context,
          title: l10n.folderRename,
          initialValue: folder.folderName,
          confirmLabel: l10n.applyBtn,
          cancelLabel: l10n.cancelBtn,
        );
        if (nextName == null || nextName.trim().isEmpty) return;
        final res = await notifier.renameFolder(folder, nextName);
        if (context.mounted && res.ok) {
          showOhSnackBar(
            context,
            res.usedAlias ? l10n.folderRenamedAlias : l10n.folderRenamedSuccess,
          );
        }
      },
      onOpenSettings: () => _openFolderSettingsSheet(context, notifier, folder),
      onDelete: () async {
        if (folder.videoCount == 0) {
          final confirmed = await OhConfirmDialog.show(
            context,
            title: l10n.folderDeleteTitle,
            message: l10n.folderDeleteEmptyConfirmMsg(folder.folderName),
            confirmLabel: l10n.folderDelete,
            cancelLabel: l10n.cancelBtn,
            isDanger: true,
          );
          if (!confirmed || !context.mounted) return;
          await notifier.deleteFolderWithData(
            folder,
            deleteDirectory: true,
            overrideVideos: overrideVideos,
          );
          return;
        }
        final sizeLabel = Formatters.formatFileSize(folder.totalSizeBytes);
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
        if (choice == FolderDeleteChoice.cancel || !context.mounted) return;
        await notifier.deleteFolderWithData(
          folder,
          deleteDirectory: choice == FolderDeleteChoice.deleteAll,
          overrideVideos: overrideVideos,
        );
      },
    );
  }

  void _openSingleDeleteDialog(
    BuildContext context,
    VideoItem video,
    LibraryNotifier notifier,
  ) {
    showDialog<void>(
      context: context,
      builder: (_) => DeleteVideosConfirmDialog(
        count: 1,
        onConfirm: () => notifier.deleteVideos([video]),
      ),
    );
  }
}

class _CollectionListCard extends StatelessWidget {
  const _CollectionListCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.iconBorder,
    required this.title,
    this.subtitle,
    this.badges = const [],
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final Color iconBorder;
  final String title;
  final String? subtitle;
  final List<String> badges;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: iconBorder),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 5),
                    if (badges.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final b in badges)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: OHPalette.surfaceElevated,
                                borderRadius: BorderRadius.circular(50),
                                border: Border.all(
                                  color: OHPalette.borderHairline,
                                ),
                              ),
                              child: Text(
                                b,
                                style: const TextStyle(
                                  color: OHPalette.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      )
                    else if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: OHPalette.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: OHPalette.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: OHPalette.borderHairline),
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: OHPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddVideosToFolderSheet extends StatefulWidget {
  const _AddVideosToFolderSheet({
    required this.folderName,
    required this.candidates,
    required this.onAddSelected,
  });

  final String folderName;
  final List<VideoItem> candidates;
  final ValueChanged<List<VideoItem>>? onAddSelected;

  @override
  State<_AddVideosToFolderSheet> createState() =>
      _AddVideosToFolderSheetState();
}

class _AddVideosToFolderSheetState extends State<_AddVideosToFolderSheet> {
  final Set<String> _selectedUris = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final maxH = MediaQuery.of(context).size.height * 0.72;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.folderAddVideosTitle,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.folderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: OHPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: OHPalette.borderHairline),
            if (widget.candidates.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  l10n.folderNoMovableVideos,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 13,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: widget.candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final video = widget.candidates[idx];
                    final selected = _selectedUris.contains(video.contentUri);
                    return Material(
                      color: selected
                          ? accent.withValues(alpha: 0.12)
                          : OHPalette.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected
                              ? accent.withValues(alpha: 0.65)
                              : OHPalette.borderHairline,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            if (!selected) {
                              _selectedUris.add(video.contentUri);
                            } else {
                              _selectedUris.remove(video.contentUri);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 76,
                                  height: 46,
                                  child: VideoThumbnailBox(
                                    contentUri: video.contentUri,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      video.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OHPalette.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${video.folderName} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(video.durationMs))}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OHPalette.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected ? accent : OHPalette.textMuted,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (widget.candidates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OHPalette.pureWhite,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: OHPalette.surfaceElevated,
                      disabledForegroundColor: OHPalette.textMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed:
                        _selectedUris.isEmpty || widget.onAddSelected == null
                            ? null
                            : () {
                                final chosen = widget.candidates
                                    .where(
                                      (v) =>
                                          _selectedUris.contains(v.contentUri),
                                    )
                                    .toList();
                                Navigator.pop(context);
                                widget.onAddSelected!(chosen);
                              },
                    child: Text(
                      l10n.folderAddSelectedCount(_selectedUris.length),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FolderRowCard extends StatelessWidget {
  const _FolderRowCard({
    required this.folder,
    required this.onOpen,
    required this.onLongPress,
    required this.onOpenMenu,
    this.isPinned = false,
    this.tag = FolderTag.general,
  });

  final FolderSummary folder;
  final VoidCallback onOpen;
  final VoidCallback onLongPress;
  final VoidCallback onOpenMenu;
  final bool isPinned;
  final FolderTag tag;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: OHPalette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: OHPalette.borderHairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onLongPress();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 96,
                  height: 60,
                  child: folder.coverUri == null
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0C10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: OHPalette.borderHairline,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              folderTagIcon(tag),
                              size: 26,
                              color: OHPalette.textMuted,
                            ),
                          ),
                        )
                      : VideoThumbnailBox(contentUri: folder.coverUri),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isPinned) ...[
                          Icon(
                            Icons.push_pin_rounded,
                            size: 13,
                            color: accent,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            folder.folderName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      folder.videoCount == 0
                          ? l10n.videosCountPlural(0)
                          : '${l10n.videosCountPlural(folder.videoCount)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(folder.totalDurationMs))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    if (folder.videoCount > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        Formatters.ltrIsolate(
                          Formatters.formatFileSize(folder.totalSizeBytes),
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: OHPalette.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenMenu,
                tooltip: l10n.actionMore,
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: OHPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
