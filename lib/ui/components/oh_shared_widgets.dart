import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_thumbnail_provider.dart';

class OhBrandLogoMark extends StatelessWidget {
  const OhBrandLogoMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Image.asset(
      'assets/brand/oh_brand_logo.png',
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.play_circle_filled_rounded,
        size: size,
        color: accent,
      ),
    );
  }
}

class VideoThumbnailBox extends ConsumerStatefulWidget {
  const VideoThumbnailBox({
    super.key,
    required this.contentUri,
    this.fit = BoxFit.cover,
    this.iconSize = 26,
  });

  final String? contentUri;
  final BoxFit fit;
  final double iconSize;

  @override
  ConsumerState<VideoThumbnailBox> createState() => _VideoThumbnailBoxState();
}

class _VideoThumbnailBoxState extends ConsumerState<VideoThumbnailBox> {
  Uint8List? _bytes;
  String? _loadedUri;
  int _loadedWidth = 480;
  int _loadedHeight = 270;

  @override
  void didUpdateWidget(covariant VideoThumbnailBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentUri != widget.contentUri) {
      _bytes = null;
      _loadedUri = null;
    }
  }

  void _ensureLoaded(int width, int height) {
    final uri = widget.contentUri;
    if (uri == null || uri.isEmpty) {
      _bytes = null;
      _loadedUri = null;
      return;
    }
    if (_loadedUri == uri &&
        _loadedWidth == width &&
        _loadedHeight == height) {
      return;
    }
    final provider = ref.read(videoThumbnailProvider);
    final cached = provider.getCached(uri, width: width, height: height);
    if (cached != null) {
      _bytes = cached;
      _loadedUri = uri;
      _loadedWidth = width;
      _loadedHeight = height;
      return;
    }
    _bytes = null;
    _loadedUri = uri;
    _loadedWidth = width;
    _loadedHeight = height;
    provider.load(uri, width: width, height: height).then((data) {
      if (!mounted ||
          _loadedUri != uri ||
          _loadedWidth != width ||
          _loadedHeight != height ||
          data == null) {
        return;
      }
      setState(() => _bytes = data);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.hasBoundedWidth ? constraints.maxWidth : 160.0;
        final h = constraints.hasBoundedHeight ? constraints.maxHeight : 90.0;
        final bucket = VideoThumbnailProvider.bucketDimensions(w, h, dpr);
        _ensureLoaded(bucket.width, bucket.height);

        final bytes = _bytes;
        if (bytes != null) {
          return RepaintBoundary(
            child: Image.memory(
              bytes,
              fit: widget.fit,
              cacheWidth: bucket.width,
              gaplessPlayback: true,
              width: double.infinity,
              height: double.infinity,
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            gradient: _gradientForUri(widget.contentUri),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.movie_rounded,
            color: OHPalette.textMuted.withValues(alpha: 0.7),
            size: widget.iconSize,
          ),
        );
      },
    );
  }

  LinearGradient _gradientForUri(String? uri) {
    if (uri == null || uri.isEmpty) {
      return const LinearGradient(
        colors: [OHPalette.surfaceElevated, OHPalette.surfaceCard],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    final hash = uri.hashCode.abs() % 4;
    return switch (hash) {
      0 => const LinearGradient(
          colors: [Color(0xFF1A2942), Color(0xFF0E131D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      1 => const LinearGradient(
          colors: [Color(0xFF2B1A2E), Color(0xFF110F18)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      2 => const LinearGradient(
          colors: [Color(0xFF152A2E), Color(0xFF0D1418)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      _ => const LinearGradient(
          colors: [Color(0xFF2B2216), Color(0xFF12110E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
    };
  }
}

class MiniBadge extends StatelessWidget {
  const MiniBadge({
    super.key,
    required this.text,
    this.highlighted = false,
  });

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: highlighted
            ? accent.withValues(alpha: 0.18)
            : OHPalette.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: highlighted
            ? Border.all(color: accent.withValues(alpha: 0.6), width: 0.6)
            : null,
      ),
      child: Text(
        Formatters.ltrIsolate(text),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: highlighted ? accent : OHPalette.textSecondary,
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.countLabel,
  });

  final String title;
  final String? countLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (countLabel != null)
            Text(
              countLabel!,
              style: Theme.of(context).textTheme.labelMedium,
            ),
        ],
      ),
    );
  }
}
