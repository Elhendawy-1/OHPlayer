import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../data/media/video_models.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_cover_viewer_screen.dart';

/// Payload returned by [AudioTagEditorSheet] describing edits for one or
/// multiple tracks.
///
/// In batch mode (`isBatch == true`), untouched fields remain `null` so
/// callers preserve existing per-track values for those fields.
@immutable
class AudioTagEditorResult {
  const AudioTagEditorResult({
    required this.tracks,
    required this.isBatch,
    this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.genre,
    this.year,
    this.trackNumber,
    this.comment,
    this.coverPath,
    this.clearCover = false,
    this.writeToFile = true,
  });

  final List<AudioItem> tracks;
  final bool isBatch;
  final String? title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final String? comment;
  final String? coverPath;
  final bool clearCover;
  final bool writeToFile;
}

/// OLED Single & Batch Audio Tag Editor+ sheet with integrated Cover Art
/// preview, replacement, removal, and full-screen zoom shortcut.
class AudioTagEditorSheet extends ConsumerStatefulWidget {
  const AudioTagEditorSheet({
    super.key,
    required this.tracks,
    required this.onSave,
    this.initialArtworkBytes,
    this.onPickCoverPath,
    this.onZoomCover,
  });

  final List<AudioItem> tracks;
  final Future<bool> Function(AudioTagEditorResult result) onSave;
  final Uint8List? initialArtworkBytes;
  final Future<String?> Function()? onPickCoverPath;
  final VoidCallback? onZoomCover;

  static Future<bool?> show(
    BuildContext context, {
    required List<AudioItem> tracks,
    required Future<bool> Function(AudioTagEditorResult result) onSave,
    Uint8List? initialArtworkBytes,
    Future<String?> Function()? onPickCoverPath,
    VoidCallback? onZoomCover,
  }) {
    if (tracks.isEmpty) return Future<bool?>.value(false);
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioTagEditorSheet(
        tracks: tracks,
        onSave: onSave,
        initialArtworkBytes: initialArtworkBytes,
        onPickCoverPath: onPickCoverPath,
        onZoomCover: onZoomCover,
      ),
    );
  }

  @override
  ConsumerState<AudioTagEditorSheet> createState() =>
      _AudioTagEditorSheetState();
}

class _AudioTagEditorSheetState extends ConsumerState<AudioTagEditorSheet> {
  static const String _kTitle = 'title';
  static const String _kArtist = 'artist';
  static const String _kAlbum = 'album';
  static const String _kAlbumArtist = 'albumArtist';
  static const String _kGenre = 'genre';
  static const String _kYear = 'year';
  static const String _kTrackNo = 'trackNumber';
  static const String _kComment = 'comment';

  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  late final TextEditingController _albumCtrl;
  late final TextEditingController _albumArtistCtrl;
  late final TextEditingController _genreCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _trackNoCtrl;
  late final TextEditingController _commentCtrl;

  final Set<String> _touchedFields = <String>{};
  final Set<String> _originallyDifferingBatchFields = <String>{};

  Uint8List? _embeddedBytes;
  String? _pickedCoverPath;
  bool _clearCover = false;
  bool _writeToFile = true;
  bool _isSaving = false;

  bool get _isBatch => widget.tracks.length > 1;
  AudioItem get _primaryTrack => widget.tracks.first;

  @override
  void initState() {
    super.initState();
    _embeddedBytes = widget.initialArtworkBytes;

    if (_isBatch) {
      final sharedTitle = _sharedString((t) => t.title);
      if (sharedTitle == null) _originallyDifferingBatchFields.add(_kTitle);
      _titleCtrl = TextEditingController(text: sharedTitle ?? '');

      final sharedArtist = _sharedString((t) => t.artist);
      if (sharedArtist == null) _originallyDifferingBatchFields.add(_kArtist);
      _artistCtrl = TextEditingController(text: sharedArtist ?? '');

      final sharedAlbum = _sharedString((t) => t.album);
      if (sharedAlbum == null) _originallyDifferingBatchFields.add(_kAlbum);
      _albumCtrl = TextEditingController(text: sharedAlbum ?? '');

      final sharedAlbumArtist = _sharedString((t) => t.albumArtist);
      if (sharedAlbumArtist == null) {
        _originallyDifferingBatchFields.add(_kAlbumArtist);
      }
      _albumArtistCtrl = TextEditingController(text: sharedAlbumArtist ?? '');

      final sharedGenre = _sharedString((t) => t.genre);
      if (sharedGenre == null) _originallyDifferingBatchFields.add(_kGenre);
      _genreCtrl = TextEditingController(text: sharedGenre ?? '');

      final sharedYear = _sharedPositiveInt((t) => t.year);
      if (sharedYear == null && _hasDifferingInt((t) => t.year)) {
        _originallyDifferingBatchFields.add(_kYear);
      }
      _yearCtrl = TextEditingController(
        text: sharedYear != null ? '$sharedYear' : '',
      );

      final sharedTrackNo = _sharedPositiveInt((t) => t.trackNumber);
      if (sharedTrackNo == null && _hasDifferingInt((t) => t.trackNumber)) {
        _originallyDifferingBatchFields.add(_kTrackNo);
      }
      _trackNoCtrl = TextEditingController(
        text: sharedTrackNo != null ? '$sharedTrackNo' : '',
      );

      final sharedComment = _sharedString((t) => t.comment);
      if (sharedComment == null) _originallyDifferingBatchFields.add(_kComment);
      _commentCtrl = TextEditingController(text: sharedComment ?? '');
    } else {
      final t = _primaryTrack;
      _titleCtrl = TextEditingController(text: t.title);
      _artistCtrl = TextEditingController(text: t.artist);
      _albumCtrl = TextEditingController(text: t.album);
      _albumArtistCtrl = TextEditingController(text: t.albumArtist);
      _genreCtrl = TextEditingController(text: t.genre);
      _yearCtrl = TextEditingController(text: t.year > 0 ? '${t.year}' : '');
      _trackNoCtrl = TextEditingController(
        text: t.trackNumber > 0 ? '${t.trackNumber}' : '',
      );
      _commentCtrl = TextEditingController(text: t.comment);
    }

    if (_embeddedBytes == null) {
      Future.microtask(_loadPrimaryArtwork);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _albumArtistCtrl.dispose();
    _genreCtrl.dispose();
    _yearCtrl.dispose();
    _trackNoCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  String? _sharedString(String Function(AudioItem track) selector) {
    final first = selector(widget.tracks.first).trim();
    for (var i = 1; i < widget.tracks.length; i++) {
      if (selector(widget.tracks[i]).trim() != first) {
        return null;
      }
    }
    return first;
  }

  int? _sharedPositiveInt(int Function(AudioItem track) selector) {
    final first = selector(widget.tracks.first);
    for (var i = 1; i < widget.tracks.length; i++) {
      if (selector(widget.tracks[i]) != first) {
        return null;
      }
    }
    return first > 0 ? first : null;
  }

  bool _hasDifferingInt(int Function(AudioItem track) selector) {
    final first = selector(widget.tracks.first);
    for (var i = 1; i < widget.tracks.length; i++) {
      if (selector(widget.tracks[i]) != first) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadPrimaryArtwork() async {
    if (!mounted) return;
    try {
      final bytes = await ref.read(platformBridgeProvider).getAudioArtwork(
            _primaryTrack.contentUri,
            albumId: _primaryTrack.albumId,
          );
      if (mounted && bytes != null && bytes.isNotEmpty) {
        setState(() => _embeddedBytes = bytes);
      }
    } catch (_) {}
  }

  void _onFieldChanged(String key, String value) {
    final trimmed = value.trim();
    final treatAsUntouched = _isBatch &&
        _originallyDifferingBatchFields.contains(key) &&
        trimmed.isEmpty;
    if (treatAsUntouched) {
      if (_touchedFields.contains(key)) {
        setState(() => _touchedFields.remove(key));
      }
      return;
    }
    if (!_touchedFields.contains(key)) {
      setState(() => _touchedFields.add(key));
    }
  }

  Future<void> _pickCoverImage() async {
    if (widget.onPickCoverPath != null) {
      final path = await widget.onPickCoverPath!();
      if (!mounted || path == null || path.trim().isEmpty) return;
      setState(() {
        _pickedCoverPath = path.trim();
        _clearCover = false;
      });
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: false,
      );
      final path = result?.files.singleOrNull?.path?.trim();
      if (!mounted || path == null || path.isEmpty) return;
      setState(() {
        _pickedCoverPath = path;
        _clearCover = false;
      });
    } catch (_) {}
  }

  void _removeCover() {
    setState(() {
      _pickedCoverPath = null;
      _clearCover = true;
    });
  }

  void _openZoomCover() {
    if (widget.onZoomCover != null) {
      widget.onZoomCover!();
      return;
    }
    AudioCoverViewerScreen.show(
      context,
      track: _primaryTrack,
      artworkBytes: _clearCover ? null : _embeddedBytes,
      customCoverPath: _clearCover ? null : _pickedCoverPath,
    );
  }

  String? _batchStringValue(String key, TextEditingController ctrl) {
    if (!_touchedFields.contains(key)) return null;
    final trimmed = ctrl.text.trim();
    if (trimmed.isEmpty && _originallyDifferingBatchFields.contains(key)) {
      return null;
    }
    return trimmed;
  }

  int? _batchIntValue(String key, TextEditingController ctrl) {
    if (!_touchedFields.contains(key)) return null;
    final trimmed = ctrl.text.trim();
    if (trimmed.isEmpty && _originallyDifferingBatchFields.contains(key)) {
      return null;
    }
    return int.tryParse(trimmed) ?? 0;
  }

  AudioTagEditorResult _buildResult() {
    if (_isBatch) {
      return AudioTagEditorResult(
        tracks: widget.tracks,
        isBatch: true,
        title: _batchStringValue(_kTitle, _titleCtrl),
        artist: _batchStringValue(_kArtist, _artistCtrl),
        album: _batchStringValue(_kAlbum, _albumCtrl),
        albumArtist: _batchStringValue(_kAlbumArtist, _albumArtistCtrl),
        genre: _batchStringValue(_kGenre, _genreCtrl),
        year: _batchIntValue(_kYear, _yearCtrl),
        trackNumber: _batchIntValue(_kTrackNo, _trackNoCtrl),
        comment: _batchStringValue(_kComment, _commentCtrl),
        coverPath: _pickedCoverPath,
        clearCover: _clearCover,
        writeToFile: _writeToFile,
      );
    }

    return AudioTagEditorResult(
      tracks: widget.tracks,
      isBatch: false,
      title: _titleCtrl.text.trim(),
      artist: _artistCtrl.text.trim(),
      album: _albumCtrl.text.trim(),
      albumArtist: _albumArtistCtrl.text.trim(),
      genre: _genreCtrl.text.trim(),
      year: int.tryParse(_yearCtrl.text.trim()) ?? 0,
      trackNumber: int.tryParse(_trackNoCtrl.text.trim()) ?? 0,
      comment: _commentCtrl.text.trim(),
      coverPath: _pickedCoverPath,
      clearCover: _clearCover,
      writeToFile: _writeToFile,
    );
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var saved = false;
    try {
      saved = await widget.onSave(_buildResult());
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (saved) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final primaryMeta = ref.watch(
      extendedMetadataProvider.select(
        (s) => s.audioFor(_primaryTrack.contentUri),
      ),
    );
    final overrideCoverPath = ref.watch(
      audioCustomizationProvider.select(
        (s) => s.tagOverrides[_primaryTrack.contentUri]?.customCoverPath,
      ),
    );
    final effectivePrimaryMeta =
        (primaryMeta.customCoverPath == null ||
                primaryMeta.customCoverPath!.trim().isEmpty) &&
            overrideCoverPath != null &&
            overrideCoverPath.trim().isNotEmpty
            ? primaryMeta.copyWith(customCoverPath: overrideCoverPath.trim())
            : primaryMeta;

    final title = _isBatch
        ? l10n.audioTagBatchTitle(widget.tracks.length)
        : l10n.audioTagEditorTitle;
    final subtitle = _isBatch
        ? l10n.audioTagKeepExisting
        : _primaryTrack.title;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: OhBottomSheetContainer(
        title: title,
        subtitle: subtitle,
        maxHeightFactor: 0.92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Cover Art Section
                    _buildCoverCard(
                      l10n: l10n,
                      oh: oh,
                      accent: accent,
                      primaryMeta: effectivePrimaryMeta,
                    ),
                    const SizedBox(height: 16),

                    // Core Metadata Fields
                    _buildTagField(
                      fieldKey: _kTitle,
                      inputKey: const ValueKey('tag_field_title'),
                      controller: _titleCtrl,
                      label: l10n.audioTagFieldTitle,
                      hintText: _isBatch && _sharedString((t) => t.title) == null
                          ? l10n.audioTagKeepExisting
                          : null,
                      oh: oh,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),
                    _buildTagField(
                      fieldKey: _kArtist,
                      inputKey: const ValueKey('tag_field_artist'),
                      controller: _artistCtrl,
                      label: l10n.audioTagFieldArtist,
                      hintText: _isBatch && _sharedString((t) => t.artist) == null
                          ? l10n.audioTagKeepExisting
                          : null,
                      oh: oh,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),
                    _buildTagField(
                      fieldKey: _kAlbum,
                      inputKey: const ValueKey('tag_field_album'),
                      controller: _albumCtrl,
                      label: l10n.audioTagFieldAlbum,
                      hintText: _isBatch && _sharedString((t) => t.album) == null
                          ? l10n.audioTagKeepExisting
                          : null,
                      oh: oh,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),
                    _buildTagField(
                      fieldKey: _kAlbumArtist,
                      inputKey: const ValueKey('tag_field_album_artist'),
                      controller: _albumArtistCtrl,
                      label: l10n.audioTagFieldAlbumArtist,
                      hintText: _isBatch &&
                              _sharedString((t) => t.albumArtist) == null
                          ? l10n.audioTagKeepExisting
                          : null,
                      oh: oh,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),
                    _buildTagField(
                      fieldKey: _kGenre,
                      inputKey: const ValueKey('tag_field_genre'),
                      controller: _genreCtrl,
                      label: l10n.audioTagFieldGenre,
                      hintText: _isBatch && _sharedString((t) => t.genre) == null
                          ? l10n.audioTagKeepExisting
                          : null,
                      oh: oh,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),

                    // Year & Track Number 2-column row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildTagField(
                            fieldKey: _kYear,
                            inputKey: const ValueKey('tag_field_year'),
                            controller: _yearCtrl,
                            label: l10n.audioTagFieldYear,
                            hintText: _isBatch &&
                                    _sharedPositiveInt((t) => t.year) == null
                                ? l10n.audioTagKeepExisting
                                : '2025',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            oh: oh,
                            accent: accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTagField(
                            fieldKey: _kTrackNo,
                            inputKey: const ValueKey('tag_field_track_no'),
                            controller: _trackNoCtrl,
                            label: l10n.audioTagFieldTrackNo,
                            hintText: _isBatch &&
                                    _sharedPositiveInt((t) => t.trackNumber) ==
                                        null
                                ? l10n.audioTagKeepExisting
                                : '1',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            oh: oh,
                            accent: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Comment multiline field
                    _buildTagField(
                      fieldKey: _kComment,
                      inputKey: const ValueKey('tag_field_comment'),
                      controller: _commentCtrl,
                      label: l10n.audioTagFieldComment,
                      hintText:
                          _isBatch && _sharedString((t) => t.comment) == null
                              ? l10n.audioTagKeepExisting
                              : null,
                      maxLines: 3,
                      oh: oh,
                      accent: accent,
                    ),

                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        14,
                        8,
                        8,
                        8,
                      ),
                      decoration: BoxDecoration(
                        color: oh.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: oh.borderHairline),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.audio_file_rounded,
                            size: 18,
                            color: accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.audioWriteTagsToFile,
                                  style: TextStyle(
                                    color: oh.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.audioWriteTagsToFileSubtitle,
                                  style: TextStyle(
                                    color: oh.textSecondary,
                                    fontSize: 11.5,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            key: const ValueKey(
                              'tag_editor_write_to_file_switch',
                            ),
                            value: _writeToFile,
                            onChanged: (v) =>
                                setState(() => _writeToFile = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sticky Action Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: oh.surfaceLow,
                border: Border(top: BorderSide(color: oh.borderHairline)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: oh.textSecondary,
                        side: BorderSide(color: oh.borderHairline),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed:
                          _isSaving ? null : () => Navigator.of(context).pop(false),
                      child: Text(
                        l10n.cancelBtn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const ValueKey('tag_editor_save_btn'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: onAccent,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isSaving ? null : _submit,
                      icon: _isSaving
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: onAccent,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 20),
                      label: Text(
                        l10n.applyBtn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverCard({
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
    required AudioExtraMeta primaryMeta,
  }) {
    Widget preview;
    if (_pickedCoverPath != null && _pickedCoverPath!.isNotEmpty) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 76,
          height: 76,
          child: Image.file(
            File(_pickedCoverPath!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => AudioArtworkWidget(
              contentUri: _primaryTrack.contentUri,
              size: 76,
              borderRadius: 14,
              accentColor: accent,
            ),
          ),
        ),
      );
    } else if (_clearCover) {
      preview = AudioArtworkWidget(
        contentUri: _primaryTrack.contentUri,
        size: 76,
        borderRadius: 14,
        accentColor: accent,
      );
    } else {
      preview = AudioArtworkWidget(
        contentUri: _primaryTrack.contentUri,
        embeddedBytes: _embeddedBytes,
        audioMeta: primaryMeta,
        size: 76,
        borderRadius: 14,
        accentColor: accent,
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oh.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: oh.borderHairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: l10n.mediaActionViewCover,
            child: GestureDetector(
              onTap: _openZoomCover,
              child: preview,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('tag_editor_change_cover_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: oh.textPrimary,
                    side: BorderSide(color: accent.withValues(alpha: 0.5)),
                    backgroundColor: accent.withValues(alpha: 0.12),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _pickCoverImage,
                  icon: Icon(Icons.photo_library_rounded, size: 16, color: accent),
                  label: Text(
                    l10n.audioTagChangeCover,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('tag_editor_remove_cover_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: oh.textSecondary,
                    side: BorderSide(color: oh.borderHairline),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _removeCover,
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(
                    l10n.audioTagRemoveCover,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('tag_editor_zoom_cover_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: oh.textSecondary,
                    side: BorderSide(color: oh.borderHairline),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _openZoomCover,
                  icon: const Icon(Icons.zoom_in_rounded, size: 16),
                  label: Text(
                    l10n.mediaActionViewCover,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagField({
    required String fieldKey,
    required Key inputKey,
    required TextEditingController controller,
    required String label,
    String? hintText,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    required OHThemeColors oh,
    required Color accent,
  }) {
    final isEditedBatch = _isBatch && _touchedFields.contains(fieldKey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isEditedBatch ? accent : oh.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (isEditedBatch) ...[
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: inputKey,
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: (value) => _onFieldChanged(fieldKey, value),
          style: TextStyle(color: oh.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: oh.textMuted, fontSize: 13.5),
            filled: true,
            fillColor: oh.surfaceElevated,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: oh.borderHairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isEditedBatch
                    ? accent.withValues(alpha: 0.55)
                    : oh.borderHairline,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
