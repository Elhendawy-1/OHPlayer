import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_top_toast.dart';

/// Full-screen pure `#000000` OLED Cover Art Zoom & Save Viewer.
class AudioCoverViewerScreen extends ConsumerStatefulWidget {
  const AudioCoverViewerScreen({
    super.key,
    required this.track,
    this.artworkBytes,
    this.customCoverPath,
    this.onSaveToGallery,
    this.onShareCover,
  });

  final AudioItem track;
  final Uint8List? artworkBytes;
  final String? customCoverPath;
  final Future<bool> Function(Uint8List bytes)? onSaveToGallery;
  final Future<bool> Function(Uint8List bytes)? onShareCover;

  static Future<void> show(
    BuildContext context, {
    required AudioItem track,
    Uint8List? artworkBytes,
    String? customCoverPath,
    Future<bool> Function(Uint8List bytes)? onSaveToGallery,
    Future<bool> Function(Uint8List bytes)? onShareCover,
  }) {
    return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => AudioCoverViewerScreen(
          track: track,
          artworkBytes: artworkBytes,
          customCoverPath: customCoverPath,
          onSaveToGallery: onSaveToGallery,
          onShareCover: onShareCover,
        ),
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  ConsumerState<AudioCoverViewerScreen> createState() =>
      _AudioCoverViewerScreenState();
}

class _AudioCoverViewerScreenState extends ConsumerState<AudioCoverViewerScreen>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformCtrl = TransformationController();
  final GlobalKey _viewerKey = GlobalKey();
  late final AnimationController _zoomAnimCtrl;
  Animation<Matrix4>? _zoomAnim;
  Offset? _lastDoubleTapGlobalPos;

  Uint8List? _bytes;
  ({int width, int height})? _resolution;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isSharing = false;
  bool _chromeVisible = true;

  @override
  void initState() {
    super.initState();
    _zoomAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        final anim = _zoomAnim;
        if (anim != null) {
          _transformCtrl.value = anim.value;
        }
      });

    final initialCustomPath = _resolveCustomCoverPath();
    if (initialCustomPath != null && initialCustomPath.isNotEmpty) {
      // Always prefer user-picked / stored custom cover before embedded bytes.
      _isLoading = true;
      Future.microtask(() => _loadArtworkBytes(customPath: initialCustomPath));
    } else if (widget.artworkBytes != null && widget.artworkBytes!.isNotEmpty) {
      _bytes = widget.artworkBytes;
      _resolution = _extractHeaderResolution(widget.artworkBytes!);
      if (_resolution == null) {
        Future.microtask(() => _decodeResolutionAsync(widget.artworkBytes!));
      }
    } else {
      _isLoading = true;
      Future.microtask(_loadArtworkBytes);
    }
  }

  @override
  void dispose() {
    _zoomAnimCtrl.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  String? _resolveCustomCoverPath() {
    final explicit = widget.customCoverPath?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    final extPath = ref
        .read(extendedMetadataProvider)
        .audioFor(widget.track.contentUri)
        .customCoverPath
        ?.trim();
    if (extPath != null && extPath.isNotEmpty) return extPath;

    final overridePath = ref
        .read(audioCustomizationProvider)
        .tagOverrides[widget.track.contentUri]
        ?.customCoverPath
        ?.trim();
    if (overridePath != null && overridePath.isNotEmpty) return overridePath;

    return null;
  }

  ({int width, int height})? _extractHeaderResolution(Uint8List bytes) {
    try {
      final info = img.findDecoderForData(bytes)?.startDecode(bytes);
      if (info != null && info.width > 0 && info.height > 0) {
        return (width: info.width, height: info.height);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _loadArtworkBytes({String? customPath}) async {
    if (!mounted) return;
    Uint8List? loaded;

    try {
      final resolvedCustom = customPath ?? _resolveCustomCoverPath();
      if (resolvedCustom != null && resolvedCustom.isNotEmpty) {
        final file = File(resolvedCustom);
        if (file.existsSync()) {
          loaded = file.readAsBytesSync();
        }
      }
      if ((loaded == null || loaded.isEmpty) &&
          widget.artworkBytes != null &&
          widget.artworkBytes!.isNotEmpty) {
        loaded = widget.artworkBytes;
      }
      if (loaded == null || loaded.isEmpty) {
        loaded = await ref.read(platformBridgeProvider).getAudioArtwork(
              widget.track.contentUri,
              albumId: widget.track.albumId,
            );
      }
    } catch (_) {
      loaded = widget.artworkBytes;
    }

    if (!mounted) return;
    final resolvedBytes = (loaded != null && loaded.isNotEmpty) ? loaded : null;
    final fastRes =
        resolvedBytes != null ? _extractHeaderResolution(resolvedBytes) : null;
    setState(() {
      _bytes = resolvedBytes;
      _resolution = fastRes;
      _isLoading = false;
    });
    if (resolvedBytes != null && fastRes == null) {
      await _decodeResolutionAsync(resolvedBytes);
    }
  }

  Future<void> _decodeResolutionAsync(Uint8List bytes) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
      final w = image.width;
      final h = image.height;
      if (!mounted) return;
      if (w > 0 && h > 0) {
        setState(() => _resolution = (width: w, height: h));
      }
    } catch (_) {
      // Non-decodable or mock bytes: resolution badge simply omitted.
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  void _handleDoubleTap() {
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    final Matrix4 target;
    if (currentScale > 1.25) {
      target = Matrix4.identity();
    } else {
      const targetScale = 2.5;
      Offset focal = Offset.zero;
      final renderObj = _viewerKey.currentContext?.findRenderObject();
      if (renderObj is RenderBox && renderObj.hasSize) {
        final global = _lastDoubleTapGlobalPos;
        if (global != null) {
          final local = renderObj.globalToLocal(global);
          focal = Offset(
            local.dx.clamp(0.0, renderObj.size.width),
            local.dy.clamp(0.0, renderObj.size.height),
          );
        } else {
          focal = Offset(renderObj.size.width / 2, renderObj.size.height / 2);
        }
      }
      target = Matrix4.identity()
        ..translateByDouble(
          -focal.dx * (targetScale - 1.0),
          -focal.dy * (targetScale - 1.0),
          0,
          1,
        )
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _transformCtrl.value = target;
      return;
    }

    _zoomAnim = Matrix4Tween(
      begin: _transformCtrl.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _zoomAnimCtrl, curve: Curves.easeOutCubic),
    );
    _zoomAnimCtrl.forward(from: 0);
  }

  bool _isPngBytes(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
  }

  Future<void> _saveToGallery() async {
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty || _isSaving) return;
    final l10n = AppLocalizations.of(context)!;

    if (widget.onSaveToGallery != null) {
      setState(() => _isSaving = true);
      final ok = await widget.onSaveToGallery!(bytes);
      if (!mounted) return;
      setState(() => _isSaving = false);
      showOhTopToast(
        context,
        ok ? l10n.audioCoverSavedGallery : l10n.audioCoverSaveFailed,
        icon: ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      var albumGranted = await Gal.hasAccess(toAlbum: true) ||
          await Gal.requestAccess(toAlbum: true);
      var saveGranted = albumGranted;
      if (!albumGranted) {
        saveGranted = await Gal.hasAccess(toAlbum: false) ||
            await Gal.requestAccess(toAlbum: false);
      }
      if (!saveGranted) {
        if (mounted) {
          showOhTopToast(
            context,
            l10n.audioCoverSaveFailed,
            icon: Icons.error_outline_rounded,
          );
        }
        return;
      }

      final safeName = widget.track.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\u0600-\u06FF]'), '_')
          .trim();
      final prefix = safeName.isEmpty ? 'OHCover' : safeName;
      await Gal.putImageBytes(
        bytes,
        album: albumGranted ? 'OH Player' : null,
        name: '${prefix}_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (!mounted) return;
      showOhTopToast(
        context,
        l10n.audioCoverSavedGallery,
        icon: Icons.download_done_rounded,
      );
    } catch (_) {
      if (!mounted) return;
      showOhTopToast(
        context,
        l10n.audioCoverSaveFailed,
        icon: Icons.error_outline_rounded,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareCover() async {
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty || _isSharing) return;
    final l10n = AppLocalizations.of(context)!;

    if (widget.onShareCover != null) {
      setState(() => _isSharing = true);
      await widget.onShareCover!(bytes);
      if (mounted) setState(() => _isSharing = false);
      return;
    }

    setState(() => _isSharing = true);
    try {
      final isPng = _isPngBytes(bytes);
      final ext = isPng ? 'png' : 'jpg';
      final mime = isPng ? 'image/png' : 'image/jpeg';
      final tempDir = await getTemporaryDirectory();
      final outPath = p.join(
        tempDir.path,
        'oh_cover_${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      await File(outPath).writeAsBytes(bytes, flush: true);

      final res = await ref.read(platformBridgeProvider).shareMedia(
        items: [
          {
            'contentUri': Uri.file(outPath).toString(),
            'filePath': outPath,
            'mimeType': mime,
          },
        ],
        chooserTitle: widget.track.title,
      );
      if (!res.success && mounted) {
        showOhTopToast(
          context,
          res.errorMessage ?? l10n.shareFailedNotice,
          icon: Icons.error_outline_rounded,
        );
      }
    } catch (_) {
      if (mounted) {
        showOhTopToast(
          context,
          l10n.shareFailedNotice,
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final hasBytes = _bytes != null && _bytes!.isNotEmpty;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final chromeDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

    return Scaffold(
      backgroundColor: Colors.black,
      body: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Center interactive artwork canvas
            GestureDetector(
              key: const ValueKey('cover_viewer_canvas'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _chromeVisible = !_chromeVisible),
              onDoubleTapDown: (details) =>
                  _lastDoubleTapGlobalPos = details.globalPosition,
              onDoubleTap: hasBytes ? _handleDoubleTap : null,
              child: Center(
                child: _isLoading
                    ? CircularProgressIndicator(color: accent)
                    : hasBytes
                        ? SizedBox.expand(
                            key: _viewerKey,
                            child: InteractiveViewer(
                              key: const ValueKey('cover_viewer_interactive'),
                              transformationController: _transformCtrl,
                              minScale: 1.0,
                              maxScale: 5.0,
                              clipBehavior: Clip.none,
                              child: Center(
                                child: Image.memory(
                                  _bytes!,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, _, _) =>
                                      _buildEmptyArtwork(l10n, accent),
                                ),
                              ),
                            ),
                          )
                        : _buildEmptyArtwork(l10n, accent),
              ),
            ),

            // Top OLED header bar
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_chromeVisible,
                child: AnimatedOpacity(
                  opacity: _chromeVisible ? 1.0 : 0.0,
                  duration: chromeDuration,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xE6000000),
                          Color(0x00000000),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          8,
                          8,
                          12,
                          16,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              key: const ValueKey('cover_viewer_close_btn'),
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: OHPalette.textPrimary,
                              ),
                              tooltip: MaterialLocalizations.of(context)
                                  .backButtonTooltip,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                l10n.audioCoverViewerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OHPalette.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_resolution != null)
                              Flexible(
                                flex: 0,
                                child: Container(
                                  key: const ValueKey(
                                    'cover_viewer_resolution_badge',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OHPalette.surfaceCard,
                                    borderRadius:
                                        BorderRadius.circular(OHRadii.pill),
                                    border: Border.all(
                                      color: OHPalette.borderHairline,
                                    ),
                                  ),
                                  child: Text(
                                    Formatters.ltrIsolate(
                                      '${_resolution!.width} × ${_resolution!.height} px',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OHPalette.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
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

            // Bottom metadata & actions OLED glass bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_chromeVisible,
                child: AnimatedOpacity(
                  opacity: _chromeVisible ? 1.0 : 0.0,
                  duration: chromeDuration,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Color(0xF5000000),
                          Color(0xCC000000),
                          Color(0x00000000),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              widget.track.title,
                              textDirection: !RegExp(r'[\u0590-\u08FF]')
                                      .hasMatch(widget.track.title)
                                  ? TextDirection.ltr
                                  : null,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Builder(
                              builder: (_) {
                                final sub = [
                                  if (widget.track.artist.trim().isNotEmpty)
                                    widget.track.artist.trim(),
                                  if (widget.track.album.trim().isNotEmpty)
                                    widget.track.album.trim(),
                                ].join(' • ');
                                return Text(
                                  sub,
                                  textDirection: !RegExp(r'[\u0590-\u08FF]')
                                          .hasMatch(sub)
                                      ? TextDirection.ltr
                                      : null,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OHPalette.textSecondary,
                                    fontSize: 13,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            LayoutBuilder(
                              builder: (ctx, constraints) {
                                final stackActions =
                                    MediaQuery.textScalerOf(ctx).scale(14.0) >
                                            18.5 ||
                                        constraints.maxWidth < 310;
                                final saveBtn = FilledButton.icon(
                                  key: const ValueKey('cover_viewer_save_btn'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: onAccent,
                                    disabledBackgroundColor:
                                        OHPalette.surfaceElevated,
                                    disabledForegroundColor:
                                        OHPalette.textMuted,
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: (hasBytes && !_isSaving)
                                      ? _saveToGallery
                                      : null,
                                  icon: _isSaving
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: onAccent,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.download_rounded,
                                          size: 20,
                                        ),
                                  label: Text(
                                    l10n.audioCoverSaveGallery,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                                final shareBtn = OutlinedButton.icon(
                                  key: const ValueKey(
                                    'cover_viewer_share_btn',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: OHPalette.textPrimary,
                                    disabledForegroundColor:
                                        OHPalette.textMuted,
                                    side: const BorderSide(
                                      color: OHPalette.glassStroke,
                                    ),
                                    backgroundColor: OHPalette.surfaceCard,
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: (hasBytes && !_isSharing)
                                      ? _shareCover
                                      : null,
                                  icon: _isSharing
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: OHPalette.textPrimary,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.share_rounded,
                                          size: 19,
                                        ),
                                  label: Text(
                                    l10n.actionShare,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                                if (stackActions) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      saveBtn,
                                      const SizedBox(height: 10),
                                      shareBtn,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: saveBtn),
                                    const SizedBox(width: 12),
                                    Expanded(child: shareBtn),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyArtwork(AppLocalizations l10n, Color accent) {
    return Container(
      width: 240,
      height: 240,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.album_rounded,
              color: accent,
              size: 38,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.audioCoverNoArtwork,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OHPalette.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
