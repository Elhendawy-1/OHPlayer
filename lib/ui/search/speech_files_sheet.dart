import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/transcription/transcription_service.dart';
import '../../l10n/app_localizations.dart';
import '../transcription/stt_models_sheet.dart';

typedef SpeechFile = ({
  String title,
  String contentUri,
  String folderId,
  String folderName,
  int durationMs,
});

class SpeechFilesSheet extends ConsumerStatefulWidget {
  const SpeechFilesSheet({
    super.key,
    required this.files,
    this.selectAllInitially = false,
  });
  final bool selectAllInitially;
  final List<SpeechFile> files;

  @override
  ConsumerState<SpeechFilesSheet> createState() => _SpeechFilesSheetState();
}

class _SpeechFilesSheetState extends ConsumerState<SpeechFilesSheet> {
  final selected = <String>{};
  var language = TranscriptionLanguageMode.english;
  String model = WhisperModelSpec.baseQ51.id;
  final groups = <String, List<SpeechFile>>{};

  @override
  void initState() {
    super.initState();
    for (final f in widget.files) {
      if (widget.selectAllInitially) selected.add(f.contentUri);
      groups.putIfAbsent(f.folderId, () => []).add(f);
    }
    Future.microtask(() {
      if (mounted) {
        ref.read(transcriptionServiceProvider.notifier).listDownloadedModels();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(transcriptionServiceProvider);
    final ready = state.isModelDownloaded(model);
    final busy = state.activeJob?.status.isActive ?? false;
    final folders = groups.values.toList();
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .9,
        child: Column(
          children: [
            ListTile(
              title: Text(l.speechChoose),
              subtitle: Text(l.sttOfflinePrivacyNotice),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: l.cancelBtn,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                DropdownButton<TranscriptionLanguageMode>(
                  value: language,
                  items: [
                    for (final m in TranscriptionLanguageMode.values)
                      DropdownMenuItem(
                        value: m,
                        child: Text(switch (m) {
                          TranscriptionLanguageMode.english => l.sttLangEnglish,
                          TranscriptionLanguageMode.modernStandardArabic =>
                            l.sttLangMsa,
                          TranscriptionLanguageMode.egyptianArabic =>
                            l.sttLangEgyptian,
                        }),
                      ),
                  ],
                  onChanged: (m) {
                    if (m != null) setState(() => language = m);
                  },
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await SttModelsSheet.show(
                      context,
                      selectedModelId: model,
                    );
                    if (mounted && picked != null) {
                      setState(() => model = picked);
                    }
                  },
                  icon: Icon(ready ? Icons.tune : Icons.download),
                  label: Text(
                    WhisperModelSpec.byId(model)?.displayName ?? model,
                  ),
                ),
              ],
            ),
            Expanded(
              child: folders.isEmpty
                  ? Center(child: Text(l.universalSearchNoResults))
                  : ListView.builder(
                      itemCount: folders.length,
                      itemBuilder: (context, i) {
                        final files = folders[i];
                        final count = files
                            .where((f) => selected.contains(f.contentUri))
                            .length;
                        return ExpansionTile(
                          initiallyExpanded: folders.length == 1,
                          leading: Checkbox(
                            tristate: true,
                            value: count == 0
                                ? false
                                : count == files.length
                                ? true
                                : null,
                            onChanged: (_) => setState(() {
                              final ids = files.map((f) => f.contentUri);
                              if (count == files.length) {
                                selected.removeAll(ids);
                              } else {
                                selected.addAll(ids);
                              }
                            }),
                          ),
                          title: Text(
                            files.first.folderName.isEmpty
                                ? l.speechChoose
                                : files.first.folderName,
                          ),
                          subtitle: Text('$count / ${files.length}'),
                          children: [
                            for (final file in files)
                              CheckboxListTile(
                                title: Text(
                                  file.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                value: selected.contains(file.contentUri),
                                onChanged: (check) => setState(() {
                                  if (check == true) {
                                    selected.add(file.contentUri);
                                  } else {
                                    selected.remove(file.contentUri);
                                  }
                                }),
                              ),
                          ],
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                icon: Icon(ready ? Icons.transcribe : Icons.download),
                label: Text(
                  ready
                      ? '${l.sttStartBtn} (${selected.length})'
                      : l.sttOfflineModelsTitle,
                ),
                onPressed: busy || (ready && selected.isEmpty)
                    ? null
                    : () async {
                        if (!ready) {
                          final picked = await SttModelsSheet.show(
                            context,
                            selectedModelId: model,
                          );
                          if (mounted && picked != null) {
                            setState(() => model = picked);
                          }
                          return;
                        }
                        final items = [
                          for (final f in widget.files)
                            if (selected.contains(f.contentUri))
                              (
                                contentUri: f.contentUri,
                                title: f.title,
                                durationMs: f.durationMs,
                              ),
                        ];
                        final service = ref.read(
                          transcriptionServiceProvider.notifier,
                        );
                        Navigator.pop(context);
                        await service.enqueueBatchTranscription(
                          items,
                          languageMode: language,
                          modelId: model,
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
