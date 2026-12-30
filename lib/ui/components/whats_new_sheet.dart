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
      useRootNavigator: true,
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
              Icons.library_music_rounded,
              'مكتبة صوت احترافية: الفنانون والألبومات والأنواع والقوائم الذكية',
              'فصل تلقائي للفنانين المتعددين وفرز ذكي، وقوائم تلقائية (الأكثر استماعاً، المضاف حديثاً، لم يُشغّل)، وعرض هرمي لمجلدات الصوت وتخصيص كامل للتبويبات.',
            ),
            (
              Icons.lyrics_rounded,
              'كلمات متزامنة .lrc مع محرر وتكرار الأسطر A–B',
              'عرض كلمات مضمّنة أو ملفات .lrc مع تمرير تلقائي، والضغط على أي سطر للانتقال، وختم التوقيت المباشر، وتحديد أسطر A–B للتكرار.',
            ),
            (
              Icons.content_cut_rounded,
              'محرر الوسوم+ وعارض الغلاف وقص الصوت الاحترافي',
              'تعديل وسوم مقطع واحد أو عدة مقاطع دفعة واحدة، تكبير وحفظ غلاف الألبوم، وقص الصوت بمخطط موجي وتلاشي الدخول والخروج بصيغتي M4A وWAV.',
            ),
            (
              Icons.widgets_rounded,
              'ويدجت الصوت وأزرار الإشعارات والاختصارات المثبّتة',
              'تحكّم بالمفضلة والعشوائي والتكرار من الإشعارات وويدجت الشاشة الرئيسية، وثبّت اختصارات مباشرة لمجلداتك وقوائمك المفضلة.',
            ),
          ]
        : const [
            (
              Icons.library_music_rounded,
              'Pro Audio Library: Artists, Albums, Genres & Smart Playlists',
              'Multi-artist splitting, smart article-aware sorting, 4 auto playlists, hierarchical audio folder tree, and customizable audio tabs.',
            ),
            (
              Icons.lyrics_rounded,
              'Synced .lrc Lyrics, Live Stamper & Line A–B Repeat',
              'Auto-scrolling embedded and sidecar .lrc lyrics with tap-to-seek, timing offset, Tap-to-Sync editor, and line-based A–B looping.',
            ),
            (
              Icons.content_cut_rounded,
              'Tag Editor+, Cover Viewer & Waveform Audio Cutter',
              'Single and batch ID3 tag editing, pinch-to-zoom album artwork viewer, and precision waveform audio trimming with M4A/WAV fade export.',
            ),
            (
              Icons.widgets_rounded,
              'Audio Home Widget, Notification Controls & Shortcuts',
              'Customize Favorite, Shuffle & Repeat notification buttons, control audio from the OLED home widget, and pin folder/playlist shortcuts.',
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
