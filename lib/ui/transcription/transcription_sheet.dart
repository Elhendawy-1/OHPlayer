import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/transcription/transcription_service.dart';
import '../../data/search/speech_index.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import 'stt_models_sheet.dart';

/// Bottom sheet for offline Whisper transcription with language selector,
/// progress controls, RTL-aware timestamped viewer, search, and export actions.
class TranscriptionSheet extends ConsumerStatefulWidget {
  const TranscriptionSheet({
    super.key,
    required this.contentUri,
    required this.title,
    this.durationMs = 0,
    this.onSeekToMs,
  });

  final String contentUri;
  final String title;
  final int durationMs;
  final ValueChanged<int>? onSeekToMs;

  static Future<void> show(
    BuildContext context, {
    required String contentUri,
    required String title,
    int durationMs = 0,
    ValueChanged<int>? onSeekToMs,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TranscriptionSheet(
        contentUri: contentUri,
        title: title,
        durationMs: durationMs,
        onSeekToMs: onSeekToMs,
      ),
    );
  }

  @override
  ConsumerState<TranscriptionSheet> createState() => _TranscriptionSheetState();
}

class _TranscriptionSheetState extends ConsumerState<TranscriptionSheet> {
  TranscriptionLanguageMode _languageMode = TranscriptionLanguageMode.english;
  String _selectedModelId = WhisperModelSpec.baseQ51.id;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _savedTranscriptId;
  List<TranscriptSegment> _savedSegments = const [];
  bool _translateToEnglishOnTranscribe = false;
  List<TranscriptSegment>? _translatedSegments;
  bool _isTranslating = false;
  bool _showingTranslation = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitialData);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final notifier = ref.read(transcriptionServiceProvider.notifier);
    final downloaded = await notifier.listDownloadedModels();
    if (mounted &&
        !downloaded.contains(_selectedModelId) &&
        downloaded.isNotEmpty) {
      setState(() => _selectedModelId = downloaded.first);
    }
    final existing = await notifier.loadTranscriptsForUri(widget.contentUri);
    if (!mounted || existing.isEmpty) return;
    final latest = existing.first;
    setState(() {
      _savedTranscriptId = latest.id;
      _languageMode = TranscriptionLanguageMode.fromCode(latest.languageMode);
      _selectedModelId = latest.modelId;
      _savedSegments = TranscriptSegment.decodeList(latest.segmentsJson);
    });
  }

  String _languageLabel(TranscriptionLanguageMode mode) {
    if (Directionality.of(context) == TextDirection.rtl) {
      final l = AppLocalizations.of(context)!;
      return switch (mode) {
        TranscriptionLanguageMode.english => l.sttLangEnglish,
        TranscriptionLanguageMode.modernStandardArabic => l.sttLangMsa,
        TranscriptionLanguageMode.egyptianArabic => l.sttLangEgyptian,
      };
    }
    switch (mode) {
      case TranscriptionLanguageMode.english:
        return 'English';
      case TranscriptionLanguageMode.modernStandardArabic:
        return 'Modern Standard Arabic (العربية الفصحى)';
      case TranscriptionLanguageMode.egyptianArabic:
        return 'Egyptian Arabic (العامية المصرية)';
    }
  }

  String _languageHelper(TranscriptionLanguageMode mode) {
    if (Directionality.of(context) == TextDirection.rtl) {
      return switch (mode) {
        TranscriptionLanguageMode.english =>
          'للمحاضرات الإنجليزية والمصطلحات العلمية',
        TranscriptionLanguageMode.modernStandardArabic =>
          'للدروس والخطب باللغة الفصحى',
        TranscriptionLanguageMode.egyptianArabic =>
          'للشرح بالعامية المصرية والمصطلحات الإنجليزية',
      };
    }
    switch (mode) {
      case TranscriptionLanguageMode.english:
        return 'Clear punctuated English preserving technical terms and names.';
      case TranscriptionLanguageMode.modernStandardArabic:
        return 'Formal Arabic (Fusha) with RTL layout and Arabic punctuation.';
      case TranscriptionLanguageMode.egyptianArabic:
        return 'Colloquial Egyptian dialect (Masri) preserving natural expressions.';
    }
  }

  Future<void> _startTranscription() async {
    setState(() {
      _translatedSegments = null;
      _showingTranslation = false;
    });
    await ref
        .read(transcriptionServiceProvider.notifier)
        .startTranscription(
          contentUri: widget.contentUri,
          title: widget.title,
          languageMode: _languageMode,
          modelId: _selectedModelId,
          durationMs: widget.durationMs,
          translateToEnglish:
              _languageMode.isRtl && _translateToEnglishOnTranscribe,
        );
  }

  Future<void> _toggleTranslate(List<TranscriptSegment> sourceSegments) async {
    if (_showingTranslation) {
      setState(() => _showingTranslation = false);
      return;
    }
    if (_translatedSegments != null && _translatedSegments!.isNotEmpty) {
      setState(() => _showingTranslation = true);
      return;
    }
    setState(() => _isTranslating = true);
    final isSourceRtl = _languageMode.isRtl;
    final result = await ref
        .read(transcriptionServiceProvider.notifier)
        .translateSegments(
          sourceSegments,
          sourceLang: isSourceRtl ? 'ar' : 'en',
          targetLang: isSourceRtl ? 'en' : 'ar',
        );
    if (!mounted) return;
    setState(() {
      _isTranslating = false;
      _translatedSegments = result;
      _showingTranslation = true;
    });
  }

  Future<void> _copyAll(List<TranscriptSegment> segments) async {
    final text = TranscriptionService.formatAsTxt(
      segments,
      includeTimestamps: true,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transcript copied to clipboard')),
    );
  }

  Future<void> _shareTranscript(List<TranscriptSegment> segments) async {
    final text = TranscriptionService.formatAsTxt(
      segments,
      includeTimestamps: true,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transcript copied for sharing')),
    );
  }

  Future<void> _exportFile(
    List<TranscriptSegment> segments, {
    required String ext,
  }) async {
    final content = ext == 'srt'
        ? TranscriptionService.formatAsSrt(segments)
        : TranscriptionService.formatAsTxt(segments, includeTimestamps: true);
    final dir = await getTemporaryDirectory();
    final safeName = widget.title.replaceAll(RegExp(r'[^\w\-]+'), '_');
    final file = File('${dir.path}/$safeName.$ext');
    await file.writeAsString(content);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Exported to ${file.path}')));
  }

  Future<void> _deleteSaved() async {
    final id =
        _savedTranscriptId ??
        ref.read(transcriptionServiceProvider).activeJob?.id;
    if (id == null) return;
    await ref.read(transcriptionServiceProvider.notifier).deleteTranscript(id);
    if (!mounted) return;
    setState(() {
      _savedTranscriptId = null;
      _savedSegments = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.ohColors;
    final sttState = ref.watch(transcriptionServiceProvider);
    final activeJob = sttState.activeJob?.contentUri == widget.contentUri
        ? sttState.activeJob
        : null;
    final isRunning = sttState.activeJob?.status.isActive ?? false;

    final allSegments = (activeJob != null && activeJob.segments.isNotEmpty)
        ? activeJob.segments
        : _savedSegments;
    final query = normalizeSpeech(_searchQuery);
    final visibleSegments = query.isEmpty
        ? allSegments
        : allSegments
              .where((s) => normalizeSpeech(s.text).contains(query))
              .toList(growable: false);
    final isRtl = (activeJob?.languageMode ?? _languageMode).isRtl;

    return OhBottomSheetContainer(
      title: l10n.sttTranscribeAudioTitle,
      subtitle: widget.title,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  MediaQuery.paddingOf(context).bottom + 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Language selector
                    Text(
                      Directionality.of(context) == TextDirection.rtl
                          ? 'لغة التسجيل'
                          : 'Language Mode',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final mode in TranscriptionLanguageMode.values) ...[
                      _LanguageTile(
                        label: _languageLabel(mode),
                        helper: _languageHelper(mode),
                        selected: _languageMode == mode,
                        enabled: !isRunning,
                        onTap: () => setState(() => _languageMode = mode),
                      ),
                      const SizedBox(height: 6),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (model, label) in [
                          (WhisperModelSpec.tinyQ51, l10n.speechQualityFast),
                          (
                            WhisperModelSpec.baseQ51,
                            l10n.speechQualityBalanced,
                          ),
                          (
                            WhisperModelSpec.smallQ51,
                            l10n.speechQualityAccurate,
                          ),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: _selectedModelId == model.id,
                            onSelected: isRunning
                                ? null
                                : (_) => setState(
                                    () => _selectedModelId = model.id,
                                  ),
                          ),
                      ],
                    ),
                    // Model selector row
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${Directionality.of(context) == TextDirection.rtl ? 'النموذج' : 'Model'}: ${WhisperModelSpec.byId(_selectedModelId)?.displayName ?? _selectedModelId}',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: isRunning
                              ? null
                              : () async {
                                  final picked = await SttModelsSheet.show(
                                    context,
                                    selectedModelId: _selectedModelId,
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _selectedModelId = picked);
                                  }
                                },
                          icon: Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: colors.accent,
                          ),
                          label: Text(
                            l10n.sttOfflineModelsTitle,
                            style: TextStyle(color: colors.accent),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (isRunning && activeJob == null)
                      Text(
                        sttState.activeJob!.title,
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    // Controls
                    if (isRunning && activeJob != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(OHRadii.md),
                          border: Border.all(color: colors.borderHairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              activeJob.statusText.isNotEmpty
                                  ? activeJob.statusText
                                  : 'Transcribing offline...',
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(OHRadii.pill),
                              child: LinearProgressIndicator(
                                value: activeJob.progress > 0
                                    ? activeJob.progress
                                    : null,
                                minHeight: 6,
                                backgroundColor: colors.surfaceCard,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  colors.accent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: colors.borderHairline,
                                      ),
                                    ),
                                    child: Text(
                                      'Run in Background',
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () => ref
                                      .read(
                                        transcriptionServiceProvider.notifier,
                                      )
                                      .cancelTranscription(activeJob.id),
                                  child: Text(
                                    l10n.sttCancelBtn,
                                    style: TextStyle(color: colors.danger),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ] else if (isRunning) ...[
                      const LinearProgressIndicator(),
                    ] else if (!sttState.isModelDownloaded(
                      _selectedModelId,
                    )) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(OHRadii.md),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              Directionality.of(context) == TextDirection.rtl
                                  ? 'الموديل المختار غير محمّل بعد. حمّله مرة واحدة للعمل أوفلاين بدون أخطاء.'
                                  : 'Selected model is not downloaded yet. Download it once to transcribe offline.',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: () async {
                                final picked = await SttModelsSheet.show(
                                  context,
                                  selectedModelId: _selectedModelId,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _selectedModelId = picked);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.accent,
                                foregroundColor: OHTheme.contrastSafeOnColor(
                                  colors.accent,
                                ),
                              ),
                              icon: const Icon(
                                Icons.download_rounded,
                                size: 18,
                              ),
                              label: Text(
                                Directionality.of(context) == TextDirection.rtl
                                    ? 'تحميل الموديل الآن'
                                    : 'Download Model Now',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      if (_languageMode.isRtl) ...[
                        Material(
                          type: MaterialType.transparency,
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _translateToEnglishOnTranscribe,
                            activeColor: colors.accent,
                            title: Text(
                              Directionality.of(context) == TextDirection.rtl
                                  ? 'ترجمة مباشرة للإنجليزية (أوفلاين عبر Whisper)'
                                  : 'Translate directly to English (offline via Whisper)',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onChanged: (v) => setState(
                              () =>
                                  _translateToEnglishOnTranscribe = v ?? false,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      ElevatedButton.icon(
                        onPressed: _startTranscription,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: OHTheme.contrastSafeOnColor(
                            colors.accent,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(OHRadii.md),
                          ),
                        ),
                        icon: const Icon(Icons.mic_rounded, size: 19),
                        label: Text(
                          l10n.sttStartBtn,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (activeJob?.errorMessage != null && !isRunning) ...[
                      const SizedBox(height: 8),
                      Text(
                        activeJob!.errorMessage!,
                        style: TextStyle(color: colors.danger, fontSize: 12.5),
                      ),
                    ],
                    if (allSegments.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Divider(color: colors.borderHairline),
                      const SizedBox(height: 10),
                      // Search box
                      TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 13.5,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.speechSearch,
                          hintStyle: TextStyle(color: colors.textMuted),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: colors.textMuted,
                            size: 19,
                          ),
                          filled: true,
                          fillColor: colors.surfaceElevated,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(OHRadii.md),
                            borderSide: BorderSide(
                              color: colors.borderHairline,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(OHRadii.md),
                            borderSide: BorderSide(
                              color: colors.borderHairline,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Export toolbar
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _ActionChipButton(
                            icon: Icons.translate_rounded,
                            label: _isTranslating
                                ? '...'
                                : (_showingTranslation
                                      ? (Directionality.of(context) ==
                                                TextDirection.rtl
                                            ? 'الأصلي'
                                            : 'Original')
                                      : (Directionality.of(context) ==
                                                TextDirection.rtl
                                            ? 'ترجمة'
                                            : 'Translate')),
                            onPressed: _isTranslating
                                ? () {}
                                : () => _toggleTranslate(allSegments),
                          ),
                          _ActionChipButton(
                            icon: Icons.copy_rounded,
                            label: l10n.sttCopyBtn,
                            onPressed: () => _copyAll(allSegments),
                          ),
                          _ActionChipButton(
                            icon: Icons.share_rounded,
                            label: l10n.sttShareBtn,
                            onPressed: () => _shareTranscript(allSegments),
                          ),
                          _ActionChipButton(
                            icon: Icons.description_outlined,
                            label: '${l10n.sttExportBtn} .txt',
                            onPressed: () =>
                                _exportFile(allSegments, ext: 'txt'),
                          ),
                          _ActionChipButton(
                            icon: Icons.subtitles_outlined,
                            label: '${l10n.sttExportBtn} .srt',
                            onPressed: () =>
                                _exportFile(allSegments, ext: 'srt'),
                          ),
                          if (_savedTranscriptId != null ||
                              activeJob?.status ==
                                  TranscriptionStatus.completed)
                            _ActionChipButton(
                              icon: Icons.delete_outline_rounded,
                              label: l10n.sttDeleteBtn,
                              isDanger: true,
                              onPressed: _deleteSaved,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Timestamped segments (shows translated segments when toggled)
                      Directionality(
                        textDirection: (_showingTranslation ? !isRtl : isRtl)
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final seg
                                in (_showingTranslation &&
                                        _translatedSegments != null
                                    ? _translatedSegments!
                                    : visibleSegments))
                              InkWell(
                                borderRadius: BorderRadius.circular(OHRadii.sm),
                                onTap: () =>
                                    widget.onSeekToMs?.call(seg.startMs),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                    horizontal: 6,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.accent.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            OHRadii.xs,
                                          ),
                                        ),
                                        child: Text(
                                          Formatters.ltrIsolate(
                                            TranscriptSegment.formatTxtTimestamp(
                                              seg.startMs,
                                            ),
                                          ),
                                          style: TextStyle(
                                            color: colors.accent,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          seg.text,
                                          style: TextStyle(
                                            color: colors.textPrimary,
                                            fontSize: 13.5,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.label,
    required this.helper,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String helper;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(OHRadii.md),
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.12)
              : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(OHRadii.md),
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: 0.65)
                : colors.borderHairline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? colors.accent : colors.textMuted,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    helper,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final fg = isDanger ? colors.danger : colors.textPrimary;
    return ActionChip(
      onPressed: onPressed,
      backgroundColor: colors.surfaceElevated,
      side: BorderSide(
        color: isDanger
            ? colors.danger.withValues(alpha: 0.45)
            : colors.borderHairline,
      ),
      avatar: Icon(icon, size: 15, color: fg),
      label: Text(label, style: TextStyle(color: fg, fontSize: 12)),
    );
  }
}
