import 'package:flutter/foundation.dart';

enum BackgroundTaskType {
  videoToAudio('video_to_audio'),
  transcription('transcription'),
  modelDownload('model_download'),
  appUpdateDownload('app_update_download'),
  mediaExport('media_export'),
  clipExport('clip_export'),
  fileOperation('file_operation');

  const BackgroundTaskType(this.key);
  final String key;

  static BackgroundTaskType fromKey(String? key) {
    return BackgroundTaskType.values.firstWhere(
      (e) => e.key == key,
      orElse: () => BackgroundTaskType.mediaExport,
    );
  }
}

enum BackgroundTaskStatus {
  queued('queued'),
  preparing('preparing'),
  running('running'),
  paused('paused'),
  completed('completed'),
  failed('failed'),
  cancelled('cancelled');

  const BackgroundTaskStatus(this.key);
  final String key;

  bool get isActive =>
      this == BackgroundTaskStatus.queued ||
      this == BackgroundTaskStatus.preparing ||
      this == BackgroundTaskStatus.running ||
      this == BackgroundTaskStatus.paused;

  bool get isTerminal =>
      this == BackgroundTaskStatus.completed ||
      this == BackgroundTaskStatus.failed ||
      this == BackgroundTaskStatus.cancelled;

  static BackgroundTaskStatus fromKey(String? key) {
    return BackgroundTaskStatus.values.firstWhere(
      (e) => e.key == key,
      orElse: () => BackgroundTaskStatus.queued,
    );
  }
}

@immutable
class BackgroundTaskRecord {
  const BackgroundTaskRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.inputUri,
    required this.status,
    this.progress = 0.0,
    this.bytesProcessed = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0,
    this.etaMs = 0,
    this.outputPath = '',
    this.outputUri = '',
    this.errorMessage,
    this.canRetry = false,
    this.canPause = false,
    this.metadataJson = '{}',
    required this.startedAt,
    required this.updatedAt,
  });

  final String id;
  final BackgroundTaskType type;
  final String title;
  final String inputUri;
  final BackgroundTaskStatus status;
  final double progress;
  final int bytesProcessed;
  final int totalBytes;
  final int speedBytesPerSec;
  final int etaMs;
  final String outputPath;
  final String outputUri;
  final String? errorMessage;
  final bool canRetry;
  final bool canPause;
  final String metadataJson;
  final int startedAt;
  final int updatedAt;

  BackgroundTaskRecord copyWith({
    String? id,
    BackgroundTaskType? type,
    String? title,
    String? inputUri,
    BackgroundTaskStatus? status,
    double? progress,
    int? bytesProcessed,
    int? totalBytes,
    int? speedBytesPerSec,
    int? etaMs,
    String? outputPath,
    String? outputUri,
    String? errorMessage,
    bool clearError = false,
    bool? canRetry,
    bool? canPause,
    String? metadataJson,
    int? startedAt,
    int? updatedAt,
  }) {
    return BackgroundTaskRecord(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      inputUri: inputUri ?? this.inputUri,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      bytesProcessed: bytesProcessed ?? this.bytesProcessed,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      etaMs: etaMs ?? this.etaMs,
      outputPath: outputPath ?? this.outputPath,
      outputUri: outputUri ?? this.outputUri,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      canRetry: canRetry ?? this.canRetry,
      canPause: canPause ?? this.canPause,
      metadataJson: metadataJson ?? this.metadataJson,
      startedAt: startedAt ?? this.startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@immutable
class BackgroundTasksState {
  const BackgroundTasksState({
    this.tasks = const [],
  });

  final List<BackgroundTaskRecord> tasks;

  List<BackgroundTaskRecord> get activeTasks =>
      tasks.where((t) => t.status.isActive).toList(growable: false);

  List<BackgroundTaskRecord> get completedTasks =>
      tasks.where((t) => t.status.isTerminal).toList(growable: false);

  int get activeCount => tasks.where((t) => t.status.isActive).length;

  BackgroundTaskRecord? byId(String id) {
    for (final task in tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  BackgroundTaskRecord? findActiveDuplicate({
    required BackgroundTaskType type,
    required String inputUri,
    required String metadataJson,
  }) {
    for (final task in tasks) {
      if (task.status.isActive &&
          task.type == type &&
          task.inputUri == inputUri &&
          task.metadataJson == metadataJson) {
        return task;
      }
    }
    return null;
  }
}
