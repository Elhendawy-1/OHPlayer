import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/store/extended_metadata_store.dart';
import '../components/oh_dialogs.dart';

/// 7-day in-app Recycle Bin with instant Restore & permanent delete.
class RecycleBinScreen extends ConsumerWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final accent = Theme.of(context).colorScheme.primary;
    final ext = ref.watch(extendedMetadataProvider);
    final notifier = ref.read(extendedMetadataProvider.notifier);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final entries = ext.trash.values.toList()
      ..sort((a, b) => b.trashedAtMs.compareTo(a.trashedAtMs));

    return Scaffold(
      backgroundColor: OHPalette.trueBlack,
      appBar: AppBar(
        backgroundColor: OHPalette.trueBlack,
        title: Text(
          isAr ? 'سلة المحذوفات (7 أيام)' : 'Recycle Bin (7 Days)',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (entries.isNotEmpty)
            TextButton(
              onPressed: () async {
                final ok = await OhConfirmDialog.show(
                  context,
                  title: isAr ? 'إفراغ السلة؟' : 'Empty Recycle Bin?',
                  message: isAr
                      ? 'سيتم مسح جميع العناصر (${entries.length}) نهائيًا.'
                      : 'Permanently remove all ${entries.length} items from Recycle Bin?',
                  confirmLabel: isAr ? 'إفراغ' : 'Empty',
                  cancelLabel: isAr ? 'إلغاء' : 'Cancel',
                  isDanger: true,
                );
                if (!ok) return;
                for (final e in entries) {
                  notifier.removeFromTrash(e.contentUri);
                }
              },
              child: Text(
                isAr ? 'إفراغ' : 'Empty',
                style: const TextStyle(color: OHPalette.cinemaRed),
              ),
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.delete_outline_rounded,
                      size: 46,
                      color: OHPalette.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAr
                          ? 'سلة المحذوفات فارغة\nالعناصر المحذوفة تُحفظ هنا لمدة 7 أيام قبل الحذف النهائي.'
                          : 'Recycle Bin is empty.\nDeleted items stay here for 7 days for safe recovery.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final daysLeft = entry.remainingDays(nowMs);
                return Material(
                  color: OHPalette.surfaceCard,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: OHPalette.borderHairline),
                  ),
                  child: ListTile(
                    title: Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OHPalette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      isAr
                          ? '${Formatters.formatFileSize(entry.sizeBytes)} · متبقٍ $daysLeft يوم'
                          : '${Formatters.formatFileSize(entry.sizeBytes)} · ${daysLeft}d left',
                      style: const TextStyle(
                        color: OHPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: isAr ? 'استعادة' : 'Restore',
                          icon: Icon(Icons.restore_rounded, color: accent),
                          onPressed: () {
                            notifier.restoreFromTrash(entry.contentUri);
                            showOhSnackBar(
                              context,
                              isAr ? 'تمت الاستعادة' : 'Restored',
                            );
                          },
                        ),
                        IconButton(
                          tooltip: isAr ? 'حذف نهائي' : 'Delete forever',
                          icon: const Icon(
                            Icons.delete_forever_rounded,
                            color: OHPalette.cinemaRed,
                          ),
                          onPressed: () =>
                              notifier.removeFromTrash(entry.contentUri),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
