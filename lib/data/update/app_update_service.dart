import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/security/app_update_security.dart';
import 'app_update_io_stub.dart'
    if (dart.library.io) 'app_update_io.dart';
import 'app_update_models.dart';

export 'app_update_models.dart';

final appUpdateTransportProvider = Provider<AppUpdateTransport>((ref) {
  return createPlatformUpdateTransport();
});

final appUpdateCurrentVersionProvider = Provider<String>((ref) {
  return AppConstants.currentAppVersion;
});

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  bool _cancelRequested = false;
  Future<void>? _inFlightCheck;

  @override
  AppUpdateState build() => const AppUpdateState();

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

  Future<void> _performCheck({required bool manual}) async {
    state = state.copyWith(
      phase: AppUpdatePhase.checking,
      clearErrorMessage: true,
    );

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
        final abis = await ref.read(platformBridgeProvider).getDeviceAbis();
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

  Future<void> downloadAndInstallUpdate() async {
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
      return;
    }

    _cancelRequested = false;
    state = state.copyWith(
      phase: AppUpdatePhase.downloading,
      selectedVariant: variant,
      downloadProgress: 0.0,
      downloadedBytes: 0,
      totalBytes: 0,
      clearErrorMessage: true,
    );

    final transport = ref.read(appUpdateTransportProvider);
    final expectedSha256 = info.pickApkSha256(abis);
    try {
      final filePath = await transport.downloadApk(
        url: url,
        fileName: 'OH-Player-v${info.version}-$variant.apk',
        onProgress: (received, total) {
          final frac = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            downloadProgress: frac,
            downloadedBytes: received,
            totalBytes: total > 0 ? total : 0,
          );
        },
        isCancelled: () => _cancelRequested,
      );
      if (expectedSha256 != null && expectedSha256.isNotEmpty) {
        final verified = await verifyDownloadedApkFileSha256(
          filePath,
          expectedSha256,
        );
        if (!verified) {
          state = state.copyWith(
            phase: AppUpdatePhase.error,
            errorMessage: 'download_failed',
            clearDownloadedApkPath: true,
          );
          return;
        }
      }
      state = state.copyWith(
        phase: AppUpdatePhase.readyToInstall,
        downloadProgress: 1.0,
        downloadedApkPath: filePath,
      );
      await installDownloadedApk();
    } on AppUpdateCancelledException {
      state = state.copyWith(
        phase: AppUpdatePhase.available,
        downloadProgress: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
      );
    } catch (_) {
      state = state.copyWith(
        phase: AppUpdatePhase.error,
        errorMessage: 'download_failed',
      );
    }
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
    if (state.phase == AppUpdatePhase.downloading) {
      state = state.copyWith(
        phase: AppUpdatePhase.available,
        downloadProgress: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
      );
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
