import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_section_screen.dart';
import '../components/oh_dialogs.dart';
import '../components/whats_new_sheet.dart';
import '../folders/folders_screen.dart';
import '../library/file_operations_sheets.dart';
import '../library/home_library_screen.dart';
import '../library/library_notifier.dart';
import '../player/floating_mini_player.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';
import '../player/player_screen.dart';
import '../playlists/playlists_screen.dart';
import '../settings/action_bar_customizer_screen.dart';
import '../settings/settings_screen.dart';
import '../vault/private_vault_screen.dart';

enum MainTab { home, folders, audio, settings }

class OHMainShell extends ConsumerStatefulWidget {
  const OHMainShell({super.key});

  @override
  ConsumerState<OHMainShell> createState() => _OHMainShellState();
}

class _OHMainShellState extends ConsumerState<OHMainShell>
    with WidgetsBindingObserver {
  MainTab _activeTab = MainTab.home;
  bool _showActionBarCustomizer = false;
  bool _showPrivateVaultPlaceholder = false;
  bool _showPlaylistsScreen = false;
  bool _showQuickTipsManual = false;
  bool _tipsDialogScheduled = false;
  bool _whatsNewScheduled = false;
  int _activePlayerRoutes = 0;
  StreamSubscription<Map<String, dynamic>>? _externalUriSub;
  final ValueNotifier<List<String>> _folderTreeSegments =
      ValueNotifier<List<String>>(const []);
  DateTime? _lastBackPressAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final bridge = ref.read(platformBridgeProvider);
    bridge.getInitialExternalUri().then((uri) {
      if (mounted && uri != null && uri.trim().isNotEmpty) {
        _openExternalUri(uri);
      }
    });
    bridge.getInitialExternalUriQueue().then((uris) {
      if (mounted && uris.isNotEmpty) {
        _openExternalUriQueue(uris);
      }
    });
    bridge.getInitialQuickAction().then((action) {
      if (mounted && action != null && action.trim().isNotEmpty) {
        _handleQuickAction(action);
      }
    });
    _externalUriSub = bridge.events.listen((event) {
      final type = event['type'];
      if (type == 'externalUri') {
        final uri = event['uri'] as String?;
        if (mounted && uri != null && uri.trim().isNotEmpty) {
          _openExternalUri(uri);
        }
      } else if (type == 'externalUriQueue') {
        final raw = event['uris'];
        if (mounted && raw is List) {
          final uris = raw
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .toList();
          if (uris.isNotEmpty) {
            _openExternalUriQueue(uris);
          }
        }
      } else if (type == 'quickAction') {
        final action = event['action'] as String?;
        if (mounted && action != null && action.trim().isNotEmpty) {
          _handleQuickAction(action);
        }
      }
    });
    if (!kIsWeb) {
      Future.microtask(() {
        if (mounted) {
          unawaited(
            ref.read(appUpdateProvider.notifier).checkForUpdate(manual: false),
          );
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppPaused());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _externalUriSub?.cancel();
    _folderTreeSegments.dispose();
    super.dispose();
  }

  void _pushPlayerRoute(Widget page) {
    _activePlayerRoutes++;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page))
        .whenComplete(() {
      if (mounted && _activePlayerRoutes > 0) {
        _activePlayerRoutes--;
      }
    });
  }

  Future<void> _openExternalUri(String uri) async {
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    final resolved =
        await ref.read(platformBridgeProvider).resolveUriDisplayName(uri);
    final rawName = (resolved != null && resolved.trim().isNotEmpty)
        ? resolved
        : (Uri.tryParse(uri)?.pathSegments.lastOrNull ?? 'Video');
    final title = Formatters.cleanDisplayTitle(rawName);
    if (!mounted) return;
    if (_activePlayerRoutes > 0 && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    _pushPlayerRoute(
      PlayerScreen(
        args: PlayerLaunchArgs(
          contentUri: uri,
          title: title.isNotEmpty ? title : 'Video',
          displayName: rawName,
        ),
      ),
    );
  }

  Future<void> _openExternalUriQueue(List<String> uris) async {
    if (uris.isEmpty) return;
    if (uris.length == 1) {
      await _openExternalUri(uris.first);
      return;
    }
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    final bridge = ref.read(platformBridgeProvider);
    final items = <VideoItem>[];
    for (var i = 0; i < uris.length; i++) {
      final uri = uris[i];
      final resolved = await bridge.resolveUriDisplayName(uri);
      final rawName = (resolved != null && resolved.trim().isNotEmpty)
          ? resolved
          : (Uri.tryParse(uri)?.pathSegments.lastOrNull ?? 'Video ${i + 1}');
      final title = Formatters.cleanDisplayTitle(rawName);
      items.add(
        VideoItem(
          id: uri.hashCode,
          contentUri: uri,
          displayName: rawName,
          title: title.isNotEmpty ? title : 'Video ${i + 1}',
          folderId: 'external_queue',
          folderName: 'Open-In Queue',
          durationMs: 0,
          sizeBytes: 0,
          width: 0,
          height: 0,
          mimeType: 'video/*',
          dateAddedSec: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        ),
      );
    }
    if (!mounted) return;
    if (_activePlayerRoutes > 0 && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    _pushPlayerRoute(
      PlayerScreen(
        args: PlayerLaunchArgs(
          contentUri: items.first.contentUri,
          title: items.first.title,
          displayName: items.first.displayName,
          playlistVideos: items,
          isSequentialQueue: true,
        ),
      ),
    );
  }

  Future<void> _handleQuickAction(String action) async {
    switch (action) {
      case 'open_library':
        _selectTab(MainTab.home);
      case 'resume_last':
        final last = ref.read(libraryProvider).continueWatching.firstOrNull;
        if (last != null) {
          _openVideoInPlayer(last);
        } else {
          _selectTab(MainTab.home);
        }
      case 'open_file':
        await ref.read(libraryProvider.notifier).pickSingleFile();
      case 'open_audio':
        final prefs = ref.read(userPreferencesProvider).value;
        if (prefs != null && !prefs.audioSectionEnabled) {
          await ref
              .read(userPreferencesProvider.notifier)
              .setAudioSectionEnabled(true);
        }
        if (mounted) _selectTab(MainTab.audio);
      case 'open_vault':
        _selectTab(MainTab.folders);
        if (mounted) {
          setState(() => _showPrivateVaultPlaceholder = true);
        }
    }
  }

  void _openVideoInPlayer(VideoItem video) {
    if (_activePlayerRoutes > 0) return;
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    final siblings =
        ref.read(libraryProvider.notifier).folderPlaylistFor(video.folderId);
    _pushPlayerRoute(
      PlayerScreen(
        args: PlayerLaunchArgs(
          contentUri: video.contentUri,
          title: video.title,
          displayName: video.displayName,
          initialDurationMs: video.durationMs,
          folderId: video.folderId,
          playlistVideos: siblings,
        ),
      ),
    );
  }

  void _openVaultEntryInPlayer(VaultEntry entry) {
    if (_activePlayerRoutes > 0) return;
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    _pushPlayerRoute(
      PlayerScreen(
        args: PlayerLaunchArgs(
          contentUri: entry.contentUri,
          title: entry.title,
          initialDurationMs: entry.durationMs,
          isVaultPlayback: true,
        ),
      ),
    );
  }

  void _openLockedVideoInPlayer(VideoItem video) {
    if (_activePlayerRoutes > 0) return;
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    _pushPlayerRoute(
      PlayerScreen(
        args: PlayerLaunchArgs(
          contentUri: video.contentUri,
          title: video.title,
          displayName: video.displayName,
          initialDurationMs: video.durationMs,
          folderId: video.folderId,
          isVaultPlayback: true,
        ),
      ),
    );
  }

  void _expandMiniPlayer() {
    if (_activePlayerRoutes > 0) return;
    ref.read(audioStopSignalProvider.notifier).trigger();
    final detached = ref.read(miniPlayerProvider.notifier).detachForExpand();
    if (detached == null) return;
    _pushPlayerRoute(
      PlayerScreen(
        args: detached.args,
        existingController: detached,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final prefsAsync = ref.watch(userPreferencesProvider);
    final prefs = prefsAsync.value ?? const UserPreferences();
    final libraryState = ref.watch(libraryProvider);
    final libraryNotifier = ref.read(libraryProvider.notifier);
    final miniController = ref.watch(miniPlayerProvider);

    ref.listen<bool>(
      userPreferencesProvider.select(
        (v) => v.value?.audioSectionEnabled ?? false,
      ),
      (prev, next) {
        if (prev == true && !next) {
          ref.read(audioStopSignalProvider.notifier).trigger();
          if (_activeTab == MainTab.audio && mounted) {
            setState(() => _activeTab = MainTab.home);
          }
        }
      },
    );

    ref.listen<int>(openAudioTabSignalProvider, (_, _) {
      if (!mounted) return;
      _selectTab(MainTab.audio);
    });

    ref.listen<LibraryState>(libraryProvider, (prev, next) {
      final queueLaunch = next.pendingQueueLaunch;
      if (queueLaunch != null) {
        libraryNotifier.consumePendingQueueLaunch();
        if (_activePlayerRoutes == 0) {
          ref.read(audioStopSignalProvider.notifier).trigger();
          ref.read(miniPlayerProvider.notifier).close();
          _pushPlayerRoute(
            PlayerScreen(
              args: PlayerLaunchArgs(
                contentUri: queueLaunch.video.contentUri,
                title: queueLaunch.video.title,
                displayName: queueLaunch.video.displayName,
                initialDurationMs: queueLaunch.video.durationMs,
                folderId: queueLaunch.video.folderId,
                playlistVideos: queueLaunch.queue,
                isSequentialQueue: queueLaunch.isSequentialQueue,
              ),
            ),
          );
        }
      }

      final previewVideo = next.selectedPreviewVideo;
      if (previewVideo != null &&
          prev?.selectedPreviewVideo?.contentUri != previewVideo.contentUri) {
        libraryNotifier.dismissVideoPreview();
        _openVideoInPlayer(previewVideo);
      }

      final feedback = next.fileOpFeedback;
      if (feedback != null && feedback != prev?.fileOpFeedback) {
        libraryNotifier.clearFileOpFeedback();
        final msg = switch (feedback.type) {
          FileOpFeedbackType.folderCreated => l10n.folderCreatedSuccess,
          FileOpFeedbackType.createFolderFailed => l10n.fileOpCreateFolderFailed,
          FileOpFeedbackType.moved => feedback.succeeded == 0 &&
                  feedback.failed > 0
              ? l10n.fileOpFailed
              : (feedback.failed > 0
                  ? l10n.fileOpPartialFailure(feedback.failed)
                  : l10n.fileOpMovedSuccess(feedback.succeeded)),
          FileOpFeedbackType.deleted => feedback.succeeded == 0 &&
                  feedback.failed > 0
              ? l10n.fileOpFailed
              : (feedback.failed > 0
                  ? l10n.fileOpPartialFailure(feedback.failed)
                  : l10n.fileOpDeletedSuccess(feedback.succeeded)),
          FileOpFeedbackType.folderMoved => feedback.succeeded == 0 &&
                  feedback.failed > 0
              ? l10n.fileOpFailed
              : (feedback.failed > 0
                  ? l10n.fileOpPartialFailure(feedback.failed)
                  : l10n.folderMovedSuccess),
          FileOpFeedbackType.folderDeleted => feedback.succeeded == 0 &&
                  feedback.failed > 0
              ? l10n.fileOpFailed
              : (feedback.failed > 0
                  ? l10n.fileOpPartialFailure(feedback.failed)
                  : l10n.folderDeletedSuccess),
        };
        showOhSnackBar(context, msg);
      }
    });

    if (prefsAsync.hasValue &&
        !prefs.hasSeenOnboardingTips &&
        !_tipsDialogScheduled) {
      _tipsDialogScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showQuickTipsDialog();
      });
    } else if (prefsAsync.hasValue &&
        prefs.hasSeenOnboardingTips &&
        prefs.lastSeenAppVersion.isNotEmpty &&
        prefs.lastSeenAppVersion != AppConstants.currentAppVersion &&
        !_whatsNewScheduled) {
      _whatsNewScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        WhatsNewSheet.show(context).whenComplete(() {
          if (mounted) {
            ref
                .read(userPreferencesProvider.notifier)
                .setLastSeenAppVersion(AppConstants.currentAppVersion);
          }
        });
      });
    }

    if (_showQuickTipsManual) {
      _showQuickTipsManual = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showQuickTipsDialog();
      });
    }

    final isSubScreen = _showPrivateVaultPlaceholder ||
        _showPlaylistsScreen ||
        _showActionBarCustomizer;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (libraryState.isSelectionMode) {
          libraryNotifier.clearSelection();
        } else if (_showPrivateVaultPlaceholder) {
          setState(() => _showPrivateVaultPlaceholder = false);
        } else if (_showPlaylistsScreen) {
          if (libraryState.selectedPlaylistId != null) {
            libraryNotifier.selectPlaylist(null);
          } else {
            setState(() => _showPlaylistsScreen = false);
          }
        } else if (_showActionBarCustomizer) {
          setState(() => _showActionBarCustomizer = false);
        } else if (_activeTab == MainTab.home && libraryState.isSearchActive) {
          libraryNotifier.toggleSearch(false);
        } else if (_activeTab == MainTab.folders &&
            libraryState.selectedFolderId != null) {
          libraryNotifier.selectFolder(null);
        } else if (_activeTab == MainTab.folders &&
            _folderTreeSegments.value.isNotEmpty) {
          final segs = _folderTreeSegments.value;
          _folderTreeSegments.value = segs.sublist(0, segs.length - 1);
        } else if (_activeTab != MainTab.home) {
          _selectTab(MainTab.home);
        } else {
          final now = DateTime.now();
          if (_lastBackPressAt != null &&
              now.difference(_lastBackPressAt!) < const Duration(seconds: 2)) {
            _lastBackPressAt = null;
            SystemNavigator.pop();
          } else {
            _lastBackPressAt = now;
            showOhSnackBar(context, l10n.pressBackAgainToExit);
          }
        }
      },
      child: Scaffold(
        backgroundColor: OHPalette.trueBlack,
        body: Stack(
          children: [
            Positioned.fill(
              child: switch (_activeTab) {
                MainTab.home => HomeLibraryScreen(
                    language: prefs.language,
                    onToggleLanguage: (lang) =>
                        ref.read(userPreferencesProvider.notifier).setLanguage(lang),
                    onOpenFolderFromSearch: (folder) {
                      libraryNotifier.selectFolder(folder);
                      setState(() {
                        _activeTab = MainTab.folders;
                        _showPrivateVaultPlaceholder = false;
                        _showPlaylistsScreen = false;
                      });
                    },
                    onOpenPlaylistFromSearch: (playlist) {
                      libraryNotifier.selectPlaylist(playlist.id);
                      setState(() {
                        _activeTab = MainTab.folders;
                        _showPrivateVaultPlaceholder = false;
                        _showPlaylistsScreen = true;
                      });
                    },
                  ),
                MainTab.folders => _showPrivateVaultPlaceholder
                    ? PrivateVaultScreen(
                        entries: libraryState.vaultEntries,
                        lockedFolders: libraryState.lockedVaultFolders,
                        lockedFolderVideos:
                            libraryState.lockedVaultFolderVideos,
                        onPlayEntry: _openVaultEntryInPlayer,
                        onPlayLockedVideo: _openLockedVideoInPlayer,
                        onRemoveEntry: libraryNotifier.removeFromVault,
                        onUnlockFolder: (folder) {
                          ref
                              .read(extendedMetadataProvider.notifier)
                              .setFolderVaultLocked(folder.folderId, false);
                          showOhSnackBar(context, l10n.folderVaultUnlockedNotice);
                        },
                        onBack: () =>
                            setState(() => _showPrivateVaultPlaceholder = false),
                      )
                    : _showPlaylistsScreen
                        ? PlaylistsScreen(
                            onBack: () {
                              libraryNotifier.selectPlaylist(null);
                              setState(() => _showPlaylistsScreen = false);
                            },
                          )
                        : FoldersScreen(
                            folderTreeSegments: _folderTreeSegments,
                            onOpenVault: () => setState(
                              () => _showPrivateVaultPlaceholder = true,
                            ),
                            onOpenPlaylists: () =>
                                setState(() => _showPlaylistsScreen = true),
                          ),
                MainTab.audio => AudioSectionScreen(
                    skipBackwardSeconds: prefs.skipBackwardSeconds,
                    skipForwardSeconds: prefs.skipForwardSeconds,
                  ),
                MainTab.settings => _showActionBarCustomizer
                    ? ActionBarCustomizerScreen(
                        onBack: () =>
                            setState(() => _showActionBarCustomizer = false),
                      )
                    : SettingsScreen(
                        onOpenActionBarCustomizer: () =>
                            setState(() => _showActionBarCustomizer = true),
                        onShowQuickTips: () =>
                            setState(() => _showQuickTipsManual = true),
                      ),
              },
            ),

            // Floating Glass Pill Bottom Dock (or Selection Action Bar)
            if (!isSubScreen || libraryState.isSelectionMode)
              Positioned(
              left: 22,
              right: 22,
              bottom: 10,
              child: SafeArea(
                top: false,
                child: libraryState.isSelectionMode
                    ? SelectionBottomActionBar(
                        isBusy: libraryState.isFileOperationInProgress,
                        onAddToPlaylist: () {
                          final uris = libraryNotifier
                              .getSelectedVideos()
                              .map((v) => v.contentUri)
                              .toList();
                          if (uris.isEmpty) return;
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: OHPalette.surfaceCard,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(22),
                              ),
                            ),
                            builder: (_) =>
                                AddToPlaylistBottomSheet(contentUris: uris),
                          );
                        },
                        onMove: () => _openBatchMoveSheet(libraryNotifier),
                        onVault: () {
                          if ((prefs.vaultPinHash ?? '').isEmpty) {
                            showOhSnackBar(
                              context,
                              l10n.folderVaultPinRequired,
                            );
                            return;
                          }
                          libraryNotifier.moveSelectedToVault();
                        },
                        onDelete: () => _openBatchDeleteDialog(
                          libraryState.selectedUris.length,
                          libraryNotifier,
                        ),
                      )
                    : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: OHPalette.glassFill,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: OHPalette.glassStroke),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x80000000),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _DockTabItem(
                          selected: _activeTab == MainTab.home,
                          icon: Icons.home_rounded,
                          label: l10n.navHome,
                          onTap: () => _selectTab(MainTab.home),
                        ),
                      ),
                      Expanded(
                        child: _DockTabItem(
                          selected: _activeTab == MainTab.folders,
                          icon: Icons.folder_rounded,
                          label: l10n.navFolders,
                          onTap: () => _selectTab(MainTab.folders),
                        ),
                      ),
                      if (prefs.audioSectionEnabled)
                        Expanded(
                          child: _DockTabItem(
                            selected: _activeTab == MainTab.audio,
                            icon: Icons.headphones_rounded,
                            label: l10n.navAudio,
                            onTap: () => _selectTab(MainTab.audio),
                          ),
                        ),
                      Expanded(
                        child: _DockTabItem(
                          selected: _activeTab == MainTab.settings,
                          icon: Icons.settings_rounded,
                          label: l10n.navSettings,
                          onTap: () => _selectTab(MainTab.settings),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Draggable Floating Mini-Player (PiP fallback)
            if (miniController != null)
              FloatingMiniPlayer(
                controller: miniController,
                onExpand: _expandMiniPlayer,
                onClose: () => ref.read(miniPlayerProvider.notifier).close(),
                onBeforeResume: () =>
                    ref.read(audioStopSignalProvider.notifier).trigger(),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBatchMoveSheet(LibraryNotifier notifier) async {
    final folders = await notifier.loadTargetFolders();
    if (!mounted) return;
    final selected = notifier.getSelectedVideos();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: OHPalette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => MoveToFolderBottomSheet(
        folders: folders,
        onSelectFolder: (f) => notifier.moveVideosToFolder(selected, f.path),
        onCreateFolderAndMove: (parent, name) =>
            notifier.createFolderAndMove(selected, parent, name),
      ),
    );
  }

  void _openBatchDeleteDialog(int count, LibraryNotifier notifier) {
    final selected = notifier.getSelectedVideos();
    showDialog<void>(
      context: context,
      builder: (_) => DeleteVideosConfirmDialog(
        count: count,
        onConfirm: () => notifier.deleteVideos(selected),
      ),
    );
  }

  void _selectTab(MainTab tab) {
    final notifier = ref.read(libraryProvider.notifier);
    notifier.clearSelection();
    _lastBackPressAt = null;
    if (tab != MainTab.folders) {
      notifier.selectFolder(null);
      notifier.selectPlaylist(null);
      _folderTreeSegments.value = const [];
    }
    setState(() {
      _activeTab = tab;
      if (tab != MainTab.settings) _showActionBarCustomizer = false;
      if (tab != MainTab.folders) {
        _showPrivateVaultPlaceholder = false;
        _showPlaylistsScreen = false;
      }
    });
  }

  void _showQuickTipsDialog() {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OHPalette.surfaceCard,
        title: Text(
          l10n.tipsTitle,
          style: const TextStyle(
            color: OHPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final tip in [l10n.tips1, l10n.tips2, l10n.tips3, l10n.tips4])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '• $tip',
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
            },
            child: Text(
              l10n.tipsGotIt,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(() {
      if (mounted) {
        final prefsNotifier = ref.read(userPreferencesProvider.notifier);
        prefsNotifier.setHasSeenOnboardingTips(true);
        final currentVer =
            ref.read(userPreferencesProvider).value?.lastSeenAppVersion ?? '';
        if (currentVer.isEmpty) {
          prefsNotifier.setLastSeenAppVersion(AppConstants.currentAppVersion);
        }
      }
    });
  }
}

class _DockTabItem extends StatelessWidget {
  const _DockTabItem({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final tint = selected ? OHPalette.pureWhite : OHPalette.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? OHPalette.pureWhite.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: selected ? accent : tint),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: tint,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

