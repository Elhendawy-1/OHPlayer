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
              Icons.headphones_rounded,
              'صوتيات وبودكاست متكاملة',
              'قائمة تشغيل التالية، مؤقت نوم الصوت، علامات صوتية، تخطي الصمت، تشغيل أي فيديو كصوت فقط واستخراج MP3/M4A أوفلاين.',
            ),
            (
              Icons.usb_rounded,
              'دعم فلاشة USB وكارت الذاكرة',
              'تصفح وشغّل الفيديوهات مباشرة من وحدات التخزين الخارجية مع اختصارات سريعة للأيقونة وويدجت OLED.',
            ),
            (
              Icons.bar_chart_rounded,
              'إحصائيات محلية ومعلومات الملفات',
              'شاشة إحصائيات المشاهدة والوقت الموفّر، دليل الإيماءات التفاعلي، واقتراحات المكتبة الذكية.',
            ),
            (
              Icons.lock_rounded,
              'تعزيز أمان الخزنة الخاصة',
              'التحقق من الرمز الحالي قبل تغييره، تأكيد الاستعادة إلى المكتبة، ودعم المجلدات المقفولة بالكامل.',
            ),
          ]
        : const [
            (
              Icons.headphones_rounded,
              'Full Audio & Podcast Suite',
              'Up-Next Queue, Sleep Timer, Audio Bookmarks, Skip Silence, Play Video as Audio-Only & offline .m4a extraction.',
            ),
            (
              Icons.usb_rounded,
              'USB OTG & System Integration',
              'Browse & play directly from USB/SD storage, App Icon Quick Shortcuts, Multi-File Open-In Queue & OLED Widget.',
            ),
            (
              Icons.bar_chart_rounded,
              'Watch Stats & Rich Media Info',
              'Local watch time & time-saved insights, interactive Visual Gesture Guide & Smart Library Hints.',
            ),
            (
              Icons.lock_rounded,
              'Hardened Private Vault',
              'Current PIN verification on change, unhide confirmation dialog & Locked Folders management inside Vault.',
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
