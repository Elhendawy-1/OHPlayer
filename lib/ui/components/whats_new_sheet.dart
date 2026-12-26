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
              Icons.system_update_rounded,
              'تحديثات مباشرة من GitHub داخل التطبيق',
              'إشعار تلقائي عند توفر إصدار جديد مع تمييز التحديث الضروري والروتيني، تحميل داخل التطبيق بشريط تقدم، وفتح المثبّت مباشرة.',
            ),
            (
              Icons.picture_in_picture_alt_rounded,
              'نافذة PiP موحّدة 16:9 وأزرار متناسقة',
              'أزرار تحكم دائرية متساوية تماماً (رجوع · تشغيل/إيقاف · تقديم) وتمركز مثالي للفيديو الطولي والعرضي على شاشة OLED سوداء.',
            ),
            (
              Icons.headphones_rounded,
              'تطوير شامل لتحكمات قسم الصوتيات',
              'مشغّل صوتي مصغّر مرفوع فوق الشريط السفلي بأربعة صفوف مريحة، استجابة فورية لجميع الأزرار، وقفل لمنع ارتداد شريط التمرير.',
            ),
            (
              Icons.folder_open_rounded,
              'رجوع متدرّج في شجرة المجلدات وخروج بضغطتين',
              'زر الرجوع داخل المجلدات الفرعية يرجع مستوى واحد للخلف، ومن الشاشة الرئيسية يتطلب ضغطتين خلال ثانيتين مع إشعار واضح.',
            ),
          ]
        : const [
            (
              Icons.system_update_rounded,
              'Direct GitHub In-App Updates',
              'Automatic release detection with Urgent vs Routine badges, in-app APK download progress bar, and direct Android installer launch.',
            ),
            (
              Icons.picture_in_picture_alt_rounded,
              'Unified 16:9 PiP & Equal Transport Buttons',
              'Three perfectly uniform circular buttons (Rewind · Play/Pause · Forward) with centered BoxFit.contain framing for both portrait and landscape videos.',
            ),
            (
              Icons.headphones_rounded,
              'Overhauled Audio Player Controls',
              'Clean 4-row mini player positioned above the floating dock with instant button response, smooth scrubbing, and seek-lock protection.',
            ),
            (
              Icons.folder_open_rounded,
              'Folder Tree Back Nav & Double-Back Exit',
              'System back steps up one folder level inside FolderTreeView, and Home requires double-back within 2s with a clear toast.',
            ),
          ];

    return OhBottomSheetContainer(
      title: l10n.whatsNewTitle,
      subtitle: l10n.whatsNewVersionBadge,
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
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: OHPalette.pureWhite,
                foregroundColor: Colors.black,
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
