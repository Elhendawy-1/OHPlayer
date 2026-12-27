import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/oh_data_store.dart';
import '../db/oh_database.dart';
import 'background_task_models.dart';

export 'background_task_models.dart';

class _TaskCallbacks {
  const _TaskCallbacks({
    this.onCancel,
    this.onPause,
    this.onResume,
    this.onRetry,
  });

  final FutureOr<void> Function()? onCancel;
  final FutureOr<void> Function()? onPause;
  final FutureOr<void> Function()? onResume;
  final FutureOr<void> Function()? onRetry;
}

class BackgroundTaskManager extends Notifier<BackgroundTasksState> {
  final Map<String, _TaskCallbacks> _callbacks = {};
  StreamSubscription<List<BackgroundTask>>? _sub;
  int _seq = 0;

  OHDataStore get _store => ref.read(dataStoreProvider);

  @override
  BackgroundTasksState build() {
    final store = ref.watch(dataStoreProvider);
    _sub?.cancel();
    _sub = store.watchBackgroundTasks().listen((rows) {
      if (!ref.mounted) return;
      state = BackgroundTasksState(
        tasks: rows.where((row)=>row.type != 'transcription' && row.type != 'model_download').map(_fromRow).toList(growable: false),
      );
    });
    ref.onDispose(() {
      _sub?.cancel();
      _callbacks.clear();
    });
    return const BackgroundTasksState();
  }

  static BackgroundTaskRecord _fromRow(BackgroundTask row) {
    return BackgroundTaskRecord(
      id: row.id,
      type: BackgroundTaskType.fromKey(row.type),
      title: row.title,
      inputUri: row.inputUri,
      status: BackgroundTaskStatus.fromKey(row.status),
      progress: row.progress.clamp(0.0, 1.0),
      bytesProcessed: row.bytesProcessed,
      totalBytes: row.totalBytes,
      speedBytesPerSec: row.speedBytesPerSec,
      etaMs: row.etaMs,
      outputPath: row.outputPath,
      outputUri: row.outputUri,
      errorMessage: row.errorMessage,
      canRetry: row.canRetry,
      canPause: row.canPause,
      metadataJson: row.metadataJson,
      startedAt: row.startedAt,
      updatedAt: row.updatedAt,
    );
  }

  static BackgroundTasksCompanion _toCompanion(BackgroundTaskRecord task) {
    return BackgroundTasksCompanion.insert(
      id: task.id,
      type: task.type.key,
      title: task.title,
      inputUri: task.inputUri,
      status: task.status.key,
      progress: Value(task.progress.clamp(0.0, 1.0)),
      bytesProcessed: Value(task.bytesProcessed),
      totalBytes: Value(task.totalBytes),
      speedBytesPerSec: Value(task.speedBytesPerSec),
      etaMs: Value(task.etaMs),
      outputPath: Value(task.outputPath),
      outputUri: Value(task.outputUri),
      errorMessage: Value(task.errorMessage),
      canRetry: Value(task.canRetry),
      canPause: Value(task.canPause),
      metadataJson: Value(task.metadataJson),
      startedAt: task.startedAt,
      updatedAt: task.updatedAt,
    );
  }

  String _generateId(BackgroundTaskType type) {
    final now = DateTime.now().microsecondsSinceEpoch;
    return '${type.key}_${now}_${_seq++}';
  }

  void _applyLocal(BackgroundTaskRecord task) {
    final list = List<BackgroundTaskRecord>.of(state.tasks);
    final idx = list.indexWhere((t) => t.id == task.id);
    if (idx >= 0) {
      list[idx] = task;
    } else {
      list.insert(0, task);
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = BackgroundTasksState(tasks: list);
  }

  Future<BackgroundTaskRecord> enqueueTask({
    String? id,
    required BackgroundTaskType type,
    required String title,
    required String inputUri,
    String metadataJson = '{}',
    int totalBytes = 0,
    bool canPause = false,
    bool canRetry = false,
    BackgroundTaskStatus initialStatus = BackgroundTaskStatus.queued,
    FutureOr<void> Function()? onCancel,
    FutureOr<void> Function()? onPause,
    FutureOr<void> Function()? onResume,
    FutureOr<void> Function()? onRetry,
  }) async {
    final existing = state.findActiveDuplicate(
      type: type,
      inputUri: inputUri,
      metadataJson: metadataJson,
    );
    if (existing != null) {
      if (onCancel != null ||
          onPause != null ||
          onResume != null ||
          onRetry != null) {
        _callbacks[existing.id] = _TaskCallbacks(
          onCancel: onCancel ?? _callbacks[existing.id]?.onCancel,
          onPause: onPause ?? _callbacks[existing.id]?.onPause,
          onResume: onResume ?? _callbacks[existing.id]?.onResume,
          onRetry: onRetry ?? _callbacks[existing.id]?.onRetry,
        );
      }
      return existing;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final task = BackgroundTaskRecord(
      id: id ?? _generateId(type),
      type: type,
      title: title,
      inputUri: inputUri,
      status: initialStatus,
      totalBytes: totalBytes,
      canPause: canPause,
      canRetry: canRetry,
      metadataJson: metadataJson,
      startedAt: now,
      updatedAt: now,
    );
    _callbacks[task.id] = _TaskCallbacks(
      onCancel: onCancel,
      onPause: onPause,
      onResume: onResume,
      onRetry: onRetry,
    );
    _applyLocal(task);
    await _store.upsertBackgroundTask(_toCompanion(task));
    return task;
  }

  void attachCallbacks(
    String taskId, {
    FutureOr<void> Function()? onCancel,
    FutureOr<void> Function()? onPause,
    FutureOr<void> Function()? onResume,
    FutureOr<void> Function()? onRetry,
  }) {
    final prev = _callbacks[taskId];
    _callbacks[taskId] = _TaskCallbacks(
      onCancel: onCancel ?? prev?.onCancel,
      onPause: onPause ?? prev?.onPause,
      onResume: onResume ?? prev?.onResume,
      onRetry: onRetry ?? prev?.onRetry,
    );
  }

  Future<void> updateTask(
    String taskId, {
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
  }) async {
    final current = state.byId(taskId);
    if (current == null) return;
    final updated = current.copyWith(
      status: status,
      progress: progress?.clamp(0.0, 1.0),
      bytesProcessed: bytesProcessed,
      totalBytes: totalBytes,
      speedBytesPerSec: speedBytesPerSec,
      etaMs: etaMs,
      outputPath: outputPath,
      outputUri: outputUri,
      errorMessage: errorMessage,
      clearError: clearError,
      canRetry: canRetry,
      canPause: canPause,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _applyLocal(updated);
    await _store.upsertBackgroundTask(_toCompanion(updated));
  }

  Future<void> pauseTask(String taskId) async {
    final cb = _callbacks[taskId]?.onPause;
    if (cb != null) await cb();
    await updateTask(taskId, status: BackgroundTaskStatus.paused);
  }

  Future<void> resumeTask(String taskId) async {
    final cb = _callbacks[taskId]?.onResume;
    if (cb != null) await cb();
    await updateTask(taskId, status: BackgroundTaskStatus.running);
  }

  Future<void> cancelTask(String taskId) async {
    final cb = _callbacks[taskId]?.onCancel;
    if (cb != null) await cb();
    await updateTask(taskId, status: BackgroundTaskStatus.cancelled);
  }

  Future<void> retryTask(String taskId) async {
    final cb = _callbacks[taskId]?.onRetry;
    if (cb != null) {
      await updateTask(
        taskId,
        status: BackgroundTaskStatus.queued,
        progress: 0.0,
        bytesProcessed: 0,
        speedBytesPerSec: 0,
        etaMs: 0,
        clearError: true,
      );
      await cb();
    }
  }

  Future<void> dismissTask(String taskId) async {
    _callbacks.remove(taskId);
    state = BackgroundTasksState(
      tasks: state.tasks.where((t) => t.id != taskId).toList(growable: false),
    );
    await _store.deleteBackgroundTask(taskId);
  }

  Future<void> clearCompleted() async {
    final terminalIds =
        state.completedTasks.map((t) => t.id).toSet();
    for (final id in terminalIds) {
      _callbacks.remove(id);
    }
    state = BackgroundTasksState(
      tasks: state.activeTasks,
    );
    await _store.deleteTerminalBackgroundTasks();
  }
}

final backgroundTaskManagerProvider =
    NotifierProvider<BackgroundTaskManager, BackgroundTasksState>(
  BackgroundTaskManager.new,
);
