import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/security/app_update_security.dart';
import '../prefs/user_preferences.dart';
import '../tasks/background_task_manager.dart';
import 'app_update_io.dart';
import 'app_update_models.dart';

export 'app_update_models.dart';

const String kUpdateDownloadStatePrefKey = 'oh_update_download_state';
const String kUpdateDeviceNotifiedVersionPrefKey =
    'oh_update_device_notified_version_v1';
const String kUpdateLastCheckAtMsPrefKey = 'oh_update_last_check_at_ms_v1';

final appUpdateTransportProvider = Provider<AppUpdateTransport>((ref) {
  return createPlatformUpdateTransport();
});

final appUpdateCurrentVersionProvider = Provider<String>((ref) {
  return AppConstants.currentAppVersion;
});

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  bool _cancelRequested = false;
  bool _pauseRequested = false;
  bool _usingNativeDownload = false;
  String? _activeTaskId;
  StreamSubscription<Map<String, dynamic>>? _bridgeEventSub;
  Future<void>? _inFlightCheck;
  DateTime? _lastCheckAt;
  String? _notifiedDeviceVersion;
  final List<({DateTime at, int bytes})> _speedSamples = [];
  double _emaSpeedBytesPerSec = 0.0;

  @override
  AppUpdateState build() {
    final bridge = ref.read(platformBridgeProvider);
    _bridgeEventSub?.cancel();
    _bridgeEventSub = bridge.events.listen(_handleBridgeEvent);
    ref.onDispose(() {
      _bridgeEventSub?.cancel();
      _bridgeEventSub = null;
    });
    Future.microtask(restorePersistedState);
    return const AppUpdateState();
  }

  bool get _isAndroidNativePlatform =>
      defaultTargetPlatform == TargetPlatform.android;

  BackgroundTaskManager? get _taskManager {
    try {
      return ref.read(backgroundTaskManagerProvider.notifier);
    } catch (_) {
      return null;
    }
  }

  Future<void> _syncTaskProgress({
    required BackgroundTaskStatus status,
    double? progress,
    int? bytesProcessed,
    int? totalBytes,
    int? speedBytesPerSec,
    int? etaMs,
    String? outputPath,
    String? errorMessage,
  }) async {
    final taskId = _activeTaskId;
    final tm = _taskManager;
    if (taskId == null || tm == null) return;
    await tm.updateTask(
      taskId,
      status: status,
      progress: progress,
      bytesProcessed: bytesProcessed,
      totalBytes: totalBytes,
      speedBytesPerSec: speedBytesPerSec,
      etaMs: etaMs,
      outputPath: outputPath,
      errorMessage: errorMessage,
    );
  }

  Future<void> _ensureBackgroundTask(AppUpdateInfo info, String url) async {
    final tm = _taskManager;
    if (tm == null) return;
    final task = await tm.enqueueTask(
      type: BackgroundTaskType.appUpdateDownload,
      title: 'OH Player v${info.version}',
      inputUri: url,
      canPause: true,
      canRetry: true,
      initialStatus: BackgroundTaskStatus.running,
      onPause: () => pauseDownload(),
      onResume: () => resumeDownload(),
      onCancel: () => cancelDownload(),
      onRetry: () => retryDownload(),
    );
    _activeTaskId = task.id;
  }

  void _handleBridgeEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString();
    if (type == null || !type.startsWith('updateDownload')) return;
    switch (type) {
      case 'updateDownloadProgress':
        final downloaded = (event['downloadedBytes'] as num?)?.toInt() ?? 0;
        final total = (event['totalBytes'] as num?)?.toInt() ?? 0;
        final progress = (event['progress'] as num?)?.toDouble() ??
            (total > 0 ? (downloaded / total).clamp(0.0, 1.0) : 0.0);
        final speed = (event['speedBytesPerSec'] as num?)?.toDouble() ?? 0.0;
        final etaMs = (event['etaMs'] as num?)?.toInt() ?? 0;
        state = state.copyWith(
          phase: AppUpdatePhase.downloading,
          isPaused: false,
          downloadProgress: progress.clamp(0.0, 1.0),
          downloadedBytes: downloaded,
          totalBytes: total,
          speedBytesPerSec: speed,
          etaMs: etaMs,
        );
        unawaited(_syncTaskProgress(
          status: BackgroundTaskStatus.running,
          progress: progress.clamp(0.0, 1.0),
          bytesProcessed: downloaded,
          totalBytes: total,
          speedBytesPerSec: speed.round(),
          etaMs: etaMs,
        ));
      case 'updateDownloadPaused':
        final downloaded = (event['downloadedBytes'] as num?)?.toInt() ?? state.downloadedBytes;
        final total = (event['totalBytes'] as num?)?.toInt() ?? state.totalBytes;
        state = state.copyWith(
          phase: AppUpdatePhase.paused,
          isPaused: true,
          speedBytesPerSec: 0.0,
          etaMs: 0,
          downloadedBytes: downloaded,
          totalBytes: total,
        );
        unawaited(_persistState());
        unawaited(_syncTaskProgress(
          status: BackgroundTaskStatus.paused,
          bytesProcessed: downloaded,
          totalBytes: total,
          speedBytesPerSec: 0,
          etaMs: 0,
        ));
      case 'updateDownloadCancelled':
        _usingNativeDownload = false;
        state = state.copyWith(
          phase: AppUpdatePhase.available,
          downloadProgress: 0.0,
          downloadedBytes: 0,
          totalBytes: 0,
          speedBytesPerSec: 0.0,
          etaMs: 0,
          isPaused: false,
          insufficientStorage: false,
        );
        unawaited(_persistState());
        unawaited(_syncTaskProgress(
          status: BackgroundTaskStatus.cancelled,
          speedBytesPerSec: 0,
          etaMs: 0,
        ));
      case 'updateDownloadReady':
      case 'updateDownloadCompleted':
      case 'updateDownloadComplete':
        _usingNativeDownload = false;
        final apkPath = event['apkPath']?.toString() ?? event['filePath']?.toString();
        state = state.copyWith(
          phase: AppUpdatePhase.readyToInstall,
          downloadProgress: 1.0,
          speedBytesPerSec: 0.0,
          etaMs: 0,
          isPaused: false,
          downloadedApkPath: apkPath,
        );
        unawaited(_persistState());
        unawaited(_syncTaskProgress(
          status: BackgroundTaskStatus.completed,
          progress: 1.0,
          outputPath: apkPath,
          speedBytesPerSec: 0,
          etaMs: 0,
        ));
        if (apkPath != null && apkPath.isNotEmpty) {
          unawaited(installDownloadedApk());
        }
      case 'updateDownloadError':
      case 'updateDownloadFailed':
        _usingNativeDownload = false;
        final errCode = event['errorCode']?.toString() ?? 'download_failed';
        final noSpace = event['insufficientStorage'] == true || errCode == 'insufficient_storage';
        state = state.copyWith(
          phase: AppUpdatePhase.error,
          errorMessage: errCode,
          insufficientStorage: noSpace,
          speedBytesPerSec: 0.0,
          etaMs: 0,
          isPaused: false,
        );
        unawaited(_persistState());
        unawaited(_syncTaskProgress(
          status: BackgroundTaskStatus.failed,
          errorMessage: errCode,
          speedBytesPerSec: 0,
          etaMs: 0,
        ));
    }
  }

  Future<void> restorePersistedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kUpdateDownloadStatePrefKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final restored = AppUpdateState.fromPersistJson(decoded);
      if (restored != null && state.phase == AppUpdatePhase.idle) {
        state = restored;
      }
    } catch (_) {
      // Ignore malformed persisted state
    }
  }

  Future<void> _persistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.phase == AppUpdatePhase.idle ||
          state.phase == AppUpdatePhase.upToDate) {
        await prefs.remove(kUpdateDownloadStatePrefKey);
      } else {
        await prefs.setString(
          kUpdateDownloadStatePrefKey,
          jsonEncode(state.toPersistJson()),
        );
      }
    } catch (_) {
      // Non-fatal persistence failure
    }
  }

  Future<void> checkForUpdate({bool manual = false}) async {
    if (state.phase == AppUpdatePhase.downloading) return;
    final inFlight = _inFlightCheck;
    if (inFlight != null) {
      await inFlight;
      if (!manual || state.availableUpdate != null) return;
    }

    final future = _performCheck(manual: manual);
    _inFlightCheck = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightCheck, future)) {
        _inFlightCheck = null;
      }
    }
  }

  /// Checks for updates only when at least [minInterval] has elapsed since the
  /// last check (used on app resume so frequent foregrounding stays quiet).
  Future<void> checkForUpdateIfStale({
    Duration minInterval = const Duration(hours: 6),
  }) async {
    if (state.phase == AppUpdatePhase.downloading || _inFlightCheck != null) {
      return;
    }
    final now = DateTime.now();
    var lastCheck = _lastCheckAt;
    if (lastCheck == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final storedMs = prefs.getInt(kUpdateLastCheckAtMsPrefKey);
        if (storedMs != null && storedMs > 0) {
          lastCheck = DateTime.fromMillisecondsSinceEpoch(storedMs);
          _lastCheckAt = lastCheck;
        }
      } catch (_) {}
    }
    if (minInterval > Duration.zero &&
        lastCheck != null &&
        now.difference(lastCheck) < minInterval) {
      return;
    }
    await checkForUpdate(manual: false);
  }

  /// Seeds a preview update without any network request (for tests).
  void seedQaPreviewUpdate({AppUpdateInfo? info}) {
    final preview = info ??
        const AppUpdateInfo(
          version: '4.4.0',
          priority: UpdatePriority.routine,
          titleEn: 'OH Player v4.4.0',
          titleAr: 'تحديث OH Player v4.4.0',
          notesEn:
              'Proactive update notifications, audio listening stats, and shuffle controls.',
          notesAr:
              'إشعارات التحديثات التلقائية وإحصائيات الاستماع للصوت وأزرار التشغيل العشوائي.',
          arm64Url:
              'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.4.0/OH-Player.apk',
          universalUrl:
              'https://github.com/Elhendawy-1/OHPlayer/releases/download/v4.4.0/OH-Player-Universal.apk',
        );
    state = state.copyWith(
      phase: AppUpdatePhase.available,
      availableUpdate: preview,
      selectedVariant: 'ARM64',
      downloadProgress: 0.0,
      downloadedBytes: 0,
      totalBytes: 0,
      clearDownloadedApkPath: true,
      clearErrorMessage: true,
    );
  }

  Future<void> _performCheck({required bool manual}) async {
    state = state.copyWith(
      phase: AppUpdatePhase.checking,
      clearErrorMessage: true,
    );

    final checkStartedAt = DateTime.now();
    _lastCheckAt = checkStartedAt;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        kUpdateLastCheckAtMsPrefKey,
        checkStartedAt.millisecondsSinceEpoch,
      );
    } catch (_) {}

    final transport = ref.read(appUpdateTransportProvider);
    final currentVersion = ref.read(appUpdateCurrentVersionProvider);

    try {
      AppUpdateInfo? parsed;
      for (final metaUrl in const [
        AppUpdateSecurity.manifestUrl,
        AppUpdateSecurity.pagesManifestUrl,
      ]) {
        final raw = await transport.fetchText(metaUrl);
        if (raw != null && raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            parsed = AppUpdateInfo.tryParseManifestJson(decoded);
            if (parsed != null) break;
          }
        }
      }

      if (parsed == null) {
        final releaseRaw =
            await transport.fetchText(AppUpdateSecurity.latestReleaseApiUrl);
        if (releaseRaw != null && releaseRaw.trim().isNotEmpty) {
          final decoded = jsonDecode(releaseRaw);
          if (decoded is Map<String, dynamic>) {
            parsed = AppUpdateInfo.tryParseGitHubReleaseJson(decoded);
          }
        }
      }

      if (parsed == null) {
        state = state.copyWith(
          phase: manual ? AppUpdatePhase.error : AppUpdatePhase.idle,
          errorMessage: manual ? 'check_failed' : null,
        );
        return;
      }

      if (AppUpdateSecurity.compareSemVer(parsed.version, currentVersion) > 0) {
        final bridge = ref.read(platformBridgeProvider);
        final abis = await bridge.getDeviceAbis();
        state = state.copyWith(
          phase: AppUpdatePhase.available,
          availableUpdate: parsed,
          selectedVariant: parsed.pickVariantLabel(abis),
          downloadProgress: 0.0,
          downloadedBytes: 0,
          totalBytes: 0,
          clearDownloadedApkPath: true,
          clearErrorMessage: true,
        );
        unawaited(_persistState());
        try {
          final prefs = await SharedPreferences.getInstance();
          final lastNotified =
              prefs.getString(kUpdateDeviceNotifiedVersionPrefKey);
          if (lastNotified != parsed.version &&
              _notifiedDeviceVersion != parsed.version) {
            final targetVersion = parsed.version;
            _notifiedDeviceVersion = targetVersion;
            AppLanguage? appLang;
            try {
              appLang = ref.read(userPreferencesProvider).value?.language;
            } catch (_) {}
            final isAr = appLang != null
                ? appLang == AppLanguage.arabic
                : PlatformDispatcher.instance.locale.languageCode == 'ar';
            final title = isAr
                ? (parsed.titleAr.isNotEmpty ? parsed.titleAr : parsed.titleEn)
                : (parsed.titleEn.isNotEmpty ? parsed.titleEn : parsed.titleAr);
            final notes = isAr
                ? (parsed.notesAr.isNotEmpty ? parsed.notesAr : parsed.notesEn)
                : (parsed.notesEn.isNotEmpty ? parsed.notesEn : parsed.notesAr);
            final perfTip = isAr
                ? 'نوصي بالتحديث للحصول على أفضل أداء وتجربة استخدام.'
                : 'Update recommended for the best performance and experience.';
            final body = notes.isNotEmpty
                ? '$perfTip\n$notes'
                : (isAr
                    ? 'يتوفر تحديث جديد v$targetVersion — $perfTip'
                    : 'Update v$targetVersion is available — $perfTip');
            unawaited(
              bridge
                  .showUpdateAvailableNotification(
                    version: targetVersion,
                    title: title.isNotEmpty ? title : 'OH Player v$targetVersion',
                    body: body,
                    isUrgent: parsed.isUrgent,
                  )
                  .then((shown) async {
                    if (shown) {
                      try {
                        await prefs.setString(
                          kUpdateDeviceNotifiedVersionPrefKey,
                          targetVersion,
                        );
                      } catch (_) {}
                    } else if (_notifiedDeviceVersion == targetVersion) {
                      _notifiedDeviceVersion = null;
                    }
                  })
                  .catchError((_) {
                    if (_notifiedDeviceVersion == targetVersion) {
                      _notifiedDeviceVersion = null;
                    }
                  }),
            );
          }
        } catch (_) {}
      } else {
        state = state.copyWith(
          phase: manual ? AppUpdatePhase.upToDate : AppUpdatePhase.idle,
          clearAvailableUpdate: true,
          clearDownloadedApkPath: true,
          clearErrorMessage: true,
        );
      }
    } catch (_) {
      state = state.copyWith(
        phase: manual ? AppUpdatePhase.error : AppUpdatePhase.idle,
        errorMessage: manual ? 'check_failed' : null,
      );
    }
  }

  Future<void> downloadAndInstallUpdate({int resumeFromBytes = 0}) async {
    final info = state.availableUpdate;
    if (info == null || state.phase == AppUpdatePhase.downloading) return;

    final bridge = ref.read(platformBridgeProvider);
    final abis = await bridge.getDeviceAbis();
    final url = info.pickApkUrl(abis);
    final variant = info.pickVariantLabel(abis);
    if (url == null || url.isEmpty) {
      state = state.copyWith(
        phase: AppUpdatePhase.error,
        errorMessage: 'no_apk',
      );
      unawaited(_persistState());
      return;
    }

    _cancelRequested = false;
    _pauseRequested = false;
    _speedSamples
      ..clear()
      ..add((at: DateTime.now(), bytes: resumeFromBytes));
    _emaSpeedBytesPerSec = 0.0;

    state = state.copyWith(
      phase: AppUpdatePhase.downloading,
      selectedVariant: variant,
      isPaused: false,
      insufficientStorage: false,
      speedBytesPerSec: 0.0,
      etaMs: 0,
      downloadProgress: resumeFromBytes > 0 && state.totalBytes > 0
          ? (resumeFromBytes / state.totalBytes).clamp(0.0, 1.0)
          : 0.0,
      downloadedBytes: resumeFromBytes,
      totalBytes: resumeFromBytes > 0 ? state.totalBytes : 0,
      clearErrorMessage: true,
    );
    unawaited(_persistState());

    final transport = ref.read(appUpdateTransportProvider);
    final expectedSha256 = info.pickApkSha256(abis);
    final fileName = 'OH-Player-v${info.version}-$variant.apk';
    await _ensureBackgroundTask(info, url);

    if (_isAndroidNativePlatform && resumeFromBytes == 0) {
      final started = await bridge.startUpdateDownload(
        url: url,
        version: info.version,
        fileName: fileName,
        sha256: expectedSha256 ?? '',
      );
      if (started) {
        _usingNativeDownload = true;
        return;
      }
    }
    _usingNativeDownload = false;

    try {
      final filePath = await transport.downloadApk(
        url: url,
        fileName: fileName,
        resumeFromBytes: resumeFromBytes,
        onProgress: (received, total) {
          final frac = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          final now = DateTime.now();
          final speed = _sampleSmoothedSpeed(now, received);
          final etaMs = (total > received && speed > 1.0)
              ? (((total - received) * 1000.0) / speed).round()
              : 0;
          state = state.copyWith(
            downloadProgress: frac,
            downloadedBytes: received,
            totalBytes: total > 0 ? total : state.totalBytes,
            speedBytesPerSec: speed,
            etaMs: etaMs,
          );
          unawaited(_syncTaskProgress(
            status: BackgroundTaskStatus.running,
            progress: frac,
            bytesProcessed: received,
            totalBytes: total > 0 ? total : state.totalBytes,
            speedBytesPerSec: speed.round(),
            etaMs: etaMs,
          ));
        },
        isCancelled: () => _cancelRequested,
        isPaused: () => _pauseRequested,
      );
      if (expectedSha256 != null && expectedSha256.isNotEmpty) {
        final verified = await verifyDownloadedApkFileSha256(
          filePath,
          expectedSha256,
        );
        if (!verified) {
          state = state.copyWith(
            phase: AppUpdatePhase.error,
            errorMessage: 'sha256_mismatch',
            speedBytesPerSec: 0.0,
            etaMs: 0,
            clearDownloadedApkPath: true,
          );
          unawaited(_persistState());
          unawaited(_syncTaskProgress(
            status: BackgroundTaskStatus.failed,
            errorMessage: 'sha256_mismatch',
            speedBytesPerSec: 0,
            etaMs: 0,
          ));
          return;
        }
      }
      state = state.copyWith(
        phase: AppUpdatePhase.readyToInstall,
        downloadProgress: 1.0,
        speedBytesPerSec: 0.0,
        etaMs: 0,
        isPaused: false,
        downloadedApkPath: filePath,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.completed,
        progress: 1.0,
        outputPath: filePath,
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
      await installDownloadedApk();
    } on AppUpdatePausedException catch (e) {
      state = state.copyWith(
        phase: AppUpdatePhase.paused,
        isPaused: true,
        speedBytesPerSec: 0.0,
        etaMs: 0,
        downloadedBytes: e.downloadedBytes,
        totalBytes: e.totalBytes > 0 ? e.totalBytes : state.totalBytes,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.paused,
        bytesProcessed: e.downloadedBytes,
        totalBytes: e.totalBytes > 0 ? e.totalBytes : state.totalBytes,
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
    } on AppUpdateInsufficientStorageException {
      state = state.copyWith(
        phase: AppUpdatePhase.error,
        insufficientStorage: true,
        errorMessage: 'insufficient_storage',
        speedBytesPerSec: 0.0,
        etaMs: 0,
        isPaused: false,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.failed,
        errorMessage: 'insufficient_storage',
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
    } on AppUpdateCancelledException {
      state = state.copyWith(
        phase: AppUpdatePhase.available,
        downloadProgress: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
        speedBytesPerSec: 0.0,
        etaMs: 0,
        isPaused: false,
        insufficientStorage: false,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.cancelled,
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
    } catch (_) {
      state = state.copyWith(
        phase: AppUpdatePhase.error,
        errorMessage: 'download_failed',
        speedBytesPerSec: 0.0,
        etaMs: 0,
        isPaused: false,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.failed,
        errorMessage: 'download_failed',
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
    }
  }

  double _sampleSmoothedSpeed(DateTime now, int receivedBytes) {
    _speedSamples.add((at: now, bytes: receivedBytes));
    while (_speedSamples.length > 2 &&
        now.difference(_speedSamples.first.at).inMilliseconds > 3000) {
      _speedSamples.removeAt(0);
    }
    if (_speedSamples.length < 2) return _emaSpeedBytesPerSec;
    final oldest = _speedSamples.first;
    final dtMs = now.difference(oldest.at).inMilliseconds;
    if (dtMs <= 0) return _emaSpeedBytesPerSec;
    final dBytes = (receivedBytes - oldest.bytes).clamp(0, receivedBytes);
    final windowSpeed = (dBytes * 1000.0) / dtMs;
    if (_emaSpeedBytesPerSec <= 0.0) {
      _emaSpeedBytesPerSec = windowSpeed;
    } else {
      _emaSpeedBytesPerSec =
          (0.35 * windowSpeed) + (0.65 * _emaSpeedBytesPerSec);
    }
    return _emaSpeedBytesPerSec;
  }

  void pauseDownload() {
    if (state.phase != AppUpdatePhase.downloading) return;
    _pauseRequested = true;
    if (_isAndroidNativePlatform &&
        (_usingNativeDownload || state.phase == AppUpdatePhase.downloading)) {
      unawaited(ref.read(platformBridgeProvider).pauseUpdateDownload());
    }
    state = state.copyWith(
      phase: AppUpdatePhase.paused,
      isPaused: true,
      speedBytesPerSec: 0.0,
      etaMs: 0,
    );
    unawaited(_persistState());
    unawaited(_syncTaskProgress(
      status: BackgroundTaskStatus.paused,
      speedBytesPerSec: 0,
      etaMs: 0,
    ));
  }

  Future<void> resumeDownload() async {
    if (state.phase != AppUpdatePhase.paused && !state.isPaused) return;
    if (_isAndroidNativePlatform) {
      final bridge = ref.read(platformBridgeProvider);
      final info = state.availableUpdate;
      String? url;
      String? fileName;
      String? sha256;
      if (info != null) {
        final abis = await bridge.getDeviceAbis();
        url = info.pickApkUrl(abis);
        final variant = info.pickVariantLabel(abis);
        fileName = 'OH-Player-v${info.version}-$variant.apk';
        sha256 = info.pickApkSha256(abis);
      }
      final ok = await bridge.resumeUpdateDownload(
        url: url,
        version: info?.version,
        fileName: fileName,
        sha256: sha256,
      );
      if (ok) {
        _usingNativeDownload = true;
        state = state.copyWith(
          phase: AppUpdatePhase.downloading,
          isPaused: false,
        );
        unawaited(_persistState());
        unawaited(_syncTaskProgress(status: BackgroundTaskStatus.running));
        return;
      }
    }
    await downloadAndInstallUpdate(resumeFromBytes: state.downloadedBytes);
  }

  /// Opens the verified official GitHub release/APK URL in the system browser
  /// as a fast one-tap fallback when the user prefers browser downloading.
  Future<bool> openDownloadInBrowser() async {
    final info = state.availableUpdate;
    if (info == null) return false;
    final bridge = ref.read(platformBridgeProvider);
    final abis = await bridge.getDeviceAbis();
    final url = info.pickBrowserDownloadUrl(abis);
    if (!AppUpdateSecurity.isAllowedBrowserUpdateUrl(url)) {
      return false;
    }
    return bridge.openExternalUrl(url);
  }

  Future<void> retryDownload() async {
    if (state.availableUpdate == null) {
      await checkForUpdate(manual: true);
      return;
    }
    await downloadAndInstallUpdate(resumeFromBytes: 0);
  }

  Future<void> installDownloadedApk() async {
    final path = state.downloadedApkPath;
    if (path == null || path.isEmpty) return;
    final bridge = ref.read(platformBridgeProvider);
    final canInstall = await bridge.canInstallPackages();
    if (!canInstall) {
      state = state.copyWith(phase: AppUpdatePhase.needsInstallPermission);
      return;
    }
    final launched = await bridge.installDownloadedApk(path);
    if (!launched) {
      state = state.copyWith(
        phase: AppUpdatePhase.error,
        errorMessage: 'install_failed',
      );
    } else {
      state = state.copyWith(phase: AppUpdatePhase.readyToInstall);
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await ref.read(platformBridgeProvider).openInstallUnknownAppsSettings();
  }

  void cancelDownload() {
    _cancelRequested = true;
    _pauseRequested = false;
    if (_isAndroidNativePlatform &&
        (_usingNativeDownload ||
            state.phase == AppUpdatePhase.downloading ||
            state.phase == AppUpdatePhase.paused)) {
      unawaited(ref.read(platformBridgeProvider).cancelUpdateDownload());
    }
    _usingNativeDownload = false;
    if (state.phase == AppUpdatePhase.downloading ||
        state.phase == AppUpdatePhase.paused) {
      state = state.copyWith(
        phase: AppUpdatePhase.available,
        downloadProgress: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
        speedBytesPerSec: 0.0,
        etaMs: 0,
        isPaused: false,
        insufficientStorage: false,
      );
      unawaited(_persistState());
      unawaited(_syncTaskProgress(
        status: BackgroundTaskStatus.cancelled,
        speedBytesPerSec: 0,
        etaMs: 0,
      ));
    }
  }

  void dismissBannerForSession() {
    final version = state.availableUpdate?.version;
    if (version == null) return;
    state = state.copyWith(dismissedVersion: version);
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(
  AppUpdateNotifier.new,
);
