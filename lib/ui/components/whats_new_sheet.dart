import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/oh_theme.dart';
import '../../l10n/app_localizations.dart';
import 'oh_dialogs.dart';

class WhatsNewSheet extends StatelessWidget {
  const WhatsNewSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const WhatsNewSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final items = isAr
        ? const [
            (
              Icons.play_circle_filled_rounded,
              'متابعة المشاهدة الفورية عند الخروج',
              'يظهر آخر فيديو شاهدته فوراً في صف «متابعة المشاهدة» بمجرد الخروج من المشغّل، مع حفظ لحظي وحماية كاملة للوضع المتخفي والخزنة الخاصة.',
            ),
            (
              Icons.headphones_rounded,
              'شريط الصوتيات المصغّر الدائم في كل التبويبات',
              'يتحرك شريط الصوتيات معك فوق شريط التنقل السفلي في الرئيسية والمجلدات والصوتيات والإعدادات، ويظل متاحاً عند الإيقاف المؤقت حتى تغلقه بنفسك.',
            ),
            (
              Icons.rocket_launch_rounded,
              'تنزيل تحديثات فائق السرعة + خيار المتصفح',
              'محرك تنزيل متعدد المسارات (HTTP Range) مباشرة من GitHub مع إيقاف واستئناف وتحقق SHA-256، وزر بديل للتنزيل عبر المتصفح.',
            ),
          ]
        : const [
            (
              Icons.play_circle_filled_rounded,
              'Instant Continue Watching on Exit',
              'Your latest watched video appears immediately as #1 in Continue Watching on exit, with instant persistence and strict Incognito & Vault isolation.',
            ),
            (
              Icons.headphones_rounded,
              'Persistent Global Audio Mini-Player',
              'Stays anchored above the bottom bar across Home, Folders, Audio & Settings—even while paused—until you close, swipe away, or play a video.',
            ),
            (
              Icons.rocket_launch_rounded,
              'High-Speed Parallel Updates & Browser Fallback',
              'Multi-connection HTTP Range downloader directly from GitHub with pause/resume, SHA-256 verification, and a one-tap Download in Browser option.',
            ),
          ];

    return OhBottomSheetContainer(
      title: l10n.whatsNewTitle,
      subtitle: l10n.whatsNewVersionBadge(AppConstants.currentAppVersion),
      maxHeightFactor: 0.78,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (icon, title, desc) in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, color: accent, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  desc,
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
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: OHTheme.contrastSafeOnColor(accent),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                l10n.whatsNewClose,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
