import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/file_reference_migrator.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../audio/audio_playback_notifier.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_shared_widgets.dart';
import '../library/file_operations_sheets.dart';
import '../library/media_info_sheet.dart';
import '../player/mini_player_controller.dart';
import '../player/player_controller.dart';
import '../player/player_screen.dart';

@immutable
class _BrowserLocation {
  const _BrowserLocation({
    required this.name,
    required this.dirPath,
    this.treeUri,
    this.documentId,
    this.volumeUuid = '',
  });

  final String name;
  final String dirPath;
  final String? treeUri;
  final String? documentId;
  final String volumeUuid;
}

/// Full-featured External Storage & SAF browser supporting USB Flash/OTG,
/// SD Cards, External HDD/SSD, and MTP connected phones with live mount/unmount
/// monitoring, zero-copy streaming playback, full file/folder management,
/// 30-day Recycle Bin deletion, sorting, search, and multi-selection.
class ExternalStorageBrowserScreen extends ConsumerStatefulWidget {
  const ExternalStorageBrowserScreen({
    super.key,
    this.onPlayVideo,
    this.onPlayAudio,
  });

  /// Optional test/host hook overriding default [PlayerScreen] navigation.
  final void Function(VideoItem video, List<VideoItem> queue)? onPlayVideo;

  /// Optional test/host hook overriding default [AudioPlaybackNotifier] launch.
  final void Function(AudioItem audio, List<AudioItem> queue)? onPlayAudio;

  @override
  ConsumerState<ExternalStorageBrowserScreen> createState() =>
      _ExternalStorageBrowserScreenState();
}

class _ExternalStorageBrowserScreenState
    extends ConsumerState<ExternalStorageBrowserScreen> {
  final SelectionController _selection = SelectionController();
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _isBusy = false;
  String? _directoryError;
  String? _activeOpId;

  List<StorageVolumeInfo> _volumes = const [];
  List<SafTreeGrantInfo> _persistedGrants = const [];
  List<DirectoryEntryInfo> _entries = const [];
  Map<String, int> _durationMsByUri = const {};
  final List<_BrowserLocation> _pathStack = [];
  final List<_BrowserLocation> _forwardStack = [];

  MediaSortConfig _sortConfig = const MediaSortConfig(
    field: MediaSortField.name,
    direction: SortDirection.asc,
  );
  bool _searchVisible = false;
  String _searchQuery = '';

  StreamSubscription<StorageVolumeEvent>? _volumeSub;

  OHPlatformBridge get _bridge => ref.read(platformBridgeProvider);
  OHDataStore get _store => ref.read(dataStoreProvider);

  @override
  void initState() {
    super.initState();
    _loadVolumes();
    _volumeSub = _bridge.storageVolumeEvents.listen(_handleStorageVolumeEvent);
  }

  @override
  void dispose() {
    _volumeSub?.cancel();
    _selection.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _handleStorageVolumeEvent(StorageVolumeEvent evt) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;

    if (evt.isDisconnected) {
      final browsingDisconnected = _isBrowsingVolume(evt);
      if (browsingDisconnected) {
        if (_activeOpId != null) {
          _bridge.cancelFileOperation(opId: _activeOpId);
          _activeOpId = null;
        }
        _selection.exit();
        setState(() {
          _pathStack.clear();
          _forwardStack.clear();
          _entries = const [];
          _directoryError = null;
          _isBusy = false;
        });
      }
      showOhSnackBar(
        context,
        l10n.extStorageDisconnectedBanner,
        icon: Icons.usb_off_rounded,
      );
      _loadVolumes(preserveLocation: !browsingDisconnected);
      return;
    }

    if (evt.isMounted) {
      showOhSnackBar(
        context,
        l10n.extStorageReconnectedBanner,
        icon: Icons.usb_rounded,
      );
      _loadVolumes(preserveLocation: _pathStack.isNotEmpty);
      return;
    }

    _loadVolumes(preserveLocation: _pathStack.isNotEmpty);
  }

  bool _isBrowsingVolume(StorageVolumeEvent evt) {
    if (_pathStack.isEmpty) return false;
    final current = _pathStack.last;
    final rootLoc = _pathStack.first;
    final evtUuid = evt.uuid.trim().toLowerCase();
    final evtPath = evt.path.trim().toLowerCase();

    if (evtUuid.isNotEmpty &&
        (current.volumeUuid.toLowerCase() == evtUuid ||
            rootLoc.volumeUuid.toLowerCase() == evtUuid ||
            (current.treeUri?.toLowerCase().contains(evtUuid) ?? false))) {
      return true;
    }
    if (evtPath.isNotEmpty &&
        (current.dirPath.toLowerCase().startsWith(evtPath) ||
            rootLoc.dirPath.toLowerCase().startsWith(evtPath))) {
      return true;
    }
    // If event carries no specific path/uuid, treat any removable external
    // browsing session as affected so we fail safely back to volume list.
    return evtUuid.isEmpty && evtPath.isEmpty;
  }

  Future<void> _loadVolumes({bool preserveLocation = false}) async {
    if (!preserveLocation) {
      setState(() {
        _loading = true;
        _directoryError = null;
      });
    }
    try {
      final volumes = await _bridge.getExternalStorageVolumesTyped();
      if (!mounted) return;
      setState(() {
        _volumes = volumes;
        if (!preserveLocation) {
          _pathStack.clear();
          _forwardStack.clear();
          _entries = const [];
          _selection.exit();
          _loading = false;
        }
      });

      // Load persisted SAF grants and SQLite grant history without blocking
      // initial volume rendering.
      unawaited(_loadPersistedGrants());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _loadPersistedGrants() async {
    try {
      final nativeGrants = await _bridge.listPersistedSafTrees();
      final grantsByUri = <String, SafTreeGrantInfo>{
        for (final g in nativeGrants) g.treeUri: g,
      };
      if (!mounted) return;
      if (grantsByUri.isNotEmpty || _persistedGrants.isNotEmpty) {
        setState(() {
          _persistedGrants = grantsByUri.values.toList();
        });
      }

      List<ExternalStorageGrant> dbGrants = const [];
      try {
        dbGrants = await _store.getAllExternalStorageGrants();
      } catch (_) {}
      if (!mounted || dbGrants.isEmpty) return;
      var added = false;
      for (final dbG in dbGrants) {
        if (!grantsByUri.containsKey(dbG.treeUri)) {
          grantsByUri[dbG.treeUri] = SafTreeGrantInfo(
            treeUri: dbG.treeUri,
            uuid: dbG.volumeUuid,
            displayName: dbG.displayName,
            isAccessible: false,
            storageType: dbG.storageType,
            totalBytes: dbG.totalBytes,
            availableBytes: dbG.availableBytes,
          );
          added = true;
        }
      }
      if (added && mounted) {
        setState(() {
          _persistedGrants = grantsByUri.values.toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _openLocation(
    _BrowserLocation location, {
    bool push = true,
    bool clearForward = true,
  }) async {
    _selection.exit();
    setState(() {
      _loading = true;
      _directoryError = null;
    });
    try {
      List<DirectoryEntryInfo> items = await _bridge
          .browseDirectoryEnhanced(
            dirPath: location.dirPath,
            treeUri: location.treeUri,
            parentDocumentId: location.documentId,
          )
          .timeout(
            const Duration(seconds: 4),
            onTimeout: () => const [],
          );
      // Backward compatibility for test bridges that only override legacy
      // `browseDirectory(path)` without overriding `browseDirectoryEnhanced`.
      if (items.isEmpty &&
          location.dirPath.isNotEmpty &&
          (location.treeUri == null || location.treeUri!.isEmpty)) {
        final legacyRaw = await _bridge.browseDirectory(location.dirPath);
        if (legacyRaw.isNotEmpty) {
          items = legacyRaw.map(DirectoryEntryInfo.fromMap).toList();
        }
      }
      if (!mounted) return;
      setState(() {
        if (push) {
          _pathStack.add(location);
          if (clearForward) _forwardStack.clear();
        }
        _entries = items;
        _loading = false;
      });
      unawaited(_loadHistoryDurations());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (push) {
          _pathStack.add(location);
          if (clearForward) _forwardStack.clear();
        }
        _entries = const [];
        _directoryError = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openVolume(StorageVolumeInfo vol) async {
    if (vol.isMtp || (vol.requiresSafGrant && !vol.hasSafAccess)) {
      await _requestSafGrant(volumeUuid: vol.uuid.isEmpty ? null : vol.uuid);
      return;
    }
    final treeUri = vol.treeUri.trim().isNotEmpty ? vol.treeUri.trim() : null;
    await _openLocation(
      _BrowserLocation(
        name: vol.name,
        dirPath: vol.path,
        treeUri: treeUri,
        volumeUuid: vol.uuid,
      ),
    );
  }

  Future<void> _openGrant(SafTreeGrantInfo grant) async {
    final l10n = AppLocalizations.of(context)!;
    if (!grant.isAccessible) {
      final regrant = await OhConfirmDialog.show(
        context,
        title: grant.displayName,
        message: l10n.recycleBinPermissionExpired,
        confirmLabel: l10n.extStorageConnectBtn,
        cancelLabel: l10n.cancelBtn,
      );
      if (regrant && mounted) {
        await _requestSafGrant(
          volumeUuid: grant.uuid.isEmpty ? null : grant.uuid,
        );
      }
      return;
    }
    await _openLocation(
      _BrowserLocation(
        name: grant.displayName,
        dirPath: '',
        treeUri: grant.treeUri,
        volumeUuid: grant.uuid,
      ),
    );
  }

  Future<void> _requestSafGrant({String? volumeUuid}) async {
    final l10n = AppLocalizations.of(context)!;
    final granted = await _bridge.requestSafTreeAccess(volumeUuid: volumeUuid);
    if (!mounted) return;
    if (granted == null || granted.treeUri.isEmpty) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      await _store.upsertExternalStorageGrant(
        ExternalStorageGrantsCompanion.insert(
          treeUri: granted.treeUri,
          volumeUuid: Value(granted.uuid),
          displayName: granted.displayName,
          storageType: Value(granted.storageType),
          totalBytes: Value(granted.totalBytes),
          availableBytes: Value(granted.availableBytes),
          lastConnectedAt: now,
          createdAt: now,
        ),
      );
    } catch (_) {}
    if (!mounted) return;
    showOhSnackBar(context, l10n.extStorageReconnectedBanner);
    await _loadVolumes();
    if (!mounted) return;
    await _openLocation(
      _BrowserLocation(
        name: granted.displayName,
        dirPath: '',
        treeUri: granted.treeUri,
        volumeUuid: granted.uuid,
      ),
    );
  }

  Future<void> _removeGrant(SafTreeGrantInfo grant) async {
    await _bridge.releaseSafTreeAccess(grant.treeUri);
    try {
      await _store.deleteExternalStorageGrant(grant.treeUri);
    } catch (_) {}
    if (mounted) {
      await _loadVolumes();
    }
  }

  Future<void> _pickZeroCopyExternalFile() async {
    final picked = await _bridge.pickDocumentZeroCopy(allowMultiple: true);
    if (picked.isEmpty || !mounted) return;

    final audioItems = <AudioItem>[];
    final videoItems = <VideoItem>[];
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    for (final info in picked) {
      if (info.isAudio) {
        audioItems.add(
          AudioItem(
            id: info.uri.hashCode,
            contentUri: info.uri,
            title: Formatters.cleanDisplayTitle(info.displayName),
            artist: '',
            album: '',
            durationMs: 0,
            sizeBytes: info.sizeBytes,
            formatBadge: _extUpper(info.displayName, fallback: 'AUDIO'),
            folderName: 'External',
            mimeType: info.mimeType,
          ),
        );
      } else {
        videoItems.add(
          VideoItem(
            id: info.uri.hashCode,
            contentUri: info.uri,
            displayName: info.displayName,
            title: Formatters.cleanDisplayTitle(info.displayName),
            folderId: 'external_saf',
            folderName: 'External',
            durationMs: 0,
            sizeBytes: info.sizeBytes,
            width: 0,
            height: 0,
            mimeType: info.mimeType,
            dateAddedSec: nowSec,
          ),
        );
      }
    }

    if (videoItems.isNotEmpty) {
      await _launchVideo(videoItems.first, videoItems);
    } else if (audioItems.isNotEmpty) {
      await _launchAudio(audioItems.first, audioItems);
    }
  }

  void _navigateUp() {
    if (_selection.isSelectionMode) {
      _selection.exit();
      return;
    }
    if (_searchVisible) {
      setState(() {
        _searchVisible = false;
        _searchCtrl.clear();
        _searchQuery = '';
      });
      return;
    }
    if (_pathStack.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    final popped = _pathStack.removeLast();
    _forwardStack.add(popped);
    if (_pathStack.isEmpty) {
      _loadVolumes();
    } else {
      _openLocation(_pathStack.last, push: false, clearForward: false);
    }
  }

  void _navigateForward() {
    if (_forwardStack.isEmpty) return;
    final next = _forwardStack.removeLast();
    _openLocation(next, push: true, clearForward: false);
  }

  void _jumpToBreadcrumb(int stackIndex) {
    if (stackIndex < 0) {
      _forwardStack.clear();
      _loadVolumes();
      return;
    }
    if (stackIndex >= _pathStack.length - 1) return;
    _pathStack.removeRange(stackIndex + 1, _pathStack.length);
    _forwardStack.clear();
    _openLocation(_pathStack.last, push: false, clearForward: false);
  }

  String _extUpper(String name, {String fallback = 'MEDIA'}) {
    final dot = name.lastIndexOf('.');
    if (dot > 0 && dot < name.length - 1) {
      return name.substring(dot + 1).toUpperCase();
    }
    return fallback;
  }

  String _entryId(DirectoryEntryInfo entry) {
    if (entry.contentUri.isNotEmpty) return entry.contentUri;
    if (entry.path.isNotEmpty) return entry.path;
    return '${entry.treeUri}:${entry.documentId}:${entry.name}';
  }

  bool _isVideoEntry(DirectoryEntryInfo entry) {
    if (entry.isDirectory) return false;
    if (entry.isVideo) return true;
    if (entry.isAudio) return false;
    final ext = _extUpper(entry.name, fallback: '');
    return VideoItem.knownExtensions.contains(ext) ||
        entry.mimeType.toLowerCase().startsWith('video/');
  }

  bool _isAudioEntry(DirectoryEntryInfo entry) {
    if (entry.isDirectory) return false;
    if (entry.isAudio) return true;
    final mime = entry.mimeType.toLowerCase();
    if (mime.startsWith('audio/')) return true;
    final ext = _extUpper(entry.name, fallback: '');
    const audioExts = {
      'MP3', 'M4A', 'AAC', 'FLAC', 'WAV', 'OGG', 'OPUS', 'WMA', 'MKA',
      'AIFF', 'AIF', 'AC3', 'DTS', 'ALAC', 'AMR', 'MID', 'MIDI', 'MP2', 'APE',
    };
    return audioExts.contains(ext);
  }

  VideoItem _toVideoItem(DirectoryEntryInfo entry) {
    final folderName = _pathStack.isNotEmpty ? _pathStack.last.name : 'External';
    final uri = entry.contentUri.isNotEmpty
        ? entry.contentUri
        : (entry.path.isNotEmpty ? Uri.file(entry.path).toString() : '');
    return VideoItem(
      id: uri.hashCode,
      contentUri: uri,
      displayName: entry.name,
      title: Formatters.cleanDisplayTitle(entry.name),
      folderId: _pathStack.isNotEmpty ? _pathStack.last.dirPath : 'external',
      folderName: folderName,
      durationMs: 0,
      sizeBytes: entry.sizeBytes,
      width: 0,
      height: 0,
      mimeType: entry.mimeType,
      dateAddedSec: entry.modifiedAtSec,
      dateModifiedSec: entry.modifiedAtSec,
      dateCreatedSec: entry.createdAtSec,
      storageVolumeId:
          _pathStack.isNotEmpty ? _pathStack.last.volumeUuid : 'external',
      filePath: entry.path,
    );
  }

  AudioItem _toAudioItem(DirectoryEntryInfo entry) {
    final folderName = _pathStack.isNotEmpty ? _pathStack.last.name : 'External';
    final uri = entry.contentUri.isNotEmpty
        ? entry.contentUri
        : (entry.path.isNotEmpty ? Uri.file(entry.path).toString() : '');
    return AudioItem(
      id: uri.hashCode,
      contentUri: uri,
      title: Formatters.cleanDisplayTitle(entry.name),
      artist: '',
      album: folderName,
      durationMs: 0,
      sizeBytes: entry.sizeBytes,
      formatBadge: _extUpper(entry.name, fallback: 'AUDIO'),
      filePath: entry.path,
      folderId: _pathStack.isNotEmpty ? _pathStack.last.dirPath : 'external',
      folderName: folderName,
      dateAddedSec: entry.modifiedAtSec,
      dateModifiedSec: entry.modifiedAtSec,
      mimeType: entry.mimeType,
    );
  }

  Future<void> _launchVideo(VideoItem video, List<VideoItem> queue) async {
    if (widget.onPlayVideo != null) {
      widget.onPlayVideo!(video, queue);
      return;
    }
    try {
      await ref.read(audioPlaybackProvider.notifier).stopAndClear();
    } catch (_) {}
    try {
      ref.read(miniPlayerProvider.notifier).close();
    } catch (_) {}
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          args: PlayerLaunchArgs(
            contentUri: video.contentUri,
            title: video.title,
            displayName: video.displayName,
            folderId: video.folderId,
            folderName: video.folderName,
            playlistVideos: queue.length > 1 ? queue : const [],
            isSequentialQueue: queue.length > 1,
          ),
        ),
      ),
    );
  }

  Future<void> _launchAudio(AudioItem audio, List<AudioItem> queue) async {
    if (widget.onPlayAudio != null) {
      widget.onPlayAudio!(audio, queue);
      return;
    }
    final startIdx = queue.indexWhere((a) => a.contentUri == audio.contentUri);
    await ref.read(audioPlaybackProvider.notifier).playTrack(
          audio,
          queue: queue.isNotEmpty ? queue : [audio],
          startIndex: startIdx >= 0 ? startIdx : 0,
        );
  }

  void _openEntry(DirectoryEntryInfo entry, List<DirectoryEntryInfo> visible) {
    if (entry.isDirectory) {
      final parentLoc = _pathStack.isNotEmpty ? _pathStack.last : null;
      _openLocation(
        _BrowserLocation(
          name: entry.name,
          dirPath: entry.path,
          treeUri: entry.treeUri.isNotEmpty
              ? entry.treeUri
              : parentLoc?.treeUri,
          documentId:
              entry.documentId.isNotEmpty ? entry.documentId : null,
          volumeUuid: parentLoc?.volumeUuid ?? '',
        ),
      );
      return;
    }
    if (_isAudioEntry(entry)) {
      final siblingAudios =
          visible.where(_isAudioEntry).map(_toAudioItem).toList();
      _launchAudio(_toAudioItem(entry), siblingAudios);
      return;
    }
    final siblingVideos =
        visible.where(_isVideoEntry).map(_toVideoItem).toList();
    final target = _toVideoItem(entry);
    final queue = siblingVideos.isNotEmpty ? siblingVideos : [target];
    _launchVideo(target, queue);
  }

  List<DirectoryEntryInfo> _sortedFilteredEntries() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _entries.where((e) {
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q);
    }).toList();

    final dirMult = _sortConfig.direction == SortDirection.asc ? 1 : -1;

    filtered.sort((a, b) {
      // Directories stay grouped cleanly above files.
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      final cmp = switch (_sortConfig.field) {
        MediaSortField.name =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        MediaSortField.dateCreated =>
          (a.createdAtSec > 0 ? a.createdAtSec : a.modifiedAtSec).compareTo(
            b.createdAtSec > 0 ? b.createdAtSec : b.modifiedAtSec,
          ),
        MediaSortField.dateModified ||
        MediaSortField.dateAdded ||
        MediaSortField.recentlyPlayed =>
          a.modifiedAtSec.compareTo(b.modifiedAtSec),
        MediaSortField.size => a.sizeBytes.compareTo(b.sizeBytes),
        MediaSortField.mediaType => _extUpper(a.name).compareTo(_extUpper(b.name)),
        MediaSortField.duration => _compareDuration(a, b),
      };
      if (cmp != 0) return cmp * dirMult;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return filtered;
  }

  Future<void> _loadHistoryDurations() async {
    try {
      final history = await _store.getRecentMediaHistory(limit: 200);
      if (!mounted || history.isEmpty) return;
      final map = <String, int>{};
      for (final h in history) {
        if (h.durationMs > 0) {
          map[h.contentUri] = h.durationMs;
        }
      }
      if (map.isNotEmpty && mounted) {
        setState(() => _durationMsByUri = map);
      }
    } catch (_) {}
  }

  int _compareDuration(DirectoryEntryInfo a, DirectoryEntryInfo b) {
    final durA = _durationMsByUri[a.contentUri] ?? 0;
    final durB = _durationMsByUri[b.contentUri] ?? 0;
    if (durA > 0 || durB > 0) {
      final cmp = durA.compareTo(durB);
      if (cmp != 0) return cmp;
    }
    return a.sizeBytes.compareTo(b.sizeBytes);
  }

  // --- File & Folder Operations inside External Storage ---

  Future<void> _refreshCurrentDirectory() async {
    if (_pathStack.isEmpty) {
      await _loadVolumes();
      return;
    }
    await _openLocation(_pathStack.last, push: false, clearForward: false);
  }

  Future<void> _createFolderHere() async {
    if (_pathStack.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.fileOpCreateFolder,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      hintText: l10n.fileOpFolderNameHint,
    );
    if (name == null || !mounted) return;
    final clean = VideoFileOperationMath.sanitizeFolderName(name);
    if (clean.isEmpty) return;

    final loc = _pathStack.last;
    setState(() => _isBusy = true);
    try {
      final res = await _bridge.createFolder(
        parentPath: loc.dirPath,
        folderName: clean,
        parentTreeUri: loc.treeUri,
        parentDocumentId: loc.documentId,
      );
      if (!mounted) return;
      if (res.success) {
        showOhSnackBar(context, l10n.folderCreatedSuccess);
        await _refreshCurrentDirectory();
      } else {
        showOhSnackBar(
          context,
          res.errorMessage ?? l10n.fileOpCreateFolderFailed,
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _renameEntry(DirectoryEntryInfo entry) async {
    final l10n = AppLocalizations.of(context)!;
    final newName = await OhTextInputDialog.show(
      context,
      title: entry.isDirectory ? l10n.folderRename : l10n.videoRenameTitle,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      initialValue: entry.name,
    );
    if (newName == null || !mounted) return;
    final clean = VideoFileOperationMath.sanitizeFolderName(newName);
    if (clean.isEmpty || clean == entry.name) return;

    final loc = _pathStack.isNotEmpty ? _pathStack.last : null;
    setState(() => _isBusy = true);
    try {
      final NativeRenameResult res;
      if (entry.isDirectory) {
        res = await _bridge.renameFolderV2(
          folderPath: entry.path,
          newFolderName: clean,
          treeUri: entry.treeUri.isNotEmpty ? entry.treeUri : loc?.treeUri,
          folderDocumentUri:
              entry.contentUri.isNotEmpty ? entry.contentUri : null,
        );
      } else {
        res = await _bridge.renameFile(
          contentUri: entry.contentUri,
          filePath: entry.path.isNotEmpty ? entry.path : null,
          newDisplayName: clean,
          treeUri: entry.treeUri.isNotEmpty ? entry.treeUri : loc?.treeUri,
        );
      }
      if (!mounted) return;
      if (res.success) {
        showOhSnackBar(
          context,
          entry.isDirectory
              ? l10n.folderRenamedSuccess
              : l10n.videoRenamedSuccess,
        );
        await _refreshCurrentDirectory();
      } else {
        showOhSnackBar(
          context,
          res.errorMessage ?? l10n.fileOpFailed,
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _transferEntries(
    List<DirectoryEntryInfo> targets, {
    required bool isCopy,
  }) async {
    if (targets.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final blockedSubtrees = targets
        .where((e) => e.isDirectory && e.path.isNotEmpty)
        .map((e) => e.path)
        .toList();

    final pickerVolumes = <StorageVolumeInfo>[
      if (!_volumes.any((v) => v.isPrimary))
        StorageVolumeInfo(
          name: l10n.internalStorageLabel,
          path: '/storage/emulated/0',
          isPrimary: true,
          isRemovable: false,
          storageType: 'internal',
        ),
      ..._volumes,
    ];

    TargetFolderOption? destination;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoveToFolderBottomSheet(
        folders: const [],
        isCopyMode: isCopy,
        excludedSubtreePaths: blockedSubtrees,
        storageVolumes: pickerVolumes,
        loadChildren: (dirPath, treeUri) async {
          final loaded = await _bridge.browseDirectoryEnhanced(
            dirPath: dirPath,
            treeUri: treeUri,
          );
          return loaded
              .where((e) => e.isDirectory)
              .map(
                (e) => TargetFolderOption(
                  path: e.path.isNotEmpty ? e.path : e.contentUri,
                  displayName: e.name,
                  relativePath: e.path.isNotEmpty
                      ? VideoFileOperationMath.formatRelativeDisplayPath(e.path)
                      : e.name,
                  treeUri: e.treeUri.isNotEmpty ? e.treeUri : treeUri,
                  isExternal: (e.treeUri.isNotEmpty || (treeUri?.isNotEmpty ?? false)),
                ),
              )
              .toList();
        },
        onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
          final created = await _bridge.createFolder(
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
          );
        },
        onSelectFolder: (target) => destination = target,
        onConfirm: (target) => destination = target,
        onCreateFolderAndMove: (_, _) {},
      ),
    );

    final targetDir = destination;
    if (targetDir == null || !mounted) return;

    final loc = _pathStack.isNotEmpty ? _pathStack.last : null;
    final payloadItems = targets
        .map(
          (e) => <String, String>{
            'contentUri': e.contentUri,
            'filePath': e.path,
            'displayName': e.name,
            'isDirectory': e.isDirectory.toString(),
            if (e.treeUri.isNotEmpty || (loc?.treeUri?.isNotEmpty ?? false))
              'treeUri': e.treeUri.isNotEmpty ? e.treeUri : loc!.treeUri!,
          },
        )
        .toList();

    var policy = FileConflictPolicy.keepBoth;
    final conflictRes = await _bridge.checkFileConflicts(
      items: payloadItems,
      targetDirPath: targetDir.path,
      targetTreeUri: targetDir.treeUri,
    );
    if (!mounted) return;
    if (conflictRes.hasConflicts) {
      final decision = await showFileConflictDialog(
        context,
        conflictingNames:
            conflictRes.conflicts.map((c) => c.displayName).toList(),
        allowApplyToAll: conflictRes.conflicts.length > 1,
      );
      if (!mounted ||
          decision == null ||
          decision.policy == FileConflictPolicy.cancel) {
        return;
      }
      policy = decision.policy;
    }

    final opId = 'ext_${DateTime.now().millisecondsSinceEpoch}';
    _activeOpId = opId;
    setState(() => _isBusy = true);
    try {
      final NativeFileBatchResult res = isCopy
          ? await _bridge.copyFiles(
              items: payloadItems,
              targetDirPath: targetDir.path,
              targetTreeUri: targetDir.treeUri,
              conflictPolicy: policy.key,
              opId: opId,
            )
          : await _bridge.moveItems(
              items: payloadItems,
              targetDirPath: targetDir.path,
              targetTreeUri: targetDir.treeUri,
              conflictPolicy: policy.key,
              opId: opId,
            );
      if (!mounted) return;
      _selection.exit();
      if (res.succeededCount > 0) {
        showOhSnackBar(
          context,
          isCopy
              ? l10n.fileOpCopiedSuccess(res.succeededCount)
              : l10n.fileOpMovedSuccess(res.succeededCount),
        );
      } else if (res.failedCount > 0) {
        showOhSnackBar(
          context,
          res.errorMessage ?? l10n.fileOpPartialFailure(res.failedCount),
          icon: Icons.error_outline_rounded,
        );
      }
      await _refreshCurrentDirectory();
    } finally {
      if (_activeOpId == opId) _activeOpId = null;
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteToRecycleBin(List<DirectoryEntryInfo> targets) async {
    if (targets.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;

    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.fileOpDeleteConfirmTitle,
      message: l10n.recycleBinDeletePrompt(targets.length),
      confirmLabel: l10n.fileOpDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!confirmed || !mounted) return;

    final loc = _pathStack.isNotEmpty ? _pathStack.last : null;
    final payloadItems = targets
        .map(
          (e) => <String, dynamic>{
            'contentUri': e.contentUri,
            'filePath': e.path,
            'displayName': e.name,
            'itemType': e.isDirectory
                ? 'folder'
                : (_isAudioEntry(e) ? 'audio' : 'video'),
            'mimeType': e.mimeType,
            'sizeBytes': e.sizeBytes,
            'storageVolumeId': loc?.volumeUuid ?? 'external',
            if (e.treeUri.isNotEmpty || (loc?.treeUri?.isNotEmpty ?? false))
              'storageTreeUri':
                  e.treeUri.isNotEmpty ? e.treeUri : loc!.treeUri!,
            'folderName': loc?.name ?? 'External',
          },
        )
        .toList();

    final opId = 'rb_${DateTime.now().millisecondsSinceEpoch}';
    _activeOpId = opId;
    setState(() => _isBusy = true);
    try {
      final res = await _bridge.moveToRecycleBin(
        items: payloadItems,
        opId: opId,
      );
      if (res.stagedEntries.isNotEmpty) {
        final extNotifier = ref.read(extendedMetadataProvider.notifier);
        final widgetSync = ref.read(continueWatchingWidgetSyncProvider);
        final migrator = FileReferenceMigrator(
          _store,
          onExtendedMetadataDelete: (uri) {
            extNotifier.deleteVideoExtra(uri);
          },
          onWidgetSyncNeeded: () async {
            await widgetSync.syncNow(force: true);
          },
        );
        for (final staged in res.stagedEntries) {
          await migrator.recordMovedToTrash(
            recycleBinEntry: RecycleBinItemsCompanion.insert(
              id: staged.id,
              originalUri: staged.originalUri,
              originalPath: staged.originalPath,
              originalParentPath: staged.originalParentPath,
              originalFolderName: staged.originalFolderName,
              displayName: staged.displayName,
              itemType: staged.itemType,
              mimeType: Value(staged.mimeType),
              sizeBytes: Value(staged.sizeBytes),
              durationMs: Value(staged.durationMs),
              storageVolumeId: Value(staged.storageVolumeId),
              storageTreeUri: Value(staged.storageTreeUri),
              stagedPath: staged.stagedPath,
              childManifestJson: Value(staged.childManifestJson),
              metadataSnapshotJson: Value(staged.metadataSnapshotJson),
              deletedAt: staged.deletedAt,
              expiresAt: staged.expiresAt,
            ),
          );
        }
      }
      if (!mounted) return;
      _selection.exit();
      if (res.succeededCount > 0) {
        showOhSnackBar(context, l10n.recycleBinMovedNotice(res.succeededCount));
        await _refreshCurrentDirectory();
      } else {
        showOhSnackBar(
          context,
          res.errorMessage ?? l10n.fileOpFailed,
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (_activeOpId == opId) _activeOpId = null;
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareEntries(List<DirectoryEntryInfo> targets) async {
    if (targets.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;

    if (targets.length == 1 && targets.single.isDirectory) {
      final folder = targets.single;
      final choice = await showFolderShareChoiceSheet(
        context,
        folderName: folder.name,
      );
      if (choice == null || !mounted) return;
      final loc = _pathStack.isNotEmpty ? _pathStack.last : null;
      final children = await _bridge.browseDirectoryEnhanced(
        dirPath: folder.path,
        treeUri: folder.treeUri.isNotEmpty ? folder.treeUri : loc?.treeUri,
        parentDocumentId:
            folder.documentId.isNotEmpty ? folder.documentId : null,
      );
      final mediaFiles = children.where((c) => !c.isDirectory).toList();
      if (mediaFiles.isEmpty) {
        if (mounted) showOhSnackBar(context, l10n.shareEmptyFolderNotice);
        return;
      }
      final payload = mediaFiles
          .map(
            (c) => <String, String>{
              'contentUri': c.contentUri,
              'filePath': c.path,
              'displayName': c.name,
              'mimeType': c.mimeType,
            },
          )
          .toList();
      if (choice == FolderShareChoice.zipArchive) {
        if (mounted) showOhSnackBar(context, l10n.shareCreatingZip);
        final res = await _bridge.shareFolderAsZip(
          folderPath: folder.path,
          items: payload,
          archiveName: folder.name,
          chooserTitle: l10n.shareFolderTitle,
        );
        if (!res.success && mounted) {
          showOhSnackBar(context, res.errorMessage ?? l10n.shareZipFailed);
        }
      } else {
        final res = await _bridge.shareMedia(
          items: payload,
          chooserTitle: l10n.actionShare,
        );
        if (!res.success && mounted) {
          showOhSnackBar(context, res.errorMessage ?? l10n.shareFailedNotice);
        }
      }
      return;
    }

    final payload = targets
        .where((e) => !e.isDirectory)
        .map(
          (e) => <String, String>{
            'contentUri': e.contentUri,
            'filePath': e.path,
            'displayName': e.name,
            'mimeType': e.mimeType,
          },
        )
        .toList();
    if (payload.isEmpty) {
      showOhSnackBar(context, l10n.shareEmptyFolderNotice);
      return;
    }
    final res = await _bridge.shareMedia(
      items: payload,
      chooserTitle: l10n.actionShare,
    );
    if (!res.success && mounted) {
      showOhSnackBar(context, res.errorMessage ?? l10n.shareFailedNotice);
    }
  }

  Future<void> _showEntryInfo(DirectoryEntryInfo entry) async {
    final loc = _pathStack.isNotEmpty ? _pathStack.last : null;
    if (entry.isDirectory) {
      await showFolderInfoSheet(
        context,
        folderName: entry.name,
        path: entry.path.isNotEmpty ? entry.path : entry.contentUri,
        statsFuture: _bridge.getFolderStats(
          folderPath: entry.path,
          treeUri: entry.treeUri.isNotEmpty ? entry.treeUri : loc?.treeUri,
          documentId: entry.documentId.isNotEmpty ? entry.documentId : null,
        ),
      );
      return;
    }
    if (_isVideoEntry(entry)) {
      await MediaInfoSheet.show(context, video: _toVideoItem(entry));
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final path = entry.path.isNotEmpty ? entry.path : entry.contentUri;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OhBottomSheetContainer(
        title: l10n.mediaInfoTitle,
        subtitle: entry.name,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.borderHairline),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isAudioEntry(entry)
                              ? Icons.audiotrack_rounded
                              : Icons.insert_drive_file_outlined,
                          size: 18,
                          color: accent,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          l10n.mediaInfoContainer,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          Formatters.ltrIsolate(_extUpper(entry.name)),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 18, color: colors.borderHairline),
                    Row(
                      children: [
                        Icon(Icons.storage_rounded, size: 18, color: accent),
                        const SizedBox(width: 10),
                        Text(
                          l10n.mediaInfoFileSize,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          Formatters.ltrIsolate(
                            Formatters.formatFileSize(entry.sizeBytes),
                          ),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (path.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.borderHairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.mediaInfoPath,
                              style: TextStyle(
                                color: colors.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: path));
                              showOhSnackBar(ctx, l10n.mediaInfoPathCopied);
                            },
                            icon: Icon(
                              Icons.copy_rounded,
                              size: 15,
                              color: accent,
                            ),
                            label: Text(
                              l10n.mediaInfoCopyPath,
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        Formatters.ltrIsolate(path),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEntryActionsMenu(
    DirectoryEntryInfo entry,
    List<DirectoryEntryInfo> visible,
  ) async {
    final isAudio = _isAudioEntry(entry);
    final actionContext = entry.isDirectory
        ? MediaActionContext.externalFolder
        : (isAudio
            ? MediaActionContext.externalAudio
            : MediaActionContext.externalVideo);
    final audioUri = isAudio ? _toAudioItem(entry).contentUri : '';
    final isFavorite = isAudio &&
        ref.read(extendedMetadataProvider).audioFor(audioUri).isFavorite;

    await showMediaActionsSheet(
      context,
      title: entry.name,
      subtitle: entry.isDirectory
          ? null
          : Formatters.ltrIsolate(Formatters.formatFileSize(entry.sizeBytes)),
      actionContext: actionContext,
      isFavorite: isFavorite,
      allowOpenWith: false,
      onAction: (action) {
        switch (action) {
          case MediaAction.play:
            _openEntry(entry, visible);
          case MediaAction.playAsAudio:
            _launchAudio(_toAudioItem(entry), [_toAudioItem(entry)]);
          case MediaAction.playNext:
            ref.read(audioPlaybackProvider.notifier).playNext(
                  _toAudioItem(entry),
                );
          case MediaAction.addToQueue:
            ref.read(audioPlaybackProvider.notifier).addToQueue(
                  _toAudioItem(entry),
                );
          case MediaAction.favorite:
            if (isAudio) {
              ref
                  .read(extendedMetadataProvider.notifier)
                  .toggleAudioFavorite(audioUri);
            }
          case MediaAction.share:
            _shareEntries([entry]);
          case MediaAction.copy:
            _transferEntries([entry], isCopy: true);
          case MediaAction.move:
            _transferEntries([entry], isCopy: false);
          case MediaAction.rename:
            _renameEntry(entry);
          case MediaAction.fileInfo:
            _showEntryInfo(entry);
          case MediaAction.delete:
            _deleteToRecycleBin([entry]);
          default:
            break;
        }
      },
    );
  }

  Future<void> _openSortSheet() async {
    final picked = await showMediaSortSheet(
      context,
      current: _sortConfig,
    );
    if (picked != null && mounted) {
      setState(() => _sortConfig = picked);
    }
  }

  String _storageTypeLabel(StorageVolumeInfo vol, AppLocalizations l10n) {
    if (vol.isMtp || vol.storageType == 'mtp') {
      return l10n.extStorageTypeMtpPhone;
    }
    if (vol.isPrimary && !vol.isRemovable) {
      return l10n.internalStorageLabel;
    }
    return switch (vol.storageType.toLowerCase()) {
      'internal' => l10n.internalStorageLabel,
      'sd_card' || 'sdcard' => l10n.extStorageTypeSdCard,
      'usb_otg' => l10n.extStorageTypeUsbOtg,
      'usb_flash' || 'usb' => l10n.extStorageTypeUsbFlash,
      'hdd' || 'ssd' || 'external_drive' => l10n.extStorageTypeExternalDrive,
      _ => vol.isRemovable
          ? l10n.extStorageTypeUsbFlash
          : l10n.extStorageTypeExternalDrive,
    };
  }

  IconData _storageTypeIcon(StorageVolumeInfo vol) {
    if (vol.isMtp || vol.storageType == 'mtp') return Icons.smartphone_rounded;
    if (vol.isPrimary && !vol.isRemovable) return Icons.phone_android_rounded;
    return switch (vol.storageType.toLowerCase()) {
      'internal' => Icons.phone_android_rounded,
      'sd_card' || 'sdcard' => Icons.sd_card_rounded,
      'hdd' || 'ssd' || 'external_drive' => Icons.storage_rounded,
      _ => vol.isRemovable ? Icons.usb_rounded : Icons.sd_storage_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    const chevronIcon = Icons.chevron_right_rounded;
    final inDirectory = _pathStack.isNotEmpty;
    final visibleEntries = inDirectory ? _sortedFilteredEntries() : const <DirectoryEntryInfo>[];

    return PopScope(
      canPop: !inDirectory && !_selection.isSelectionMode && !_searchVisible,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _navigateUp();
      },
      child: ListenableBuilder(
        listenable: _selection,
        builder: (context, _) {
          final isSel = _selection.isSelectionMode;
          final selectedEntries = visibleEntries
              .where((e) => _selection.isSelected(_entryId(e)))
              .toList();

          return Scaffold(
            backgroundColor: colors.background,
            appBar: isSel
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 8),
                    child: SafeArea(
                      bottom: false,
                      child: SelectionTopBar(
                        selectedCount: _selection.count,
                        controller: _selection,
                        totalVisibleCount: visibleEntries.length,
                        onClose: _selection.exit,
                        onSelectAll: () => _selection.selectAll(
                          visibleEntries.map(_entryId),
                        ),
                        onDeselectAll: _selection.deselectAll,
                      ),
                    ),
                  )
                : AppBar(
                    backgroundColor: colors.background,
                    leading: IconButton(
                      tooltip:
                          MaterialLocalizations.of(context).backButtonTooltip,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: _navigateUp,
                    ),
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inDirectory
                              ? _pathStack.last.name
                              : l10n.externalStorageTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          inDirectory
                              ? Formatters.ltrIsolate(
                                  _pathStack.last.dirPath.isNotEmpty
                                      ? _pathStack.last.dirPath
                                      : l10n.extStorageStreamingHint,
                                )
                              : l10n.externalStorageSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      if (_forwardStack.isNotEmpty)
                        IconButton(
                          tooltip: l10n.extStorageForwardTooltip,
                          onPressed: _navigateForward,
                          icon: const Icon(Icons.arrow_forward_rounded),
                        ),
                      if (inDirectory) ...[
                        IconButton(
                          tooltip: l10n.searchHint,
                          onPressed: () {
                            setState(() {
                              _searchVisible = !_searchVisible;
                              if (!_searchVisible) {
                                _searchCtrl.clear();
                                _searchQuery = '';
                              }
                            });
                          },
                          icon: Icon(
                            _searchVisible
                                ? Icons.search_off_rounded
                                : Icons.search_rounded,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.librarySortTitle,
                          onPressed: _openSortSheet,
                          icon: const Icon(Icons.sort_rounded),
                        ),
                        IconButton(
                          tooltip: l10n.fileOpCreateFolder,
                          onPressed: _isBusy ? null : _createFolderHere,
                          icon: const Icon(Icons.create_new_folder_rounded),
                        ),
                      ],
                      IconButton(
                        tooltip: l10n.extStorageRefresh,
                        onPressed: _isBusy
                            ? null
                            : () => inDirectory
                                ? _refreshCurrentDirectory()
                                : _loadVolumes(),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
            body: Column(
              children: [
                if (_isBusy)
                  LinearProgressIndicator(
                    minHeight: 2.5,
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),

                // Top action bar on volume root screen
                if (!inDirectory) _buildRootActionsBar(l10n, accent),

                // Breadcrumb + search bar inside a directory
                if (inDirectory) ...[
                  _buildBreadcrumbBar(accent, chevronIcon),
                  if (_searchVisible)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: TextStyle(color: colors.textPrimary),
                        decoration: InputDecoration(
                          hintText: l10n.searchHint,
                          hintStyle: TextStyle(color: colors.textMuted),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: colors.textMuted,
                            size: 20,
                          ),
                          filled: true,
                          fillColor: colors.surfaceCard,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: colors.borderHairline,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],

                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : !inDirectory
                          ? _buildVolumesList(l10n, accent, chevronIcon)
                          : _buildDirectoryList(
                              l10n,
                              accent,
                              chevronIcon,
                              visibleEntries,
                              isSel,
                            ),
                ),
              ],
            ),
            bottomNavigationBar: isSel
                ? SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: SelectionBottomActionBar(
                        controller: _selection,
                        isBusy: _isBusy,
                        showVault: false,
                        onShare: () => _shareEntries(selectedEntries),
                        onCopy: () =>
                            _transferEntries(selectedEntries, isCopy: true),
                        onMove: () =>
                            _transferEntries(selectedEntries, isCopy: false),
                        onVault: () {},
                        onDelete: () => _deleteToRecycleBin(selectedEntries),
                      ),
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }

  Widget _buildRootActionsBar(AppLocalizations l10n, Color accent) {
    final colors = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: onAccent,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _requestSafGrant,
            icon: const Icon(Icons.usb_rounded, size: 19),
            label: Text(
              l10n.extStorageConnectBtn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: accent.withValues(alpha: 0.45)),
              backgroundColor: colors.surfaceCard,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _pickZeroCopyExternalFile,
            icon: Icon(Icons.folder_open_rounded, color: accent, size: 18),
            label: Text(
              l10n.externalStoragePickFiles,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbBar(Color accent, IconData chevronIcon) {
    final colors = context.ohColors;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _CrumbChip(
            label: AppLocalizations.of(context)!.externalStorageTitle,
            active: false,
            accent: accent,
            onTap: () => _jumpToBreadcrumb(-1),
          ),
          for (var i = 0; i < _pathStack.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(chevronIcon, size: 16, color: colors.textMuted),
            ),
            _CrumbChip(
              label: _pathStack[i].name,
              active: i == _pathStack.length - 1,
              accent: accent,
              onTap: () => _jumpToBreadcrumb(i),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVolumesList(
    AppLocalizations l10n,
    Color accent,
    IconData chevronIcon,
  ) {
    final colors = context.ohColors;
    final hasMtp = _volumes.any((v) => v.isMtp || v.storageType == 'mtp');
    if (_volumes.isEmpty && _persistedGrants.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.usb_off_rounded,
                size: 46,
                color: colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.externalStorageNoVolumes,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        if (hasMtp) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.smartphone_rounded, color: accent, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.extStorageMtpBannerTitle,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.extStorageMtpBannerBody,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        for (final vol in _volumes) ...[
          _buildVolumeCard(vol, l10n, accent, chevronIcon),
          const SizedBox(height: 10),
        ],

        if (_persistedGrants.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
            child: Text(
              l10n.extStorageGrantedFolders,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final grant in _persistedGrants) ...[
            _buildGrantCard(grant, l10n, accent, chevronIcon),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  Widget _buildVolumeCard(
    StorageVolumeInfo vol,
    AppLocalizations l10n,
    Color accent,
    IconData chevronIcon,
  ) {
    final colors = context.ohColors;
    final hasCapacity = vol.totalBytes > 0;
    final usedFrac = hasCapacity
        ? (vol.usedBytes / vol.totalBytes).clamp(0.0, 1.0)
        : 0.0;
    final typeColor = vol.isRemovable ? OHPalette.electricCyan : accent;

    return Material(
      color: colors.surfaceCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderHairline),
      ),
      child: InkWell(
        onTap: () => _openVolume(vol),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _storageTypeIcon(vol),
                      color: typeColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vol.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _InfoPill(
                              label: _storageTypeLabel(vol, l10n),
                              color: typeColor,
                            ),
                            _InfoPill(
                              label: l10n.externalStorageDirectBadge,
                              color: accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(chevronIcon, color: colors.textSecondary),
                ],
              ),
              if (hasCapacity) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: usedFrac,
                    minHeight: 5,
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(typeColor),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  l10n.extStorageSpaceSummary(
                    Formatters.ltrIsolate(
                      Formatters.formatFileSize(vol.availableBytes),
                    ),
                    Formatters.ltrIsolate(
                      Formatters.formatFileSize(vol.totalBytes),
                    ),
                  ),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ] else if (vol.path.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  Formatters.ltrIsolate(vol.path),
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
      ),
    );
  }

  Widget _buildGrantCard(
    SafTreeGrantInfo grant,
    AppLocalizations l10n,
    Color accent,
    IconData chevronIcon,
  ) {
    final colors = context.ohColors;
    return Material(
      color: colors.surfaceCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: grant.isAccessible
              ? colors.borderHairline
              : colors.danger.withValues(alpha: 0.45),
        ),
      ),
      child: ListTile(
        onTap: () => _openGrant(grant),
        leading: Icon(
          grant.isAccessible
              ? Icons.folder_special_rounded
              : Icons.lock_clock_rounded,
          color: grant.isAccessible ? accent : colors.danger,
        ),
        title: Text(
          grant.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          grant.isAccessible
              ? l10n.extStorageStreamingHint
              : l10n.recycleBinPermissionExpired,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: grant.isAccessible ? colors.textSecondary : colors.danger,
            fontSize: 11.5,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.extStorageRemoveGrant,
              onPressed: () => _removeGrant(grant),
              icon: Icon(
                Icons.link_off_rounded,
                color: colors.textSecondary,
                size: 20,
              ),
            ),
            Icon(chevronIcon, color: colors.textMuted, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectoryList(
    AppLocalizations l10n,
    Color accent,
    IconData chevronIcon,
    List<DirectoryEntryInfo> entries,
    bool isSelectionMode,
  ) {
    final colors = context.ohColors;
    if (_directoryError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.folder_off_rounded,
                size: 44,
                color: colors.danger,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.fileOpFailed,
                style: TextStyle(color: colors.textSecondary),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _refreshCurrentDirectory,
                child: Text(l10n.retryBtn),
              ),
            ],
          ),
        ),
      );
    }

    if (entries.isEmpty) {
      return Center(
        child: Text(
          l10n.externalStorageEmpty,
          style: TextStyle(color: colors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final entry = entries[idx];
        final id = _entryId(entry);
        final selected = _selection.isSelected(id);
        final isVideo = _isVideoEntry(entry);
        final isAudio = _isAudioEntry(entry);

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
            onTap: () {
              if (isSelectionMode) {
                HapticFeedback.selectionClick();
                _selection.toggle(id);
              } else {
                _openEntry(entry, entries);
              }
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              if (isSelectionMode) {
                _selection.toggle(id);
              } else {
                _selection.enterWith(id);
              }
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
              child: Row(
                children: [
                  if (isSelectionMode) ...[
                    Checkbox(
                      value: selected,
                      activeColor: accent,
                      onChanged: (_) => _selection.toggle(id),
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (entry.isDirectory)
                    Container(
                      width: 48,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.folder_rounded,
                        color: colors.warning,
                        size: 22,
                      ),
                    )
                  else if (isVideo)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 60,
                        height: 38,
                        child: VideoThumbnailBox(
                          contentUri: entry.contentUri.isNotEmpty
                              ? entry.contentUri
                              : entry.path,
                          iconSize: 18,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 48,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isAudio
                            ? Icons.audiotrack_rounded
                            : Icons.insert_drive_file_outlined,
                        color: accent,
                        size: 20,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        if (!entry.isDirectory) ...[
                          const SizedBox(height: 2),
                          Text(
                            Formatters.ltrIsolate(
                              '${_extUpper(entry.name)} · ${Formatters.formatFileSize(entry.sizeBytes)}',
                            ),
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!isSelectionMode)
                    IconButton(
                      tooltip: l10n.actionMore,
                      onPressed: () => _openEntryActionsMenu(entry, entries),
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: colors.textSecondary,
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CrumbChip extends StatelessWidget {
  const _CrumbChip({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.16)
              : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.5)
                : colors.borderHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : colors.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
