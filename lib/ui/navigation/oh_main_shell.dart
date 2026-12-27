import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/active_selection_host.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/tasks/background_task_manager.dart';
import '../../data/update/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_section_screen.dart';
import '../audio/global_audio_mini_bar.dart';
import '../components/oh_dialogs.dart';
import '../components/whats_new_sheet.dart';
import '../folders/folders_screen.dart';
import '../library/file_operations_sheets.dart';
import '../library/home_library_screen.dart';
import '../library/library_notifier.dart';
import '../library/media_action_coordinator.dart';
import '../player/floating_mini_player.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';
import '../player/player_screen.dart';
import '../playlists/playlists_screen.dart';
import '../settings/action_bar_customizer_screen.dart';
import '../settings/settings_screen.dart';
import '../tasks/background_tasks_sheet.dart';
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
  bool _startupUpdateChecked = false;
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
    unawaited(_consumeColdStartIntent(bridge));
    bridge.getInitialQuickAction().then((action) {
      if (mounted && action != null && action.trim().isNotEmpty) {
        _handleQuickAction(action);
      }
    });
    _externalUriSub = bridge.events.listen((event) {
      final type = event['type'];
      if (type == 'externalUri' || type == 'externalUriQueue') {
        final payload = IncomingMediaPayload.fromMap(event);
        if (mounted && !payload.isEmpty) {
          unawaited(_handleIncomingPayload(payload));
        }
      } else if (type == 'quickAction') {
        final action = event['action'] as String?;
        if (mounted && action != null && action.trim().isNotEmpty) {
          _handleQuickAction(action);
        }
      }
    });
    // Non-blocking startup Recycle Bin 30-day expiry purge after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(libraryProvider.notifier)
            .purgeExpiredRecycleBin(sweepOrphans: true),
      );
    });
  }

  Future<void> _consumeColdStartIntent(OHPlatformBridge bridge) async {
    final payload = await bridge.getInitialExternalPayload();
    if (!mounted) return;
    if (payload != null && !payload.isEmpty) {
      await _handleIncomingPayload(payload);
      return;
    }
    // Backward-compatible fallback for older test mocks
    final uri = await bridge.getInitialExternalUri();
    if (mounted && uri != null && uri.trim().isNotEmpty) {
      await _openExternalUri(uri);
      return;
    }
    final uris = await bridge.getInitialExternalUriQueue();
    if (mounted && uris.isNotEmpty) {
      await _openExternalUriQueue(uris);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppPaused());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(audioPlaybackProvider.notifier).onAppResumed());
      unawaited(ref.read(libraryProvider.notifier).purgeExpiredRecycleBin());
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

  Future<void> _handleIncomingPayload(IncomingMediaPayload payload) async {
    if (payload.isEmpty || !mounted) return;

    final isAudioPayload = payload.mediaType.toLowerCase() == 'audio' ||
        (payload.items.isNotEmpty && payload.items.every((i) => i.isAudio));
    final isShareAction = payload.action == 'android.intent.action.SEND' ||
        payload.action == 'android.intent.action.SEND_MULTIPLE';

    if (isAudioPayload) {
      ref.read(miniPlayerProvider.notifier).close();
      final prefs = ref.read(userPreferencesProvider).value;
      if (prefs != null && !prefs.audioSectionEnabled) {
        await ref
            .read(userPreferencesProvider.notifier)
            .setAudioSectionEnabled(true);
      }
      final tracks = payload.items.isNotEmpty
          ? payload.items
              .map(
                (i) => AudioItem(
                  id: i.uri.hashCode,
                  contentUri: i.uri,
                  title: Formatters.cleanDisplayTitle(
                    i.displayName.isNotEmpty ? i.displayName : 'Audio',
                  ),
                  artist: '',
                  album: '',
                  durationMs: 0,
                  sizeBytes: i.sizeBytes,
                  formatBadge: _guessAudioBadge(i.displayName, i.mimeType),
                  mimeType: i.mimeType,
                ),
              )
              .toList()
          : payload.uris
              .map(
                (u) => AudioItem(
                  id: u.hashCode,
                  contentUri: u,
                  title: Formatters.cleanDisplayTitle(
                    payload.title.isNotEmpty
                        ? payload.title
                        : (Uri.tryParse(u)?.pathSegments.lastOrNull ?? 'Audio'),
                  ),
                  artist: '',
                  album: '',
                  durationMs: 0,
                  sizeBytes: 0,
                  formatBadge: 'AUDIO',
                ),
              )
              .toList();
      if (tracks.isEmpty || !mounted) return;
      final audioNotifier = ref.read(audioPlaybackProvider.notifier);
      await audioNotifier.playTrack(
        tracks.first,
        queue: tracks,
        startIndex: 0,
      );
      if (payload.positionMs > 0) {
        audioNotifier.seekTo(payload.positionMs);
      }
      if (!mounted) return;
      _selectTab(MainTab.audio);
      if (isShareAction && !payload.isWidgetLaunch) {
        final l10n = AppLocalizations.of(context);
        if (l10n != null) {
          showOhSnackBar(context, l10n.incomingSharedMediaNotice(tracks.length));
        }
      }
      return;
    }

    // Video payload (single or queue) — stream directly without copying
    if (payload.isQueue && payload.uris.length > 1) {
      await _openExternalUriQueue(payload.uris);
    } else if (payload.uris.isNotEmpty) {
      await _openExternalUri(
        payload.uris.first,
        titleOverride: payload.title,
      );
    }
    if (mounted && isShareAction && !payload.isWidgetLaunch) {
      final l10n = AppLocalizations.of(context);
      if (l10n != null) {
        showOhSnackBar(
          context,
          l10n.incomingSharedMediaNotice(payload.uris.length),
        );
      }
    }
  }

  static String _guessAudioBadge(String name, String mime) {
    final dot = name.lastIndexOf('.');
    if (dot >= 0 && dot < name.length - 1) {
      return name.substring(dot + 1).toUpperCase();
    }
    if (mime.contains('flac')) return 'FLAC';
    if (mime.contains('ogg')) return 'OGG';
    if (mime.contains('wav')) return 'WAV';
    if (mime.contains('aac') || mime.contains('mp4')) return 'M4A';
    return 'MP3';
  }

  Future<void> _openExternalUri(String uri, {String? titleOverride}) async {
    ref.read(audioStopSignalProvider.notifier).trigger();
    ref.read(miniPlayerProvider.notifier).close();
    final resolved =
        await ref.read(platformBridgeProvider).resolveUriDisplayName(uri);
    final rawName = (titleOverride != null && titleOverride.trim().isNotEmpty)
        ? titleOverride.trim()
        : ((resolved != null && resolved.trim().isNotEmpty)
            ? resolved
            : (Uri.tryParse(uri)?.pathSegments.lastOrNull ?? 'Video'));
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

  void _openVideoInPlayer(VideoItem video, {int? searchPositionMs}) {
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
          searchPositionMs: searchPositionMs,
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
    final shellPrefs = ref.watch(
      userPreferencesProvider.select((asyncVal) {
        final p = asyncVal.value ?? const UserPreferences();
        return (
          hasValue: asyncVal.hasValue,
          language: p.language,
          audioSectionEnabled: p.audioSectionEnabled,
          skipBackwardSeconds: p.skipBackwardSeconds,
          skipForwardSeconds: p.skipForwardSeconds,
          hasSeenOnboardingTips: p.hasSeenOnboardingTips,
          lastSeenAppVersion: p.lastSeenAppVersion,
          autoCheckUpdatesOnStartup: p.autoCheckUpdatesOnStartup,
          vaultPinHash: p.vaultPinHash,
          navBarStyle: p.navBarStyle,
        );
      }),
    );
    final colors = context.ohColors;
    final libraryState = ref.watch(libraryProvider);
    final libraryNotifier = ref.read(libraryProvider.notifier);
    final activeSelectionOverlay = ref.watch(activeSelectionHostProvider);
    final activeTasks = ref.watch(
      backgroundTaskManagerProvider.select(
        (s) => s.tasks.where((t) => t.status.isActive).toList(growable: false),
      ),
    );
    final miniController = ref.watch(miniPlayerProvider);
    final hasActiveAudioTrack = ref.watch(
      audioPlaybackProvider.select((s) => s.activeTrack != null),
    );

    // Respect autoCheckUpdatesOnStartup preference (strict offline-only when false)
    if (!kIsWeb && shellPrefs.hasValue && !_startupUpdateChecked) {
      _startupUpdateChecked = true;
      if (shellPrefs.autoCheckUpdatesOnStartup) {
        Future.microtask(() {
          if (mounted) {
            unawaited(
              ref
                  .read(appUpdateProvider.notifier)
                  .checkForUpdate(manual: false),
            );
          }
        });
      }
    }

    ref.listen<bool>(
      userPreferencesProvider.select(
        (v) => v.value?.audioSectionEnabled ?? true,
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
        final msg = MediaActionCoordinator.formatFileOpFeedback(l10n, feedback);
        showOhSnackBar(context, msg);
      }
    });

    if (shellPrefs.hasValue &&
        !shellPrefs.hasSeenOnboardingTips &&
        !_tipsDialogScheduled) {
      _tipsDialogScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showQuickTipsDialog();
      });
    } else if (shellPrefs.hasValue &&
        shellPrefs.hasSeenOnboardingTips &&
        shellPrefs.lastSeenAppVersion.isNotEmpty &&
        shellPrefs.lastSeenAppVersion != AppConstants.currentAppVersion &&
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
    final isSelectionActive =
        activeSelectionOverlay != null || libraryState.isSelectionMode;
    final showGlobalAudioMiniBar =
        hasActiveAudioTrack && !isSubScreen && !isSelectionActive;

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
        backgroundColor: colors.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: GlobalAudioMiniBarHost(
                child: switch (_activeTab) {
                  MainTab.home => HomeLibraryScreen(
                      onPlayAt: (video, time) => _openVideoInPlayer(video, searchPositionMs: time),
                      language: shellPrefs.language,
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
                      skipBackwardSeconds: shellPrefs.skipBackwardSeconds,
                      skipForwardSeconds: shellPrefs.skipForwardSeconds,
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
            ),

            // Exactly ONE bottom bar: Active Selection Overlay OR Library Selection Bar OR Navigation Dock
            if (activeSelectionOverlay != null ||
                libraryState.isSelectionMode ||
                !isSubScreen)
              Positioned(
                left: (activeSelectionOverlay == null &&
                        !libraryState.isSelectionMode &&
                        shellPrefs.navBarStyle == NavBarStyle.dockedBar)
                    ? 0
                    : 22,
                right: (activeSelectionOverlay == null &&
                        !libraryState.isSelectionMode &&
                        shellPrefs.navBarStyle == NavBarStyle.dockedBar)
                    ? 0
                    : 22,
                bottom: (activeSelectionOverlay == null &&
                        !libraryState.isSelectionMode &&
                        shellPrefs.navBarStyle == NavBarStyle.dockedBar)
                    ? 0
                    : 10,
                child: SafeArea(
                  top: false,
                  child: activeSelectionOverlay != null
                      ? activeSelectionOverlay.barBuilder(context)
                      : libraryState.isSelectionMode
                          ? SelectionBottomActionBar(
                              selectedCount: libraryState.selectedUris.length,
                              isBusy: libraryState.isFileOperationInProgress,
                              onShare: () => MediaActionCoordinator.shareVideos(
                                context,
                                ref,
                                libraryNotifier.getSelectedVideos(),
                              ),
                              onCopy: () => MediaActionCoordinator
                                  .openTransferVideosSheet(
                                context,
                                ref,
                                libraryNotifier.getSelectedVideos(),
                                isCopyMode: true,
                              ),
                              onAddToPlaylist: () {
                                final uris = libraryNotifier
                                    .getSelectedVideos()
                                    .map((v) => v.contentUri)
                                    .toList();
                                MediaActionCoordinator.openAddToPlaylistSheet(
                                  context,
                                  uris,
                                );
                              },
                              onMove: () => MediaActionCoordinator
                                  .openTransferVideosSheet(
                                context,
                                ref,
                                libraryNotifier.getSelectedVideos(),
                                isCopyMode: false,
                              ),
                              onVault: () => MediaActionCoordinator
                                  .moveSelectedToVaultGuarded(
                                context,
                                ref,
                              ),
                              onDelete: () => MediaActionCoordinator
                                  .confirmDeleteVideosToRecycleBin(
                                context,
                                ref,
                                libraryNotifier.getSelectedVideos(),
                              ),
                            )
                          : Container(
                              key: const ValueKey('shell_bottom_nav_bar'),
                              padding: EdgeInsets.symmetric(
                                horizontal: shellPrefs.navBarStyle ==
                                        NavBarStyle.dockedBar
                                    ? 12
                                    : 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: colors.glassFill,
                                borderRadius: shellPrefs.navBarStyle ==
                                        NavBarStyle.dockedBar
                                    ? null
                                    : BorderRadius.circular(30),
                                border: shellPrefs.navBarStyle ==
                                        NavBarStyle.dockedBar
                                    ? Border(
                                        top: BorderSide(
                                          color: colors.borderHairline,
                                        ),
                                      )
                                    : Border.all(color: colors.glassStroke),
                                boxShadow: shellPrefs.navBarStyle ==
                                        NavBarStyle.dockedBar
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: Theme.of(context)
                                                        .brightness ==
                                                    Brightness.dark
                                                ? 0.5
                                                : 0.12,
                                          ),
                                          blurRadius: 20,
                                          offset: const Offset(0, 8),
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
                                  if (shellPrefs.audioSectionEnabled)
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

            // Persistent Global Audio Mini-Player Banner (above bottom nav on all 4 tabs)
            AnimatedPositioned(
              duration: OHMotion.normal,
              curve: OHMotion.standard,
              left: GlobalAudioMiniBarLayout.miniBarHorizontalInset(
                shellPrefs.navBarStyle,
              ),
              right: GlobalAudioMiniBarLayout.miniBarHorizontalInset(
                shellPrefs.navBarStyle,
              ),
              bottom: GlobalAudioMiniBarLayout.miniBarBottomOffset(
                shellPrefs.navBarStyle,
              ),
              child: IgnorePointer(
                ignoring: !showGlobalAudioMiniBar,
                child: SafeArea(
                  top: false,
                  child: GlobalAudioMiniBar(
                    visible: showGlobalAudioMiniBar,
                    navBarStyle: shellPrefs.navBarStyle,
                  ),
                ),
              ),
            ),

            // Floating minimal Background Tasks pill (only when active tasks exist)
            if (activeTasks.isNotEmpty)
              AnimatedPositioned(
                key: const ValueKey('shell_background_tasks_pill'),
                duration: OHMotion.normal,
                curve: OHMotion.standard,
                left: 22,
                right: 22,
                bottom: GlobalAudioMiniBarLayout.backgroundTasksBottomOffset(
                  navBarStyle: shellPrefs.navBarStyle,
                  isAudioMiniBarVisible: showGlobalAudioMiniBar,
                  isSelectionActive: isSelectionActive,
                  isSubScreen: isSubScreen,
                ),
                child: SafeArea(
                  top: false,
                  child: Align(
                    alignment: Alignment.center,
                    child: Material(
                      color: colors.surfaceElevated,
                      elevation: 6,
                      shadowColor: Colors.black.withValues(alpha: 0.28),
                      shape: StadiumBorder(
                        side: BorderSide(color: colors.borderHairline),
                      ),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => BackgroundTasksSheet.show(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  value: activeTasks.length == 1 &&
                                          activeTasks.first.progress > 0
                                      ? activeTasks.first.progress
                                      : null,
                                  color: colors.accent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  activeTasks.length == 1
                                      ? activeTasks.first.title
                                      : '${activeTasks.length} background tasks',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.tipsTitle,
          style: TextStyle(
            color: colors.textPrimary,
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
                  style: TextStyle(
                    color: colors.textSecondary,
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
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final tint = selected ? colors.textPrimary : colors.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? colors.textPrimary.withValues(alpha: 0.12)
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

