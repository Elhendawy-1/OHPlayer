import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../db/oh_data_store.dart';
import '../db/oh_database.dart';
import '../tasks/background_task_manager.dart';
import 'transcription_models.dart';

export 'transcription_models.dart';

/// App-scoped offline Speech-to-Text service powered by Whisper (native JNI on
/// Android, persisted in Drift `MediaTranscripts` table).
class TranscriptionService extends Notifier<TranscriptionState> {
  static const MethodChannel _channel = MethodChannel(
    'com.ohplayer.app/platform',
  );

  StreamSubscription<Map<String, dynamic>>? _eventSub;

  static final List<RegExp> _hallucinationPatterns = [
    RegExp(
      r'^\[(?:music|applause|laughter|silence|blank_audio|noise|موسيقى|تصفيق|ضحك|صمت)\]$',
      caseSensitive: false,
    ),
    RegExp(
      r'^\((?:music|applause|laughter|silence|noise|موسيقى|تصفيق|ضحك|صمت)\)$',
      caseSensitive: false,
    ),
    RegExp(r'^♪+$'),
    RegExp(r'^thank you for watching\.?$', caseSensitive: false),
    RegExp(r'^thanks for watching\.?$', caseSensitive: false),
    RegExp(r'^please subscribe\.?$', caseSensitive: false),
    RegExp(r'^شكراً للمشاهدة\.?$'),
    RegExp(r'^اشترك في القناة\.?$'),
    RegExp(r'^[.\s…\-_]+$'),
  ];

  int _jobSeq = 0;
  final _cancelledJobs = <String>{};

  OHDataStore get _store => ref.read(dataStoreProvider);

  @override
  TranscriptionState build() {
    final bridge = ref.watch(platformBridgeProvider);
    _eventSub?.cancel();
    _eventSub = bridge.events.listen(_handleNativeEvent);
    ref.onDispose(() {
      _eventSub?.cancel();
      _eventSub = null;
    });
    return const TranscriptionState();
  }

  void _handleNativeEvent(Map<String, dynamic> event) {
    if (_cancelledJobs.contains(event['jobId'])) return;
    final type = event['type'] as String?;
    if (type == 'transcriptionProgress') {
      final jobId = event['jobId'] as String?;
      final pct = (event['percent'] as num?)?.toInt() ?? 0;
      final statusText = event['statusText'] as String? ?? 'Transcribing...';
      final progress = (pct / 100.0).clamp(0.0, 1.0);
      final active = state.activeJob;
      if (active != null &&
          (jobId == null || jobId.isEmpty || active.id == jobId)) {
        state = state.copyWith(
          activeJob: active.copyWith(
            status: TranscriptionStatus.transcribing,
            progress: progress,
            statusText: statusText,
          ),
        );
      }
      if (jobId != null && jobId.isNotEmpty) {
        unawaited(
          ref
              .read(backgroundTaskManagerProvider.notifier)
              .updateTask(
                jobId,
                status: BackgroundTaskStatus.running,
                progress: progress,
              ),
        );
      }
    } else if (type == 'sttModelDownloadProgress') {
      final modelId = event['modelId'] as String?;
      if (modelId == null || modelId.isEmpty) return;
      final downloaded = (event['bytesDownloaded'] as num?)?.toInt() ?? 0;
      final total = (event['totalBytes'] as num?)?.toInt() ?? 0;
      final pct = (event['percent'] as num?)?.toInt() ?? 0;
      final progress = total > 0
          ? (downloaded / total).clamp(0.0, 1.0)
          : (pct / 100.0).clamp(0.0, 1.0);
      final nextDownloads = Map<String, ModelDownloadProgress>.of(
        state.modelDownloads,
      );
      nextDownloads[modelId] = ModelDownloadProgress(
        modelId: modelId,
        progress: progress,
        bytesDownloaded: downloaded,
        totalBytes: total,
        isDownloading: true,
      );
      state = state.copyWith(modelDownloads: nextDownloads);
    } else if (type == 'transcriptionPartialSegments') {
      final jobId = event['jobId'] as String?;
      final active = state.activeJob;
      if (active != null &&
          (jobId == null || jobId.isEmpty || active.id == jobId)) {
        final rawList = (event['segments'] as List?) ?? const [];
        final incoming = rawList
            .whereType<Map>()
            .map(
              (m) => TranscriptSegment.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList(growable: false);
        if (incoming.isNotEmpty) {
          final cleaned = postProcessSegments(incoming, active.languageMode);
          if (cleaned.isNotEmpty) {
            state = state.copyWith(
              activeJob: active.copyWith(
                segments: [...active.segments, ...cleaned],
              ),
            );
          }
        }
      }
    }
  }

  /// Queries native Android layer for whether `libwhisper_jni.so` is loaded.
  Future<bool> checkEngineAvailability() async {
    try {
      final available = await _channel.invokeMethod<bool>(
        'isTranscriptionEngineAvailable',
      );
      final ok = available ?? false;
      state = state.copyWith(isEngineAvailable: ok);
      return ok;
    } on MissingPluginException {
      state = state.copyWith(isEngineAvailable: false);
      return false;
    } catch (_) {
      state = state.copyWith(isEngineAvailable: false);
      return false;
    }
  }

  /// Returns the set of locally downloaded GGML model IDs.
  Future<Set<String>> listDownloadedModels() async {
    try {
      final ids =
          await _channel.invokeListMethod<String>('listWhisperModels') ??
          const <String>[];
      final set = ids.toSet();
      state = state.copyWith(downloadedModelIds: set);
      return set;
    } on MissingPluginException {
      return state.downloadedModelIds;
    } catch (_) {
      return state.downloadedModelIds;
    }
  }

  /// Downloads a Whisper GGML model only after explicit user consent.
  /// Returns `false` if consent was not granted or the download failed.
  Future<bool> downloadModel(
    String modelId, {
    required bool userConsented,
  }) async {
    if (!userConsented) {
      return false;
    }
    final spec = WhisperModelSpec.byId(modelId);
    if (spec == null) return false;

    final taskManager = ref.read(backgroundTaskManagerProvider.notifier);
    final task = await taskManager.enqueueTask(
      type: BackgroundTaskType.modelDownload,
      title: 'Whisper ${spec.displayName}',
      inputUri: spec.downloadUrl,
      totalBytes: spec.approxSizeBytes,
      initialStatus: BackgroundTaskStatus.running,
    );

    final nextDownloads = Map<String, ModelDownloadProgress>.of(
      state.modelDownloads,
    );
    nextDownloads[modelId] = ModelDownloadProgress(
      modelId: modelId,
      totalBytes: spec.approxSizeBytes,
      isDownloading: true,
    );
    state = state.copyWith(modelDownloads: nextDownloads);

    try {
      final ok =
          await _channel.invokeMethod<bool>('downloadWhisperModel', {
            'modelId': spec.id,
            'fileName': spec.fileName,
            'url': spec.downloadUrl,
            'expectedBytes': spec.approxSizeBytes,
          }) ??
          false;

      final doneDownloads = Map<String, ModelDownloadProgress>.of(
        state.modelDownloads,
      );
      if (ok) {
        doneDownloads.remove(modelId);
        state = state.copyWith(
          downloadedModelIds: {...state.downloadedModelIds, modelId},
          modelDownloads: doneDownloads,
        );
        await taskManager.updateTask(
          task.id,
          status: BackgroundTaskStatus.completed,
          progress: 1.0,
          bytesProcessed: spec.approxSizeBytes,
        );
      } else {
        doneDownloads[modelId] = ModelDownloadProgress(
          modelId: modelId,
          isDownloading: false,
          errorMessage: 'Model download failed.',
        );
        state = state.copyWith(modelDownloads: doneDownloads);
        await taskManager.updateTask(
          task.id,
          status: BackgroundTaskStatus.failed,
          errorMessage: 'Model download failed.',
        );
      }
      return ok;
    } on MissingPluginException {
      final errDownloads = Map<String, ModelDownloadProgress>.of(
        state.modelDownloads,
      );
      errDownloads[modelId] = ModelDownloadProgress(
        modelId: modelId,
        isDownloading: false,
        errorMessage: 'Native model download is unavailable on this platform.',
      );
      state = state.copyWith(modelDownloads: errDownloads);
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.failed,
        errorMessage: 'Native model download is unavailable on this platform.',
      );
      return false;
    } catch (e) {
      final errDownloads = Map<String, ModelDownloadProgress>.of(
        state.modelDownloads,
      );
      errDownloads[modelId] = ModelDownloadProgress(
        modelId: modelId,
        isDownloading: false,
        errorMessage: e.toString(),
      );
      state = state.copyWith(modelDownloads: errDownloads);
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.failed,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  /// Cancels an active model download cleanly.
  Future<bool> cancelModelDownload(String modelId) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('cancelWhisperModelDownload', {
            'modelId': modelId,
          }) ??
          false;
      final next = Map<String, ModelDownloadProgress>.of(state.modelDownloads)
        ..remove(modelId);
      state = state.copyWith(modelDownloads: next);
      return ok;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Translates transcript segments offline using Android ML Kit (EN <-> AR).
  Future<List<TranscriptSegment>> translateSegments(
    List<TranscriptSegment> segments, {
    required String sourceLang,
    required String targetLang,
  }) async {
    if (segments.isEmpty) return const [];
    try {
      final texts = segments.map((s) => s.text).toList(growable: false);
      final translated =
          await _channel.invokeListMethod<String>('translateTranscriptText', {
            'texts': texts,
            'sourceLang': sourceLang,
            'targetLang': targetLang,
          }) ??
          const <String>[];
      if (translated.length != segments.length) return segments;
      return [
        for (var i = 0; i < segments.length; i++)
          TranscriptSegment(
            startMs: segments[i].startMs,
            endMs: segments[i].endMs,
            text: translated[i],
          ),
      ];
    } catch (_) {
      return segments;
    }
  }

  /// Enqueues multiple audio files for sequential background transcription.
  Future<void> enqueueBatchTranscription(
    List<({String contentUri, String title, int durationMs})> items, {
    required TranscriptionLanguageMode languageMode,
    required String modelId,
  }) async {
    for (final item in items) {
      final result = await startTranscription(
        contentUri: item.contentUri,
        title: item.title,
        languageMode: languageMode,
        modelId: modelId,
        durationMs: item.durationMs,
      );
      if (result.status == TranscriptionStatus.cancelled) break;
    }
  }

  /// Deletes a locally cached Whisper GGML model file.
  Future<bool> deleteModel(String modelId) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('deleteWhisperModel', {
            'modelId': modelId,
          }) ??
          false;
      if (ok) {
        final next = Set<String>.of(state.downloadedModelIds)..remove(modelId);
        state = state.copyWith(downloadedModelIds: next);
      }
      return ok;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Starts an offline transcription job for any local audio/video URI.
  Future<TranscriptionJobState> startTranscription({
    required String contentUri,
    required String title,
    required TranscriptionLanguageMode languageMode,
    required String modelId,
    int durationMs = 0,
    bool translateToEnglish = false,
  }) async {
    final jobId = 'stt_${DateTime.now().microsecondsSinceEpoch}_${_jobSeq++}';
    var job = TranscriptionJobState(
      id: jobId,
      contentUri: contentUri,
      title: title,
      languageMode: languageMode,
      modelId: modelId,
      status: TranscriptionStatus.preparing,
      progress: 0.0,
      statusText: 'Preparing audio...',
      durationMs: durationMs,
    );
    if (state.activeJob?.status.isActive ?? false) {
      return job.copyWith(
        status: TranscriptionStatus.failed,
        errorMessage: 'A transcription is already running.',
      );
    }
    state = state.copyWith(activeJob: job);

    final taskManager = ref.read(backgroundTaskManagerProvider.notifier);
    final task = await taskManager.enqueueTask(
      id: jobId,
      type: BackgroundTaskType.transcription,
      title: title,
      inputUri: contentUri,
      initialStatus: BackgroundTaskStatus.preparing,
      onCancel: () => cancelTranscription(jobId),
    );

    Future<TranscriptionJobState> finishCancellation() async {
      final cancelled = job.copyWith(
        status: TranscriptionStatus.cancelled,
        statusText: 'Cancelled',
      );
      if (state.activeJob?.id == jobId) {
        state = state.copyWith(activeJob: cancelled);
      }
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.cancelled,
      );
      return cancelled;
    }

    try {
      if (_cancelledJobs.contains(jobId)) return await finishCancellation();
      job = job.copyWith(
        status: TranscriptionStatus.transcribing,
        statusText: 'Transcribing offline...',
      );
      state = state.copyWith(activeJob: job);
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.running,
      );

      if (_cancelledJobs.contains(jobId)) return await finishCancellation();
      final result = await _channel
          .invokeMapMethod<String, dynamic>('startTranscription', {
            'jobId': jobId,
            'contentUri': contentUri,
            'title': title,
            'modelId': modelId,
            'language': languageMode.whisperLangCode,
            'languageMode': languageMode.code,
            'initialPrompt': languageMode.initialPrompt,
            'translate': translateToEnglish,
          });

      if (result?['cancelled'] == true || _cancelledJobs.contains(jobId)) {
        return await finishCancellation();
      }
      final rawSegments = (result?['segments'] as List?) ?? const [];
      final parsed = rawSegments
          .whereType<Map>()
          .map((m) => TranscriptSegment.fromJson(Map<String, dynamic>.from(m)))
          .toList(growable: false);
      final cleaned = postProcessSegments(parsed, languageMode);
      final outDuration =
          (result?['durationMs'] as num?)?.toInt() ?? durationMs;

      job = job.copyWith(
        status: TranscriptionStatus.completed,
        progress: 1.0,
        statusText: cleaned.isEmpty ? 'No speech detected.' : 'Completed',
        segments: cleaned,
        durationMs: outDuration,
      );
      state = state.copyWith(activeJob: job);

      await saveTranscript(
        id: job.id,
        contentUri: contentUri,
        mediaTitle: title,
        languageMode: languageMode,
        modelId: modelId,
        segments: cleaned,
        durationMs: outDuration,
      );

      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.completed,
        progress: 1.0,
      );
      return job;
    } on MissingPluginException {
      job = job.copyWith(
        status: TranscriptionStatus.failed,
        errorMessage: 'Offline speech engine is unavailable on this device.',
      );
      state = state.copyWith(activeJob: job);
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.failed,
        errorMessage: job.errorMessage,
      );
      return job;
    } catch (e) {
      if (_cancelledJobs.contains(jobId)) return await finishCancellation();
      job = job.copyWith(
        status: TranscriptionStatus.failed,
        errorMessage: e.toString(),
      );
      state = state.copyWith(activeJob: job);
      await taskManager.updateTask(
        task.id,
        status: BackgroundTaskStatus.failed,
        errorMessage: job.errorMessage,
      );
      return job;
    } finally {
      _cancelledJobs.remove(jobId);
    }
  }

  /// Cancels an active transcription job cleanly.
  Future<void> cancelTranscription(String jobId) async {
    if (state.activeJob?.id != jobId ||
        state.activeJob?.status.isActive != true) {
      return;
    }
    _cancelledJobs.add(jobId);
    try {
      await _channel.invokeMethod<bool>('cancelTranscription', {
        'jobId': jobId,
      });
    } catch (_) {
      // Ignore if native engine is absent or already stopped.
    }
    final active = state.activeJob;
    if (active != null && active.id == jobId) {
      state = state.copyWith(
        activeJob: active.copyWith(
          status: TranscriptionStatus.cancelled,
          statusText: 'Cancelled',
        ),
      );
    }
  }

  // --- SQLite Transcript Persistence ---

  Future<void> saveTranscript({
    required String id,
    required String contentUri,
    required String mediaTitle,
    required TranscriptionLanguageMode languageMode,
    required String modelId,
    required List<TranscriptSegment> segments,
    int durationMs = 0,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final fullText = segments
        .map((s) => s.text.trim())
        .where((t) => t.isNotEmpty)
        .join(' ');
    await _store.upsertMediaTranscript(
      MediaTranscriptsCompanion.insert(
        id: id,
        contentUri: contentUri,
        mediaTitle: mediaTitle,
        languageMode: languageMode.code,
        modelId: modelId,
        fullText: fullText,
        segmentsJson: Value(TranscriptSegment.encodeList(segments)),
        durationMs: Value(durationMs),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<MediaTranscript?> getTranscript(String id) {
    return _store.getMediaTranscript(id);
  }

  Future<List<MediaTranscript>> loadTranscriptsForUri(String contentUri) {
    return _store.getTranscriptsByUri(contentUri);
  }

  Stream<List<MediaTranscript>> watchTranscriptsForUri(String contentUri) {
    return _store.watchTranscriptsForUri(contentUri);
  }

  Future<int> deleteTranscript(String id) {
    return _store.deleteMediaTranscript(id);
  }

  // --- Post-Processing, Overlap Deduplication & Export Helpers ---

  /// Removes common Whisper silence/non-speech hallucinations and normalizes
  /// spacing while preserving Egyptian colloquial wording.
  static String cleanTranscriptText(
    String raw,
    TranscriptionLanguageMode mode,
  ) {
    var text = raw.trim();
    if (text.isEmpty) return '';

    for (final pattern in _hallucinationPatterns) {
      if (pattern.hasMatch(text)) {
        return '';
      }
      text = text.replaceAll(pattern, '').trim();
    }

    // Collapse excessive identical consecutive words (3+ repeats -> 1).
    text = text.replaceAllMapped(
      RegExp(r'\b(\S+)(?:\s+\1){2,}\b', caseSensitive: false, unicode: true),
      (match) => match.group(1)!,
    );

    return mode.postProcessText(text);
  }

  /// Cleans hallucinations and deduplicates overlapping chunk boundaries.
  static List<TranscriptSegment> postProcessSegments(
    List<TranscriptSegment> rawSegments,
    TranscriptionLanguageMode mode,
  ) {
    if (rawSegments.isEmpty) return const [];
    final cleaned = <TranscriptSegment>[];
    for (final seg in rawSegments) {
      final text = cleanTranscriptText(seg.text, mode);
      if (text.isEmpty) continue;
      cleaned.add(
        TranscriptSegment(
          startMs: seg.startMs < 0 ? 0 : seg.startMs,
          endMs: seg.endMs < seg.startMs ? seg.startMs : seg.endMs,
          text: text,
          wordStartsMs: seg.wordStartsMs,
        ),
      );
    }
    return deduplicateOverlapSegments(cleaned);
  }

  /// Deduplicates identical or overlapping text emitted across 30s/2s-overlap
  /// audio chunk boundaries.
  static List<TranscriptSegment> deduplicateOverlapSegments(
    List<TranscriptSegment> segments, {
    int overlapWindowMs = 2500,
  }) {
    if (segments.length <= 1) return segments;
    final out = <TranscriptSegment>[segments.first];

    for (var i = 1; i < segments.length; i++) {
      final prev = out.last;
      final curr = segments[i];
      final prevNorm = _normalizeForCompare(prev.text);
      final currNorm = _normalizeForCompare(curr.text);

      if (currNorm.isEmpty) continue;

      final isNear =
          curr.startMs < prev.endMs &&
          curr.endMs > prev.startMs &&
          curr.startMs >= prev.startMs - overlapWindowMs;

      // Drop exact duplicate near boundary.
      if (isNear && currNorm == prevNorm) {
        if (curr.endMs > prev.endMs) {
          out[out.length - 1] = TranscriptSegment(
            startMs: prev.startMs,
            endMs: curr.endMs,
            text: prev.text,
            wordStartsMs: prev.wordStartsMs,
          );
        }
        continue;
      }

      // Trim longest matching word suffix/prefix overlap.
      if (isNear) {
        final prevWords = prev.text.trim().split(RegExp(r'\s+'));
        final currWords = curr.text.trim().split(RegExp(r'\s+'));
        final maxOverlap = prevWords.length < currWords.length
            ? prevWords.length
            : currWords.length;
        var matched = 0;
        for (var k = maxOverlap; k >= 1; k--) {
          final tail = prevWords
              .sublist(prevWords.length - k)
              .map(_normalizeForCompare)
              .join(' ');
          final head = currWords
              .sublist(0, k)
              .map(_normalizeForCompare)
              .join(' ');
          if (tail == head && tail.isNotEmpty) {
            matched = k;
            break;
          }
        }
        if (matched > 0) {
          final remaining = currWords.sublist(matched).join(' ').trim();
          if (remaining.isEmpty) {
            if (curr.endMs > prev.endMs) {
              out[out.length - 1] = TranscriptSegment(
                startMs: prev.startMs,
                endMs: curr.endMs,
                text: prev.text,
                wordStartsMs: prev.wordStartsMs,
              );
            }
            continue;
          }
          out.add(
            TranscriptSegment(
              startMs: curr.startMs,
              endMs: curr.endMs,
              text: remaining,
              wordStartsMs: curr.wordStartsMs.skip(matched).toList(),
            ),
          );
          continue;
        }
      }

      out.add(curr);
    }

    return out;
  }

  static String _normalizeForCompare(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[.,!?;:،؟؛"\x27()\[\]{}]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Exports segments as plain text (optionally with `[MM:SS]` timestamps).
  static String formatAsTxt(
    List<TranscriptSegment> segments, {
    bool includeTimestamps = false,
  }) {
    if (segments.isEmpty) return '';
    return segments
        .map((s) => s.toTxtLine(includeTimestamps: includeTimestamps))
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  /// Exports segments as valid SubRip (`.srt`) subtitle content.
  static String formatAsSrt(List<TranscriptSegment> segments) {
    if (segments.isEmpty) return '';
    final blocks = <String>[];
    var index = 1;
    for (final seg in segments) {
      if (seg.text.trim().isEmpty) continue;
      blocks.add(seg.toSrtBlock(index++));
    }
    return blocks.join('\n\n');
  }
}

final transcriptionServiceProvider =
    NotifierProvider<TranscriptionService, TranscriptionState>(
      TranscriptionService.new,
    );
