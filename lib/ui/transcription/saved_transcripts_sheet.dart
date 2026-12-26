import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/transcription/transcription_service.dart';
import 'transcription_sheet.dart';

/// Library sheet listing all saved offline transcripts with instant full-text
/// search across titles and transcript bodies.
class SavedTranscriptsSheet extends ConsumerStatefulWidget {
  const SavedTranscriptsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SavedTranscriptsSheet(),
    );
  }

  @override
  ConsumerState<SavedTranscriptsSheet> createState() =>
      _SavedTranscriptsSheetState();
}

class _SavedTranscriptsSheetState extends ConsumerState<SavedTranscriptsSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final store = ref.read(dataStoreProvider);

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.82,
      decoration: BoxDecoration(
        color: oh.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: oh.borderHairline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: oh.borderHairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Icon(Icons.description_outlined, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isRtl ? 'مكتبة التفريغات النصية' : 'Saved Transcripts',
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: oh.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: oh.textPrimary),
                decoration: InputDecoration(
                  hintText: isRtl
                      ? 'ابحث في العناوين أو محتوى التفريغات...'
                      : 'Search titles or transcript text...',
                  hintStyle: TextStyle(color: oh.textMuted),
                  prefixIcon: Icon(Icons.search_rounded, color: oh.textMuted),
                  filled: true,
                  fillColor: oh.surfaceElevated,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: oh.borderHairline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: oh.borderHairline),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: StreamBuilder<List<MediaTranscript>>(
                stream: store.watchAllTranscripts(),
                builder: (ctx, snap) {
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final all = snap.data ?? const <MediaTranscript>[];
                  final filtered = _query.isEmpty
                      ? all
                      : all
                          .where(
                            (t) =>
                                t.mediaTitle.toLowerCase().contains(_query) ||
                                t.fullText.toLowerCase().contains(_query),
                          )
                          .toList();
                  if (filtered.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isRtl
                              ? 'لا توجد تفريغات نصية محفوظة بعد.\nيمكنك تحويل أي مقطع صوتي لنص من قائمة الـ 3 نقط أو من المشغل الكامل.'
                              : 'No saved transcripts yet.\nTranscribe any audio track from the 3-dot menu or Full Player.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: oh.textMuted,
                            fontSize: 13.5,
                            height: 1.5,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final item = filtered[i];
                      final isTextRtl =
                          TranscriptionLanguageMode.fromCode(item.languageMode)
                              .isRtl;
                      return Material(
                        color: oh.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => TranscriptionSheet.show(
                            context,
                            contentUri: item.contentUri,
                            title: item.mediaTitle,
                            durationMs: item.durationMs,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: oh.borderHairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.mediaTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: oh.textPrimary,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: oh.danger,
                                      ),
                                      onPressed: () =>
                                          store.deleteMediaTranscript(item.id),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: isTextRtl
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                                  child: Text(
                                    item.fullText.trim().isEmpty
                                        ? '—'
                                        : item.fullText.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: oh.textSecondary,
                                      fontSize: 12.5,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      item.languageMode,
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      Formatters.ltrIsolate(
                                        Formatters.formatDurationMs(
                                          item.durationMs,
                                        ),
                                      ),
                                      style: TextStyle(
                                        color: oh.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
