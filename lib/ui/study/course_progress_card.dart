import 'package:flutter/material.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/study/study_progress_analyzer.dart';
import '../../l10n/app_localizations.dart';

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
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final progress = StudyProgressAnalyzer.computeProgress(videos);
    final left1x = Formatters.ltrIsolate(
      Formatters.formatDurationMs(progress.remainingDurationMs),
    );
    final leftFast = Formatters.ltrIsolate(
      Formatters.formatDurationMs(progress.remainingAtSpeedMs(speed)),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderHairline),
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
                  '${l10n.courseProgressTitle}: ${Formatters.ltrIsolate('${progress.completedCount}/${progress.totalCount} (${progress.completionPercent}%)')}',
                  style: TextStyle(
                    color: colors.textPrimary,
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
              backgroundColor: colors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${l10n.courseProgressRemainingAtSpeed(left1x, Formatters.ltrIsolate('1.0x'))} · ${l10n.courseProgressRemainingAtSpeed(leftFast, Formatters.ltrIsolate('${speed}x'))}',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
