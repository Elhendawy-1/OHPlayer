import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../data/tasks/background_task_manager.dart';
import 'clip_export_service.dart';

@immutable
class ClipExportJobState {
  const ClipExportJobState({
    this.isExporting = false,
    this.exportId,
    this.format,
    this.status,
    this.progressPercent = 0,
    this.etaMs = 0,
    this.outputPath,
    this.outputUri,
    this.errorCode,
    this.sizeBytes = 0,
  });

  final bool isExporting;
  final String? exportId;
  final ClipExportFormat? format;
  final ClipExportStatus? status;
  final int progressPercent;
  final int etaMs;
  final String? outputPath;
  final String? outputUri;
  final String? errorCode;
  final int sizeBytes;

  ClipExportJobState copyWith({
    bool? isExporting,
    String? exportId,
    bool clearExportId = false,
    ClipExportFormat? format,
    ClipExportStatus? status,
    int? progressPercent,
    int? etaMs,
    String? outputPath,
    String? outputUri,
    String? errorCode,
    bool clearErrorCode = false,
    int? sizeBytes,
  }) {
    return ClipExportJobState(
      isExporting: isExporting ?? this.isExporting,
      exportId: clearExportId ? null : (exportId ?? this.exportId),
      format: format ?? this.format,
      status: status ?? this.status,
      progressPercent: progressPercent ?? this.progressPercent,
      etaMs: etaMs ?? this.etaMs,
      outputPath: outputPath ?? this.outputPath,
      outputUri: outputUri ?? this.outputUri,
      errorCode: clearErrorCode ? null : (errorCode ?? this.errorCode),
      sizeBytes: sizeBytes ?? this.sizeBytes,
    );
  }
}

/// App-scoped Riverpod manager for background MP4/GIF exports.
/// Independent of `PlayerController` so leaving `PlayerScreen` never cancels
/// or loses an active export.
class ClipExportManager extends Notifier<ClipExportJobState> {
  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  ClipExportJobState build() {
    final bridge = ref.read(platformBridgeProvider);
    _sub?.cancel();
    _sub = bridge.events.listen(_handlePlatformEvent);
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    return const ClipExportJobState();
  }

  void _handlePlatformEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString();
    final eventId = event['exportId']?.toString();
    if (type == 'clipExportProgress') {
      if (state.exportId != null && eventId != null && eventId != state.exportId) {
        return;
      }
      final pct = (event['percent'] as num?)?.toInt() ?? state.progressPercent;
      final eta = (event['etaMs'] as num?)?.toInt() ?? 0;
      state = state.copyWith(
        isExporting: true,
        exportId: eventId ?? state.exportId,
        status: ClipExportStatus.exporting,
        progressPercent: pct.clamp(0, 100),
        etaMs: eta,
        clearErrorCode: true,
      );
    } else if (type == 'clipExportCompleted') {
      if (state.exportId != null && eventId != null && eventId != state.exportId) {
        return;
      }
      state = state.copyWith(
        isExporting: false,
        status: ClipExportStatus.saved,
        progressPercent: 100,
        etaMs: 0,
        outputPath: event['outputPath']?.toString() ?? state.outputPath,
        outputUri: event['outputUri']?.toString() ?? state.outputUri,
        sizeBytes: (event['sizeBytes'] as num?)?.toInt() ?? state.sizeBytes,
        clearErrorCode: true,
      );
    } else if (type == 'clipExportCancelled') {
      if (state.exportId != null && eventId != null && eventId != state.exportId) {
        return;
      }
      state = state.copyWith(
        isExporting: false,
        status: ClipExportStatus.cancelled,
        etaMs: 0,
        clearErrorCode: true,
      );
    } else if (type == 'clipExportFailed') {
      if (state.exportId != null && eventId != null && eventId != state.exportId) {
        return;
      }
      state = state.copyWith(
        isExporting: false,
        status: ClipExportStatus.failed,
        etaMs: 0,
        errorCode: event['errorCode']?.toString() ?? 'export_failed',
      );
    }
  }

  Future<void> startExport({
    required String sourceUri,
    required String title,
    required ClipExportOptions options,
    required int positionMs,
    required int durationMs,
    int? abPointAMs,
    int? abPointBMs,
  }) async {
    final range = ClipExportService.computeRangeForOptions(
      options: options,
      positionMs: positionMs,
      durationMs: durationMs,
      abPointAMs: abPointAMs,
      abPointBMs: abPointBMs,
    );
    final isGif = options.format == ClipExportFormat.gif;
    final ext = isGif ? 'gif' : 'mp4';
    final exportId = '${ext}_${DateTime.now().millisecondsSinceEpoch}';
    final safeBase = (options.outputFileName?.trim().isNotEmpty == true
            ? options.outputFileName!.trim()
            : title.trim())
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final fileName = '${safeBase.isEmpty ? "oh_clip" : safeBase}_$exportId.$ext';

    beginJob(exportId: exportId, format: options.format);

    BackgroundTaskManager? taskManager;
    String? taskId;
    try {
      final tm = ref.read(backgroundTaskManagerProvider.notifier);
      taskManager = tm;
      final task = await tm.enqueueTask(
        id: exportId,
        type: BackgroundTaskType.clipExport,
        title: title.isEmpty ? fileName : title,
        inputUri: sourceUri,
        initialStatus: BackgroundTaskStatus.running,
        onCancel: () => cancelActiveExport(),
      );
      taskId = task.id;
    } catch (_) {
      taskManager = null;
    }

    String outputPath;
    try {
      final cacheDir = await getTemporaryDirectory();
      outputPath = '${cacheDir.path}/$fileName';
    } catch (_) {
      outputPath = fileName;
    }

    final bridge = ref.read(platformBridgeProvider);
    final result = isGif
        ? await bridge.exportGifToFile(
            uri: sourceUri,
            startMs: range.startMs,
            endMs: range.endMs,
            outputPath: outputPath,
            fps: options.gifFps,
            maxWidth: options.gifMaxWidth,
            quality: options.gifQuality.nativeKey,
            exportId: exportId,
          )
        : await bridge.exportMp4Clip(
            uri: sourceUri,
            startMs: range.startMs,
            endMs: range.endMs,
            outputPath: outputPath,
            mode: options.effectiveMp4Mode.nativeKey,
            maxHeight: options.maxHeight,
            videoBitrateMbps: options.videoBitrateMbps,
            fps: options.fps,
            exportId: exportId,
          );

    if (result.cancelled) {
      state = state.copyWith(
        isExporting: false,
        status: ClipExportStatus.cancelled,
        etaMs: 0,
      );
      if (taskManager != null && taskId != null) {
        await taskManager.updateTask(
          taskId,
          status: BackgroundTaskStatus.cancelled,
        );
      }
      return;
    }
    if (result.success) {
      completeJob(
        outputPath: result.outputPath,
        outputUri: result.outputPath,
        sizeBytes: result.sizeBytes,
      );
      if (taskManager != null && taskId != null) {
        await taskManager.updateTask(
          taskId,
          status: BackgroundTaskStatus.completed,
          progress: 1.0,
          outputPath: result.outputPath,
          outputUri: result.outputPath,
          totalBytes: result.sizeBytes,
          bytesProcessed: result.sizeBytes,
        );
      }
      return;
    }
    final err = result.errorCode ?? 'export_failed';
    failJob(err);
    if (taskManager != null && taskId != null) {
      await taskManager.updateTask(
        taskId,
        status: BackgroundTaskStatus.failed,
        errorMessage: err,
      );
    }
  }

  void beginJob({
    required String exportId,
    required ClipExportFormat format,
  }) {
    state = ClipExportJobState(
      isExporting: true,
      exportId: exportId,
      format: format,
      status: ClipExportStatus.exporting,
      progressPercent: 0,
      etaMs: 0,
    );
  }

  void completeJob({
    String? outputPath,
    String? outputUri,
    int sizeBytes = 0,
  }) {
    state = state.copyWith(
      isExporting: false,
      status: ClipExportStatus.saved,
      progressPercent: 100,
      etaMs: 0,
      outputPath: outputPath,
      outputUri: outputUri,
      sizeBytes: sizeBytes,
      clearErrorCode: true,
    );
  }

  void failJob(String errorCode) {
    state = state.copyWith(
      isExporting: false,
      status: ClipExportStatus.failed,
      etaMs: 0,
      errorCode: errorCode,
    );
  }

  Future<bool> cancelActiveExport() async {
    final id = state.exportId;
    if (!state.isExporting || id == null || id.isEmpty) return false;
    final bridge = ref.read(platformBridgeProvider);
    final ok = await bridge.cancelClipExport(exportId: id);
    if (ok) {
      state = state.copyWith(
        isExporting: false,
        status: ClipExportStatus.cancelled,
        etaMs: 0,
      );
    }
    return ok;
  }

  void clearStatus() {
    if (state.isExporting) return;
    state = const ClipExportJobState();
  }
}

final clipExportManagerProvider =
    NotifierProvider<ClipExportManager, ClipExportJobState>(
  ClipExportManager.new,
);
