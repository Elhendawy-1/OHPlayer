import 'package:flutter/material.dart';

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
    final accent = Theme.of(context).colorScheme.primary;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final items = isAr
        ? const [
            (
              Icons.swipe_vertical_rounded,
              'إيماءات قابلة للتخصيص الكامل',
              'الوضع الافتراضي الجديد: الصوت يمين والسطوع يسار! ويمكنك الآن تبديل الجهتين بضغطة واحدة أو تخصيص التكبير والتصغير والسرعة والتقديم لأي منطقة.',
            ),
            (
              Icons.folder_special_rounded,
              'إجراءات المجلد بالضغط المطول',
              'حذف المجلد، نقله، نقله إلى الخزنة الخاصة، إضافته إلى قائمة تشغيل، تثبيته، إخفاؤه وإعادة تسميته من نافذة OLED أنيقة.',
            ),
            (
              Icons.timer_rounded,
              'مؤقت وقت المشاهدة الفعلي',
              'يحسب الوقت الفعلي الذي شاهدته فقط — مع استبعاد التخطي والتوقف المؤقت — لإحصائيات مشاهدة دقيقة.',
            ),
            (
              Icons.notifications_active_rounded,
              'إشعارات OLED علوية وتحسين المشغّل',
              'تنبيهات عائمة من الأعلى لا تغطي الأيقونات، إخفاء تلقائي عند التوقف بعد 2.5ث، وتحسين libmpv وإزالة نافذة الفيديو التالي.',
            ),
          ]
        : const [
            (
              Icons.swipe_vertical_rounded,
              'Fully Customizable Player Gestures',
              'New default: Right = Volume & Boost, Left = Brightness! Swap sides in 1 tap or assign Zoom, Speed, Seek, or Off to any swipe zone.',
            ),
            (
              Icons.folder_special_rounded,
              'Folder Long-Press Actions',
              'Delete, move, move to Private Vault, add to playlist, pin, hide & rename folders from a pure OLED sheet.',
            ),
            (
              Icons.timer_rounded,
              'Actual Watch Time Timer',
              'Tracks real active viewing seconds only — excluding skips and pauses — for accurate Watch Stats.',
            ),
            (
              Icons.notifications_active_rounded,
              'Top OLED Toasts & Clean Pause',
              'Smooth top pill toasts that never cover dock icons, 2.5s pause auto-hide, libmpv tuning & no Next-Video popup.',
            ),
          ];

    return OhBottomSheetContainer(
      title: l10n.whatsNewTitle,
      subtitle: l10n.whatsNewVersionBadge,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                            style: const TextStyle(
                              color: OHPalette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            style: const TextStyle(
                              color: OHPalette.textSecondary,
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
            const SizedBox(height: 6),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: OHPalette.pureWhite,
                foregroundColor: Colors.black,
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
          ],
        ),
      ),
    );
  }
}
