import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../player/player_controller.dart';
import '../player/player_screen.dart';

class ExternalStorageBrowserScreen extends ConsumerStatefulWidget {
  const ExternalStorageBrowserScreen({super.key});

  @override
  ConsumerState<ExternalStorageBrowserScreen> createState() =>
      _ExternalStorageBrowserScreenState();
}

class _ExternalStorageBrowserScreenState
    extends ConsumerState<ExternalStorageBrowserScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _volumes = const [];
  List<Map<String, dynamic>> _entries = const [];
  final List<({String name, String path})> _pathStack = [];

  @override
  void initState() {
    super.initState();
    _loadVolumes();
  }

  Future<void> _loadVolumes() async {
    setState(() => _loading = true);
    final list =
        await ref.read(platformBridgeProvider).getExternalStorageVolumes();
    if (!mounted) return;
    setState(() {
      _volumes = list;
      _pathStack.clear();
      _entries = const [];
      _loading = false;
    });
  }

  Future<void> _openDirectory(String name, String path, {bool push = true}) async {
    setState(() => _loading = true);
    final items = await ref.read(platformBridgeProvider).browseDirectory(path);
    if (!mounted) return;
    setState(() {
      if (push) {
        _pathStack.add((name: name, path: path));
      }
      _entries = items;
      _loading = false;
    });
  }

  void _navigateUp() {
    if (_pathStack.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    _pathStack.removeLast();
    if (_pathStack.isEmpty) {
      _loadVolumes();
    } else {
      final top = _pathStack.last;
      _openDirectory(top.name, top.path, push: false);
    }
  }

  Future<void> _pickSystemFiles() async {
    if (kIsWeb) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.media,
        allowMultiple: true,
      );
      final files = result?.files
              .where((f) => f.path != null && f.path!.isNotEmpty)
              .toList() ??
          const [];
      if (files.isEmpty || !mounted) return;
      final items = [
        for (final f in files)
          VideoItem(
            id: f.path!.hashCode,
            contentUri: Uri.file(f.path!).toString(),
            filePath: f.path!,
            displayName: f.name,
            title: Formatters.cleanDisplayTitle(f.name),
            folderId: 'external_usb',
            folderName: 'USB / Files',
            durationMs: 0,
            sizeBytes: f.size,
            width: 0,
            height: 0,
            mimeType: 'video/*',
            dateAddedSec: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          ),
      ];
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(
            args: PlayerLaunchArgs(
              contentUri: items.first.contentUri,
              title: items.first.title,
              displayName: items.first.displayName,
              playlistVideos: items.length > 1 ? items : const [],
              isSequentialQueue: items.length > 1,
            ),
          ),
        ),
      );
    } catch (_) {}
  }

  void _playEntry(Map<String, dynamic> entry) {
    final uri = entry['contentUri']?.toString() ?? '';
    final name = entry['name']?.toString() ?? 'Media';
    if (uri.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          args: PlayerLaunchArgs(
            contentUri: uri,
            title: Formatters.cleanDisplayTitle(name),
            displayName: name,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final inDirectory = _pathStack.isNotEmpty;

    return Scaffold(
      backgroundColor: OHPalette.trueBlack,
      appBar: AppBar(
        backgroundColor: OHPalette.trueBlack,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _navigateUp,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              inDirectory ? _pathStack.last.name : l10n.externalStorageTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              inDirectory
                  ? Formatters.ltrIsolate(_pathStack.last.path)
                  : l10n.externalStorageSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OHPalette.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loadVolumes,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: accent.withValues(alpha: 0.55)),
                  backgroundColor: OHPalette.surfaceCard,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _pickSystemFiles,
                icon: Icon(Icons.folder_open_rounded, color: accent, size: 18),
                label: Text(
                  l10n.externalStoragePickFiles,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : !inDirectory
                    ? (_volumes.isEmpty
                        ? Center(
                            child: Text(
                              l10n.externalStorageNoVolumes,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: _volumes.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final vol = _volumes[idx];
                              final name =
                                  vol['name']?.toString() ?? 'External Volume';
                              final path = vol['path']?.toString() ?? '';
                              final removable = vol['isRemovable'] == true;
                              return Material(
                                color: OHPalette.surfaceCard,
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: const BorderSide(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                                child: ListTile(
                                  onTap: () => _openDirectory(name, path),
                                  leading: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: (removable
                                              ? OHPalette.electricCyan
                                              : accent)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      removable
                                          ? Icons.usb_rounded
                                          : Icons.sd_storage_rounded,
                                      color: removable
                                          ? OHPalette.electricCyan
                                          : accent,
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    Formatters.ltrIsolate(path),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      l10n.externalStorageDirectBadge,
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ))
                    : (_entries.isEmpty
                        ? Center(
                            child: Text(
                              l10n.externalStorageEmpty,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: _entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final entry = _entries[idx];
                              final isDir = entry['isDirectory'] == true;
                              final name = entry['name']?.toString() ?? '';
                              final path = entry['path']?.toString() ?? '';
                              final sizeBytes =
                                  (entry['sizeBytes'] as num?)?.toInt() ?? 0;
                              return Material(
                                color: OHPalette.surfaceCard,
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                                child: ListTile(
                                  onTap: () => isDir
                                      ? _openDirectory(name, path)
                                      : _playEntry(entry),
                                  leading: Icon(
                                    isDir
                                        ? Icons.folder_rounded
                                        : Icons.play_circle_outline_rounded,
                                    color: isDir ? OHPalette.warmGold : accent,
                                  ),
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: isDir
                                      ? null
                                      : Text(
                                          Formatters.ltrIsolate(
                                            Formatters.formatFileSize(sizeBytes),
                                          ),
                                          style: const TextStyle(
                                            color: OHPalette.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                  trailing: Icon(
                                    isDir
                                        ? Icons.chevron_right_rounded
                                        : Icons.play_arrow_rounded,
                                    color: OHPalette.textSecondary,
                                  ),
                                ),
                              );
                            },
                          )),
          ),
        ],
      ),
    );
  }
}
