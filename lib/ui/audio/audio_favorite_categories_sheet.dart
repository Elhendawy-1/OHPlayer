import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../l10n/app_localizations.dart';

/// Bottom sheet for toggling Favorite status and assigning Favorite Categories
/// (with inline category creation) for one or more audio tracks.
class AudioFavoriteCategoriesSheet extends ConsumerStatefulWidget {
  const AudioFavoriteCategoriesSheet({
    super.key,
    required this.contentUris,
    this.title,
  });

  final List<String> contentUris;
  final String? title;

  static Future<void> show(
    BuildContext context, {
    required List<String> contentUris,
    String? title,
  }) {
    if (contentUris.isEmpty) return Future<void>.value();
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioFavoriteCategoriesSheet(
        contentUris: contentUris,
        title: title,
      ),
    );
  }

  @override
  ConsumerState<AudioFavoriteCategoriesSheet> createState() =>
      _AudioFavoriteCategoriesSheetState();
}

class _AudioFavoriteCategoriesSheetState
    extends ConsumerState<AudioFavoriteCategoriesSheet> {
  final TextEditingController _newCatCtrl = TextEditingController();
  bool _creating = false;
  String _selectedColorHex = '#3B82F6';
  late bool _isFavorite;
  late Set<String> _selectedCatIds;

  static const _colorOptions = [
    '#3B82F6',
    '#10B981',
    '#EF4444',
    '#F59E0B',
    '#8B5CF6',
    '#EC4899',
    '#14B8A6',
  ];

  @override
  void initState() {
    super.initState();
    final metaState = ref.read(extendedMetadataProvider);
    if (widget.contentUris.length == 1) {
      final meta = metaState.audioFor(widget.contentUris.first);
      _isFavorite = meta.isFavorite;
      _selectedCatIds = Set<String>.of(meta.favoriteCategoryIds);
    } else {
      _isFavorite = true;
      _selectedCatIds = {};
    }
  }

  @override
  void dispose() {
    _newCatCtrl.dispose();
    super.dispose();
  }

  void _createCategory() {
    final name = _newCatCtrl.text.trim();
    if (name.isEmpty) return;
    final created = ref
        .read(extendedMetadataProvider.notifier)
        .createAudioFavoriteCategory(name, colorHex: _selectedColorHex);
    if (created != null) {
      setState(() {
        _selectedCatIds.add(created.id);
        _isFavorite = true;
        _newCatCtrl.clear();
        _creating = false;
      });
    }
  }

  void _save() {
    final notifier = ref.read(extendedMetadataProvider.notifier);
    if (widget.contentUris.length == 1) {
      final uri = widget.contentUris.first;
      if (!_isFavorite) {
        notifier.setAudioFavoriteCategories(
          uri,
          const [],
          markFavorite: false,
        );
        final cur = ref.read(extendedMetadataProvider).audioFor(uri);
        if (cur.isFavorite) {
          notifier.toggleAudioFavorite(uri);
        }
      } else {
        notifier.setAudioFavoriteCategories(
          uri,
          _selectedCatIds.toList(),
          markFavorite: true,
        );
      }
    } else {
      if (_selectedCatIds.isEmpty) {
        notifier.batchAddAudioToFavoriteCategory(widget.contentUris);
      } else {
        for (final catId in _selectedCatIds) {
          notifier.batchAddAudioToFavoriteCategory(
            widget.contentUris,
            categoryId: catId,
          );
        }
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final categories = ref.watch(
      extendedMetadataProvider.select((s) => s.audioFavoriteCategories),
    );
    final isBatch = widget.contentUris.length > 1;

    return Material(
      color: oh.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: oh.borderHairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: oh.borderHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.favorite_rounded, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.audioFavoriteCategoriesTitle,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.title != null || isBatch)
                          Text(
                            isBatch
                                ? l10n.fileOpSelectedCount(
                                    widget.contentUris.length,
                                  )
                                : widget.title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _creating = !_creating),
                    icon: Icon(Icons.add_rounded, size: 18, color: accent),
                    label: Text(
                      l10n.audioFavoritesNewCategory,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (!isBatch) ...[
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  key: const ValueKey('fav_cat_mark_favorite_switch'),
                  contentPadding: EdgeInsets.zero,
                  value: _isFavorite,
                  activeTrackColor: accent,
                  title: Text(
                    l10n.audioAddFavorite,
                    style: TextStyle(
                      color: oh.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onChanged: (v) => setState(() {
                    _isFavorite = v;
                    if (!v) {
                      _selectedCatIds.clear();
                    }
                  }),
                ),
              ],
              if (_creating) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: oh.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: oh.borderHairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _newCatCtrl,
                        autofocus: true,
                        style: TextStyle(color: oh.textPrimary),
                        decoration: InputDecoration(
                          hintText: isRtl
                              ? 'اسم التصنيف (مثل: محاضرات، مراجعة)'
                              : 'Category name (e.g., Lectures)',
                          hintStyle: TextStyle(color: oh.textMuted),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onSubmitted: (_) => _createCategory(),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final hex in _colorOptions)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedColorHex = hex),
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(
                                        int.parse(
                                          'FF${hex.replaceFirst('#', '')}',
                                          radix: 16,
                                        ),
                                      ),
                                      border: Border.all(
                                        color: _selectedColorHex == hex
                                            ? oh.textPrimary
                                            : Colors.transparent,
                                        width: 2.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          FilledButton(
                            onPressed: _createCategory,
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor:
                                  OHTheme.contrastSafeOnColor(accent),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                            ),
                            child: Text(l10n.applyBtn),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (categories.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    isRtl
                        ? 'لا توجد تصنيفات بعد — اضغط "تصنيف جديد" لإنشاء قائمة مفضلة مخصصة.'
                        : 'No categories yet — tap "New" to create a custom favorite category.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: oh.textMuted, fontSize: 13),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    itemBuilder: (ctx, i) {
                      final cat = categories[i];
                      final checked = _selectedCatIds.contains(cat.id);
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: checked,
                        activeColor: cat.color,
                        title: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: cat.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                cat.name,
                                style: TextStyle(
                                  color: oh.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selectedCatIds.add(cat.id);
                              _isFavorite = true;
                            } else {
                              _selectedCatIds.remove(cat.id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              FilledButton(
                key: const ValueKey('fav_cat_save_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: OHTheme.contrastSafeOnColor(accent),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
                child: Text(
                  l10n.audioLyricsSaveAction,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
