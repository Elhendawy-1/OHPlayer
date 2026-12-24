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
              Icons.widgets_rounded,
              'ويدجت متابعة المشاهدة بتصميم OLED متكامل',
              'تصميم سينمائي جديد بالكامل بحواف دائرية متوافقة مع النظام، صورة مصغّرة حقيقية من لحظة التوقف، الوقت المتبقي، شريط تقدم بلونك المفضل، وزر إضافة مباشر للشاشة الرئيسية.',
            ),
            (
              Icons.picture_in_picture_alt_rounded,
              'تحكم كامل داخل نافذة الصورة داخل صورة (PiP)',
              'أوقف وشغّل الفيلم، ارجع للخلف، قدّم للأمام، أو بدّل السرعة (1x / 1.5x / 2x) مباشرة من نافذة PiP المصغّرة والمشغّل العائم بدون الحاجة لتكبير الفيديو.',
            ),
            (
              Icons.swipe_vertical_rounded,
              'إيماءات قابلة للتخصيص الكامل',
              'الوضع الافتراضي: الصوت يمين والسطوع يسار، مع تبديل بضغطة واحدة وتخصيص التكبير والتصغير والسرعة والتقديم لأي منطقة.',
            ),
            (
              Icons.folder_special_rounded,
              'إجراءات المجلد ومؤقت المشاهدة الفعلي',
              'حذف، نقل، خزنة خاصة، قوائم تشغيل، ومؤقت يحسب وقت المشاهدة الفعلي فقط بدون التخطي أو الإيقاف المؤقت.',
            ),
          ]
        : const [
            (
              Icons.widgets_rounded,
              'Redesigned OLED Continue Watching Widget',
              'All-new cinematic media widget with live video thumbnail, rounded system corners, remaining time, dynamic accent progress bar, Resume/Library buttons, and 1-tap Add to Home Screen.',
            ),
            (
              Icons.picture_in_picture_alt_rounded,
              'Interactive Picture-in-Picture (PiP) Controls',
              'Play/Pause, Rewind, Fast-Forward, and cycle Playback Speed (1x / 1.5x / 2x) directly from the compact Android PiP window and floating mini-player.',
            ),
            (
              Icons.swipe_vertical_rounded,
              'Fully Customizable Player Gestures',
              'Right = Volume & Boost, Left = Brightness by default — swap sides in 1 tap or assign Zoom, Speed, Seek, or Off to any swipe zone.',
            ),
            (
              Icons.folder_special_rounded,
              'Folder Actions & Actual Watch Timer',
              'Long-press folder management backed by MediaStore plus accurate Watch Stats tracking real active viewing time only.',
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
