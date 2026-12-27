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
              Icons.transcribe_rounded,
              'تحويل الكلام إلى نص أوفلاين (EN / الفصحى / العامية المصرية)',
              'محرك whisper.cpp v1.7.6 مدمج محلياً مع إدارة النماذج ودعم العامية المصرية بدون رفع ملفاتك.',
            ),
            (
              Icons.graphic_eq_rounded,
              'تخطي الصمت الذكي V2 للفيديو والصوت',
              'تحليل صوتي ذكي بفلترة ترددات الكلام وتتبع الضوضاء وحماية الموسيقى وإعدادات مخصصة.',
            ),
            (
              Icons.downloading_rounded,
              'مركز مهام الخلفية والتحديثات والتصدير',
              'تحديثات قابلة للاستئناف مع تحقق SHA-256، وتصدير GIF/MP4 مباشر إلى MediaStore دون البقاء في الشاشة.',
            ),
            (
              Icons.palette_rounded,
              'ثيمات Light / Dark / AMOLED وتخصيص شامل',
              'ألوان مخصصة بمعيار WCAG 2.1، تفعيل مكتبة الصوتيات افتراضياً مع المشغّل الكامل، وتوطين كامل عربي/إنجليزي.',
            ),
          ]
        : const [
            (
              Icons.transcribe_rounded,
              'Offline Speech-to-Text (EN / MSA / Egyptian Arabic)',
              'Bundled whisper.cpp v1.7.6 JNI engine with offline model manager and dedicated Egyptian Arabic mode.',
            ),
            (
              Icons.graphic_eq_rounded,
              'Intelligent Skip Silence V2',
              'Voice-band VAD with adaptive noise floor, music-aware protection, and dedicated Video/Audio settings.',
            ),
            (
              Icons.downloading_rounded,
              'Global Background Tasks, Updates & Exports',
              'Resumable HTTP Range updates with SHA-256 verification and background MediaStore GIF/MP4 exports.',
            ),
            (
              Icons.palette_rounded,
              'Light / Dark / AMOLED Redesign & Audio Suite',
              'Custom accent picker with true WCAG 2.1 contrast, default Audio Library & Full Player, and full EN/AR localization.',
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
