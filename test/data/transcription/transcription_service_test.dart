import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/transcription/transcription_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TranscriptionLanguageMode', () {
    test('supports English, Modern Standard Arabic, and Egyptian Arabic', () {
      expect(TranscriptionLanguageMode.english.code, 'en');
      expect(TranscriptionLanguageMode.english.whisperLangCode, 'en');
      expect(TranscriptionLanguageMode.english.isRtl, isFalse);

      expect(TranscriptionLanguageMode.modernStandardArabic.code, 'ar-MSA');
      expect(
          TranscriptionLanguageMode.modernStandardArabic.whisperLangCode, 'ar');
      expect(TranscriptionLanguageMode.modernStandardArabic.isRtl, isTrue);

      expect(TranscriptionLanguageMode.egyptianArabic.code, 'ar-EG');
      expect(TranscriptionLanguageMode.egyptianArabic.whisperLangCode, 'ar');
      expect(TranscriptionLanguageMode.egyptianArabic.isRtl, isTrue);
    });

    test('Egyptian Arabic prompt is distinct from MSA and English', () {
      final en = TranscriptionLanguageMode.english.initialPrompt;
      final msa = TranscriptionLanguageMode.modernStandardArabic.initialPrompt;
      final eg = TranscriptionLanguageMode.egyptianArabic.initialPrompt;

      expect(eg, isNot(equals(msa)));
      expect(eg, isNot(equals(en)));
      expect(eg, contains('إزيك'));
      expect(eg, contains('عشان'));
      expect(eg, contains('دلوقتي'));
      expect(eg, contains('video'));
    });

    test('fromCode maps canonical and legacy codes', () {
      expect(
        TranscriptionLanguageMode.fromCode('ar-EG'),
        TranscriptionLanguageMode.egyptianArabic,
      );
      expect(
        TranscriptionLanguageMode.fromCode('ar-MSA'),
        TranscriptionLanguageMode.modernStandardArabic,
      );
      expect(
        TranscriptionLanguageMode.fromCode('en'),
        TranscriptionLanguageMode.english,
      );
    });
  });

  group('WhisperModelSpec', () {
    test('exposes tiny, base, and small q5_1 official GGML specs', () {
      expect(WhisperModelSpec.catalog.map((m) => m.id).toList(), [
        'tiny-q5_1',
        'base-q5_1',
        'small-q5_1',
        'large-v3-turbo-q5_0',
      ]);
      expect(WhisperModelSpec.byId('tiny-q5_1')?.approxSizeLabel, '~32 MB');
      expect(WhisperModelSpec.byId('base-q5_1')?.approxSizeLabel, '~60 MB');
      expect(WhisperModelSpec.byId('small-q5_1')?.approxSizeLabel, '~190 MB');
    });
  });

  group('Overlap deduplication & hallucination cleanup', () {
    test('deduplicates exact duplicate segments near chunk boundary', () {
      final input = [
        const TranscriptSegment(
          startMs: 28000,
          endMs: 30000,
          text: 'Hello everyone welcome back',
        ),
        const TranscriptSegment(
          startMs: 28500,
          endMs: 30500,
          text: 'Hello everyone welcome back',
        ),
        const TranscriptSegment(
          startMs: 30600,
          endMs: 33000,
          text: 'Today we build offline STT',
        ),
      ];

      final out = TranscriptionService.deduplicateOverlapSegments(input);
      expect(out.length, 2);
      expect(out[0].startMs, 28000);
      expect(out[0].endMs, 30500);
      expect(out[1].text, 'Today we build offline STT');
    });

    test('trims overlapping suffix/prefix words across boundaries', () {
      final input = [
        const TranscriptSegment(
          startMs: 0,
          endMs: 2000,
          text: 'إزيك عامل إيه النهاردة',
        ),
        const TranscriptSegment(
          startMs: 1800,
          endMs: 4000,
          text: 'عامل إيه النهاردة يا صديقي',
        ),
      ];

      final out = TranscriptionService.deduplicateOverlapSegments(input);
      expect(out.length, 2);
      expect(out[0].text, 'إزيك عامل إيه النهاردة');
      expect(out[1].text, 'يا صديقي');
    });

    test('removes common English and Arabic Whisper hallucinations', () {
      expect(
        TranscriptionService.cleanTranscriptText(
          '[MUSIC]',
          TranscriptionLanguageMode.english,
        ),
        isEmpty,
      );
      expect(
        TranscriptionService.cleanTranscriptText(
          'شكراً للمشاهدة.',
          TranscriptionLanguageMode.modernStandardArabic,
        ),
        isEmpty,
      );
      expect(
        TranscriptionService.cleanTranscriptText(
          '[صمت]',
          TranscriptionLanguageMode.egyptianArabic,
        ),
        isEmpty,
      );
      // Preserves legitimate colloquial Egyptian speech.
      expect(
        TranscriptionService.cleanTranscriptText(
          'إزيك عامل إيه؟ عايز افتح الـ file ده دلوقتي',
          TranscriptionLanguageMode.egyptianArabic,
        ),
        contains('عايز'),
      );
    });

    test('handles silent clips cleanly with empty output', () {
      final out = TranscriptionService.postProcessSegments(
        const [
          TranscriptSegment(startMs: 0, endMs: 5000, text: '[SILENCE]'),
          TranscriptSegment(startMs: 5000, endMs: 10000, text: '   '),
        ],
        TranscriptionLanguageMode.english,
      );
      expect(out, isEmpty);
      expect(TranscriptionService.formatAsSrt(out), isEmpty);
      expect(TranscriptionService.formatAsTxt(out), isEmpty);
    });
  });

  group('SRT and TXT export formatting', () {
    const segments = [
      TranscriptSegment(
        startMs: 1200,
        endMs: 4500,
        text: 'First line',
      ),
      TranscriptSegment(
        startMs: 65000,
        endMs: 68250,
        text: 'Second line',
      ),
    ];

    test('formats valid SRT output', () {
      final srt = TranscriptionService.formatAsSrt(segments);
      expect(
        srt,
        '1\n00:00:01,200 --> 00:00:04,500\nFirst line\n\n'
        '2\n00:01:05,000 --> 00:01:08,250\nSecond line',
      );
    });

    test('formats TXT with and without timestamps', () {
      expect(
        TranscriptionService.formatAsTxt(segments, includeTimestamps: false),
        'First line\nSecond line',
      );
      expect(
        TranscriptionService.formatAsTxt(segments, includeTimestamps: true),
        '[00:01] First line\n[01:05] Second line',
      );
    });
  });

  group('TranscriptionService persistence & consent', () {
    test('Native cancellation stops a batch and never indexes partial words', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer(
        overrides: [dataStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      const platform = MethodChannel('com.ohplayer.app/platform');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var calls = 0;
      messenger.setMockMethodCallHandler(platform, (call) async {
        if (call.method == 'startTranscription') {
          calls++;
          return {
            'cancelled': true,
            'segments': [{'text': 'partial', 'startMs':0, 'endMs':120}],
          };
        }
        return null;
      });
      addTearDown(()=>messenger.setMockMethodCallHandler(platform,null));
      final service=container.read(transcriptionServiceProvider.notifier);
      await service.enqueueBatchTranscription([
        for (final name in ['one','two'])
          (contentUri:'content://media/$name',title:name,durationMs:5000)
      ],languageMode:TranscriptionLanguageMode.english,modelId:'base-q5_1');
      expect(calls,1);
      expect(container.read(transcriptionServiceProvider).activeJob?.status, TranscriptionStatus.cancelled);
      expect(await store.watchAllTranscripts().first,isEmpty);
    });

    test('rejects model download without explicit user consent', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer(
        overrides: [dataStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final service = container.read(transcriptionServiceProvider.notifier);
      final result = await service.downloadModel(
        'tiny-q5_1',
        userConsented: false,
      );
      expect(result, isFalse);
    });

    test('saves, loads, and deletes transcripts in InMemoryOHStore', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer(
        overrides: [dataStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final service = container.read(transcriptionServiceProvider.notifier);
      const uri = 'content://media/external/video/media/42';
      const segs = [
        TranscriptSegment(
          startMs: 0,
          endMs: 2500,
          text: 'ده تجربة كلام بالمصري',
        ),
      ];

      await service.saveTranscript(
        id: 't_1',
        contentUri: uri,
        mediaTitle: 'Sample Video',
        languageMode: TranscriptionLanguageMode.egyptianArabic,
        modelId: 'base-q5_1',
        segments: segs,
        durationMs: 2500,
      );

      final loaded = await service.loadTranscriptsForUri(uri);
      expect(loaded.length, 1);
      expect(loaded.first.id, 't_1');
      expect(loaded.first.languageMode, 'ar-EG');
      expect(loaded.first.modelId, 'base-q5_1');
      expect(loaded.first.fullText, 'ده تجربة كلام بالمصري');

      final decoded = TranscriptSegment.decodeList(loaded.first.segmentsJson);
      expect(decoded.length, 1);
      expect(decoded.first.text, 'ده تجربة كلام بالمصري');

      final deleted = await service.deleteTranscript('t_1');
      expect(deleted, 1);
      expect(await service.loadTranscriptsForUri(uri), isEmpty);
    });
  });
}
