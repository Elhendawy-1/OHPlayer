import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/transcription/transcription_service.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/transcription/stt_models_sheet.dart';
import 'package:oh_player/ui/transcription/transcription_sheet.dart';

class _FakeTranscriptionService extends TranscriptionService {
  _FakeTranscriptionService(this._initial);

  final TranscriptionState _initial;
  String? lastCancelledJobId;
  String? lastDeletedModelId;

  @override
  TranscriptionState build() => _initial;

  @override
  Future<Set<String>> listDownloadedModels() async =>
      state.downloadedModelIds;

  @override
  Future<List<MediaTranscript>> loadTranscriptsForUri(String contentUri) async =>
      const [];

  @override
  Future<bool> deleteModel(String modelId) async {
    lastDeletedModelId = modelId;
    final next = Set<String>.of(state.downloadedModelIds)..remove(modelId);
    state = state.copyWith(downloadedModelIds: next);
    return true;
  }

  @override
  Future<void> cancelTranscription(String jobId) async {
    lastCancelledJobId = jobId;
    final active = state.activeJob;
    if (active != null && active.id == jobId) {
      state = state.copyWith(
        activeJob: active.copyWith(status: TranscriptionStatus.cancelled),
      );
    }
  }
}

Widget _wrap(Widget child, {required TranscriptionService Function() factory}) {
  return ProviderScope(
    overrides: [
      transcriptionServiceProvider.overrideWith(factory),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('SttModelsSheet renders official models and privacy badge',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SttModelsSheet(),
        factory: () => _FakeTranscriptionService(
          const TranscriptionState(downloadedModelIds: {'base-q5_1'}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Offline Models'), findsOneWidget);
    expect(find.textContaining('100% offline'), findsOneWidget);
    expect(find.text('Tiny (q5_1)'), findsOneWidget);
    expect(find.text('Base (q5_1)'), findsOneWidget);
    expect(find.text('Small (q5_1)'), findsOneWidget);
    expect(find.text('Download'), findsNWidgets(2));
    expect(find.text('Installed'), findsOneWidget);
  });

  testWidgets('SttModelsSheet shows explicit consent dialog before download',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SttModelsSheet(),
        factory: () => _FakeTranscriptionService(const TranscriptionState()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Download').first);
    await tester.pumpAndSettle();

    expect(find.text('Download Tiny (q5_1)?'), findsOneWidget);
    expect(find.textContaining('100% offline'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'TranscriptionSheet shows language modes, search, and invokes onSeekToMs',
      (tester) async {
    int? soughtMs;
    final job = TranscriptionJobState(
      id: 'job_1',
      contentUri: 'content://media/1',
      title: 'Demo Audio',
      languageMode: TranscriptionLanguageMode.egyptianArabic,
      modelId: 'base-q5_1',
      status: TranscriptionStatus.completed,
      progress: 1.0,
      segments: const [
        TranscriptSegment(startMs: 5000, endMs: 9000, text: 'أهلا بيك يا صديقي'),
        TranscriptSegment(startMs: 12000, endMs: 16000, text: 'إزيك عامل إيه'),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        TranscriptionSheet(
          contentUri: 'content://media/1',
          title: 'Demo Audio',
          onSeekToMs: (ms) => soughtMs = ms,
        ),
        factory: () => _FakeTranscriptionService(
          TranscriptionState(activeJob: job),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('English'), findsOneWidget);
    expect(
      find.text('Modern Standard Arabic (العربية الفصحى)'),
      findsOneWidget,
    );
    expect(find.text('Egyptian Arabic (العامية المصرية)'), findsOneWidget);

    await tester.ensureVisible(find.text('إزيك عامل إيه'));
    await tester.tap(find.text('إزيك عامل إيه'));
    await tester.pump();
    expect(soughtMs, 12000);

    await tester.enterText(find.byType(TextField), 'أهلا');
    await tester.pump();
    expect(find.text('أهلا بيك يا صديقي'), findsOneWidget);
    expect(find.text('إزيك عامل إيه'), findsNothing);
  });
}
