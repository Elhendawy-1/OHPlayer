import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Supported offline speech-to-text language modes.
enum TranscriptionLanguageMode {
  english(
    code: 'en',
    whisperLangCode: 'en',
    isRtl: false,
    displayNameKey: 'transcription_lang_english',
    initialPrompt:
        'Clear, punctuated English transcription preserving technical terms and names.',
  ),
  modernStandardArabic(
    code: 'ar-MSA',
    whisperLangCode: 'ar',
    isRtl: true,
    displayNameKey: 'transcription_lang_msa',
    initialPrompt:
        'هذه محاضرة علمية باللغة العربية الفصحى الحديثة مع مصطلحات طبية وتقنية باللغة الإنجليزية مثل physiology و pathology و algorithm و API، وعلامات ترقيم واضحة ودقيقة.',
  ),
  egyptianArabic(
    code: 'ar-EG',
    whisperLangCode: 'ar',
    isRtl: true,
    displayNameKey: 'transcription_lang_egyptian',
    initialPrompt:
        'إزيك عامل إيه؟ ده شرح محاضرة بالعامية المصرية الطبيعية زي عشان وكده ودلوقتي وعايز وحاجة ومش عارف وفاهم وبيحصل، ومعاه مصطلحات إنجليزي عادية زي lecture و video و tumor و app و file.',
  );

  const TranscriptionLanguageMode({
    required this.code,
    required this.whisperLangCode,
    required this.isRtl,
    required this.displayNameKey,
    required this.initialPrompt,
  });

  /// Canonical storage/serialization code (`en`, `ar-MSA`, `ar-EG`).
  final String code;

  /// ISO-639-1 language code passed to Whisper native inference.
  final String whisperLangCode;

  /// Whether transcript text in this mode should render RTL.
  final bool isRtl;

  /// Localization key for displaying this language mode.
  final String displayNameKey;

  /// Dedicated Whisper initial prompt guiding style and vocabulary.
  final String initialPrompt;

  static TranscriptionLanguageMode fromCode(String? code) {
    switch (code) {
      case 'ar-EG':
      case 'ar_EG':
        return TranscriptionLanguageMode.egyptianArabic;
      case 'ar-MSA':
      case 'ar_MSA':
      case 'ar':
        return TranscriptionLanguageMode.modernStandardArabic;
      case 'en':
      default:
        return TranscriptionLanguageMode.english;
    }
  }

  /// Language-specific light normalization that preserves colloquial Egyptian
  /// vocabulary in `egyptianArabic` mode.
  String postProcessText(String input) {
    var out = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (out.isEmpty) return '';

    // Remove stray spacing before common punctuation.
    out = out.replaceAllMapped(
      RegExp(r'\s+([.,!?;:،؟؛])'),
      (m) => m.group(1)!,
    );

    if (this == TranscriptionLanguageMode.modernStandardArabic ||
        this == TranscriptionLanguageMode.egyptianArabic) {
      // Remove Tatweel elongation characters sometimes hallucinated by Whisper.
      out = out.replaceAll('\u0640', '');
      // Collapse repeated Arabic question/comma marks.
      out = out.replaceAll(RegExp(r'؟{2,}'), '؟');
      out = out.replaceAll(RegExp(r'،{2,}'), '،');
    }

    return out.trim();
  }
}

/// Official GGML quantized Whisper model specifications from
/// `ggerganov/whisper.cpp`.
@immutable
class WhisperModelSpec {
  const WhisperModelSpec({
    required this.id,
    required this.fileName,
    required this.displayName,
    required this.approxSizeBytes,
    required this.approxSizeLabel,
    required this.downloadUrl,
    required this.description,
  });

  final String id;
  final String fileName;
  final String displayName;
  final int approxSizeBytes;
  final String approxSizeLabel;
  final String downloadUrl;
  final String description;

  static const WhisperModelSpec tinyQ51 = WhisperModelSpec(
    id: 'tiny-q5_1',
    fileName: 'ggml-tiny-q5_1.bin',
    displayName: 'Tiny (q5_1)',
    approxSizeBytes: 32 * 1024 * 1024,
    approxSizeLabel: '~32 MB',
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny-q5_1.bin',
    description: 'Fastest download and transcription; best for quick drafts.',
  );

  static const WhisperModelSpec baseQ51 = WhisperModelSpec(
    id: 'base-q5_1',
    fileName: 'ggml-base-q5_1.bin',
    displayName: 'Base (q5_1)',
    approxSizeBytes: 60 * 1024 * 1024,
    approxSizeLabel: '~60 MB',
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base-q5_1.bin',
    description: 'Balanced speed and accuracy for English and Arabic.',
  );

  static const WhisperModelSpec smallQ51 = WhisperModelSpec(
    id: 'small-q5_1',
    fileName: 'ggml-small-q5_1.bin',
    displayName: 'Small (q5_1)',
    approxSizeBytes: 190 * 1024 * 1024,
    approxSizeLabel: '~190 MB',
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin',
    description:
        'High accuracy and good speed for Egyptian Arabic and lectures.',
  );

  static const WhisperModelSpec largeV3TurboQ50 = WhisperModelSpec(
    id: 'large-v3-turbo-q5_0',
    fileName: 'ggml-large-v3-turbo-q5_0.bin',
    displayName: 'Large-v3 Turbo (q5_0)',
    approxSizeBytes: 574 * 1024 * 1024,
    approxSizeLabel: '~574 MB',
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin',
    description:
        'Best accuracy for Arabic, Egyptian dialect & English lecture terms with turbo speed (4 decoder layers). Recommended for 6GB+ RAM.',
  );

  static const List<WhisperModelSpec> catalog = [
    tinyQ51,
    baseQ51,
    smallQ51,
    largeV3TurboQ50,
  ];

  static WhisperModelSpec? byId(String id) {
    for (final spec in catalog) {
      if (spec.id == id) return spec;
    }
    return null;
  }
}

/// A single timestamped transcript segment.
@immutable
class TranscriptSegment {
  const TranscriptSegment({
    required this.startMs,
    required this.endMs,
    required this.text,
    this.wordStartsMs = const [],
  });

  final int startMs;
  final int endMs;
  final String text;
  final List<int> wordStartsMs;

  Map<String, dynamic> toJson() => {
        'startMs': startMs,
        'endMs': endMs,
        'text': text,
        if (wordStartsMs.isNotEmpty) 'wordStartsMs': wordStartsMs,
      };

  factory TranscriptSegment.fromJson(Map<String, dynamic> json) {
    return TranscriptSegment(
      startMs: (json['startMs'] as num?)?.toInt() ?? 0,
      endMs: (json['endMs'] as num?)?.toInt() ?? 0,
      text: (json['text'] as String?) ?? '',
      wordStartsMs: (json['wordStartsMs'] as List?)?.whereType<int>().toList() ?? const [],
    );
  }

  /// Formats milliseconds as `HH:MM:SS,mmm` for SRT export.
  static String formatSrtTimestamp(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final hours = safe ~/ 3600000;
    final minutes = (safe % 3600000) ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    final millis = safe % 1000;
    final hh = hours.toString().padLeft(2, '0');
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    final mmm = millis.toString().padLeft(3, '0');
    return '$hh:$mm:$ss,$mmm';
  }

  /// Formats milliseconds as `HH:MM:SS` (or `MM:SS` if under 1 hour) for TXT export.
  static String formatTxtTimestamp(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final hours = safe ~/ 3600000;
    final minutes = (safe % 3600000) ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Formats this segment as a single SRT cue block (1-based index).
  String toSrtBlock(int cueIndex) {
    final start = formatSrtTimestamp(startMs);
    final end = formatSrtTimestamp(endMs < startMs ? startMs : endMs);
    return '$cueIndex\n$start --> $end\n${text.trim()}';
  }

  /// Formats this segment as a TXT line with optional timestamp prefix.
  String toTxtLine({bool includeTimestamps = false}) {
    final clean = text.trim();
    if (!includeTimestamps) return clean;
    return '[${formatTxtTimestamp(startMs)}] $clean';
  }

  static String encodeList(List<TranscriptSegment> segments) {
    return jsonEncode(segments.map((s) => s.toJson()).toList(growable: false));
  }

  static List<TranscriptSegment> decodeList(String jsonStr) {
    if (jsonStr.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => TranscriptSegment.fromJson(Map<String, dynamic>.from(m)))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}

enum TranscriptionStatus {
  idle,
  preparing,
  downloadingModel,
  transcribing,
  completed,
  cancelled,
  failed;

  bool get isActive =>
      this == TranscriptionStatus.preparing ||
      this == TranscriptionStatus.downloadingModel ||
      this == TranscriptionStatus.transcribing;
}

@immutable
class TranscriptionJobState {
  const TranscriptionJobState({
    required this.id,
    required this.contentUri,
    required this.title,
    required this.languageMode,
    required this.modelId,
    this.status = TranscriptionStatus.idle,
    this.progress = 0.0,
    this.statusText = '',
    this.segments = const [],
    this.errorMessage,
    this.durationMs = 0,
  });

  final String id;
  final String contentUri;
  final String title;
  final TranscriptionLanguageMode languageMode;
  final String modelId;
  final TranscriptionStatus status;
  final double progress;
  final String statusText;
  final List<TranscriptSegment> segments;
  final String? errorMessage;
  final int durationMs;

  String get fullText =>
      segments.map((s) => s.text.trim()).where((t) => t.isNotEmpty).join(' ');

  TranscriptionJobState copyWith({
    String? id,
    String? contentUri,
    String? title,
    TranscriptionLanguageMode? languageMode,
    String? modelId,
    TranscriptionStatus? status,
    double? progress,
    String? statusText,
    List<TranscriptSegment>? segments,
    String? errorMessage,
    bool clearError = false,
    int? durationMs,
  }) {
    return TranscriptionJobState(
      id: id ?? this.id,
      contentUri: contentUri ?? this.contentUri,
      title: title ?? this.title,
      languageMode: languageMode ?? this.languageMode,
      modelId: modelId ?? this.modelId,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
      segments: segments ?? this.segments,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      durationMs: durationMs ?? this.durationMs,
    );
  }
}

@immutable
class ModelDownloadProgress {
  const ModelDownloadProgress({
    required this.modelId,
    this.progress = 0.0,
    this.bytesDownloaded = 0,
    this.totalBytes = 0,
    this.isDownloading = false,
    this.errorMessage,
  });

  final String modelId;
  final double progress;
  final int bytesDownloaded;
  final int totalBytes;
  final bool isDownloading;
  final String? errorMessage;
}

@immutable
class TranscriptionState {
  const TranscriptionState({
    this.activeJob,
    this.downloadedModelIds = const {},
    this.modelDownloads = const {},
    this.isEngineAvailable = false,
  });

  final TranscriptionJobState? activeJob;
  final Set<String> downloadedModelIds;
  final Map<String, ModelDownloadProgress> modelDownloads;
  final bool isEngineAvailable;

  bool isModelDownloaded(String modelId) => downloadedModelIds.contains(modelId);

  TranscriptionState copyWith({
    TranscriptionJobState? activeJob,
    bool clearActiveJob = false,
    Set<String>? downloadedModelIds,
    Map<String, ModelDownloadProgress>? modelDownloads,
    bool? isEngineAvailable,
  }) {
    return TranscriptionState(
      activeJob: clearActiveJob ? null : (activeJob ?? this.activeJob),
      downloadedModelIds: downloadedModelIds ?? this.downloadedModelIds,
      modelDownloads: modelDownloads ?? this.modelDownloads,
      isEngineAvailable: isEngineAvailable ?? this.isEngineAvailable,
    );
  }
}
