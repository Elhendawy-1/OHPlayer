import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';

Uint8List? _decodeAndResizeCoverIsolate(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return null;
  final resized = (decoded.width > 800 || decoded.height > 800)
      ? img.copyResize(
          decoded,
          width: decoded.width >= decoded.height ? 800 : null,
          height: decoded.height > decoded.width ? 800 : null,
        )
      : decoded;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 86));
}

/// Copies and downscales a picked cover image into the permanent app
/// `audio_covers/` directory with a unique timestamped filename, deleting any
/// previous custom cover file and evicting Flutter's `ImageCache` so the new
/// artwork renders immediately across every view.
Future<String?> persistPermanentAudioCover({
  required String sourcePath,
  required String contentUri,
  String? previousCoverPath,
}) async {
  final trimmedSrc = sourcePath.trim();
  if (trimmedSrc.isEmpty) return null;
  final srcFile = File(trimmedSrc);
  if (!srcFile.existsSync()) return null;

  final docsDir = await getApplicationDocumentsDirectory();
  final coversDir = Directory(p.join(docsDir.path, 'audio_covers'));
  if (!coversDir.existsSync()) {
    await coversDir.create(recursive: true);
  }

  final bytes = await srcFile.readAsBytes();
  final resizedBytes = await compute(_decodeAndResizeCoverIsolate, bytes);
  final outPath = p.join(
    coversDir.path,
    'cover_${contentUri.hashCode.abs()}_${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  if (resizedBytes != null) {
    await File(outPath).writeAsBytes(resizedBytes, flush: true);
  } else {
    await srcFile.copy(outPath);
  }

  if (previousCoverPath != null &&
      previousCoverPath.trim().isNotEmpty &&
      previousCoverPath.trim() != outPath) {
    final prevFile = File(previousCoverPath.trim());
    try {
      await FileImage(prevFile).evict();
    } catch (_) {}
    try {
      if (prevFile.existsSync() &&
          p.isWithin(coversDir.path, prevFile.path)) {
        await prevFile.delete();
      }
    } catch (_) {}
  }

  try {
    await FileImage(File(outPath)).evict();
  } catch (_) {}
  return outPath;
}

/// Reusable widget that displays an audio track's artwork in priority order:
/// 1. User-selected custom cover image file (from `AudioExtraMeta` or `AudioTagOverride`)
/// 2. User-selected gradient preset
/// 3. Embedded album art bytes
/// 4. Clean OLED music icon badge
class AudioArtworkWidget extends ConsumerWidget {
  const AudioArtworkWidget({
    super.key,
    required this.contentUri,
    this.embeddedBytes,
    this.size = 48,
    this.borderRadius = 12,
    this.iconSize,
    this.accentColor,
    this.audioMeta,
    this.customCoverPathOverride,
    this.resolveOverridesFromProvider = true,
  });

  final String contentUri;
  final Uint8List? embeddedBytes;
  final double size;
  final double borderRadius;
  final double? iconSize;
  final Color? accentColor;
  final AudioExtraMeta? audioMeta;
  final String? customCoverPathOverride;
  final bool resolveOverridesFromProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oh = context.ohColors;
    final accent = accentColor ?? Theme.of(context).colorScheme.primary;
    final effectiveIconSize = iconSize ?? (size * 0.46).clamp(16.0, 96.0);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final rawPixels = (size * dpr).round();
    final decodeDim = rawPixels <= 144
        ? 144
        : (rawPixels <= 256
            ? 256
            : (rawPixels <= 512 ? 512 : 768));

    final tagOverrideCover = resolveOverridesFromProvider
        ? ref.watch(
            audioCustomizationProvider.select(
              (s) => s.tagOverrideFor(contentUri)?.customCoverPath,
            ),
          )
        : null;
    final extCover = audioMeta?.customCoverPath ??
        (resolveOverridesFromProvider
            ? ref.watch(
                extendedMetadataProvider.select(
                  (s) => s.audioFor(contentUri).customCoverPath,
                ),
              )
            : null);

    final customPath = (customCoverPathOverride?.trim().isNotEmpty == true)
        ? customCoverPathOverride!.trim()
        : (extCover?.trim().isNotEmpty == true
            ? extCover!.trim()
            : (tagOverrideCover?.trim().isNotEmpty == true
                ? tagOverrideCover!.trim()
                : null));
    if (customPath != null && customPath.isNotEmpty) {
      final file = File(customPath);
      return RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: SizedBox(
            width: size,
            height: size,
            child: Image.file(
              file,
              key: ValueKey('audio_cover_file_$customPath'),
              fit: BoxFit.cover,
              cacheWidth: decodeDim,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) =>
                  _fallback(oh, accent, effectiveIconSize),
            ),
          ),
        ),
      );
    }

    final preset =
        AudioCoverGradientPreset.byId(audioMeta?.customGradientId);
    if (preset != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: preset.colors,
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.music_note_rounded,
          color: Colors.white.withValues(alpha: 0.92),
          size: effectiveIconSize,
        ),
      );
    }

    if (embeddedBytes != null && embeddedBytes!.isNotEmpty) {
      return RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: SizedBox(
            width: size,
            height: size,
            child: Image.memory(
              embeddedBytes!,
              fit: BoxFit.cover,
              cacheWidth: decodeDim,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) =>
                  _fallback(oh, accent, effectiveIconSize),
            ),
          ),
        ),
      );
    }

    return _fallback(oh, accent, effectiveIconSize);
  }

  Widget _fallback(OHThemeColors oh, Color accent, double effectiveIconSize) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.24),
            oh.surfaceElevated,
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        color: accent,
        size: effectiveIconSize,
      ),
    );
  }
}

/// Bottom sheet allowing the user to customize an audio track's cover/background
/// using either a local image (resized & persisted) or an OLED gradient preset.
class AudioCoverPickerSheet extends ConsumerStatefulWidget {
  const AudioCoverPickerSheet({
    super.key,
    required this.contentUri,
    required this.title,
  });

  final String contentUri;
  final String title;

  static Future<void> show(
    BuildContext context, {
    required String contentUri,
    required String title,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioCoverPickerSheet(
        contentUri: contentUri,
        title: title,
      ),
    );
  }

  @override
  ConsumerState<AudioCoverPickerSheet> createState() =>
      _AudioCoverPickerSheetState();
}

class _AudioCoverPickerSheetState extends ConsumerState<AudioCoverPickerSheet> {
  bool _isSaving = false;

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    setState(() => _isSaving = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: false,
      );
      final srcPath = result?.files.singleOrNull?.path;
      if (srcPath == null || srcPath.isEmpty) {
        if (mounted) setState(() => _isSaving = false);
        return;
      }

      final prevCover = ref
          .read(extendedMetadataProvider)
          .audioFor(widget.contentUri)
          .customCoverPath;
      final outPath = await persistPermanentAudioCover(
        sourcePath: srcPath,
        contentUri: widget.contentUri,
        previousCoverPath: prevCover,
      );
      if (outPath == null || outPath.isEmpty) {
        if (mounted) setState(() => _isSaving = false);
        return;
      }

      ref.read(extendedMetadataProvider.notifier).setAudioCustomCover(
            widget.contentUri,
            filePath: outPath,
          );
      final existingTagOv = ref
          .read(audioCustomizationProvider)
          .tagOverrideFor(widget.contentUri);
      if (existingTagOv != null) {
        ref.read(audioCustomizationProvider.notifier).saveSingleTagOverride(
              existingTagOv.copyWith(customCoverPath: outPath),
            );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.audioSetCustomCover ??
                (isRtl
                    ? 'تم تعيين خلفية المقطع الصوتي'
                    : 'Custom audio cover saved'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.audioCoverSaveFailed ??
                (isRtl ? 'تعذر حفظ الصورة' : 'Failed to save cover image'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final meta = ref
        .watch(extendedMetadataProvider.select((s) => s.audioFor(widget.contentUri)));

    return Container(
      decoration: BoxDecoration(
        color: oh.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: oh.borderHairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: oh.borderHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  AudioArtworkWidget(
                    contentUri: widget.contentUri,
                    audioMeta: meta,
                    size: 52,
                    borderRadius: 14,
                    accentColor: accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRtl ? 'تخصيص خلفية وغلاف الأوديو' : 'Audio Cover & Background',
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: OHTheme.contrastSafeOnColor(accent),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isSaving ? null : _pickImage,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_rounded, size: 20),
                label: Text(
                  isRtl ? 'اختيار صورة من المعرض' : 'Choose Image from Gallery',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isRtl ? 'تدرجات لونية جاهزة' : 'Curated OLED Gradients',
                style: TextStyle(
                  color: oh.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.0,
                ),
                itemCount: AudioCoverGradientPreset.all.length,
                itemBuilder: (ctx, i) {
                  final preset = AudioCoverGradientPreset.all[i];
                  final selected = meta.customGradientId == preset.id;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      ref
                          .read(extendedMetadataProvider.notifier)
                          .setAudioCustomCover(
                            widget.contentUri,
                            gradientId: preset.id,
                          );
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: preset.colors,
                        ),
                        border: Border.all(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.12),
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 24,
                            )
                          : null,
                    ),
                  );
                },
              ),
              if (meta.hasCustomCover) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: oh.textSecondary,
                    side: BorderSide(color: oh.borderHairline),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    final prevPath = ref
                        .read(extendedMetadataProvider)
                        .audioFor(widget.contentUri)
                        .customCoverPath;
                    if (prevPath != null && prevPath.isNotEmpty) {
                      FileImage(File(prevPath)).evict();
                    }
                    ref
                        .read(extendedMetadataProvider.notifier)
                        .setAudioCustomCover(widget.contentUri, clear: true);
                    final existingOv = ref
                        .read(audioCustomizationProvider)
                        .tagOverrideFor(widget.contentUri);
                    if (existingOv != null &&
                        existingOv.customCoverPath != null) {
                      ref
                          .read(audioCustomizationProvider.notifier)
                          .saveSingleTagOverride(
                            existingOv.copyWith(clearCustomCoverPath: true),
                          );
                    }
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    isRtl ? 'استعادة الغلاف الافتراضي' : 'Reset Default Cover',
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
