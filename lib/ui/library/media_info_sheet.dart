import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';

class MediaInfoSheet extends StatelessWidget {
  const MediaInfoSheet({super.key, required this.video});

  final VideoItem video;

  static Future<void> show(BuildContext context, {required VideoItem video}) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MediaInfoSheet(video: video),
    );
  }

  static int _gcd(int a, int b) {
    var x = a.abs();
    var y = b.abs();
    while (y != 0) {
      final t = y;
      y = x % y;
      x = t;
    }
    return x == 0 ? 1 : x;
  }

  static String computeAspectRatioLabel(int width, int height) {
    if (width <= 0 || height <= 0) return '—';
    final g = _gcd(width, height);
    final rw = width ~/ g;
    final rh = height ~/ g;
    return '$rw:$rh';
  }

  static String computeBitrateLabel(int sizeBytes, int durationMs) {
    if (sizeBytes <= 0 || durationMs <= 0) return '—';
    final bps = (sizeBytes * 8) / (durationMs / 1000.0);
    if (bps >= 1000000) {
      return '${(bps / 1000000).toStringAsFixed(1)} Mbps';
    }
    return '${(bps / 1000).round()} kbps';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final pathText =
        video.filePath.isNotEmpty ? video.filePath : video.contentUri;
    final resLabel = video.width > 0 && video.height > 0
        ? '${video.width}×${video.height}${video.resolutionBadge != null ? ' (${video.resolutionBadge})' : ''}'
        : '—';
    final pct = (video.progressFraction * 100).round();

    return OhBottomSheetContainer(
      title: l10n.mediaInfoTitle,
      subtitle: video.displayName,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _InfoRow(
              label: l10n.mediaInfoResolution,
              value: Formatters.ltrIsolate(resLabel),
            ),
            _InfoRow(
              label: l10n.mediaInfoAspectRatio,
              value: Formatters.ltrIsolate(
                computeAspectRatioLabel(video.width, video.height),
              ),
            ),
            _InfoRow(
              label: l10n.mediaInfoDuration,
              value: Formatters.ltrIsolate(
                Formatters.formatDurationMs(video.durationMs),
              ),
            ),
            _InfoRow(
              label: l10n.mediaInfoFileSize,
              value: Formatters.ltrIsolate(
                Formatters.formatFileSize(video.sizeBytes),
              ),
            ),
            _InfoRow(
              label: l10n.mediaInfoBitrate,
              value: Formatters.ltrIsolate(
                computeBitrateLabel(video.sizeBytes, video.durationMs),
              ),
            ),
            _InfoRow(
              label: l10n.mediaInfoContainer,
              value: Formatters.ltrIsolate(
                '${video.containerBadge} · ${video.mimeType}',
              ),
            ),
            _InfoRow(
              label: l10n.mediaInfoFolder,
              value: video.folderName,
            ),
            _InfoRow(
              label: l10n.mediaInfoProgress,
              value: Formatters.ltrIsolate('$pct%'),
            ),
            _InfoRow(
              label: l10n.mediaInfoSavedSpeed,
              value: Formatters.ltrIsolate('${video.savedSpeed}x'),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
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
                            color: colors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: pathText));
                          if (context.mounted) {
                            showOhSnackBar(context, l10n.mediaInfoPathCopied);
                          }
                        },
                        icon: Icon(Icons.copy_rounded, size: 14, color: accent),
                        label: Text(
                          l10n.mediaInfoCopyPath,
                          style: TextStyle(
                            color: accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    Formatters.ltrIsolate(pathText),
                    style: TextStyle(
                      color: colors.textMuted,
                      fontSize: 11,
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
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
