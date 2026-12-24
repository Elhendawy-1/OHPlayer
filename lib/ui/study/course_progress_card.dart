import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/study/study_progress_analyzer.dart';

/// Displays Course / Series completion progress and remaining time at 1.0x & 1.5x.
class CourseProgressCard extends StatelessWidget {
  const CourseProgressCard({
    super.key,
    required this.videos,
    this.speed = 1.5,
  });

  final List<VideoItem> videos;
  final double speed;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final accent = Theme.of(context).colorScheme.primary;
    final progress = StudyProgressAnalyzer.computeProgress(videos);
    final left1x = Formatters.formatDurationMs(progress.remainingDurationMs);
    final leftFast =
        Formatters.formatDurationMs(progress.remainingAtSpeedMs(speed));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: OHPalette.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OHPalette.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'تقدمك: ${progress.completedCount} من ${progress.totalCount} (${progress.completionPercent}%)'
                      : 'Progress: ${progress.completedCount}/${progress.totalCount} (${progress.completionPercent}%)',
                  style: const TextStyle(
                    color: OHPalette.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.completionRatio,
              minHeight: 6,
              backgroundColor: OHPalette.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'المتبقي: $left1x · على سرعة ${speed}x: $leftFast'
                : 'Remaining: $left1x · at ${speed}x: $leftFast',
            style: const TextStyle(
              color: OHPalette.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
